# frozen_string_literal: true

require 'json'

# Reads the block log written by scripts/custom/zovos-train.lic (one JSON
# object per line) and summarizes what each training block taught.
#
# The log holds Lich's cached rank, percent and learning state (0-34) before
# and after a block, and the highest learning state seen during it. Lich
# exposes no numeric experience, so everything here is worked out again from
# those three numbers; the outcome words stored in older logs are ignored.
#
#   learned - the learning state rose above where it started (new experience)
#   drained - only the rank or its percent rose: experience that was already
#             in the pool was absorbed, which any block would have allowed
#   none    - nothing moved
#   full    - every judged skill started at 32/34 or higher; nothing to judge
#   unknown - a value was missing
module TrainingAudit
  class BlockLog
    RESULTS = %w[completed timed_out failed_to_start skipped_backoff skipped_full blocked_unsafe not_owned interrupted yielded
                 blocked_maintenance maintenance_due manual_stop maintenance_session].freeze
    PROGRESS = %w[learned drained none full unknown].freeze
    # Results in which the block's script ran to an end.
    RAN = %w[completed timed_out].freeze
    FULL_STATE = 32
    # A longer pause between two blocks is a break in play, not T2 idling.
    SESSION_GAP = 600

    SkillChange = Struct.new(:name, :before, :after, :peak, keyword_init: true) do
      def known? = !before.nil? && !after.nil?
      def ranks = known? ? ((after[0] + (after[1] / 100.0)) - (before[0] + (before[1] / 100.0))).round(2) : nil
      # How far the learning state climbed above its starting point, at any time in the block.
      def rise = known? ? [peak || after[2], after[2]].max - before[2] : nil

      def outcome
        return 'unknown' unless known?
        return 'learned' if rise.positive?

        ranks.positive? ? 'drained' : 'none'
      end
    end

    Record = Struct.new(:label, :command, :character, :started_utc, :duration, :result, :stop_reason, :targets, :skills, :travel, :combat,
                        :hands, :health, :maintenance, :engaged, :line, keyword_init: true) do
      def ran? = RAN.include?(result)
      def judged = targets.empty? ? skills : skills.select { |skill| targets.include?(skill.name) }

      def progress
        outcomes = judged.map(&:outcome)
        return 'unknown' if outcomes.empty? || outcomes.all?('unknown')
        return 'learned' if outcomes.include?('learned')
        return 'full' if judged.select(&:known?).all? { |skill| skill.before[2] >= FULL_STATE }

        outcomes.include?('drained') ? 'drained' : 'none'
      end

      # A run that counts against the block: its script ran and taught nothing, or it could not start.
      def miss? = result == 'failed_to_start' || (ran? && %w[none drained].include?(progress))
      def ended_utc = started_utc && duration ? started_utc + duration : nil

      def category
        case result
        when 'manual_stop' then 'operator requested'
        when 'maintenance_session', 'blocked_maintenance', 'maintenance_due' then 'maintenance'
        when 'blocked_unsafe' then 'safety stop'
        when 'failed_to_start', 'timed_out' then 'runtime failure/timeout'
        when 'interrupted'
          stop_reason.to_s.start_with?('unsafe:') ? 'safety stop' : 'interrupted (source not confirmed)'
        when 'completed'
          stop_reason == 'hunt ended: manual_stop' ? 'stop requested (source not confirmed)' : 'completed'
        else 'not attempted'
        end
      end
    end

    Summary = Struct.new(:label, :command, :targets, :runs, :ran, :by_progress, :by_result, :seconds, :travel, :combat, :miss_streak,
                         :ranks, :rises, keyword_init: true)

    attr_reader :records, :rejected

    def self.load(path) = parse(File.read(path, encoding: 'UTF-8'))

    def self.parse(text)
      records = []
      rejected = []
      text.each_line.with_index(1) do |line, number|
        next if line.strip.empty?

        begin
          records << build(JSON.parse(line), number)
        rescue JSON::ParserError
          rejected << [number, 'not JSON']
        rescue Error => e
          rejected << [number, e.message]
        end
      end
      new(records, rejected)
    end

    def self.build(data, number)
      raise Error, 'not an object' unless data.is_a?(Hash)
      raise Error, 'no label' unless data['label'].is_a?(String) && !data['label'].empty?
      raise Error, "unknown result #{data['result'].inspect}" unless RESULTS.include?(data['result'])

      skills = data['skills'].is_a?(Hash) ? data['skills'] : {}
      hands = data['hands'].is_a?(Hash) ? data['hands'].select { |_, seconds| seconds.is_a?(Numeric) } : {}
      Record.new(label: data['label'], command: data['command'], character: data['character'], started_utc: time_or_nil(data['started_utc']),
                 duration: number_or_nil(data['duration_s']), result: data['result'], stop_reason: data['stop_reason'],
                 targets: Array(data['targets']).map(&:to_s), skills: skills.filter_map { |name, change| skill_change(name, change) },
                 travel: number_or_nil(data['travel_s']), combat: number_or_nil(data['combat_s']), hands: hands,
                 maintenance: number_or_nil(data['maintenance_s']), engaged: number_or_nil(data['engaged_s']),
                 health: data['health'].is_a?(Array) ? data['health'] : nil, line: number)
    end

    def self.skill_change(name, change)
      return nil unless change.is_a?(Hash)

      SkillChange.new(name: name.to_s, before: triple_or_nil(change['before']), after: triple_or_nil(change['after']),
                      peak: change['peak'].is_a?(Integer) ? change['peak'] : nil)
    end

    def self.number_or_nil(value) = value.is_a?(Numeric) ? value : nil
    def self.triple_or_nil(value) = value.is_a?(Array) && value.size == 3 && value.all?(Integer) ? value : nil

    def self.time_or_nil(value)
      value.is_a?(String) ? Time.iso8601(value).utc : nil
    rescue ArgumentError
      nil
    end

    def initialize(records, rejected = [])
      @records = records
      @rejected = rejected
    end

    def summaries
      @records.group_by(&:label).map do |label, runs|
        ran = runs.select(&:ran?)
        # An interrupted block still shows what it taught, so its skills count; whether it "teaches" is judged on finished runs only.
        changes = runs.flat_map(&:judged).select(&:known?).group_by(&:name)
        Summary.new(label: label, command: runs.last.command, targets: runs.last.targets, runs: runs.size, ran: ran.size,
                    by_progress: ran.map(&:progress).tally, by_result: runs.map(&:result).tally,
                    seconds: runs.filter_map(&:duration).sum, travel: runs.filter_map(&:travel).sum, combat: runs.filter_map(&:combat).sum,
                    miss_streak: miss_streak(runs),
                    ranks: changes.transform_values { |list| list.sum(&:ranks).round(2) },
                    rises: changes.transform_values { |list| list.map(&:rise).select(&:positive?).sum })
      end
    end

    # Mean length in minutes of each block's finished runs, for the schedule replay.
    def measured_minutes
      @records.select(&:ran?).group_by(&:label).filter_map do |label, runs|
        seconds = runs.filter_map(&:duration)
        [label, (seconds.sum / seconds.size / 60.0).round(1)] unless seconds.empty?
      end.to_h
    end

    # Blocks whose latest finished runs all taught nothing.
    def ineffective(limit = 3) = summaries.select { |s| s.miss_streak >= limit }

    # Seconds between the end of one block and the start of the next, within a session.
    def between_blocks
      @records.each_cons(2).sum do |earlier, later|
        gap = earlier.ended_utc && later.started_utc ? later.started_utc - earlier.ended_utc : 0
        gap.positive? && gap <= SESSION_GAP ? gap : 0
      end
    end

    # Seconds each item spent in the right hand while combat-trainer ran.
    def hands = @records.each_with_object(Hash.new(0)) { |record, total| record.hands.each { |item, seconds| total[item] += seconds } }

    # A block contains changed and targeted skills, not a complete EXP ALL.
    # Use a full snapshot for pool membership; never promote a partially
    # observed skill just because a higher-ranked one was absent from a log.
    def goals_markdown(snapshot:, policy:, tdp:, trainers:)
      unless snapshot.character && snapshot.character == policy.character && @records.all? { |r| r.character == snapshot.character }
        raise Error, 'block log, snapshot and policy need the same identified character'
      end
      seen = {}
      @records.select(&:started_utc).sort_by { |r| [r.ended_utc || r.started_utc, r.line] }.each do |record|
        record.skills.each do |skill|
          next unless skill.after

          seen[skill.name] = [(skill.after[0] + skill.after[1] / 100.0).round(2), (record.ended_utc || record.started_utc).iso8601]
        end
      end
      lines = ['## Goals in the recorded blocks', '', 'Latest cached observation, not a live rank. No observation means unknown, not zero.',
               '', '| Circle | Skill | Last observed | Observation UTC | Remaining |', '| --- | --- | --- | --- | --- |']
      policy.circle_targets.each do |target, name, needed|
        rank, time = seen[name]
        lines << "| #{target} | #{name} | #{rank || UNKNOWN} | #{time || UNKNOWN} | #{rank ? [needed - rank, 0].max.round(2) : UNKNOWN} |"
      end
      lines << '' << 'TDP membership is based on the supplied snapshot; compare TDP INFO for changes or ties.'
      if !tdp.usable || !trainers.names.all? { |name| snapshot.skill(name)&.ranks }
        lines << 'Contributors unknown: a usable model and complete EXP ALL snapshot are required.'
      else
        lines << '' << '| Snapshot pool | Counted skill | Snapshot rank | Last observed in log | Observation UTC |' << '| --- | --- | --- | --- | --- |'
        tdp.top_x.each_key do |pool|
          tdp.counted_skills(snapshot, pool, trainers.method(:skillset_of)).each do |s|
            rank, time = seen[s.name]
            lines << "| #{pool} | #{s.name} | #{s.fractional_ranks} | #{rank || UNKNOWN} | #{time || UNKNOWN} |"
          end
        end
      end
      "#{lines.join("\n")}\n"
    end

    def to_markdown
      lines = ['# Training block log', '',
               "#{@records.size} block records; #{@rejected.size} unreadable lines. Ranks, percent and learning state are Lich's cached values " \
               'before and after each block, with the highest learning state seen during it. "Learned" means the learning state rose above ' \
               'where it started; "drained" means only the rank fraction rose.', '']
      if @records.empty?
        lines << 'No blocks recorded.'
      else
        lines.concat(summary_table)
        lines << '' << time_line
        engagement = @records.filter_map(&:engaged)
        lines << "Sampled active engagement: #{engagement.empty? ? 'unknown' : "#{minutes(engagement.sum)} minutes"}. " \
                 'Counts only five-second combat samples with a fresh ASSESS opponent targeting you; stale or missing samples are not idle time.'
        maintenance = @records.filter_map(&:maintenance)
        lines << "Measured maintenance: #{maintenance.empty? ? 'unknown' : "#{minutes(maintenance.sum)} minutes"}. " \
                 'A maintenance handoff is not time spent clearing boxes, healing or selling; uninstrumented work is unknown.'
        lines << '' << '## Completion and stop causes' << ''
        lines << 'Per block: normal completions / decisions to run (including blocked starts; excluding yields, back-off, ownership conflicts and standalone maintenance).'
        @records.group_by(&:label).each do |label, group|
          attempts = group.reject { |r| r.category == 'not attempted' || r.result == 'maintenance_session' }
          next if attempts.empty?

          finished = attempts.count { |r| r.category == 'completed' }
          lines << "- #{label}: #{finished}/#{attempts.size} (#{(100.0 * finished / attempts.size).round(1)}%)."
        end
        causes = @records.reject { |r| ['completed', 'not attempted'].include?(r.category) || r.result == 'maintenance_session' }
        causes.group_by { |r| [r.category, r.stop_reason || r.result] }.sort_by { |_, items| -items.size }.each do |(category, why), items|
          lines << "- #{category}: #{why} (#{items.size}x)"
        end
        lines << '' << '## Blocks that are not teaching' << ''
        stuck = ineffective
        lines << '- None: no block has three or more finished runs in a row that taught nothing.' if stuck.empty?
        stuck.each { |s| lines << "- #{s.label}: #{s.miss_streak} runs in a row taught nothing (`#{s.command}`)" }
        lines << '' << '## Skills by block' << ''
        lines << 'Rates use only blocks with paired readings for this skill and a positive recorded duration. Rank gain can include draining a pre-existing pool.'
        lines.concat(skill_table)
        unless hands.empty?
          lines << '' << '## Time in the right hand during combat' << ''
          lines.concat(hand_table)
        end
        lines << '' << '## Latest runs' << ''
        lines.concat(run_table)
      end
      unless @rejected.empty?
        lines << '' << '## Unreadable lines' << ''
        @rejected.each { |number, reason| lines << "- line #{number}: #{reason}" }
      end
      "#{lines.join("\n")}\n"
    end

    private

    # Finished runs at the end of a block's history that taught nothing. Runs
    # that were skipped, blocked or interrupted say nothing and are passed over.
    def miss_streak(runs)
      streak = 0
      runs.reverse_each do |run|
        next unless run.ran? || run.result == 'failed_to_start'
        break unless run.miss?

        streak += 1
      end
      streak
    end

    def minutes(seconds) = (seconds / 60.0).round(1)

    def summary_table
      rows = ['| Block | Runs | Finished | Learned | Drained | Nothing | Full | Unknown | Other results | Minutes | Travel | Combat | Misses in a row |',
              '| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |']
      summaries.each do |s|
        other = s.by_result.reject { |result, _| RAN.include?(result) }.map { |result, count| "#{result} #{count}" }.join(', ')
        counts = PROGRESS.map { |progress| s.by_progress[progress] || 0 }
        rows << "| #{s.label} | #{s.runs} | #{s.ran} | #{counts.join(' | ')} | #{other} | #{minutes(s.seconds)} | #{minutes(s.travel)} | #{minutes(s.combat)} | #{s.miss_streak} |"
      end
      rows
    end

    def time_line
      total = summaries.sum(&:seconds)
      travel = summaries.sum(&:travel)
      "Recorded time: #{minutes(total)} minutes in blocks (#{minutes(travel)} walking with go2, #{minutes(summaries.sum(&:combat))} with combat-trainer running) " \
        "and #{minutes(between_blocks)} minutes between blocks (T2 idling or starting scripts)."
    end

    def skill_table
      rows = ['| Block | Skill | Permanent ranks gained | Ranks/hour | Peak mindstates gained | Mindstates/minute |', '| --- | --- | --- | --- | --- | --- |']
      @records.group_by(&:label).each do |label, group|
        observations = Hash.new { |h, k| h[k] = [] }
        group.each { |r| r.judged.select(&:known?).each { |change| observations[change.name] << [r.duration, change] } }
        observations.keys.sort.each do |skill|
          all = observations.fetch(skill)
          timed = all.select { |duration, _| duration&.positive? }
          seconds = timed.sum(&:first)
          rate = seconds.positive? ? (timed.sum { |_, c| c.ranks } * 3600.0 / seconds).round(2) : UNKNOWN
          mind_rate = seconds.positive? ? (timed.sum { |_, c| [0, c.rise].max } * 60.0 / seconds).round(3) : UNKNOWN
          rows << "| #{label} | #{skill} | #{all.sum { |_, c| c.ranks }.round(2)} | #{rate} | #{all.sum { |_, c| [0, c.rise].max }} | #{mind_rate} |"
        end
      end
      rows << '| (no skill data) | | | | | |' if rows.size == 2
      rows
    end

    def hand_table
      total = hands.values.sum.to_f
      rows = ['| Item | Minutes | Share |', '| --- | --- | --- |']
      hands.sort_by { |_, seconds| -seconds }.each { |item, seconds| rows << "| #{item} | #{minutes(seconds)} | #{(seconds * 100 / total).round}% |" }
      rows
    end

    def run_table
      rows = ['| Started (UTC) | Block | Result | Progress | Stopped because | Seconds |', '| --- | --- | --- | --- | --- | --- |']
      @records.last(20).each do |r|
        rows << "| #{r.started_utc&.iso8601 || UNKNOWN} | #{r.label} | #{r.result} | #{r.progress} | #{r.stop_reason || UNKNOWN} | #{r.duration || UNKNOWN} |"
      end
      rows
    end
  end
end
