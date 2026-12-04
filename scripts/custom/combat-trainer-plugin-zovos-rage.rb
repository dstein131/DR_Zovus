# frozen_string_literal: true

class ZovosRageTattoo
  SPELL = 'Rage of the Clans'
  PREFIX = 'zovos-rage-'
  SIGNALS = {
    invoked: '^Closing your eyes, you carefully bend some mana streams through the tattoo on your',
    harnessed: '^You tap into\b',
    held_mana: '^You are (?:holding (?<empty>no) mana|currently holding (?<amount>\d+) of mana) in localized streams around you\.',
    ready: '^(?:You feel fully prepared to cast your spell\.|Your spell pattern snaps into shape with little preparation!)',
    cast: '^Your blood rises as images of ferocious battles play across your mind\.',
    failure: '^(?:You cannot use the tattoo|Invoke what|Strain though you may|You strain, but are too mentally fatigued|Your spell .*backfires|You (?:fail|are unable) to concentrate|You (?:are|have) already prepar|Something in the area is interfering with the magical device)',
    backlash: '^(?:Your .*mistglass tetrahedron\b.*(?:shudders|absorbs|dims)|You\b[^"]*(?:sorcerous backlash|blue-black flames)|Blue-black flames\b)',
    shock: '^You are distinctly aware that completion of this spell pattern may bring you shock'
  }.freeze

  def after_initialize(_trainer)
    # Match the two reviewed T2 attack profiles without taking over other hunts.
    args = Script.current.vars[0].to_s.split
    return unless [%w[construct t2], %w[construct t2 sig]].include?(args)

    @settings = get_settings(args.drop(1))
    config = @settings['rage_tattoo']
    return if config.nil? || (config.is_a?(Hash) && config['enabled'] == false)

    prep, total, @recast = config.is_a?(Hash) ? config.values_at('prep_mana', 'total_mana', 'recast_minutes') : []
    unless config.is_a?(Hash) && config['enabled'] == true && config['prep_mana_verified'] == true &&
           total.is_a?(Integer) && (15..100).cover?(total) &&
           prep.is_a?(Integer) && (1..total).cover?(prep) &&
           @recast.is_a?(Integer) && (0..1).cover?(@recast) &&
           [@settings.buff_spell_mana_threshold, @settings.health_threshold, @settings.safety_concentration_minimum].all? { |threshold| threshold.is_a?(Numeric) }
      DRC.message('[zovos-rage] Disabled: verify tattoo prep and check the mana and recast settings.')
      return
    end

    @additional_mana = total - prep
    @watching = true
    SIGNALS.each { |event, pattern| Flags.add(flag(event), CTGameLine.matcher(pattern)) }
    if signal(:suspended)
      DRC.message('[zovos-rage] Suspended for this login after an unconfirmed cast or unsafe event.')
    end
  end

  def combat_tick(trainer, state, counter:)
    return unless @watching
    return suspend(trainer, 'sorcerous backlash or absorber response') if signal(:backlash)
    return suspend(trainer, 'Empathic Shock warning') if signal(:shock)
    return if signal(:suspended) || state.casting || !state.is_offense_allowed? || state.is_permashocked?
    return unless due? && checkprep == 'None' && checkrt.zero? && safe?(state)
    @trainer = trainer
    return unless running?

    @attempting = true
    Flags[flag(:suspended)] = true  # A cancelled attempt must not restart on the next hunt leg.
    %i[invoked harnessed ready cast failure shock].each { |event| Flags.reset(flag(event)) }
    reason = cast_tattoo(state)
    if reason
      cleanup_attempt
      suspend(trainer, reason)
    else
      Flags.delete(flag(:suspended))
      DRC.message('[zovos-rage] Rage of the Clans confirmed.')
    end
    nil
  end

  def cleanup(_trainer)
    return unless @watching

    cleanup_attempt
    SIGNALS.each_key { |event| Flags.delete(flag(event)) }
  end

  private

  def flag(event) = "#{PREFIX}#{event}"
  def signal(event) = Flags[flag(event)]
  def monotonic_now = Process.clock_gettime(Process::CLOCK_MONOTONIC)

  def due?
    spells = DRSpells.active_spells
    return false unless spells.is_a?(Hash)
    return true unless spells.key?(SPELL)

    minutes = spells[SPELL]
    minutes.is_a?(Numeric) && minutes.between?(0, @recast)
  end

  def safe?(state)
    health, mana, concentration = DRStats.health, DRStats.mana, DRStats.concentration
    !state.cleaning_up? && !state.danger && !dead? && !stunned? && !bleeding? &&
      standing? && !webbed? && !checkhidden && !checkinvisible &&
      health.is_a?(Numeric) && health >= [75, @settings.health_threshold].max &&
      XMLData.injuries.none? { |_part, injury| injury['wound'].to_i.positive? } &&
      mana.is_a?(Numeric) && mana >= @settings.buff_spell_mana_threshold &&
      concentration.is_a?(Numeric) && concentration.positive? && concentration >= @settings.safety_concentration_minimum
  end

  def running?
    # The pending stop is set before this synchronous hook can advance cleanup.
    @trainer.instance_variable_get(:@stop) == false
  end

  def wait_for(seconds, state)
    deadline = monotonic_now + seconds
    loop do
      return false if signal(:backlash) || (@attempting && (signal(:failure) || signal(:shock)))
      return false unless running? && safe?(state)
      return true if yield
      return false if monotonic_now >= deadline

      pause 0.1
    end
  end

  def held_mana(state)
    Flags.reset(flag(:held_mana))
    put 'mana'
    return unless wait_for(3, state) { signal(:held_mana) }

    match = signal(:held_mana)
    match[:empty] ? 0 : Integer(match[:amount], 10)
  end

  def cast_tattoo(state)
    return 'could not confirm an empty held-mana pool' unless held_mana(state) == 0
    return 'casting slot changed before invoking the tattoo' unless checkprep == 'None' && checkrt.zero? && due?

    put 'invoke tattoo'
    return 'tattoo preparation not confirmed' unless wait_for(5, state) { signal(:invoked) && checkprep == SPELL && checkrt.zero? }

    if @additional_mana.positive?
      # Single-send HARNESS and the same success text as DRCA.harness?.
      # DRCA uses bput, which can retry or stand/unhide on its own.
      @harness_sent = true
      put "harness #{@additional_mana}"
      return 'harness not confirmed or mana reserve reached' unless wait_for(5, state) { signal(:harnessed) && checkrt.zero? }
    end
    return 'spell never became ready' unless wait_for(25, state) { signal(:ready) && checkrt.zero? && checkprep == SPELL }
    return 'held mana does not match the configured amount' unless held_mana(state) == @additional_mana
    return 'casting slot changed before casting the tattoo' unless checkprep == SPELL && checkrt.zero?

    @cast_sent = true
    put 'cast'
    confirmed = wait_for(5, state) do
      spells = DRSpells.active_spells
      minutes = spells[SPELL] if spells.is_a?(Hash)
      signal(:cast) && checkprep == 'None' && minutes.is_a?(Numeric) && minutes > @recast
    end
    return 'cast or refreshed buff not confirmed' unless confirmed

    @attempting = @harness_sent = @cast_sent = false
    nil
  end

  def cleanup_attempt
    return unless @attempting

    unless dead? || stunned? || checkhidden || checkinvisible || checkrt.positive?
      if signal(:invoked) && checkprep == SPELL
        put 'release spell'
        put 'release mana' if @harness_sent && !@cast_sent && !signal(:backlash)
      end
    end
    @attempting = @harness_sent = @cast_sent = false
    DRC.message('[zovos-rage] Check for a prepared spell and held mana before resuming.')
  end

  def suspend(trainer, reason)
    reason = 'sorcerous backlash or absorber response' if signal(:backlash)
    reason = 'Empathic Shock warning' if signal(:shock) && !signal(:backlash)
    reason += " (#{signal(:failure)})" if signal(:failure) && !signal(:backlash) && !signal(:shock)
    Flags[flag(:suspended)] = true
    Flags.reset(flag(:backlash))
    Flags.reset(flag(:shock))
    DRC.message("[zovos-rage] #{reason}; tattoo suspended for this login. Stopping the hunt.")
    $T2.shutdown if Script.running?('t2') && $T2.respond_to?(:shutdown)
    $HUNTING_BUDDY.stop_hunting if Script.running?('hunting-buddy') && $HUNTING_BUDDY.respond_to?(:stop_hunting)
    trainer.stop
    nil
  end
end

CombatTrainer.register_plugin(ZovosRageTattoo.new)
