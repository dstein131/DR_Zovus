# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../../tools/lib/training_audit'

class ProfilesTest < Minitest::Test
  REPO = File.expand_path('../..', __dir__)
  DATA = File.join(REPO, 'tools', 'data')

  def path(suffix) = File.join(REPO, 'profiles', "Zovos-#{suffix}.yaml")
  def settings(suffix) = TrainingAudit.load_yaml(path(suffix))
  def profile(*suffixes) = TrainingAudit::Profile.load(['setup', *suffixes].map { |suffix| path(suffix) })
  def t2 = @t2 ||= profile('t2')
  def trainers = @trainers ||= TrainingAudit::TrainerMap.load(File.join(DATA, 'skill-trainers.yaml'))
  def catalog = @catalog ||= TrainingAudit::ScriptCatalog.load(File.join(DATA, 'block-scripts.yaml'))
  def policy = @policy ||= TrainingAudit::Policy.load(File.join(REPO, 'profiles', 'policy', 'Zovos-training.yaml'))
  def spell_names(section) = section.transform_values { |spell| spell['name'] }

  def test_shared_healing_and_combat_magic_are_unchanged
    setup = settings('setup')
    sets = setup['waggle_sets']
    assert_equal ['Heal', 'Heal Wounds', 'Heal Scars', 'Vitality Healing', 'Blood Staunching', 'Flush Poisons', 'Cure Disease'], sets['healing'].keys
    assert_equal ['Heal'], sets['healme'].keys
    assert_equal({ 'mana' => 5, 'cambrinth' => [5], 'prep_time' => 3 }, sets['vh']['Vitality Healing'])
    assert_equal ["khor'vela staff", 200, []], setup.values_at('cambrinth', 'cambrinth_cap', 'friends')
    assert_equal({ 'Augmentation' => 'Refresh', 'Warding' => 'Manifest Force', 'Utility' => 'Blood Staunching' },
                 spell_names(t2['combat_spell_training']))
    assert_equal [['Strange Arrow', 'Targeted Magic', true], ['Lethargy', 'Debilitation', true]],
                 t2['offensive_spells'].map { |spell| spell.values_at('name', 'skill', 'cast_only_to_train') }
  end

  def test_town_magic_uses_auto_mana_vigor_with_the_existing_other_spells
    town = settings('setup').fetch('training_spells')
    assert_equal({ 'Augmentation' => 'Vigor', 'Warding' => 'Manifest Force', 'Utility' => 'Blood Staunching' }, spell_names(town))
    assert_equal true, town.fetch('Augmentation').fetch('use_auto_mana')
  end

  def test_full_empathy_walk_bypasses_the_apprentice_and_ends_at_the_town_checkpoint
    setup = settings('setup')
    rooms = setup.fetch('perceive_health_rooms')
    refute_includes rooms, 19078
    assert_equal setup.fetch('magic_training_room'), rooms.last
    walk = t2.commands(t2.blocks_for('attunement').fetch(0)).fetch(0)
    assert_includes walk.args, 'health'
    assert_includes walk.args, "rooms=#{rooms.size}"
  end

  def test_signature_overlay_narrows_the_first_hunt_and_the_second_keeps_the_full_rotation
    first, second = t2.hunting_info
    assert_equal ['construct', 't2', 'sig'], first['args']
    assert_equal ['construct'], second['args']
    assert_equal %w[gigantic_lachmate gigantic_lachmate], t2.hunting_info.map { |hunt| hunt[:zone] }
    signature = profile('t2', 'sig')
    assert_equal({ 'Twohanded Edged' => 'glaes flamberge', 'Staves' => 'Damaris quarterstaff', 'Twohanded Blunt' => 'lifesculpted akabo' },
                 signature.weapon_training)
    assert_equal signature.configured_weapons, first['stop_on']
    assert_includes signature.configured_weapons, signature['dance_skill']
    assert_equal({ 'Small Edged' => 'sickle', 'Small Blunt' => 'Damaris mace', 'Large Edged' => 'steel dagesse',
                   'Large Blunt' => "ka'hurst hhr'ata", 'Twohanded Edged' => 'glaes flamberge', 'Twohanded Blunt' => 'lifesculpted akabo',
                   'Polearms' => 'lifesculpted glaive', 'Staves' => 'Damaris quarterstaff', 'Bow' => 'Damaris shortbow',
                   'Crossbow' => 'wyndwood crossbow', 'Slings' => 'finivire slingshot', 'Light Thrown' => 'throwing club',
                   'Heavy Thrown' => 'meteor hammer', 'Brawling' => '', 'Offhand Weapon' => 'throwing club' }, t2.weapon_training)
    assert_equal t2.configured_weapons, second['stop_on']
    assert_equal ['leather helm', 'plate mask', 'darkstone hauberk', 'leather shield', 'brigandine gloves'], t2['gear_sets']['standard']
    assert_equal({ 'Heavy Thrown' => 'whip' }, t2['attack_overrides'])
    assert_empty t2['damaris_weapon_sets']
  end

  def test_default_and_manual_defense_hunts_keep_their_own_safety_settings
    defensive = profile('def')
    hunt = defensive.hunting_info.fetch(0)
    assert_equal ['crauyarin_scuttler', ['construct', 't2', 'def']], [hunt[:zone], hunt['args']]
    assert_operator defensive['health_threshold'], :>, t2['health_threshold']
    assert defensive['sell_loot_skip_bank']
    [profile, t2, profile('t2', 'sig'), profile('t2', 'def')].each do |effective|
      guardian = effective['buff_spells']['Guardian Spirit']
      assert_equal [true, 'cast custom', 'warrior to behavior defensive'], guardian.values_at('use_auto_mana', 'cast', 'command')
      refute_equal false, effective['stop_hunting_if_bleeding']
      refute_equal true, effective['permashocked']
    end
    assert_equal false, profile('t2', 'def')['loot_bodies']
    assert_empty t2['t2_after_shutdown']
  end

  def test_standard_return_gear_resolves_for_shared_and_scuttler_profiles
    standard = t2['gear_sets'].fetch('standard')
    [profile, profile('def'), profile('t2', 'def')].each do |effective|
      assert_equal standard, effective['gear_sets'].fetch('standard')
      worn = effective['gear'].select { |item| item[:is_worn] }
      assert_equal standard, worn.map { |item| item.values_at(:adjective, :name).join(' ') }
    end
    assert_equal t2['gear'], profile('t2', 'def')['gear'], 'the scuttler overlay must not drop the configured weapons'
  end

  def test_scuttler_trial_requests_early_exit_without_field_maintenance
    defensive = profile('def')
    hunt = defensive.hunting_info.fetch(0)
    assert_equal [5, 1], hunt.values_at(:duration, 'stop_on_encumbrance')
    assert_equal ['zovos-guardian crowd=2'], hunt['during']
    assert_equal ['Parry Ability', 'Shield Usage', 'Evasion'], hunt['stop_on']
    assert_equal true, defensive['stop_on_familiar_drag']
    combat = profile('t2', 'def')
    assert_equal [false, false, false], [combat['loot_bodies'], combat['autoloot_gems'], combat['skinning']['skin']]
  end

  def test_t2_selects_scuttlers_for_both_hunt_slots_but_blocks_unverified_combat
    hunts = t2.blocks_for('hunting-buddy')
    assert_equal [['def'], ['def']], hunts.flat_map { |block| t2.commands(block).map(&:args) }
    assert_equal false, profile('def')['scuttler_trial_verified']
  end

  def test_both_lachmate_legs_loot_treasure_without_boxes_or_automatic_sales
    expected = [true, 'treasure', 0, false, true]
    keys = %w[loot_bodies custom_loot_type box_loot_limit tie_gem_pouches sell_loot_skip_bank]
    [t2, profile('t2', 'sig')].each do |effective|
      assert_equal expected, keys.map { |key| effective[key] }
      assert_equal false, effective['skinning']['skin']
    end
    t2.hunting_info.each { |hunt| assert_empty Array(hunt['after']) }
    assert_equal [2, 2], t2.hunting_info.map { |hunt| hunt['stop_on_encumbrance'] }
    refute t2.hunting_info.any? { |hunt| hunt['boxes'] }, 'the backlog guard must not turn either leg into a box-only hunt'
  end

  def test_lachmate_legs_skip_the_observed_pouch_blockers_but_keep_coins_and_ammunition
    [t2, profile('t2', 'sig')].each do |effective|
      subtractions = effective['loot_subtractions']
      assert_equal false, effective['autoloot_gems']
      assert_empty %w[ivory iolite beryl aquamarine peridot andalusite sapphire carnelian emerald] - subtractions
      assert_empty ['gold coin', 'silver coins', 'arrow', 'bolts'] & subtractions
    end
  end

  def test_attended_sales_use_the_shared_pouch_and_personal_bank
    setup = settings('setup')
    assert_equal ['gem', 'pouch', true, false], setup.values_at('gem_pouch_adjective', 'gem_pouch_noun', 'sell_loot_pouch', 'sell_loot_bundle')
    assert_equal [false, false, true, '3 silver'], setup.values_at('sell_loot_skip_bank', 'bankbot_enabled', 'sell_loot_skip_exchange', 'sell_loot_money_on_hand')
    assert_nil setup['spare_gem_pouch_container'], 'sell-loot must not restock pouches automatically'
  end

  def test_training_blocks_are_valid_and_town_blocks_are_bounded
    all = TrainingAudit::ConfigAudit.new(t2, trainers).findings + TrainingAudit::ScheduleAudit.new(t2, catalog, guild: policy.guild).findings
    assert_empty all.select { |finding| finding.severity == 'error' }.map(&:message)
    first, *town, fallback = t2.training_list
    assert_equal ['Twohanded Edged', 35], first.values_at('skill', 'start')
    assert_equal first['skill'], t2.commands(fallback).fetch(0).restart
    assert_equal 'Empathy', town.first['skill']
    t2.training_list.each do |block|
      command = t2.commands(block).fetch(0)
      entry = catalog[command.script]
      assert command.wrapped, block['name']
      assert entry && entry.terminates != 'no', block['name']
      assert command.args.all? { |argument| entry.accepts?(argument) }, command.raw
      if entry.stop_is_unsafe
        assert_nil command.max_minutes
      else
        assert_operator command.max_minutes.to_i, :>, 0
        assert_operator t2['exp_timers'][block['skill']], :>, 0
      end
    end
    magic = t2.commands(t2.blocks_for('magic-training').fetch(0)).fetch(0)
    assert_equal ['Augmentation', 'Utility'], magic.also
    assert_equal ['15', 'Augmentation,Warding,Utility'], magic.args
  end

  def test_every_enabled_nonfallback_block_starts_even_when_town_runs_to_its_limits
    [false, true].each do |worst_case|
      replay = TrainingAudit::ScheduleSimulation.new(t2, hours: 12, worst_case: worst_case)
      assert_empty replay.starved.map(&:name)
      assert_equal 0, replay.idle_minutes
    end
  end

  def test_daily_trainers_do_not_pick_live_boxes_or_burgle
    assert_equal false, profile['pick_live_boxes']
    refute_empty profile['training_box_list']
    assert profile['textbook']
    refute t2['t2_burgle_every_block']
    refute t2.block_runs?('burgle')
  end

  def test_profile_carries_the_policy_priorities_and_covers_the_goal_skills
    assert_equal policy.defenses['priority'], t2['priority_defense']
    assert_equal policy.primary_weapons, t2['priority_weapons']
    assert_nil t2['stance_override']
    assert_nil t2['cycle_armors']
    classification = TrainingAudit::Classification.new(snapshot: nil, profile: t2, trainer_map: trainers, policy: policy)
    goal_skills = policy.primary_weapons + policy.monitored_defenses + [policy.armor['primary'], 'Empathy', 'Arcana', 'Life Magic',
                  'Attunement', 'Augmentation', 'Warding', 'Utility', 'Targeted Magic', 'Debilitation', 'First Aid', 'Locksmithing', 'Stealth']
    goal_skills.each { |skill| assert_includes %w[scheduled indirect], classification[skill].klass, skill }
  end
end
