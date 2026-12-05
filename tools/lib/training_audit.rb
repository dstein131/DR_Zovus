# frozen_string_literal: true

require 'psych'
require 'time'
require 'date'

# Offline, read-only analysis of character snapshots against DR-Scripts
# profile settings. Nothing here connects to a game, Lich, or the network.
# Missing data is reported as unknown; it is never treated as zero.
module TrainingAudit
  MINDSTATE_MAX = 34
  MODES = %w[direct indirect].freeze
  CONFIDENCE = %w[confirmed inferred unverified].freeze
  UNKNOWN = 'unknown'
  # scripts/custom/zovos-train.lic: `zovos-train <suffix> [max=<minutes>] <script> [args]`.
  WRAPPER = 'zovos-train'

  class Error < StandardError; end

  def self.load_yaml(path)
    Psych.safe_load(File.read(path, encoding: 'UTF-8'), permitted_classes: [Date, Time, Symbol, Regexp], aliases: true)
  end

  # One entry of a training_list block's `scripts`, with the wrapper removed.
  # also: extra skills the block is judged by; fair: gives way to a lower
  # block that has waited longer; restart: the skill whose T2 cooldown the
  # wrapper restarts when the block ends.
  BlockCommand = Struct.new(:raw, :wrapped, :suffix, :max_minutes, :also, :fair, :restart, :words, keyword_init: true) do
    def script = words.first
    def args = words.drop(1)
  end

  def self.block_command(raw)
    words = raw.to_s.split
    return BlockCommand.new(raw: raw.to_s, wrapped: false, also: [], fair: false, words: words) unless words.first == WRAPPER

    inner = words.drop(1)
    suffix = inner.shift
    options = {}
    while (option = /\A(?:(max|also|restart)=(.+)|(fair))\z/.match(inner.first.to_s))
      options[option[1] || option[3]] = option[2] || true
      inner.shift
    end
    BlockCommand.new(raw: raw.to_s, wrapped: true, suffix: suffix, max_minutes: options['max']&.then { |value| value.match?(/\A\d+\z/) ? value.to_i : nil },
                     also: options['also'].to_s.split(',').map { |name| name.tr('_', ' ') }, fair: options['fair'] == true, restart: options['restart']&.tr('_', ' '), words: inner)
  end

  Skill = Struct.new(:name, :ranks, :percent, :mindstate, :label, keyword_init: true) do
    def fractional_ranks
      ranks.nil? ? nil : ranks + (percent || 0) / 100.0
    end

    def learning?
      !mindstate.nil? && mindstate.positive?
    end
  end

  # A character snapshot (see character/baseline/snapshot.example.yaml).
  class Snapshot
    attr_reader :character, :captured_utc, :sources, :circle, :tdps, :total_ranks, :skills, :path

    def self.load(path)
      data = TrainingAudit.load_yaml(path)
      raise Error, "#{path}: snapshot must be a mapping" unless data.is_a?(Hash)

      new(data, path: path)
    end

    def initialize(data, path: nil)
      @path = path
      @character = data['character']
      @captured_utc = parse_time(data['captured_utc'])
      @sources = Array(data['sources'])
      advancement = data['advancement'].is_a?(Hash) ? data['advancement'] : {}
      @circle = int_or_nil(advancement['circle'])
      @tdps = int_or_nil(advancement['tdps'])
      @total_ranks = int_or_nil(advancement['total_ranks'])
      @skills = parse_skills(data['skills'])
    end

    def skill(name) = @skills[name]
    def skill_names = @skills.keys

    private

    def parse_skills(list)
      return {} if list.nil?
      raise Error, 'skills must be a list of mappings' unless list.is_a?(Array)

      list.each_with_object({}) do |entry, result|
        raise Error, "skill entry must be a mapping with a name: #{entry.inspect}" unless entry.is_a?(Hash) && entry['name']

        name = entry['name'].to_s
        raise Error, "duplicate skill in snapshot: #{name}" if result.key?(name)

        mindstate = int_or_nil(entry['mindstate'])
        if mindstate && !mindstate.between?(0, MINDSTATE_MAX)
          raise Error, "#{name}: mindstate #{mindstate} outside 0..#{MINDSTATE_MAX}"
        end

        result[name] = Skill.new(name: name, ranks: int_or_nil(entry['ranks']), percent: int_or_nil(entry['progress_percent']),
                                 mindstate: mindstate, label: entry['mindstate_label'])
      end
    end

    def int_or_nil(value) = value.is_a?(Integer) ? value : nil

    def parse_time(value)
      case value
      when Time then value.utc
      when String then Time.iso8601(value).utc
      end
    rescue ArgumentError
      raise Error, "captured_utc is not ISO-8601: #{value.inspect}"
    end
  end

  # Parses pasted `EXP ALL` output. Checked against representative output;
  # unrecognised fields stay unknown (nil).
  module ExpAllParser
    SKILL = /([A-Z][A-Za-z' ]*?):\s+(\d+)\s+(\d+)%\s+([a-z][a-z ]*?)\s+\((\d+)\/#{MINDSTATE_MAX}\)/
    CIRCLE = /^Circle:\s+(\d+)/
    TDPS = /Time Development Points:\s+(\d+)/
    TOTAL = /Total Ranks Displayed:\s+(\d+)/

    module_function

    def parse(text, character: nil, captured_utc: nil, source: 'EXP ALL (manual paste)')
      skills = text.scan(SKILL).map do |name, ranks, percent, label, mindstate|
        { 'name' => name.strip, 'ranks' => ranks.to_i, 'progress_percent' => percent.to_i,
          'mindstate' => mindstate.to_i, 'mindstate_label' => label.strip }
      end
      raise Error, 'no skill lines recognised in EXP ALL text' if skills.empty?

      names = skills.map { |s| s['name'] }
      dupes = names.select { |n| names.count(n) > 1 }.uniq
      raise Error, "duplicate skills in EXP ALL text: #{dupes.join(', ')}" unless dupes.empty?

      capture = ->(regex) { (m = regex.match(text)) ? m[1].to_i : nil }
      { 'schema_version' => 1, 'character' => character, 'captured_utc' => captured_utc, 'sources' => [source],
        'advancement' => { 'circle' => capture[CIRCLE], 'tdps' => capture[TDPS], 'total_ranks' => capture[TOTAL] },
        'skills' => skills }
    end
  end

  # Skill -> trainer mapping (tools/data/skill-trainers.yaml).
  class TrainerMap
    Trainer = Struct.new(:script, :mode, :via, :status, :requires, :note, :scheduled_by, keyword_init: true)
    Entry = Struct.new(:name, :skillset, :trainers, keyword_init: true)

    attr_reader :entries, :sources

    def self.load(path) = new(TrainingAudit.load_yaml(path))

    def initialize(data)
      raise Error, 'trainer map must be a mapping with skills' unless data.is_a?(Hash) && data['skills'].is_a?(Hash)

      @sources = Array(data['sources'])
      @entries = data['skills'].to_h do |name, spec|
        spec ||= {}
        trainers = Array(spec['trainers']).map do |t|
          mode = t['mode'] || 'direct'
          status = t['status'] || 'unverified'
          raise Error, "#{name}: mode must be one of #{MODES.join('/')}" unless MODES.include?(mode)
          raise Error, "#{name}: status must be one of #{CONFIDENCE.join('/')}" unless CONFIDENCE.include?(status)
          raise Error, "#{name}: trainer needs a script" unless t['script']

          Trainer.new(script: t['script'], mode: mode, via: t['via'], status: status, requires: Array(t['requires']),
                      note: t['note'], scheduled_by: Array(t['scheduled_by'] || t['script']))
        end
        [name, Entry.new(name: name, skillset: spec['skillset'], trainers: trainers)]
      end
    end

    def [](name) = @entries[name]
    def names = @entries.keys
    def skillset_of(name) = @entries[name]&.skillset
  end

  # Top-level merge of profile files in load order (later wins), mirroring
  # Lich's top-level replacement. base.yaml is only included when passed.
  class Profile
    attr_reader :settings, :paths, :base_supplied, :sources

    def self.load(paths, base: nil)
      files = ([base] + Array(paths)).compact
      sources = {}
      merged = files.each_with_object({}) do |path, acc|
        data = TrainingAudit.load_yaml(path) || {}
        raise Error, "#{path}: profile must be a mapping" unless data.is_a?(Hash)

        data.each_key { |key| sources[key] = File.basename(path) }
        acc.merge!(data)
      end
      new(merged, paths: files, base_supplied: !base.nil?, sources: sources)
    end

    def initialize(settings, paths: [], base_supplied: false, sources: {})
      @settings = settings
      @paths = paths
      @base_supplied = base_supplied
      @sources = sources
    end

    def [](name) = @settings[name]
    def key?(name) = @settings.key?(name)
    # File that supplied a top-level key (the last one to set it), or nil.
    def source_of(name) = @sources[name]
    def training_list = @settings['training_list'].is_a?(Array) ? @settings['training_list'] : []
    def weapon_training = @settings['weapon_training'].is_a?(Hash) ? @settings['weapon_training'] : {}
    def crossing_training = Array(@settings['crossing_training'])
    def hunting_info = Array(@settings['hunting_info'])
    def commands(block) = Array(block['scripts']).map { |s| TrainingAudit.block_command(s) }

    def blocks_for(script)
      training_list.select { |b| commands(b).any? { |c| c.script == script } }
    end

    # True when a training_list block starts a command beginning with these
    # words, e.g. "attunement health" matches "attunement health rooms=10".
    def block_runs?(command)
      wanted = command.split
      training_list.any? { |b| commands(b).any? { |c| c.words.first(wanted.size) == wanted } }
    end

    # Weapon skills combat-trainer will rotate: a named weapon, or Brawling with
    # an empty entry (unarmed). Other empty entries are misconfigurations.
    def weapon_configured?(skill)
      weapon_training.key?(skill) && (skill == 'Brawling' || !weapon_training[skill].to_s.empty?)
    end

    def configured_weapons = weapon_training.keys.select { |s| weapon_configured?(s) }

    # True when the profile explicitly configures the skill through `via`.
    def configures?(skill, via)
      case via
      when nil, 'always' then true
      when 'weapon_training' then weapon_configured?(skill)
      when 'weapon_training_any' then !configured_weapons.empty?
      when 'crossing_training' then crossing_training.include?(skill)
      when 'hunting_info' then !hunting_info.empty?
      when /\Ablock:(.+)\z/ then block_runs?(Regexp.last_match(1))
      when /\Aany:(\w+)\z/
        section = @settings[Regexp.last_match(1)]
        section.respond_to?(:empty?) && !section.empty?
      when /\A(\w+)\.(.+)\z/
        section = @settings[Regexp.last_match(1)]
        return false unless section.is_a?(Hash) && section.key?(Regexp.last_match(2))

        value = section[Regexp.last_match(2)]
        !(value.nil? || value == false || (value.respond_to?(:empty?) && value.empty?))
      else
        section = @settings[via]
        return section.key?(skill) if section.is_a?(Hash)

        # Lists hold skill names, or spell entries that name their skill (offensive_spells).
        Array(section).any? { |item| item.is_a?(Hash) ? item['skill'] == skill : item == skill }
      end
    end
  end

  # Structural findings about scheduling configuration.
  class ConfigAudit
    Finding = Struct.new(:severity, :message, keyword_init: true)
    SEVERITIES = %w[error warn info].freeze

    def initialize(profile, trainer_map)
      @profile = profile
      @map = trainer_map
    end

    def findings
      list = []
      blocks = @profile.training_list
      list << finding('warn', 'training_list is empty or missing: t2 has nothing to do') if blocks.empty?
      skills_seen = Hash.new { |h, k| h[k] = [] }
      scripts_seen = Hash.new { |h, k| h[k] = [] }
      blocks.each_with_index do |block, index|
        name = block['name'] || "block #{index + 1}"
        skills = Array(block['skill']).map(&:to_s)
        scripts = @profile.commands(block).filter_map(&:script)
        start = block['start']
        # T2 runs a block while its skill is below `start`; learning states end at
        # 34, so 35 means "whenever the cooldown has passed".
        if !start.is_a?(Integer) || !start.between?(0, MINDSTATE_MAX + 1)
          list << finding('error', "#{name}: start must be an integer 0..#{MINDSTATE_MAX + 1}, got #{start.inspect}")
        elsif start.zero?
          list << finding('info', "#{name}: start 0 disables the block (no mindstate is below 0)")
        end
        list << finding('error', "#{name}: no scripts") if scripts.empty?
        list << finding('error', "#{name}: no skills") if skills.empty?
        if scripts.include?('hunting-buddy') && scripts.include?('combat-trainer')
          list << finding('error', "#{name}: starts both hunting-buddy and combat-trainer (double ownership of combat)")
        end
        skills.each { |s| skills_seen[s] << name }
        scripts.each { |s| scripts_seen[s] << name }
        skills.each do |skill|
          entry = @map[skill]
          next list << finding('warn', "#{name}: #{skill} has no trainer mapping") unless entry

          owners = entry.trainers.flat_map(&:scheduled_by)
          next if scripts.any? { |s| owners.include?(s) }

          list << finding('warn', "#{name}: none of #{scripts.join(', ')} is a known trainer for #{skill}")
        end
      end
      skills_seen.select { |_, b| b.size > 1 }.each do |skill, names|
        list << finding('info', "#{skill} appears in several blocks: #{names.join(', ')} (first eligible block wins each scan)")
      end
      scripts_seen.select { |_, b| b.size > 1 }.each do |script, names|
        list << finding('warn', "#{script} is started by several blocks: #{names.join(', ')}")
      end
      list.concat(hunt_findings)
      list.sort_by { |f| SEVERITIES.index(f.severity) }
    end

    private

    def finding(severity, message) = Finding.new(severity: severity, message: message)

    def weapon_skill?(skill) = @map[skill]&.trainers&.any? { |t| t.via == 'weapon_training' }

    def hunt_findings
      list = []
      hunt_blocks = @profile.blocks_for('hunting-buddy')
      list << finding('error', 'hunting-buddy is scheduled but hunting_info is empty') if !hunt_blocks.empty? && @profile.hunting_info.empty?
      block_skills = hunt_blocks.flat_map { |b| Array(b['skill']).map(&:to_s) }
      configured = @profile.configured_weapons
      (@profile.weapon_training.keys - configured).each do |skill|
        list << finding('warn', "#{skill} has an empty weapon_training entry (only Brawling may be unarmed); combat-trainer cannot wield it")
      end
      unless hunt_blocks.empty?
        (configured - block_skills).each do |skill|
          list << finding('info', "#{skill} is in weapon_training but not in a hunting block's skill list (it still rotates; it does not gate the block)")
        end
      end
      (block_skills - configured).select { |s| weapon_skill?(s) }.each do |skill|
        list << finding('error', "#{skill} gates a hunting block but has no weapon_training entry")
      end
      @profile.hunting_info.each_with_index do |hunt, i|
        zone = hunt[:zone] || hunt['zone']
        duration = hunt[:duration] || hunt['duration']
        list << finding('error', "hunting_info[#{i}]: missing :zone") if zone.nil?
        list << finding('warn', "hunting_info[#{i}]: no positive :duration; the hunt ends only on stop_on") unless duration.is_a?(Integer) && duration.positive?
        (Array(hunt['stop_on']) - configured).select { |s| weapon_skill?(s) }.each do |skill|
          list << finding('error', "hunting_info[#{i}]: stop_on #{skill} is not in weapon_training")
        end
      end
      list
    end
  end

  # Per-skill coverage classification.
  class Coverage
    Row = Struct.new(:skill, :skillset, :rank, :mindstate, :status, :confidence, :trainers, :schedule, :requires, keyword_init: true)
    STATUSES = %w[configured indirect available unsupported].freeze

    def initialize(snapshot:, profile:, trainer_map:)
      @snapshot = snapshot
      @profile = profile
      @map = trainer_map
    end

    def rows
      (@map.names + (@snapshot&.skill_names || [])).uniq.sort.map { |name| row_for(name) }
    end

    def summary = rows.group_by(&:status).transform_values(&:size)

    private

    def row_for(name)
      entry = @map[name]
      observed = @snapshot&.skill(name)
      trainers = entry ? entry.trainers : []
      active = trainers.select { |t| @profile.configures?(name, t.via) }
      status = if active.any? { |t| t.mode == 'direct' } then 'configured'
               elsif active.any? then 'indirect'
               elsif trainers.any? then 'available'
               else 'unsupported'
               end
      shown = active.empty? ? trainers : active
      confidence = if active.empty? then (trainers.empty? ? UNKNOWN : 'n/a')
                   else CONFIDENCE.find { |c| active.any? { |t| t.status == c } }
                   end
      Row.new(skill: name, skillset: entry&.skillset || UNKNOWN, rank: observed&.ranks || UNKNOWN,
              mindstate: observed&.mindstate || UNKNOWN, status: status, confidence: confidence,
              trainers: shown.map { |t| "#{t.script} (#{t.mode})" }.uniq, schedule: schedule_for(shown),
              requires: shown.flat_map(&:requires).uniq)
    end

    def schedule_for(trainers)
      blocks = trainers.flat_map(&:scheduled_by).uniq.flat_map { |o| @profile.blocks_for(o) }.uniq
      return 'not scheduled' if blocks.empty?

      blocks.map do |b|
        start = b['start']
        start.is_a?(Integer) && start.positive? ? "#{b['name']} (start #{start})" : "#{b['name']} (disabled)"
      end.join('; ')
    end
  end

  # Before/after comparison of two snapshots.
  class Comparison
    Delta = Struct.new(:skill, :before, :after, :ranks_gained, :mindstate_before, :mindstate_after, :ranks_per_hour, :flag,
                       keyword_init: true)
    attr_reader :before, :after

    def initialize(before, after)
      @before = before
      @after = after
    end

    def elapsed_hours
      return nil unless before.captured_utc && after.captured_utc

      hours = (after.captured_utc - before.captured_utc) / 3600.0
      raise Error, 'after snapshot is older than before snapshot' if hours.negative?

      hours
    end

    def deltas
      (before.skill_names + after.skill_names).uniq.sort.map do |name|
        b = before.skill(name)
        a = after.skill(name)
        gained = b&.fractional_ranks && a&.fractional_ranks ? (a.fractional_ranks - b.fractional_ranks).round(2) : nil
        hours = elapsed_hours
        rate = gained && hours&.positive? ? (gained / hours).round(3) : nil
        Delta.new(skill: name, before: b&.fractional_ranks, after: a&.fractional_ranks, ranks_gained: gained,
                  mindstate_before: b&.mindstate, mindstate_after: a&.mindstate, ranks_per_hour: rate, flag: flag_for(b, a, gained))
      end
    end

    def tdps_gained = before.tdps && after.tdps ? after.tdps - before.tdps : nil
    def total_ranks_gained = deltas.filter_map(&:ranks_gained).sum.round(2)

    private

    def flag_for(before, after, gained)
      return 'missing in one snapshot' if before.nil? || after.nil?
      return 'rank unknown' if gained.nil?
      return 'rank decreased (data error?)' if gained.negative?
      return 'locked/capped' if after.mindstate && after.mindstate >= 32
      return 'not learning' if gained.zero? && after.mindstate&.zero?
      return 'learning, no rank yet' if gained.zero? && after.learning?

      nil
    end
  end

  # Skillset-pool TDP model as documented on Elanthipedia (tools/data/tdp-assumptions.yaml).
  # Estimates are only produced when the assumptions file is marked usable;
  # observed TDP deltas are always reported separately from estimates.
  class TdpModel
    PoolEstimate = Struct.new(:skillset, :counted, :average_before, :average_after, :deposits, :tdps, keyword_init: true)
    attr_reader :usable, :source, :description, :payouts, :top_x, :excluded, :pool_points

    def self.load(path) = new(TrainingAudit.load_yaml(path))

    def initialize(data)
      data ||= {}
      @usable = data['usable'] == true
      @source = data['source']
      @description = data['description']
      @pool_points = data['pool_points']
      @payouts = data['payouts'] || {}
      @top_x = data['top_x'] || {}
      @excluded = Array(data['excluded_skills'])
      @pool_overrides = data['pool_overrides'] || {}
      return unless @usable
      raise Error, 'tdp-assumptions: pool_points must be a positive integer' unless @pool_points.is_a?(Integer) && @pool_points.positive?
      raise Error, 'tdp-assumptions: payouts and top_x must cover the same skillsets' unless @payouts.keys.sort == @top_x.keys.sort
    end

    # Pool a skill feeds: an explicit override (e.g. the guild skill) or its skillset.
    def pool_of(name, skillset_of) = @pool_overrides[name] || skillset_of.call(name)

    # Skills that currently count toward a pool, highest ranks first.
    def counted_skills(snapshot, skillset, skillset_of)
      x = @top_x[skillset]
      return nil unless x

      pool = snapshot.skills.values.select { |s| pool_of(s.name, skillset_of) == skillset && !@excluded.include?(s.name) && s.ranks }
      pool.sort_by { |s| [-s.ranks, s.name] }.first(x)
    end

    def average(snapshot, skillset, skillset_of)
      counted = counted_skills(snapshot, skillset, skillset_of)
      return nil if counted.nil? || counted.size < @top_x[skillset]

      counted.sum(&:ranks) / counted.size.to_f
    end

    # Lifetime TDPs a pool would have paid at the given whole-number average,
    # ignoring carry-over: sum(1..avg) points / pool_points * payout. Used to
    # reconcile the model against in-game TDP INFO totals.
    def cumulative(skillset, average)
      return nil unless usable && @payouts[skillset] && average

      avg = average.floor
      (avg * (avg + 1) / 2.0 / @pool_points * @payouts[skillset]).round(1)
    end

    def estimate(before, after, skillset_of)
      return nil unless usable

      @payouts.keys.map do |skillset|
        a0 = average(before, skillset, skillset_of)
        a1 = average(after, skillset, skillset_of)
        counted = counted_skills(after, skillset, skillset_of)&.map(&:name) || []
        next PoolEstimate.new(skillset: skillset, counted: counted, average_before: a0, average_after: a1, deposits: nil, tdps: nil) if a0.nil? || a1.nil?

        deposits = (a0.floor + 1..a1.floor).sum
        PoolEstimate.new(skillset: skillset, counted: counted, average_before: a0, average_after: a1, deposits: deposits,
                         tdps: (deposits * @payouts[skillset] / @pool_points.to_f).round(2))
      end
    end
  end

  # Markdown report assembly.
  class Report
    def initialize(snapshot: nil, profile:, trainer_map:, comparison: nil, tdp_model: nil, generated_at: Time.now.utc,
                   catalog: nil, policy: nil, title_data: nil)
      @snapshot = snapshot || comparison&.after
      @profile = profile
      @map = trainer_map
      @comparison = comparison
      @tdp = tdp_model
      @generated_at = generated_at
      @catalog = catalog
      @policy = policy
      @title_data = title_data
    end

    def to_markdown
      sections = [header, coverage_section, config_section]
      sections << progression_section if @comparison
      sections << tdp_section
      if @policy
        sections.concat(PlanReport.new(policy: @policy, snapshot: @snapshot, profile: @profile, trainer_map: @map, tdp_model: @tdp,
                                       comparison: @comparison, title_data: @title_data).sections)
      end
      sections << unknown_section
      "#{sections.join("\n\n")}\n"
    end

    private

    def header
      lines = ['# Training coverage report', '', "Generated #{@generated_at.utc.iso8601} from offline files only (no game connection).", '',
               "- Profile files: #{@profile.paths.map { |p| File.basename(p) }.join(', ')}",
               "- Inherited base.yaml defaults: #{@profile.base_supplied ? 'included' : 'NOT supplied (inherited keys unknown)'}"]
      lines << if @snapshot
                 "- Snapshot: #{@snapshot.character || UNKNOWN} captured #{@snapshot.captured_utc&.iso8601 || UNKNOWN} " \
                 "(#{@snapshot.skills.size} skills, circle #{@snapshot.circle || UNKNOWN}, TDPs #{@snapshot.tdps || UNKNOWN})"
               else
                 '- Snapshot: none supplied; ranks and learning states are unknown'
               end
      lines.join("\n")
    end

    def coverage_section
      coverage = Coverage.new(snapshot: @snapshot, profile: @profile, trainer_map: @map)
      counts = coverage.summary
      lines = ['## Skill coverage matrix', '',
               "Configured: #{counts['configured'] || 0} · Indirect: #{counts['indirect'] || 0} · " \
               "Available but unconfigured: #{counts['available'] || 0} · Unsupported: #{counts['unsupported'] || 0}", '',
               '| Skill | Set | Rank | Mind | Coverage | Confidence | Trainer | Schedule | Requires |', '| --- | --- | --- | --- | --- | --- | --- | --- | --- |']
      coverage.rows.each do |r|
        lines << "| #{r.skill} | #{r.skillset} | #{r.rank} | #{r.mindstate} | #{r.status} | #{r.confidence} | #{r.trainers.join('<br>')} | #{r.schedule} | #{r.requires.join('; ')} |"
      end
      lines.join("\n")
    end

    def config_section
      findings = ConfigAudit.new(@profile, @map).findings
      findings += ScheduleAudit.new(@profile, @catalog, guild: @policy&.guild).findings if @catalog
      findings = findings.sort_by { |f| ConfigAudit::SEVERITIES.index(f.severity) }
      lines = ['## Configuration findings', '']
      lines << '- No structural findings.' if findings.empty?
      findings.each { |f| lines << "- **#{f.severity.upcase}** #{f.message}" }
      lines.join("\n")
    end

    def progression_section
      hours = @comparison.elapsed_hours
      lines = ['## Progression between snapshots', '',
               "Elapsed: #{hours ? format('%.2f h', hours) : "#{UNKNOWN} (captured_utc missing)"} · Total ranks gained: #{@comparison.total_ranks_gained} · " \
               "Observed TDP change: #{@comparison.tdps_gained || UNKNOWN}", '',
               '| Skill | Before | After | Δ ranks | Mind before→after | Ranks/h | Flag |', '| --- | --- | --- | --- | --- | --- | --- |']
      @comparison.deltas.each do |d|
        lines << "| #{d.skill} | #{fmt(d.before)} | #{fmt(d.after)} | #{fmt(d.ranks_gained)} | #{d.mindstate_before || UNKNOWN}→#{d.mindstate_after || UNKNOWN} | #{fmt(d.ranks_per_hour)} | #{d.flag} |"
      end
      bottlenecks = @comparison.deltas.select { |d| ['not learning', 'locked/capped'].include?(d.flag) }
      scheduled = Coverage.new(snapshot: @snapshot, profile: @profile, trainer_map: @map).rows
                          .select { |r| %w[configured indirect].include?(r.status) && r.schedule.include?('(start ') }.map(&:skill)
      active, idle = bottlenecks.partition { |d| scheduled.include?(d.skill) }
      lines << '' << '### Likely bottlenecks' << ''
      lines << '- None flagged among scheduled skills.' if active.empty?
      active.each { |d| lines << "- #{d.skill}: #{d.flag} although scheduled by an enabled block (check gear, verb, target, or thresholds)" }
      lines << "- Not scheduled by any enabled block and not learning: #{idle.map(&:skill).join(', ')}" unless idle.empty?
      lines.join("\n")
    end

    def tdp_section
      lines = ['## TDP tracking', '']
      lines << "- Current TDPs (observed): #{@snapshot&.tdps || UNKNOWN}"
      lines << "- Observed (actual) TDP change between snapshots: #{@comparison.tdps_gained || "#{UNKNOWN} (tdps missing in a snapshot)"}" if @comparison
      unless @tdp&.usable
        lines << '- Estimate: unavailable (TDP model not marked usable in tools/data/tdp-assumptions.yaml)'
        return lines.join("\n")
      end
      lines << "- Model: #{@tdp.description} (source: #{@tdp.source}). Estimates ignore pool carry-over and are not in-game `TDP INFO` output."
      if @snapshot
        lines << '' << '| Skillset | Counted skills (top X) | Average |' << '| --- | --- | --- |'
        @tdp.payouts.each_key do |set|
          counted = @tdp.counted_skills(@snapshot, set, @map.method(:skillset_of)) || []
          avg = @tdp.average(@snapshot, set, @map.method(:skillset_of))
          lines << "| #{set} (X=#{@tdp.top_x[set]}) | #{counted.map { |s| "#{s.name} #{s.ranks}" }.join(', ')} | #{avg ? format('%.2f', avg) : UNKNOWN} |"
        end
      end
      if @comparison
        estimates = @tdp.estimate(@comparison.before, @comparison.after, @map.method(:skillset_of))
        total = estimates.filter_map(&:tdps).sum.round(2)
        lines << '' << '| Skillset | Avg before | Avg after | Points deposited | Est. TDPs |' << '| --- | --- | --- | --- | --- |'
        estimates.each do |e|
          lines << "| #{e.skillset} | #{e.average_before ? format('%.2f', e.average_before) : UNKNOWN} | #{e.average_after ? format('%.2f', e.average_after) : UNKNOWN} | #{fmt(e.deposits)} | #{fmt(e.tdps)} |"
        end
        lines << '' << "- Estimated TDPs from rank gains: #{total} (estimate; compare with the observed change above)"
        deltas = @comparison.deltas.to_h { |delta| [delta.skill, delta] }
        lines << '' << '| Final pool | Contributing skill | Observed permanent rank change | Ranks/hour between snapshots |' << '| --- | --- | --- | --- |'
        estimates.each do |e|
          e.counted.each do |name|
            delta = deltas.fetch(name)
            lines << "| #{e.skillset} | #{name} | #{fmt(delta.ranks_gained)} | #{fmt(delta.ranks_per_hour)} |"
          end
        end
      end
      lines.join("\n")
    end

    def unknown_section
      lines = ['## Unknowns', '']
      lines << '- No snapshot: every rank and learning state is unknown.' unless @snapshot
      lines << '- Inherited base.yaml defaults were not supplied; settings absent from the profile files are unknown here.' unless @profile.base_supplied
      if @snapshot
        unmapped = @snapshot.skill_names - @map.names
        lines << "- Observed skills with no trainer mapping: #{unmapped.join(', ')}" unless unmapped.empty?
        lines << '- Snapshot has no captured_utc; rates cannot be computed.' unless @snapshot.captured_utc
      end
      lines << '- Nothing further flagged.' if lines.size == 2
      lines.join("\n")
    end

    def fmt(value) = value.nil? ? UNKNOWN : value
  end
end

require_relative 'training_audit/schedule'
require_relative 'training_audit/block_log'
require_relative 'training_audit/policy'
