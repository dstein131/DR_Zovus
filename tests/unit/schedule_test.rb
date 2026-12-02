# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../../tools/lib/training_audit'

# Offline tests of the T2 scheduling checks. Profiles are built in memory.
class ScheduleTest < Minitest::Test
  DATA = File.expand_path('../../tools/data', __dir__)
  WEAPONS = ['Small Edged', 'Staves'].freeze

  def catalog = @catalog ||= TrainingAudit::ScriptCatalog.load(File.join(DATA, 'block-scripts.yaml'))

  def profile(settings, sources: {})
    TrainingAudit::Profile.new(settings, sources: sources)
  end

  def findings(settings, guild: nil, sources: {})
    TrainingAudit::ScheduleAudit.new(profile(settings, sources: sources), catalog, guild: guild).findings.map { |f| [f.severity, f.message] }
  end

  def messages(settings, **options) = findings(settings, **options).map(&:last)
  def block(name, skill, start, script) = { 'name' => name, 'skill' => skill, 'start' => start, 'scripts' => [script] }

  def hunt(overrides = {})
    { 'training_list' => [block('Weapons', WEAPONS.dup, 32, 'zovos-train t2 hunting-buddy t2')],
      'weapon_training' => { 'Small Edged' => 'sickle', 'Staves' => 'staff' },
      'hunting_info' => [{ zone: 'x', duration: 30, 'args' => ['construct'] }],
      'exp_timers' => {}, 'stop_on_high_threshold' => 32, 'health_threshold' => 60, 't2_after_shutdown' => ['gosafe'] }.merge(overrides)
  end

  # --- command parsing -------------------------------------------------------

  def test_block_command_strips_the_wrapper_suffix_and_time_limit
    plain = TrainingAudit.block_command('attunement health rooms=10')
    assert_equal [false, nil, nil, 'attunement', %w[health rooms=10]], [plain.wrapped, plain.suffix, plain.max_minutes, plain.script, plain.args]
    wrapped = TrainingAudit.block_command('zovos-train t2 max=20 athletics skip_magic')
    assert_equal [true, 't2', 20, 'athletics', ['skip_magic']], [wrapped.wrapped, wrapped.suffix, wrapped.max_minutes, wrapped.script, wrapped.args]
    untimed = TrainingAudit.block_command('zovos-train t2 hunting-buddy t2')
    assert_equal [nil, 'hunting-buddy', ['t2']], [untimed.max_minutes, untimed.script, untimed.args]
    assert_nil TrainingAudit.block_command('zovos-train t2').script
  end

  def test_coverage_sees_through_the_wrapper
    wrapped = profile({ 'training_list' => [block('E', 'Empathy', 25, 'zovos-train t2 max=20 attunement health rooms=10')] })
    assert wrapped.configures?('Empathy', 'block:attunement health')
    assert_equal ['E'], wrapped.blocks_for('attunement').map { |b| b['name'] }
    assert_empty wrapped.blocks_for('zovos-train')
  end

  # --- scripts and termination -----------------------------------------------

  def test_repository_catalog_is_well_formed
    refute_empty catalog.entries
    assert_equal 'zovos-train', catalog.wrapper
    assert_equal 'no', catalog['crossing-training'].terminates
    assert_equal 'conditional', catalog['athletics'].terminates
    assert catalog['hunting-buddy'].stop_is_unsafe
    assert catalog['attunement'].accepts?('rooms=10')
    refute catalog['attunement'].accepts?('rooms=ten')
    catalog.entries.each_value { |entry| refute_nil entry.ends_when, entry.name }
    assert_raises(TrainingAudit::Error) { TrainingAudit::ScriptCatalog.new('scripts' => { 'x' => { 'terminates' => 'maybe' } }) }
    assert_raises(TrainingAudit::Error) { TrainingAudit::ScriptCatalog.new({}) }
  end

  def test_a_script_that_never_exits_is_an_error
    list = { 'training_list' => [block('Town', 'Empathy', 25, 'crossing-training t2')], 'exp_timers' => { 'Empathy' => 600 } }
    assert_includes findings(list).map(&:first), 'error'
    assert(messages(list).any? { |m| m.start_with?('Town: crossing-training never exits') })
  end

  def test_a_conditionally_ending_script_needs_a_time_limit
    timers = { 'exp_timers' => { 'Athletics' => 900 }, 't2_after_shutdown' => ['gosafe'] }
    bare = messages(timers.merge('training_list' => [block('Climb', 'Athletics', 20, 'athletics skip_magic')]))
    assert(bare.any? { |m| m.start_with?('Climb: athletics is not certain to end') && m.include?('max=<minutes> athletics skip_magic') })
    limited = messages(timers.merge('training_list' => [block('Climb', 'Athletics', 20, 'zovos-train t2 max=20 athletics skip_magic')]))
    assert_empty limited
  end

  def test_a_time_limit_on_a_hunt_is_an_error
    timed = hunt('training_list' => [block('Weapons', WEAPONS.dup, 32, 'zovos-train t2 max=45 hunting-buddy t2')])
    assert_includes findings(timed), ['error', 'Weapons: max= must not be used with hunting-buddy; stopping it from outside leaves the character where it stood, possibly engaged']
  end

  def test_unknown_scripts_bad_arguments_and_empty_wrappers_are_reported
    list = { 'exp_timers' => { 'Empathy' => 600, 'Attunement' => 600, 'Appraisal' => 900 },
             'training_list' => [block('A', 'Empathy', 25, 'zovos-train t2 attunement helth rooms=ten'),
                                 block('B', 'Attunement', 20, 'zovos-train t2 mystery-trainer'),
                                 block('C', 'Appraisal', 20, 'zovos-train t2')] }
    found = findings(list)
    assert_includes found, ['warn', 'A: the installed attunement does not accept the argument `helth`']
    assert_includes found, ['warn', 'A: the installed attunement does not accept the argument `rooms=ten`']
    assert_includes found, ['warn', 'B: mystery-trainer is not in tools/data/block-scripts.yaml; whether it exits on its own is unverified']
    assert_includes found, ['error', 'C: `zovos-train t2` names no script to run']
  end

  def test_reports_whether_blocks_are_recorded_and_duplicate_wrapper_lines
    none = messages({ 'training_list' => [block('A', 'Empathy', 25, 'attunement health rooms=10')], 'exp_timers' => { 'Empathy' => 600 } })
    assert(none.any? { |m| m.start_with?('No block runs through zovos-train') })
    mixed = messages({ 'exp_timers' => { 'Empathy' => 600, 'Attunement' => 600 },
                       'training_list' => [block('A', 'Empathy', 25, 'zovos-train t2 attunement health rooms=10'), block('B', 'Attunement', 20, 'attunement rooms=16')] })
    assert_includes mixed, 'B: `attunement rooms=16` does not run through zovos-train (not recorded, no back-off, no time limit)'
    twice = messages({ 'exp_timers' => { 'Empathy' => 600, 'Attunement' => 600 },
                       'training_list' => [block('A', 'Empathy', 25, 'zovos-train t2 attunement rooms=16'), block('B', 'Attunement', 20, 'zovos-train t2 attunement rooms=16')] })
    assert(twice.any? { |m| m.include?('is in several blocks (A, B)') })
  end

  # --- cooldowns -------------------------------------------------------------

  def test_cooldown_rules_follow_t2
    assert_empty findings(hunt), 'a guarded list block in last place, with every safety setting, has nothing to report'
    unguarded = hunt('training_list' => [block('Weapons', WEAPONS.dup, 32, 'hunting-buddy t2')])
    assert_includes messages(unguarded), 'Weapons: no cooldown (list of skills); if its script exits early T2 starts it again at once, with no back-off'

    first = hunt('exp_timers' => { 'Empathy' => 600, 'Staves' => 300 })
    first['training_list'] << block('Walk', 'Empathy', 25, 'zovos-train t2 attunement health rooms=10')
    found = messages(first)
    assert_includes found, 'Weapons: a block with a list of skills has no cooldown; while any of them is below 32 T2 runs it again and the 1 enabled block(s) after it never start'
    assert_includes found, 'Weapons: T2 ignores exp_timers for a block with a list of skills (Staves)'

    scalar = { 'training_list' => [block('Walk', 'Empathy', 25, 'attunement health rooms=10')], 'exp_timers' => { 'Attunement' => 130 } }
    assert_includes messages(scalar), 'Walk: Empathy has no exp_timers entry, so T2 retries the block as soon as it ends below 25; nothing slows it'
    scalar['training_list'] = [block('Walk', 'Empathy', 25, 'zovos-train t2 attunement health rooms=10')]
    assert(messages(scalar).any? { |m| m.end_with?("only zovos-train's back-off slows it") })
    scalar['training_list'] = [block('Walk', 'Empathy', 0, 'attunement health rooms=10')]
    refute(messages(scalar).any? { |m| m.include?('exp_timers entry') }, 'a disabled block needs no cooldown')
    unknown = messages({ 'training_list' => [block('Walk', 'Empathy', 25, 'attunement health rooms=10')] })
    assert_includes unknown, 'exp_timers is not set in these files; T2 cooldowns are unknown without --base'
  end

  # --- hunt safety -----------------------------------------------------------

  def test_hunt_start_above_the_stop_threshold_is_a_relaunch_loop
    high = hunt('training_list' => [block('Weapons', WEAPONS.dup, 33, 'zovos-train t2 hunting-buddy t2')])
    assert(findings(high).any? { |severity, message| severity == 'error' && message.start_with?('Weapons: start 33 is above stop_on_high_threshold 32') })
    unknown = hunt.reject { |key, _| key == 'stop_on_high_threshold' }
    assert_includes messages(unknown), 'stop_on_high_threshold is not set in these files; cannot check the hunt block\'s start against it without --base'
  end

  def test_hunt_safety_settings_are_checked
    found = messages(hunt('health_threshold' => 0, 'stop_hunting_if_bleeding' => false, 'permashocked' => true))
    assert(found.any? { |m| m.start_with?('health_threshold is 0 in these files') })
    assert_includes found, 'stop_hunting_if_bleeding is false: the hunt continues while bleeding'
    assert_includes found, 'permashocked is true: combat-trainer treats every target as safe to attack'
    missing = hunt.reject { |key, _| key == 'health_threshold' }
    assert(messages(missing).any? { |m| m.start_with?('health_threshold is nil in these files') })
    no_mode = hunt('hunting_info' => [{ zone: 'x', duration: 30, 'args' => ['d1'] }])
    assert_empty messages(no_mode), 'not an Empath: no target mode is required'
    assert(messages(no_mode, guild: 'Empath').any? { |m| m.start_with?('hunting_info[0]: no construct or undead argument') })
    assert_empty messages({ 'training_list' => [block('W', 'Empathy', 25, 'zovos-train t2 attunement rooms=16')], 'exp_timers' => { 'Empathy' => 600 },
                            't2_after_shutdown' => ['gosafe'] }), 'no hunt scheduled: hunt settings are not required'
  end

  def test_lifecycle_settings_are_reported
    found = messages(hunt('t2_burgle_every_block' => true, 't2_before_startup' => %w[gosafe], 't2_after_shutdown' => []))
    assert_includes found, 't2_burgle_every_block is true: `burgle start` runs before every block'
    assert_includes found, 't2_before_startup runs gosafe before the first block'
    assert(found.any? { |m| m.start_with?('t2_after_shutdown is empty') })
    assert_includes messages(hunt('t2_after_shutdown' => %w[gosafe sell-loot])), 't2_after_shutdown runs sell-loot, which sells items'
    inherited = hunt.reject { |key, _| key == 't2_after_shutdown' }
    assert_includes messages(inherited), 't2_after_shutdown is not set in these files; the base default runs gosafe and sell-loot'
  end

  # --- Guardian Spirit -------------------------------------------------------

  def test_guardian_order_in_after_is_unverified_and_unscoped_in_a_setup_file
    after = { 'Guardian Spirit' => { 'use_auto_mana' => true, 'after' => [{ 'message' => 'command warrior to behavior aggressive', 'matches' => ['warrior'] }] } }
    found = messages(hunt('buff_spells' => after), sources: { 'buff_spells' => 'Testname-setup.yaml' })
    assert(found.any? { |m| m.start_with?('Guardian Spirit: the order in `after` goes out right after the cast') })
    assert(found.any? { |m| m.start_with?('Guardian Spirit: the aggressive order is in Testname-setup.yaml') })
    assert(found.any? { |m| m.start_with?('Guardian Spirit: no hunt runs zovos-guardian') })
  end

  def test_guardian_scoped_command_with_a_watcher_passes
    command = { 'Guardian Spirit' => { 'use_auto_mana' => true, 'command' => 'warrior to behavior aggressive' } }
    watched = hunt('buff_spells' => command, 'hunting_info' => [{ zone: 'x', duration: 30, 'args' => ['construct'], 'during' => ['zovos-guardian'] }])
    assert_empty findings(watched, sources: { 'buff_spells' => 'Testname-t2.yaml' })
    passive = hunt('buff_spells' => { 'Guardian Spirit' => { 'use_auto_mana' => true } })
    assert_empty findings(passive, sources: { 'buff_spells' => 'Testname-setup.yaml' }), 'no order: the warrior stays passive'
  end

  def test_guardian_timer_recast_and_kept_cyclic_are_reported
    spell = { 'Guardian Spirit' => { 'recast_every' => 300 } }
    found = messages(hunt('buff_spells' => spell, 'cyclic_no_release' => ['Guardian Spirit']))
    assert_includes found, 'Guardian Spirit: recast_every recasts it on a timer even while it is active'
    assert(found.any? { |m| m.start_with?('Guardian Spirit is in cyclic_no_release') })
  end
end
