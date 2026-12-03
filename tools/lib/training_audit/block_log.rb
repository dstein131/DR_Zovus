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
    RESULTS = %w[completed timed_out failed_to_start skipped_backoff blocked_unsafe not_owned interrupted yielded].freeze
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

    Record = Struct.new(:label, :command, :started_utc, :duration, :result, :stop_reason, :targets, :skills, :travel, :combat,
                        :hands, :health, :line, keyword_init: true) do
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
      Record.new(label: data['label'], command: data['command'], started_utc: time_or_nil(data['started_utc']),
                 duration: number_or_nil(data['duration_s']), result: data['result'], stop_reason: data['stop_reason'],
                 targets: Array(data['targets']).map(&:to_s), skills: skills.filter_map { |name, change| skill_change(name, change) },
                 travel: number_or_nil(data['travel_s']), combat: number_or_nil(data['combat_s']), hands: hands,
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
        lines << '' << '## Blocks that are not teaching' << ''
        stuck = ineffective
        lines << '- None: no block has three or more finished runs in a row that taught nothing.' if stuck.empty?
        stuck.each { |s| lines << "- #{s.label}: #{s.miss_streak} runs in a row taught nothing (`#{s.command}`)" }
        lines << '' << '## Skills by block' << ''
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
      rows = ['| Block | Skill | Ranks gained | Ranks per hour of this block | Learning states risen |', '| --- | --- | --- | --- | --- |']
      summaries.each do |s|
        s.ranks.keys.sort.each do |skill|
          rate = s.seconds.positive? ? (s.ranks[skill] * 3600.0 / s.seconds).round(2) : UNKNOWN
          rows << "| #{s.label} | #{skill} | #{s.ranks[skill]} | #{rate} | #{s.rises[skill]} |"
        end
      end
      rows << '| (no skill data) | | | | |' if rows.size == 2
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
