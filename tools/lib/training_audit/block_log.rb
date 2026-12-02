# frozen_string_literal: true

require 'json'

# Reads the block log written by scripts/custom/zovos-train.lic (one JSON
# object per line) and summarizes what each training block taught.
#
# The log holds Lich's cached rank, percent and learning state (0-34) before
# and after a block. Lich exposes no numeric experience, so "earned" below
# means the rank fraction rose; nothing is derived from elapsed time.
module TrainingAudit
  class BlockLog
    RESULTS = %w[completed timed_out failed_to_start skipped_backoff blocked_unsafe not_owned interrupted].freeze
    PROGRESS = %w[rank_gain state_gain earned_only none unknown].freeze
    # Results in which the block's script actually ran to an end.
    RAN = %w[completed timed_out].freeze
    PROGRESS_TEXT = {
      'rank_gain' => 'gained a rank', 'state_gain' => 'learning state rose', 'earned_only' => 'rank fraction rose, learning state did not',
      'none' => 'no measurable progress', 'unknown' => 'not measurable'
    }.freeze

    SkillChange = Struct.new(:name, :before, :after, :outcome, :ranks, :state, keyword_init: true)
    Record = Struct.new(:label, :command, :started_utc, :duration, :result, :stop_reason, :progress, :targets, :skills,
                        :start_threshold, :cooldown, :max_minutes, :line, keyword_init: true) do
      def ran? = RAN.include?(result)
      # A run that counts against the block: its script ran and nothing moved, or it could not start.
      def miss? = result == 'failed_to_start' || (ran? && progress == 'none')
      def taught? = ran? && %w[rank_gain state_gain].include?(progress)
    end
    Summary = Struct.new(:label, :command, :targets, :runs, :ran, :by_progress, :by_result, :seconds, :miss_streak, :last,
                         :ranks, :states, keyword_init: true)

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
      Record.new(label: data['label'], command: data['command'], started_utc: time_or_nil(data['started_utc']),
                 duration: number_or_nil(data['duration_s']), result: data['result'], stop_reason: data['stop_reason'],
                 progress: PROGRESS.include?(data['progress']) ? data['progress'] : 'unknown',
                 targets: Array(data['targets']).map(&:to_s), skills: skills.filter_map { |name, change| skill_change(name, change) },
                 start_threshold: number_or_nil(data['start_threshold']), cooldown: number_or_nil(data['cooldown_s']),
                 max_minutes: number_or_nil(data['max_minutes']), line: number)
    end

    def self.skill_change(name, change)
      return nil unless change.is_a?(Hash)

      SkillChange.new(name: name.to_s, before: triple_or_nil(change['before']), after: triple_or_nil(change['after']),
                      outcome: PROGRESS.include?(change['outcome']) ? change['outcome'] : 'unknown',
                      ranks: number_or_nil(change['ranks']), state: number_or_nil(change['state']))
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
        changes = ran.flat_map { |r| r.skills.select { |s| r.targets.empty? || r.targets.include?(s.name) } }
        Summary.new(label: label, command: runs.last.command, targets: runs.last.targets, runs: runs.size, ran: ran.size,
                    by_progress: ran.map(&:progress).tally, by_result: runs.map(&:result).tally,
                    seconds: ran.filter_map(&:duration).sum, miss_streak: miss_streak(runs), last: runs.last,
                    ranks: changes.group_by(&:name).transform_values { |list| list.filter_map(&:ranks).sum.round(2) },
                    states: changes.group_by(&:name).transform_values { |list| list.filter_map(&:state).select(&:positive?).sum })
      end
    end

    # Blocks whose latest runs all ended with no measurable progress.
    def ineffective(limit = 3) = summaries.select { |s| s.miss_streak >= limit }

    def to_markdown
      lines = ['# Training block log', '',
               "#{@records.size} block records; #{@rejected.size} unreadable lines. Ranks, percent and learning state are Lich's cached values " \
               'before and after each block; no numeric experience is available, and nothing is estimated from elapsed time.', '']
      if @records.empty?
        lines << 'No blocks recorded.'
      else
        lines.concat(summary_table)
        lines << '' << '## Blocks that are not teaching' << ''
        stuck = ineffective
        lines << '- None: no block has three or more consecutive runs without measurable progress.' if stuck.empty?
        stuck.each { |s| lines << "- #{s.label}: #{s.miss_streak} runs in a row with no measurable progress (`#{s.command}`)" }
        lines << '' << '## Skills by block' << ''
        lines.concat(skill_table)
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

    # Consecutive misses at the end of a block's history. Runs that were
    # skipped, blocked or interrupted say nothing either way and are passed over.
    def miss_streak(runs)
      streak = 0
      runs.reverse_each do |run|
        next unless run.ran? || run.result == 'failed_to_start'
        break unless run.miss?

        streak += 1
      end
      streak
    end

    def summary_table
      rows = ['| Block | Runs | Ran | Rank gained | State rose | Earned only | No progress | Not measurable | Other results | Minutes | Misses in a row |',
              '| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |']
      summaries.each do |s|
        other = s.by_result.reject { |result, _| RAN.include?(result) }.map { |result, count| "#{result} #{count}" }.join(', ')
        counts = PROGRESS.map { |progress| s.by_progress[progress] || 0 }
        rows << "| #{s.label} | #{s.runs} | #{s.ran} | #{counts.join(' | ')} | #{other} | #{(s.seconds / 60.0).round(1)} | #{s.miss_streak} |"
      end
      rows
    end

    def skill_table
      rows = ['| Block | Skill | Ranks gained | Learning states gained |', '| --- | --- | --- | --- |']
      summaries.each do |s|
        (s.ranks.keys | s.states.keys).sort.each { |skill| rows << "| #{s.label} | #{skill} | #{s.ranks[skill]} | #{s.states[skill]} |" }
      end
      rows << '| (no skill data) | | | |' if rows.size == 2
      rows
    end

    def run_table
      rows = ['| Started (UTC) | Block | Result | Progress | Stopped because | Seconds |', '| --- | --- | --- | --- | --- | --- |']
      @records.last(20).each do |r|
        rows << "| #{r.started_utc&.iso8601 || UNKNOWN} | #{r.label} | #{r.result} | #{PROGRESS_TEXT[r.progress]} | #{r.stop_reason || UNKNOWN} | #{r.duration || UNKNOWN} |"
      end
      rows
    end
  end
end
