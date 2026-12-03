# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../../tools/lib/training_audit'

# Regression guard for the repository's own profiles. Reads YAML only; nothing
# here is a claim about live behavior.
class ProfilesTest < Minitest::Test
  REPO = File.expand_path('../..', __dir__)
  DATA = File.join(REPO, 'tools', 'data')
  PAIRS = { 'working' => %w[profiles/Zovos-setup.yaml profiles/Zovos-t2.yaml],
            'proposed' => %w[profiles/proposed/Zovos-setup.yaml profiles/proposed/Zovos-t2.yaml] }.freeze
  HUNT_KEYS = %w[weapon_training gear gear_sets attack_overrides offhand_thrown damaris_weapon_sets combat_spell_training offensive_spells
                 training_abilities health_threshold skinning loot_bodies sell_loot_skip_bank].freeze

  def file(path) = TrainingAudit.load_yaml(File.join(REPO, path))
  def merged(pair) = TrainingAudit::Profile.load(PAIRS.fetch(pair).map { |path| File.join(REPO, path) })
  def trainers = @trainers ||= TrainingAudit::TrainerMap.load(File.join(DATA, 'skill-trainers.yaml'))
  def catalog = @catalog ||= TrainingAudit::ScriptCatalog.load(File.join(DATA, 'block-scripts.yaml'))
  def policy = @policy ||= TrainingAudit::Policy.load(File.join(REPO, 'profiles', 'policy', 'Zovos-training.yaml'))
  def blocks(pair) = merged(pair).training_list
  def spell_names(section) = section.transform_values { |spell| spell['name'] }

  def findings(pair, severity)
    profile = merged(pair)
    all = TrainingAudit::ConfigAudit.new(profile, trainers).findings + TrainingAudit::ScheduleAudit.new(profile, catalog, guild: policy.guild).findings
    all.select { |f| f.severity == severity }.map(&:message)
  end

  # --- healing and combat magic stay as they were ----------------------------

  def test_healing_spell_sets_are_intact_in_both_setup_files
    PAIRS.each_value do |(setup, _)|
      sets = file(setup)['waggle_sets']
      assert_equal ['Heal', 'Heal Wounds', 'Heal Scars', 'Vitality Healing', 'Blood Staunching', 'Flush Poisons', 'Cure Disease'], sets['healing'].keys, setup
      assert_equal ['Heal'], sets['healme'].keys, setup
      assert_equal({ 'mana' => 5, 'cambrinth' => [5], 'prep_time' => 3 }, sets['vh']['Vitality Healing'], setup)
      assert_equal ["khor'vela staff", 200, []], file(setup).values_at('cambrinth', 'cambrinth_cap', 'friends'), setup
      assert_equal({ 'Augmentation' => 'Refresh', 'Warding' => 'Manifest Force', 'Utility' => 'Blood Staunching' }, spell_names(file(setup)['training_spells']), setup)
    end
    changed = file(PAIRS['working'][0]).keys.reject { |key| file(PAIRS['working'][0])[key] == file(PAIRS['proposed'][0])[key] }
    assert_equal ['buff_spells'], changed, 'the proposed setup file changes only the Guardian Spirit entry'
  end

  def test_combat_magic_and_hunt_safety_are_intact_in_both_hunt_files
    PAIRS.each_value do |(_, hunt)|
      settings = file(hunt)
      assert_equal({ 'Augmentation' => 'Refresh', 'Warding' => 'Manifest Force', 'Utility' => 'Blood Staunching' }, spell_names(settings['combat_spell_training']), hunt)
      assert_equal [['Strange Arrow', 'Targeted Magic', true], ['Lethargy', 'Debilitation', true]],
                   settings['offensive_spells'].map { |spell| spell.values_at('name', 'skill', 'cast_only_to_train') }, hunt
      assert_equal({ 'Hunt' => 80, 'Perc Health' => 120, 'Tactics' => 30 }, settings['training_abilities'], hunt)
      assert_equal 60, settings['health_threshold'], hunt
      refute_equal false, settings['stop_hunting_if_bleeding'], hunt
      refute settings.key?('permashocked'), hunt
      assert_equal false, settings['t2_burgle_every_block'], hunt
      assert_equal [['gigantic_lachmate', 30, ['construct']]], settings['hunting_info'].map { |h| [h[:zone], h[:duration], h['args']] }, "#{hunt}: zone, duration and target mode"
      assert_equal 15, settings['hunting_info'].first['stop_on'].size, hunt
    end
  end

  def test_hunt_files_keep_every_weapon_gear_and_combat_setting
    working = file(PAIRS['working'][1])
    proposed = file(PAIRS['proposed'][1])
    assert_equal working, proposed, 'the proposed hunt file carries the same settings as the installed one until a new change is staged'
    assert_equal({ 'Small Edged' => 'sickle', 'Small Blunt' => 'Damaris mace', 'Large Edged' => 'steel dagesse',
                   'Large Blunt' => "ka'hurst hhr'ata", 'Twohanded Edged' => 'glaes flamberge', 'Twohanded Blunt' => 'lifesculpted akabo',
                   'Polearms' => 'lifesculpted glaive', 'Staves' => 'Damaris quarterstaff', 'Bow' => 'Damaris shortbow',
                   'Crossbow' => 'wyndwood crossbow', 'Slings' => 'finivire slingshot', 'Light Thrown' => 'throwing club',
                   'Heavy Thrown' => 'meteor hammer', 'Brawling' => '', 'Offhand Weapon' => 'throwing club' }, working['weapon_training'])
    assert_equal 19, working['gear'].size, 'no gear entry was removed'
    assert_equal ['leather helm', 'plate mask', 'darkstone hauberk', 'leather shield', 'brigandine gloves'], working['gear_sets']['standard']
    assert_equal({ 'Heavy Thrown' => 'whip' }, working['attack_overrides'])
    assert_empty HUNT_KEYS - working.keys
  end

  # --- the training list -----------------------------------------------------

  # What each block ran before it was wrapped on 2026-12-02; the wrapper must
  # start exactly the same command.
  def test_blocks_run_the_same_scripts_as_before_through_the_wrapper
    expected = {
      'Empathy (perceive health walk)' => ['Empathy', 25, 'attunement health rooms=10'],
      'Attunement (power walk)' => ['Attunement', 20, 'attunement rooms=16'],
      'Athletics (climbing practice)' => ['Athletics', 20, 'athletics skip_magic'],
      'Outdoorsmanship (collecting)' => ['Outdoorsmanship', 20, 'outdoorsmanship 10 skip_magic room=851'],
      'Scholarship (art gallery)' => ['Scholarship', 20, 'study-art scholarship'],
      'Appraisal (art gallery)' => ['Appraisal', 20, 'appraisal'],
      'Augmentation (out of combat)' => ['Augmentation', 20, 'magic-training 10 Augmentation'],
      'Warding (out of combat)' => ['Warding', 20, 'magic-training 10 Warding'],
      'Utility (out of combat)' => ['Utility', 20, 'magic-training 10 Utility'],
      'Locksmithing (training box)' => ['Locksmithing', 0, 'locksmithing']
    }
    list = blocks('working')
    assert_equal ['Weapon rotation'] + expected.keys, list.map { |block| block['name'] }, 'the hunt first, then the same town blocks in the same order'
    list.each do |block|
      commands = merged('working').commands(block)
      assert commands.all?(&:wrapped), block['name']
      assert_equal ['t2'], commands.map(&:suffix).uniq, block['name']
      next unless expected.key?(block['name'])

      assert_equal expected[block['name']], [block['skill'], block['start'], commands.map { |command| command.words.join(' ') }.join(' | ')], block['name']
    end
    hunt = list.first
    assert_equal ['Small Blunt', 32, ['hunting-buddy t2']], [hunt['skill'], hunt['start'], merged('working').commands(hunt).map { |c| c.words.join(' ') }]
  end

  # With the town blocks ahead of a cooldown-less hunt, a 7-hour session on
  # 2026-12-02 ran 74 town blocks and no hunt.
  def test_blocks_are_finite_and_the_hunt_is_first_untimed_and_has_a_cooldown
    list = blocks('working')
    profile = merged('working')
    list.each do |block|
      profile.commands(block).each do |command|
        entry = catalog[command.script]
        refute_nil entry, "#{command.script} must be in the script catalog"
        refute_equal 'no', entry.terminates, command.script
        if entry.stop_is_unsafe
          assert_nil command.max_minutes, "#{block['name']}: a hunt must not be stopped from outside"
        else
          assert_operator command.max_minutes.to_i, :>, 0, "#{block['name']} needs a time limit"
        end
        assert(command.args.all? { |argument| entry.accepts?(argument) }, "#{block['name']}: #{command.raw}")
      end
    end
    assert_empty list.select { |block| block['skill'].is_a?(Array) }, 'T2 gives a cooldown only to a block with a single skill'
    hunt = list.first
    assert_equal 'hunting-buddy', profile.commands(hunt).first.script
    assert_operator hunt['start'], :<=, profile['stop_on_high_threshold']
    assert_includes profile.hunting_info.first['stop_on'], hunt['skill'], 'the gating skill is one the hunt trains'
    assert_operator profile['exp_timers'][hunt['skill']], :>=, 900, 'the hunt cooldown is the town window'
    singles = list.select { |block| block['skill'].is_a?(String) && block['start'].positive? }
    assert_empty singles.map { |block| block['skill'] } - profile['exp_timers'].keys, 'every enabled single-skill block has a cooldown'
    magic = list.select { |block| profile.commands(block).first.script == 'magic-training' }
    magic.each { |block| assert_operator profile.commands(block).first.max_minutes, :>, profile.commands(block).first.args.first.to_i, block['name'] }
  end

  def test_locksmithing_is_drafted_but_off_and_burglary_stays_off
    block = blocks('working').find { |b| b['skill'] == 'Locksmithing' }
    assert_equal 0, block['start'], 'off until a training box is confirmed'
    assert_equal 'locksmithing', merged('working').commands(block).first.script
    assert_equal 600, merged('working')['exp_timers']['Locksmithing']
    refute merged('working').block_runs?('burgle')
  end

  def test_profiles_have_no_errors_and_only_the_known_warnings
    known = ['attunement is started by several blocks: Empathy (perceive health walk), Attunement (power walk)',
             'magic-training is started by several blocks: Augmentation (out of combat), Warding (out of combat), Utility (out of combat)']
    PAIRS.each_key do |pair|
      assert_empty findings(pair, 'error'), pair
      assert_equal known, findings(pair, 'warn'), pair
    end
  end

  # --- policy goals reach the profile ----------------------------------------

  def test_profile_carries_the_policy_priorities
    profile = merged('working')
    assert_equal policy.defenses['priority'], profile['priority_defense']
    assert_equal policy.primary_weapons, profile['priority_weapons']
    assert_empty profile['priority_weapons'] - profile.configured_weapons
    assert_nil profile['stance_override'], 'no fixed stance: combat-trainer still rotates the other defenses'
    assert_nil profile['cycle_armors'], 'no armor swapping is configured: the gear is unchanged'
  end

  def test_every_skill_has_a_class_and_the_goal_skills_are_covered
    rows = TrainingAudit::Classification.new(snapshot: nil, profile: merged('working'), trainer_map: trainers, policy: policy).rows.to_h { |r| [r.skill, r] }
    assert_equal trainers.names.sort, rows.keys.sort
    covered = %w[scheduled indirect]
    goal_skills = policy.primary_weapons + policy.monitored_defenses + [policy.armor['primary'], 'Empathy', 'Arcana', 'Life Magic', 'Attunement',
                                                                      'Augmentation', 'Warding', 'Utility', 'Targeted Magic', 'Debilitation']
    goal_skills.each { |skill| assert_includes covered, rows[skill].klass, skill }
    assert_equal 'disabled', rows['Locksmithing'].klass
    assert_equal %w[First\ Aid Stealth], rows.values.select { |r| r.klass == 'uncovered' }.map(&:skill)
  end

  # --- Guardian Spirit -------------------------------------------------------

  def test_guardian_spirit_is_aggressive_only_in_the_reviewed_hunt
    hunt = file(PAIRS['working'][1])
    spell = hunt['buff_spells']['Guardian Spirit']
    assert_equal({ 'use_auto_mana' => true, 'command' => 'warrior to behavior aggressive' }, spell)
    assert_equal ['zovos-guardian'], hunt['hunting_info'].first['during']
    refute hunt.key?('cyclic_no_release'), 'cyclic spells are released when the scripts stop'
    assert_equal [], hunt['t2_after_shutdown']
    assert_equal 'Zovos-t2.yaml', merged('working').source_of('buff_spells'), 'the hunt file, not the shared file, decides the order'
    staged = file(PAIRS['proposed'][0])['buff_spells']['Guardian Spirit']
    assert_equal({ 'use_auto_mana' => true }, staged, 'staged for the shared file: no order, so the warrior stays passive elsewhere')
  end

  def test_scripts_named_by_the_hunt_profile_exist_in_the_repository
    %w[zovos-train zovos-guardian].each { |name| assert File.exist?(File.join(REPO, 'scripts', 'custom', "#{name}.lic")), name }
  end
end
