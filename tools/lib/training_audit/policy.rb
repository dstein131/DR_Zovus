# frozen_string_literal: true

# Goal-driven reports: the six-way skill classification, title progress, the
# armor policy check and the training priorities. Inputs are a snapshot, the
# profile files and a policy file (profiles/policy/<Name>-training.yaml).
# Missing data is reported as unknown, never filled in.
module TrainingAudit
  # Reviewed goals for one character.
  class Policy
    attr_reader :character, :guild, :goals, :circle, :defenses, :armor, :weapons, :titles, :stats, :manual, :deferred

    def self.load(path)
      data = TrainingAudit.load_yaml(path)
      raise Error, "#{path}: policy must be a mapping" unless data.is_a?(Hash)

      new(data)
    end

    def initialize(data)
      @character = data['character']
      @guild = data['guild']
      @goals = Array(data['goals']).map(&:to_s)
      @circle = hash(data['circle'])
      @defenses = hash(data['defenses'])
      @armor = hash(data['armor'])
      @weapons = hash(data['weapons'])
      @titles = Array(data['titles']).map(&:to_s)
      @stats = hash(data['stats'])
      classification = hash(data['classification'])
      @manual = hash(classification['manual'])
      @deferred = hash(classification['deferred'])
      both = @manual.keys & @deferred.keys
      raise Error, "policy lists #{both.join(', ')} as both manual and deferred" unless both.empty?
      raise Error, 'policy armor.max_types must be a positive integer' if @armor.key?('max_types') && !(@armor['max_types'].is_a?(Integer) && @armor['max_types'].positive?)
    end

    def circle_requirements = Array(@circle['requirements']).select { |r| r.is_a?(Hash) && r['skill'] && r['ranks'].is_a?(Integer) }
    def circle_targets
      return [] unless @circle['target'].is_a?(Integer)

      circle_requirements.flat_map do |req|
        [req['ranks'], req['next_circle_ranks']].each_with_index.filter_map do |rank, i|
          [@circle['target'] + i, req['skill'], rank] if rank.is_a?(Integer)
        end
      end
    end
    def primary_weapons = Array(@weapons['primary']).map(&:to_s)
    def monitored_defenses = Array(@defenses['monitor']).map(&:to_s)

    private

    def hash(value) = value.is_a?(Hash) ? value : {}
  end

  # Every skill in one of six coverage classes.
  class Classification
    CLASSES = {
      'scheduled' => 'Explicitly scheduled', 'indirect' => 'Trained indirectly', 'disabled' => 'Available but disabled',
      'uncovered' => 'Not covered', 'deferred' => 'Not currently worth prioritizing', 'manual' => 'Requires manual or supervised training'
    }.freeze
    Row = Struct.new(:skill, :skillset, :rank, :mindstate, :klass, :source, :confidence, :note, keyword_init: true) do
      def label = CLASSES.fetch(klass)
    end

    def initialize(snapshot:, profile:, trainer_map:, policy: nil)
      @coverage = Coverage.new(snapshot: snapshot, profile: profile, trainer_map: trainer_map)
      @policy = policy
    end

    def rows = @coverage.rows.map { |row| classify(row) }
    def summary = rows.group_by(&:klass).transform_values(&:size)
    def [](skill) = rows.find { |row| row.skill == skill }

    private

    def classify(row)
      enabled = row.schedule.include?('(start ')
      reviewed = @policy && (@policy.manual[row.skill] ? 'manual' : (@policy.deferred[row.skill] ? 'deferred' : nil))
      reason = reviewed && (@policy.manual[row.skill] || @policy.deferred[row.skill])
      klass, note =
        if row.status == 'configured' && enabled then ['scheduled', reviewed && "policy lists it as #{reviewed}, but a profile schedules it"]
        elsif row.status == 'indirect' && enabled then ['indirect', reviewed && "policy lists it as #{reviewed}, but it learns as a side effect"]
        elsif %w[configured indirect].include?(row.status) then ['disabled', row.schedule == 'not scheduled' ? 'configured, but no block starts its script' : 'its block has start 0']
        elsif reviewed then [reviewed, reason]
        elsif row.status == 'unsupported' then ['uncovered', 'no known DR-Scripts trainer']
        else ['uncovered', row.requires.empty? ? nil : "needs: #{row.requires.join('; ')}"]
        end
      source = %w[scheduled indirect disabled].include?(klass) ? "#{row.trainers.join(', ')}: #{row.schedule}" : row.trainers.join(', ')
      Row.new(skill: row.skill, skillset: row.skillset, rank: row.rank, mindstate: row.mindstate, klass: klass, source: source,
              confidence: row.confidence, note: note)
    end
  end

  # Title requirements (tools/data/title-requirements.yaml).
  class TitleData
    attr_reader :groups, :titles, :source

    def self.load(path) = new(TrainingAudit.load_yaml(path))

    def initialize(data)
      raise Error, 'title data must be a mapping with titles' unless data.is_a?(Hash) && data['titles'].is_a?(Hash)

      @source = data['source']
      @groups = data['groups'].is_a?(Hash) ? data['groups'] : {}
      @titles = data['titles']
      @titles.each do |name, spec|
        Array(spec['requirements']).each do |req|
          raise Error, "#{name}: requirement type #{req['type'].inspect} is not skill/group/stat/other" unless %w[skill group stat other].include?(req['type'])
          raise Error, "#{name}: unknown group #{req['group']}" if req['type'] == 'group' && !@groups.key?(req['group'])
        end
      end
    end
  end

  class TitleReport
    Check = Struct.new(:text, :required, :current, :remaining, :status, :detail, keyword_init: true)
    Result = Struct.new(:title, :weapon_category, :checks, :status, keyword_init: true)
    STATUS_TEXT = {
      'eligible' => 'every listed requirement is met', 'ranks_met' => 'skill ranks met; other requirements not verified',
      'not_eligible' => 'a skill requirement is not met', 'unknown' => 'ranks unknown'
    }.freeze

    def initialize(data:, snapshot:, stats: {}, names: nil)
      @data = data
      @snapshot = snapshot
      @stats = stats || {}
      @names = names.nil? || names.empty? ? data.titles.keys : names
    end

    def results
      @names.map do |name|
        spec = @data.titles[name]
        next Result.new(title: name, weapon_category: UNKNOWN, checks: [], status: 'unknown') unless spec

        checks = Array(spec['requirements']).map { |req| check(req) }
        Result.new(title: name, weapon_category: spec['weapon_category'] || 'none', checks: checks, status: overall(checks))
      end
    end

    def to_markdown
      lines = ['## Title progress', '',
               "Requirements from #{@data.source}. The game's TITLE command is the authority; stats and favors are not in EXP ALL.", '',
               '| Title | Weapon category | Requirement | Required | Current | Remaining | Status |', '| --- | --- | --- | --- | --- | --- | --- |']
      results.each do |result|
        lines << "| **#{result.title}** | #{result.weapon_category} | | | | | **#{STATUS_TEXT[result.status]}** |"
        result.checks.each do |c|
          lines << "| | | #{c.text}#{c.detail && " (#{c.detail})"} | #{c.required || ''} | #{c.current || UNKNOWN} | #{c.remaining || ''} | #{c.status} |"
        end
      end
      lines.join("\n")
    end

    private

    def check(req)
      case req['type']
      when 'skill' then ranked(req['skill'], req['ranks'], @snapshot&.skill(req['skill'])&.ranks, nil)
      when 'group' then group_check(req)
      when 'stat'
        value = @stats[req['stat']]
        return Check.new(text: req['stat'], required: req['value'], status: 'unknown', detail: 'attribute from INFO, not recorded') unless value.is_a?(Integer)

        ranked(req['stat'], req['value'], value, nil)
      else
        Check.new(text: req['text'], status: 'not verified', detail: 'check in game')
      end
    end

    def group_check(req)
      group = @data.groups[req['group']]
      known = Array(group['skills']).filter_map { |name| @snapshot&.skill(name) }.select(&:ranks)
      best = known.max_by(&:ranks)
      notes = [best && "highest: #{best.name}", group['verified'] == true ? nil : 'group membership not verified in game', req['note']].compact
      ranked("highest #{req['group'].tr('_', ' ')} skill", req['ranks'], best&.ranks, notes.empty? ? nil : notes.join('; '))
    end

    def ranked(text, required, current, detail)
      return Check.new(text: text, required: required, status: 'unknown', detail: detail) if current.nil?

      remaining = [required - current, 0].max
      Check.new(text: text, required: required, current: current, remaining: remaining, status: remaining.zero? ? 'met' : 'not met', detail: detail)
    end

    def overall(checks)
      return 'not_eligible' if checks.any? { |c| c.status == 'not met' }
      return 'eligible' if checks.all? { |c| c.status == 'met' }

      ranked = checks.select(&:required).reject { |c| c.detail.to_s.include?('attribute from INFO') }
      ranked.all? { |c| c.status == 'met' } ? 'ranks_met' : 'unknown'
    end
  end

  # Checks the armor policy against ranks, observed learning and the profile.
  class ArmorReport
    def initialize(policy:, snapshot:, profile: nil, comparison: nil, tdp_model: nil, skillset_of: nil)
      @armor = policy.armor
      @snapshot = snapshot
      @profile = profile
      @comparison = comparison
      @tdp = tdp_model
      @skillset_of = skillset_of
    end

    def primary = @armor['primary']
    def skills = Array(@armor['skills']).map(&:to_s)

    # Armor skills with a known rank, highest first.
    def ranked = skills.filter_map { |name| @snapshot&.skill(name) }.select(&:ranks).sort_by { |s| [-s.ranks, s.name] }

    # The highest-ranked armor skill other than the primary, from actual ranks.
    def secondary = ranked.reject { |s| s.name == primary }.first&.name

    def findings
      list = []
      list.concat(rank_findings)
      list.concat(worn_findings)
      list.concat(learning_findings)
      list.concat(tdp_findings)
      list.concat(profile_findings)
      list
    end

    def to_markdown
      lines = ['## Armor policy', '', "- Primary armor: #{primary || UNKNOWN}", "- Second armor by rank: #{secondary || UNKNOWN}",
               "- Armor types allowed at once: #{@armor['max_types'] || UNKNOWN}"]
      findings.each { |text| lines << "- #{text}" }
      lines.join("\n")
    end

    private

    def rank_findings
      order = ranked
      return ['Armor ranks are unknown (no snapshot, or the armor skills are missing from it).'] if order.empty?

      position = order.index { |s| s.name == primary }
      return ["#{primary || 'The primary armor'} has no known rank."] unless position

      ["#{primary} #{order[position].ranks} is number #{position + 1} of #{order.size} armor skills by rank (#{order.map { |s| "#{s.name} #{s.ranks}" }.join(', ')})."]
    end

    def worn_findings
      worn = Array(@armor['worn']).select { |piece| piece.is_a?(Hash) }
      return ['No worn armor is listed in the policy.'] if worn.empty?

      list = []
      unverified = worn.reject { |piece| piece['armor_skill'] && piece['covers'] }
      unless unverified.empty?
        list << "#{unverified.size} of #{worn.size} worn pieces have no APPRAISE-verified armor skill and coverage: #{unverified.map { |p| p['item'] }.join(', ')}."
      end
      types = worn.filter_map { |piece| piece['armor_skill'] }.uniq
      limit = @armor['max_types']
      if limit && types.size > limit
        list << "The verified pieces use #{types.size} armor skills (#{types.join(', ')}); the policy allows #{limit}. Each extra type adds maneuvering hindrance."
      end
      if primary && unverified.empty? && !types.include?(primary)
        list << "No worn piece trains #{primary}."
      end
      list
    end

    def learning_findings
      return ['No before/after snapshots: whether the armor skills are learning is unknown.'] unless @comparison

      deltas = @comparison.deltas.select { |d| skills.include?(d.skill) && d.ranks_gained }
      return ['The snapshots hold no armor ranks to compare.'] if deltas.empty?

      list = []
      gaining = deltas.select { |d| d.ranks_gained.positive? }
      limit = @armor['max_types']
      if limit && gaining.size > limit
        list << "#{gaining.size} armor skills gained ranks between the snapshots (#{gaining.map { |d| "#{d.skill} +#{d.ranks_gained}" }.join(', ')}), so at least #{gaining.size} armor types are worn; the policy allows #{limit}."
      end
      mine = deltas.find { |d| d.skill == primary }
      if mine.nil?
        list << "#{primary} is missing from a snapshot."
      elsif mine.ranks_gained.zero? && !mine.mindstate_after.to_i.positive?
        list << "#{primary} is not learning: no rank progress and a clear learning state."
      else
        best = deltas.max_by(&:ranks_gained)
        share = best.skill == primary ? 'the most of the armor skills' : "less than #{best.skill} (+#{best.ranks_gained})"
        list << "#{primary} is learning: +#{mine.ranks_gained} ranks, learning state #{mine.mindstate_after}/#{MINDSTATE_MAX}; #{share}."
      end
      list
    end

    def tdp_findings
      return [] unless @tdp&.usable && @snapshot && @skillset_of && primary

      counted = @tdp.counted_skills(@snapshot, 'Armor', @skillset_of)
      mine = @snapshot.skill(primary)
      return [] if counted.nil? || counted.empty? || mine&.ranks.nil?
      return ["#{primary} is one of the #{counted.size} armor skills counted for Armor TDPs."] if counted.any? { |s| s.name == primary }

      lowest = counted.min_by(&:ranks)
      ["#{primary} is not one of the #{counted.size} armor skills counted for Armor TDPs (#{counted.map { |s| "#{s.name} #{s.ranks}" }.join(', ')}); " \
       "#{lowest.ranks - mine.ranks + 1} more ranks puts it past #{lowest.name}."]
    end

    def profile_findings
      return [] unless @profile

      list = []
      set = @armor['revert_gear_set']
      sets = @profile['gear_sets']
      if set
        items = sets.is_a?(Hash) ? sets[set] : nil
        list << (items.is_a?(Array) ? "The `#{set}` gear set (#{items.size} items) is kept, so the current armor can be restored." : "The `#{set}` gear set is missing from the profile.")
      end
      cycle = @profile['cycle_armors']
      if cycle.is_a?(Hash) && !cycle.empty?
        list << "cycle_armors swaps between #{cycle.keys.join(', ')}; default_armor_type is #{@profile['default_armor_type'] || 'unset'}."
        list << "default_armor_type should be #{primary} so combat-trainer returns to it." if primary && @profile['default_armor_type'] != primary
      else
        list << 'cycle_armors is not set: combat-trainer does not swap armor, so what is worn is what trains.'
      end
      list
    end
  end

  # What to emphasize now, and why. Rule-based; no invented weights.
  class Priorities
    TIERS = { 'emphasize' => 'Emphasize now', 'lever' => 'Cheapest TDP gains', 'maintain' => 'Maintenance rotation', 'hold' => 'On hold' }.freeze
    Item = Struct.new(:skill, :tier, :rank, :mindstate, :reasons, :observed, keyword_init: true)

    def initialize(policy:, snapshot:, classification:, tdp_model: nil, skillset_of: nil, comparison: nil, titles: nil)
      @policy = policy
      @snapshot = snapshot
      @classification = classification
      @tdp = tdp_model
      @skillset_of = skillset_of
      @comparison = comparison
      @titles = titles
    end

    def items
      reasons = Hash.new { |hash, key| hash[key] = [] }
      order = []
      add = lambda do |skill, text|
        order << skill unless order.include?(skill)
        reasons[skill] << text
      end
      emphasis(add)
      emphasized = order.dup
      levers(add)
      rows = @classification.rows
      rows.map do |row|
        tier = if emphasized.include?(row.skill) then 'emphasize'
               elsif order.include?(row.skill) then 'lever'
               elsif %w[manual deferred].include?(row.klass) then 'hold'
               else 'maintain'
               end
        notes = reasons[row.skill].dup
        notes << "#{row.label.downcase}#{row.note && ": #{row.note}"}" if %w[manual deferred uncovered disabled].include?(row.klass)
        notes << 'monitored defense' if @policy.monitored_defenses.include?(row.skill) && tier != 'emphasize'
        Item.new(skill: row.skill, tier: tier, rank: row.rank, mindstate: row.mindstate, reasons: notes, observed: observed(row.skill))
      end.sort_by { |item| [TIERS.keys.index(item.tier), order.index(item.skill) || order.size, item.skill] }
    end

    def to_markdown
      lines = ['## Training priorities', '',
               'Tiers follow the policy goals in order, then the TDP model. A low rank alone does not raise a skill.', '']
      items.group_by(&:tier).each do |tier, list|
        lines << "### #{TIERS[tier]}" << '' << '| Skill | Rank | Mind | Why | Last comparison |' << '| --- | --- | --- | --- | --- |'
        list.each { |i| lines << "| #{i.skill} | #{i.rank} | #{i.mindstate} | #{i.reasons.join('; ')} | #{i.observed || ''} |" }
        lines << ''
      end
      lines.join("\n").rstrip
    end

    private

    def rank_of(skill) = @snapshot&.skill(skill)&.ranks

    def emphasis(add)
      @policy.circle_requirements.each do |req|
        current = rank_of(req['skill'])
        next if current && current >= req['ranks']

        gap = current ? "#{req['ranks'] - current} to go" : 'current rank unknown'
        add.call(req['skill'], "circle #{@policy.circle['target']} needs #{req['ranks']} ranks (#{gap}#{req['verified'] == true ? '' : '; number not confirmed by EXP CIRCLE'})")
      end
      add.call(@policy.defenses['priority'], 'priority defense') if @policy.defenses['priority']
      add.call(@policy.armor['primary'], 'primary armor') if @policy.armor['primary']
      @policy.primary_weapons.each { |skill| add.call(skill, skill == @policy.weapons['signature'] ? 'signature weapon' : 'primary weapon') }
      Array(@titles).each do |result|
        result.checks.select { |c| c.status == 'not met' }.each do |c|
          skill = c.detail.to_s[/highest: ([^;]+)/, 1] || c.text
          add.call(skill, "#{result.title} needs #{c.remaining} more ranks") if @snapshot&.skill(skill)
        end
      end
    end

    def levers(add)
      return unless @tdp&.usable && @snapshot && @skillset_of

      @tdp.top_x.each_key do |pool|
        counted = @tdp.counted_skills(@snapshot, pool, @skillset_of)
        next if counted.nil? || counted.size < @tdp.top_x[pool] || counted.size < 2

        lowest = counted.min_by(&:ranks)
        add.call(lowest.name, "lowest of the #{counted.size} skills counted for #{pool} TDPs")
      end
    end

    def observed(skill)
      delta = @comparison&.deltas&.find { |d| d.skill == skill }
      return nil unless delta

      text = delta.ranks_gained ? "+#{delta.ranks_gained} ranks" : 'rank change unknown'
      text += ", #{delta.ranks_per_hour}/h" if delta.ranks_per_hour
      text += ", #{delta.flag}" if delta.flag
      text
    end
  end

  # The plan report: classification, priorities, armor and titles together.
  class PlanReport
    def initialize(policy:, snapshot:, profile:, trainer_map:, tdp_model: nil, comparison: nil, title_data: nil)
      @policy = policy
      @snapshot = snapshot || comparison&.after
      @profile = profile
      @map = trainer_map
      @tdp = tdp_model
      @comparison = comparison
      @title_data = title_data
    end

    def sections
      classification = Classification.new(snapshot: @snapshot, profile: @profile, trainer_map: @map, policy: @policy)
      titles = @title_data && TitleReport.new(data: @title_data, snapshot: @snapshot, stats: @policy.stats, names: @policy.titles)
      priorities = Priorities.new(policy: @policy, snapshot: @snapshot, classification: classification, tdp_model: @tdp,
                                  skillset_of: @map.method(:skillset_of), comparison: @comparison, titles: titles&.results)
      armor = ArmorReport.new(policy: @policy, snapshot: @snapshot, profile: @profile, comparison: @comparison, tdp_model: @tdp,
                              skillset_of: @map.method(:skillset_of))
      [goals_section, circle_section, classification_section(classification), priorities.to_markdown, defense_section, armor.to_markdown,
       weapon_section, titles&.to_markdown].compact
    end

    private

    def circle_section
      return if @policy.circle_targets.empty?

      lines = ['## Circle progress', '', 'Tracked requirements only; confirm eligibility with EXP CIRCLE.',
               '', '| Circle | Skill | Required ranks | Snapshot rank | Remaining |', '| --- | --- | --- | --- | --- |']
      @policy.circle_targets.each do |target, name, needed|
        skill = @snapshot&.skill(name)
        current = skill.fractional_ranks if skill&.ranks && skill.percent
        remaining = current && [needed - current, 0].max.round(2)
        lines << "| #{target} | #{name} | #{needed} | #{current || UNKNOWN} | #{remaining || UNKNOWN} |"
      end
      lines.join("\n")
    end

    def goals_section
      lines = ['## Policy', '', "Goals for #{@policy.character || UNKNOWN} (#{@policy.guild || UNKNOWN}), in priority order:", '']
      @policy.goals.each_with_index { |goal, index| lines << "#{index + 1}. #{goal}" }
      lines.join("\n")
    end

    def classification_section(classification)
      counts = classification.summary
      lines = ['## Skill classification', '', Classification::CLASSES.map { |key, label| "#{label}: #{counts[key] || 0}" }.join(' · '), '',
               '| Skill | Set | Rank | Mind | Class | Trained by | Confidence | Note |', '| --- | --- | --- | --- | --- | --- | --- | --- |']
      classification.rows.each do |r|
        lines << "| #{r.skill} | #{r.skillset} | #{r.rank} | #{r.mindstate} | #{r.label} | #{r.source} | #{r.confidence} | #{r.note} |"
      end
      lines.join("\n")
    end

    def defense_section
      watched = @policy.monitored_defenses
      return nil if watched.empty?

      lines = ['## Defense monitor', '', "Priority defense: #{@policy.defenses['priority'] || 'none set'}.", '',
               '| Skill | Rank | Mind | Last comparison |', '| --- | --- | --- | --- |']
      watched.each do |name|
        skill = @snapshot&.skill(name)
        delta = @comparison&.deltas&.find { |d| d.skill == name }
        seen = if delta.nil? then 'no comparison'
               elsif delta.ranks_gained.nil? then 'rank change unknown'
               else "+#{delta.ranks_gained} ranks#{delta.ranks_per_hour && ", #{delta.ranks_per_hour}/h"}#{delta.flag && ", #{delta.flag}"}"
               end
        lines << "| #{name} | #{skill&.ranks || UNKNOWN} | #{skill&.mindstate || UNKNOWN} | #{seen} |"
      end
      lines.join("\n")
    end

    def weapon_section
      considered = Array(@policy.weapons['considered']).map(&:to_s)
      return nil if considered.empty?

      counted = @tdp&.usable && @snapshot ? (@tdp.counted_skills(@snapshot, 'Weapon', @map.method(:skillset_of)) || []).map(&:name) : []
      lines = ['## Primary weapons', '', "Signature: #{@policy.weapons['signature'] || 'none set'}. Primary: #{@policy.primary_weapons.join(', ')}.", '',
               '| Skill | Rank | Mind | Counted for Weapon TDPs | Role | Configured weapon |', '| --- | --- | --- | --- | --- | --- |']
      considered.sort_by { |name| -(@snapshot&.skill(name)&.ranks || -1) }.each do |name|
        skill = @snapshot&.skill(name)
        role = name == @policy.weapons['signature'] ? 'signature' : (@policy.primary_weapons.include?(name) ? 'primary' : 'rotation')
        lines << "| #{name} | #{skill&.ranks || UNKNOWN} | #{skill&.mindstate || UNKNOWN} | #{counted.include?(name) ? 'yes' : 'no'} | #{role} | #{@profile.weapon_training[name] || 'none'} |"
      end
      priority = @profile['priority_weapons']
      lines << '' << "priority_weapons in the profile: #{priority.is_a?(Array) && !priority.empty? ? priority.join(', ') : 'not set'}."
      lines.join("\n")
    end
  end
end
