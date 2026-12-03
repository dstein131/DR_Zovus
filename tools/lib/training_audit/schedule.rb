# frozen_string_literal: true

# Checks on how T2 will run a training_list: which scripts it starts, whether
# they end, which blocks have a cooldown, and the hunt's safety settings.
# The rules mirror the installed t2.lic, hunting-buddy.lic and
# combat-trainer.lic (see docs/training-coverage-audit.md); nothing here
# talks to Lich or the game.
module TrainingAudit
  # Scripts a block may start (tools/data/block-scripts.yaml).
  class ScriptCatalog
    TERMINATES = %w[yes conditional no].freeze
    Entry = Struct.new(:name, :terminates, :ends_when, :evidence, :args, :stop_is_unsafe, keyword_init: true) do
      def accepts?(argument) = args.any? { |pattern| pattern.match?(argument) }
    end

    attr_reader :entries, :wrapper, :source

    def self.load(path) = new(TrainingAudit.load_yaml(path))

    def initialize(data)
      raise Error, 'script catalog must be a mapping with scripts' unless data.is_a?(Hash) && data['scripts'].is_a?(Hash)

      @wrapper = data['wrapper']
      @source = data['source']
      @entries = data['scripts'].to_h do |name, spec|
        spec ||= {}
        terminates = spec['terminates'].to_s
        raise Error, "#{name}: terminates must be one of #{TERMINATES.join('/')}" unless TERMINATES.include?(terminates)

        patterns = Array(spec['args']).map { |pattern| Regexp.new("\\A(?:#{pattern})\\z") }
        [name, Entry.new(name: name, terminates: terminates, ends_when: spec['ends_when'], evidence: spec['evidence'],
                         args: patterns, stop_is_unsafe: spec['stop_is_unsafe'] == true)]
      end
    end

    def [](name) = @entries[name]
  end

  class ScheduleAudit
    Finding = ConfigAudit::Finding
    HUNT_SCRIPTS = %w[hunting-buddy combat-trainer].freeze
    GUARDIAN = 'Guardian Spirit'
    WATCHER = 'zovos-guardian'

    def initialize(profile, catalog, guild: nil)
      @profile = profile
      @catalog = catalog
      @guild = guild
    end

    def findings
      list = block_findings + cooldown_findings + hunt_findings + lifecycle_findings + guardian_findings
      list.sort_by { |f| ConfigAudit::SEVERITIES.index(f.severity) }
    end

    private

    def finding(severity, message) = Finding.new(severity: severity, message: message)
    def blocks = @profile.training_list
    def name_of(block, index) = block['name'] || "block #{index + 1}"
    def enabled?(block) = block['start'].is_a?(Integer) && block['start'].positive?
    def hunting_scheduled? = blocks.any? { |b| enabled?(b) && @profile.commands(b).any? { |c| HUNT_SCRIPTS.include?(c.script) } }

    def block_findings
      list = []
      commands = blocks.each_with_index.flat_map { |b, i| @profile.commands(b).map { |c| [name_of(b, i), c] } }
      wrapped, bare = commands.partition { |_, c| c.wrapped }
      if @catalog.wrapper && !commands.empty?
        if wrapped.empty?
          list << finding('info', "No block runs through #{@catalog.wrapper}: nothing is recorded, a block that never teaches is retried on its cooldown, and no block has a time limit")
        else
          bare.each { |name, c| list << finding('info', "#{name}: `#{c.raw}` does not run through #{@catalog.wrapper} (not recorded, no back-off, no time limit)") }
        end
      end
      wrapped.group_by { |_, c| c.raw }.select { |_, uses| uses.size > 1 }.each do |raw, uses|
        list << finding('warn', "`#{raw}` is in several blocks (#{uses.map(&:first).join(', ')}); #{@catalog.wrapper} finds its block by this line and will use the first")
      end
      commands.each { |name, command| list.concat(command_findings(name, command)) }
      list
    end

    def command_findings(name, command)
      return [finding('error', "#{name}: `#{command.raw}` names no script to run")] if command.script.nil?

      entry = @catalog[command.script]
      return [finding('warn', "#{name}: #{command.script} is not in tools/data/block-scripts.yaml; whether it exits on its own is unverified")] unless entry

      list = []
      case entry.terminates
      when 'no'
        list << finding('error', "#{name}: #{command.script} never exits (#{entry.ends_when}); T2 would wait for it forever")
      when 'conditional'
        unless command.max_minutes
          list << finding('warn', "#{name}: #{command.script} is not certain to end (#{entry.ends_when}); run it as `#{@catalog.wrapper} <suffix> max=<minutes> #{command.words.join(' ')}`")
        end
      end
      if command.max_minutes && entry.stop_is_unsafe
        list << finding('error', "#{name}: max= must not be used with #{command.script}; stopping it from outside leaves the character where it stood, possibly engaged")
      end
      command.args.reject { |argument| entry.accepts?(argument) }.each do |argument|
        list << finding('warn', "#{name}: the installed #{command.script} does not accept the argument `#{argument}`")
      end
      list
    end

    # t2.lic has_cooldown? looks the block's `skill` value up in exp_timers, so
    # only a block with a single skill name can have a cooldown.
    def cooldown_findings
      list = []
      timers = @profile['exp_timers']
      unless timers.is_a?(Hash)
        list << finding('info', 'exp_timers is not set in these files; T2 cooldowns are unknown without --base') unless blocks.empty?
        return list
      end
      blocks.each_with_index do |block, index|
        next unless enabled?(block)

        name = name_of(block, index)
        guarded = @profile.commands(block).all?(&:wrapped)
        skill = block['skill']
        if skill.is_a?(Array)
          ignored = skill.map(&:to_s) & timers.keys
          list << finding('info', "#{name}: T2 ignores exp_timers for a block with a list of skills (#{ignored.join(', ')})") unless ignored.empty?
          later = blocks.drop(index + 1).count { |b| enabled?(b) }
          if later.positive?
            list << finding('warn', "#{name}: a block with a list of skills has no cooldown; while any of them is below #{block['start']} T2 runs it again and the #{later} enabled block(s) after it never start")
          elsif !guarded
            list << finding('warn', "#{name}: no cooldown (list of skills); if its script exits early T2 starts it again at once, with no back-off")
          end
        elsif !timers.key?(skill.to_s)
          restarts = @profile.commands(block).filter_map(&:restart)
          if restarts.empty?
            brake = guarded ? "only #{@catalog.wrapper}'s back-off slows it" : 'nothing slows it'
            list << finding('warn', "#{name}: #{skill} has no exp_timers entry, so T2 retries the block as soon as it ends below #{block['start']}; #{brake}")
          else
            owners = blocks.select { |b| enabled?(b) }.map { |b| b['skill'] }
            restarts.reject { |target| timers.key?(target) && owners.include?(target) }.each do |target|
              list << finding('error', "#{name}: restart=#{target.tr(' ', '_')} names no enabled block with an exp_timers cooldown")
            end
          end
        end
      end
      list
    end

    def hunt_findings
      return [] unless hunting_scheduled?

      list = []
      threshold = @profile['stop_on_high_threshold']
      hunts = blocks.each_with_index.select { |b, _| enabled?(b) && @profile.commands(b).any? { |c| c.script == 'hunting-buddy' } }
      if threshold.is_a?(Integer)
        timers = @profile['exp_timers']
        hunts.each do |block, index|
          next unless block['start'] > threshold
          # A cooldown spaces such hunts out; the wrapper waits a minute after a run that ends at once.
          next if (timers.is_a?(Hash) && timers.key?(block['skill'].to_s)) || @profile.commands(block).all?(&:wrapped)

          list << finding('error', "#{name_of(block, index)}: start #{block['start']} is above stop_on_high_threshold #{threshold} with no cooldown; with every skill between the two, T2 starts a hunt that hunting-buddy ends at once, over and over")
        end
      else
        list << finding('info', 'stop_on_high_threshold is not set in these files; cannot check the hunt block\'s start against it without --base')
      end
      health = @profile['health_threshold']
      unless health.is_a?(Integer) && health.positive?
        list << finding('warn', "health_threshold is #{health.inspect} in these files; hunting-buddy leaves a hunt only below a positive value (the base default is 0)")
      end
      list << finding('warn', 'stop_hunting_if_bleeding is false: the hunt continues while bleeding') if @profile['stop_hunting_if_bleeding'] == false
      list << finding('warn', 'permashocked is true: combat-trainer treats every target as safe to attack') if @profile['permashocked'] == true
      if @guild == 'Empath' && !@profile.configured_weapons.empty?
        @profile.hunting_info.each_with_index do |hunt, index|
          modes = Array(hunt['args']).map(&:to_s) & %w[construct undead]
          list << finding('warn', "hunting_info[#{index}]: no construct or undead argument; combat-trainer keeps an Empath's weapons and damaging spells off") if modes.empty?
        end
      end
      list
    end

    def lifecycle_findings
      list = []
      list << finding('warn', 't2_burgle_every_block is true: `burgle start` runs before every block') if @profile['t2_burgle_every_block'] == true
      before = @profile['t2_before_startup']
      list << finding('info', "t2_before_startup runs #{before.join(', ')} before the first block") if before.is_a?(Array) && !before.empty?
      return list if blocks.empty?

      after = @profile['t2_after_shutdown']
      if !@profile.key?('t2_after_shutdown')
        list << finding('info', 't2_after_shutdown is not set in these files; the base default runs gosafe and sell-loot')
      elsif Array(after).empty?
        list << finding('info', 't2_after_shutdown is empty: after `$T2.shutdown` the character stays where the last block ended (hunting-buddy returns to safe_room itself)')
      elsif Array(after).any? { |action| action.to_s.split.first == 'sell-loot' }
        list << finding('info', 't2_after_shutdown runs sell-loot, which sells items')
      end
      list
    end

    def guardian_findings
      spells = @profile['buff_spells']
      spell = spells[GUARDIAN] if spells.is_a?(Hash)
      return [] unless spell.is_a?(Hash)

      list = []
      after_orders = Array(spell['after']).filter_map { |action| action['message'].to_s if action.is_a?(Hash) }
      if after_orders.any? { |order| order.match?(/warrior/i) }
        list << finding('warn', "#{GUARDIAN}: the order in `after` goes out right after the cast, whether or not a warrior arrived, and its `matches` only end the wait. Use `command:`; combat-trainer waits for a warrior in the room first")
      end
      aggressive = (after_orders + [spell['command'].to_s]).any? { |order| order.match?(/behavior\s+aggressive/i) }
      source = @profile.source_of('buff_spells').to_s
      if aggressive && source.match?(/-setup\.ya?ml\z/i)
        list << finding('warn', "#{GUARDIAN}: the aggressive order is in #{source}, which every hunt profile inherits; an aggressive warrior attacks other players' warriors. Keep the order in the profile whose hunting area was reviewed")
      end
      if aggressive && hunting_scheduled? && @profile.hunting_info.none? { |hunt| Array(hunt['during']).any? { |s| s.to_s.split.first == WATCHER } }
        list << finding('info', "#{GUARDIAN}: no hunt runs #{WATCHER} (`during:`), so a lost warrior or another player in the room goes unreported")
      end
      list << finding('warn', "#{GUARDIAN}: recast_every recasts it on a timer even while it is active") if spell['recast_every']
      if Array(@profile['cyclic_no_release']).include?(GUARDIAN)
        list << finding('warn', "#{GUARDIAN} is in cyclic_no_release: it stays up when T2, hunting-buddy or combat-trainer stop")
      end
      list
    end
  end

  # Replays a training_list the way the installed t2.lic schedules it: run the
  # first block, top to bottom, whose cooldown has passed, then rescan; sleep a
  # minute when none is due. A `fair` block gives way, as zovos-train does, to a
  # lower `fair` block that is due and has waited longer. It assumes every block's skill is always below
  # `start`, the case in which blocks compete hardest. Block lengths come from
  # `measured` (label => minutes, from the block log), else the block's own
  # `minutes` estimate, else its max= limit; worst_case uses max= first.
  class ScheduleSimulation
    Row = Struct.new(:name, :minutes, :cooldown, :runs, :share, :longest_wait, :fallback, keyword_init: true)

    attr_reader :hours

    def initialize(profile, hours: 12, measured: {}, worst_case: false)
      @profile = profile
      @hours = hours
      @measured = measured
      @worst_case = worst_case
    end

    def rows
      @rows ||= simulate
    end

    def idle_minutes
      rows
      @idle_minutes
    end

    # Blocks that never ran, or waited longer than `limit_hours` between runs.
    # A fallback block (restart=) is meant to run only when nothing else is due.
    def starved(limit_hours = @hours) = rows.reject(&:fallback).select { |row| row.runs.zero? || row.longest_wait > limit_hours * 60 }

    def to_markdown
      basis = @worst_case ? 'every town block running to its max= limit' : 'measured block lengths where the log has them, else each block\'s `minutes` estimate'
      lines = ['# T2 schedule replay', '',
               "#{@hours} hours replayed offline with #{basis}. It assumes every skill is always below its block's `start`; " \
               'a block whose skill is still learning is skipped in game, which only makes room for the others.', '',
               '| Block | Minutes | Cooldown (min) | Runs | Share of time | Longest wait (min) |', '| --- | --- | --- | --- | --- | --- |']
      rows.each do |row|
        lines << "| #{row.name} | #{row.minutes} | #{row.cooldown ? (row.cooldown / 60.0).round : 'none'} | #{row.runs} | #{(row.share * 100).round}% | #{row.longest_wait.round} |"
      end
      lines << '' << "Idle (nothing due): #{@idle_minutes} minutes."
      missing = starved
      lines << (missing.empty? ? 'Every block runs.' : "**Never runs:** #{missing.map(&:name).join(', ')}.")
      "#{lines.join("\n")}\n"
    end

    private

    def minutes_for(block, name)
      command = @profile.commands(block).first
      choices = [@measured[name], block['minutes'], command&.max_minutes]
      choices = [command&.max_minutes, block['minutes']] if @worst_case
      minutes = choices.find { |value| value.is_a?(Numeric) && value.positive? }
      raise Error, "#{name}: no `minutes` estimate and no max= limit, so its length is unknown" unless minutes

      minutes
    end

    def simulate
      timers = @profile['exp_timers'].is_a?(Hash) ? @profile['exp_timers'] : {}
      blocks = @profile.training_list.each_with_index.filter_map do |block, index|
        next unless block['start'].is_a?(Integer) && block['start'].positive?

        name = block['name'] || "block #{index + 1}"
        skill = block['skill'].is_a?(String) ? block['skill'] : nil
        { name: name, minutes: minutes_for(block, name), skill: skill, cooldown: skill && timers[skill],
          restarts: @profile.commands(block).filter_map(&:restart), fair: @profile.commands(block).any?(&:fair), starts: [] }
      end
      horizon = @hours * 60.0
      ended = {}
      clock = 0.0
      @idle_minutes = 0
      while clock < horizon
        is_due = ->(b) { b[:cooldown].nil? || ended[b[:skill]].nil? || clock - ended[b[:skill]] >= b[:cooldown] / 60.0 }
        due = blocks.find(&is_due)
        # T2 restarts a yielding block's cooldown and rescans.
        while due && due[:fair] && due[:cooldown] && ended[due[:skill]] &&
              blocks.drop(blocks.index(due) + 1).any? { |b| b[:fair] && is_due.call(b) && (ended[b[:skill]].nil? || ended[b[:skill]] < ended[due[:skill]]) }
          ended[due[:skill]] = clock
          due = blocks.find(&is_due)
        end
        if due.nil?
          clock += 1
          @idle_minutes += 1
          next
        end
        due[:starts] << clock
        clock += due[:minutes]
        ended[due[:skill]] = clock if due[:cooldown]
        due[:restarts].each { |skill| ended[skill] = clock }
      end
      blocks.map do |b|
        marks = [0.0] + b[:starts] + [horizon]
        Row.new(name: b[:name], minutes: b[:minutes], cooldown: b[:cooldown], runs: b[:starts].size, fallback: !b[:restarts].empty?,
                share: [b[:starts].size * b[:minutes] / horizon, 1.0].min, longest_wait: marks.each_cons(2).map { |from, to| to - from }.max)
      end
    end
  end
end
