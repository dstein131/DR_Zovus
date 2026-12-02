# frozen_string_literal: true

require 'minitest/autorun'
require 'socket'
require_relative '../../tools/lib/training_audit'

# Offline tests with synthetic fixtures. Any attempt to open a network socket fails the test.
class TCPSocket
  def self.new(*) = raise('tests must not open network connections')
end

class TrainingAuditTest < Minitest::Test
  FIXTURES = File.expand_path('../fixtures', __dir__)
  REPO = File.expand_path('../..', __dir__)
  DATA = File.join(REPO, 'tools', 'data')

  def fixture(name) = File.join(FIXTURES, name)
  def trainers = @trainers ||= TrainingAudit::TrainerMap.load(File.join(DATA, 'skill-trainers.yaml'))
  def tdp = @tdp ||= TrainingAudit::TdpModel.load(File.join(DATA, 'tdp-assumptions.yaml'))
  def profile = @profile ||= TrainingAudit::Profile.load([fixture('profile_synthetic.yaml')])
  def before = @before ||= TrainingAudit::Snapshot.load(fixture('snapshot_before.yaml'))
  def after = @after ||= TrainingAudit::Snapshot.load(fixture('snapshot_after.yaml'))
  def findings = TrainingAudit::ConfigAudit.new(profile, trainers).findings.map { |f| [f.severity, f.message] }

  # --- EXP ALL import ---

  def test_exp_all_parses_two_skills_per_line_and_totals
    data = TrainingAudit::ExpAllParser.parse(File.read(fixture('exp_all_synthetic.txt')), character: 'Testname')
    names = data['skills'].map { |s| s['name'] }
    assert_equal 10, names.size
    assert_includes names, 'Shield Usage'
    assert_includes names, 'Melee Mastery'
    perception = data['skills'].find { |s| s['name'] == 'Perception' }
    assert_equal({ 'name' => 'Perception', 'ranks' => 88, 'progress_percent' => 10, 'mindstate' => 26, 'mindstate_label' => 'captivated' }, perception)
    assert_equal({ 'circle' => 42, 'tdps' => 410, 'total_ranks' => 1359 }, data['advancement'])
    assert_nil data['captured_utc']
  end

  def test_exp_all_missing_tdp_line_is_unknown_not_zero
    text = File.read(fixture('exp_all_synthetic.txt')).lines.grep_v(/Time Development/).join
    assert_nil TrainingAudit::ExpAllParser.parse(text)['advancement']['tdps']
  end

  def test_exp_all_rejects_empty_and_duplicate_input
    assert_raises(TrainingAudit::Error) { TrainingAudit::ExpAllParser.parse('nothing here') }
    dup = "Small Edged:    101 93% attentive     (10/34)\nSmall Edged:    101 93% attentive     (10/34)\n"
    assert_raises(TrainingAudit::Error) { TrainingAudit::ExpAllParser.parse(dup) }
  end

  # --- Snapshot parsing ---

  def test_snapshot_keeps_missing_values_unknown
    skill = after.skill('Unknown Rank Skill')
    assert_nil skill.ranks
    assert_nil skill.mindstate
    assert_nil skill.fractional_ranks
    refute skill.learning?
    assert_in_delta 101.5, after.skill('Small Edged').fractional_ranks
    assert_equal Time.utc(2026, 1, 1, 12), after.captured_utc
  end

  def test_snapshot_rejects_bad_mindstate_and_duplicates
    bad = { 'skills' => [{ 'name' => 'X', 'mindstate' => 35 }] }
    assert_raises(TrainingAudit::Error) { TrainingAudit::Snapshot.new(bad) }
    dup = { 'skills' => [{ 'name' => 'X' }, { 'name' => 'X' }] }
    assert_raises(TrainingAudit::Error) { TrainingAudit::Snapshot.new(dup) }
    assert_raises(TrainingAudit::Error) { TrainingAudit::Snapshot.new({ 'captured_utc' => 'yesterday' }) }
  end

  # --- Trainer map and profile ---

  def test_repository_trainer_map_is_well_formed
    refute_empty trainers.names
    trainers.entries.each_value do |entry|
      refute_empty entry.trainers, "#{entry.name} has no trainer"
      assert_includes %w[Weapon Armor Magic Survival Lore], entry.skillset, entry.name
    end
    assert_raises(TrainingAudit::Error) { TrainingAudit::TrainerMap.new('skills' => { 'X' => { 'trainers' => [{ 'script' => 's', 'mode' => 'sideways' }] } }) }
    assert_raises(TrainingAudit::Error) { TrainingAudit::TrainerMap.new('skills' => { 'X' => { 'trainers' => [{ 'script' => 's', 'status' => 'maybe' }] } }) }
  end

  def test_profile_top_level_merge_later_file_wins
    merged = TrainingAudit::Profile.new({}.merge({ 'a' => 1, 'weapon_training' => { 'Bow' => 'bow' } }).merge({ 'a' => 2, 'weapon_training' => { 'Slings' => 'sling' } }))
    assert_equal 2, merged['a']
    assert_equal({ 'Slings' => 'sling' }, merged.weapon_training, 'nested maps replace, not merge')
  end

  def test_configures_distinguishes_empty_false_and_present
    assert profile.configures?('Small Edged', 'weapon_training')
    refute profile.configures?('Large Edged', 'weapon_training'), 'empty string is not a configured weapon'
    assert profile.configures?('Anything', 'weapon_training_any')
    assert profile.configures?('Empathy', 'crossing_training')
    refute profile.configures?('Skinning', 'skinning.skin'), 'false value is not configured'
    assert profile.configures?('Perception', 'training_abilities.Hunt')
    refute profile.configures?('Targeted Magic', 'offensive_spells')
    assert profile.configures?('X', 'always')
  end

  def test_configures_reads_the_skill_named_by_a_spell_entry
    casting = TrainingAudit::Profile.new({
      'offensive_spells' => [{ 'name' => 'Strange Arrow', 'skill' => 'Targeted Magic' }],
      'combat_spell_training' => { 'Warding' => { 'name' => 'Manifest Force' } }
    })
    assert casting.configures?('Targeted Magic', 'offensive_spells')
    refute casting.configures?('Debilitation', 'offensive_spells')
    assert casting.configures?('Warding', 'combat_spell_training')
    refute casting.configures?('Utility', 'combat_spell_training')
    assert casting.configures?('Life Magic', 'any:combat_spell_training'), 'any: asks only that the section is set'
    refute casting.configures?('Life Magic', 'any:training_spells')
    refute TrainingAudit::Profile.new({ 'training_spells' => {} }).configures?('Life Magic', 'any:training_spells'), 'an empty section is not set'
  end

  def test_profile_remembers_which_file_set_each_key
    loaded = TrainingAudit::Profile.load([fixture('snapshot_before.yaml'), fixture('profile_synthetic.yaml')])
    assert_equal 'profile_synthetic.yaml', loaded.source_of('training_list')
    assert_equal 'snapshot_before.yaml', loaded.source_of('character')
    assert_nil loaded.source_of('no_such_key')
    assert loaded.key?('gear_sets')
  end

  def test_configures_matches_the_command_a_training_block_starts
    town = TrainingAudit::Profile.new({ 'training_list' => [{ 'name' => 'E', 'skill' => 'Empathy', 'start' => 25,
                                                              'scripts' => ['attunement health rooms=10'] }] })
    assert town.configures?('Empathy', 'block:attunement health')
    assert town.configures?('Attunement', 'block:attunement')
    refute town.configures?('Athletics', 'block:athletics')
    power = TrainingAudit::Profile.new({ 'training_list' => [{ 'name' => 'A', 'skill' => 'Attunement', 'start' => 20,
                                                               'scripts' => ['attunement rooms=16'] }] })
    refute power.configures?('Empathy', 'block:attunement health'), 'a plain attunement walk is not a health walk'
  end

  # --- Configuration audit ---

  def test_config_audit_flags_disabled_blocks_bad_start_and_double_ownership
    assert_includes findings, ['info', 'Town: start 0 disables the block (no mindstate is below 0)']
    assert_includes findings, ['error', 'Broken: start must be an integer 0..34, got 40']
    assert_includes findings, ['error', 'Broken: starts both hunting-buddy and combat-trainer (double ownership of combat)']
    assert_includes findings, ['warn', 'hunting-buddy is started by several blocks: Weapons, Broken']
    assert_includes findings, ['info', 'Empathy appears in several blocks: Town, Broken (first eligible block wins each scan)']
  end

  def test_config_audit_flags_trainer_mismatch_and_stop_on_gaps
    mismatch = TrainingAudit::Profile.new({ 'training_list' => [{ 'name' => 'Hunt', 'skill' => ['Appraisal'], 'start' => 10, 'scripts' => ['hunting-buddy t2'] }],
                                            'hunting_info' => [{ 'zone' => 'x', 'duration' => 30 }] })
    messages = TrainingAudit::ConfigAudit.new(mismatch, trainers).findings.map(&:message)
    assert_includes messages, 'Hunt: none of hunting-buddy is a known trainer for Appraisal'
    refute_includes findings.map(&:last), 'Broken: none of hunting-buddy, combat-trainer is a known trainer for Empathy',
                    'combat-trainer can train Empathy through the Perc Health ability'
    assert_includes findings, ['error', 'hunting_info[0]: stop_on Bow is not in weapon_training']
    assert_includes findings, ['error', 'Large Edged gates a hunting block but has no weapon_training entry']
    assert_includes findings, ['warn', 'Large Edged has an empty weapon_training entry (only Brawling may be unarmed); combat-trainer cannot wield it']
    brawler = TrainingAudit::Profile.new({ 'weapon_training' => { 'Brawling' => '' } })
    assert brawler.configures?('Brawling', 'weapon_training'), 'empty Brawling entry means unarmed'
  end

  def test_config_audit_requires_hunting_info_when_hunting_is_scheduled
    bare = TrainingAudit::Profile.new({ 'training_list' => [{ 'name' => 'W', 'skill' => ['Small Edged'], 'start' => 10, 'scripts' => ['hunting-buddy'] }],
                                        'weapon_training' => { 'Small Edged' => 'sickle' } })
    messages = TrainingAudit::ConfigAudit.new(bare, trainers).findings.map(&:message)
    assert_includes messages, 'hunting-buddy is scheduled but hunting_info is empty'
    empty = TrainingAudit::ConfigAudit.new(TrainingAudit::Profile.new({}), trainers).findings.map(&:message)
    assert_includes empty, 'training_list is empty or missing: t2 has nothing to do'
  end

  # --- Coverage ---

  def test_coverage_classification
    rows = TrainingAudit::Coverage.new(snapshot: after, profile: profile, trainer_map: trainers).rows.to_h { |r| [r.skill, r] }
    assert_equal 'configured', rows['Small Edged'].status
    assert_equal 'Weapons (start 32); Broken (start 40)', rows['Small Edged'].schedule
    assert_equal 'available', rows['Large Edged'].status, 'blank weapon entry is not configured'
    assert_equal 'indirect', rows['Shield Usage'].status
    assert_equal 'available', rows['Forging'].status
    assert_equal 'unsupported', rows['Unknown Rank Skill'].status
    assert_equal 'unknown', rows['Forging'].rank, 'skill absent from snapshot is unknown, not 0'
    assert_equal 'Town (disabled)', rows['Empathy'].schedule
    assert_equal 'configured', rows['Perception'].status, 'training_abilities.Hunt counts'
  end

  def test_coverage_without_snapshot_marks_all_ranks_unknown
    rows = TrainingAudit::Coverage.new(snapshot: nil, profile: profile, trainer_map: trainers).rows
    assert rows.all? { |r| r.rank == 'unknown' && r.mindstate == 'unknown' }
  end

  # --- Comparison ---

  def test_comparison_rank_gains_rates_and_flags
    cmp = TrainingAudit::Comparison.new(before, after)
    assert_in_delta 2.0, cmp.elapsed_hours
    d = cmp.deltas.to_h { |x| [x.skill, x] }
    assert_in_delta 1.0, d['Small Edged'].ranks_gained
    assert_in_delta 0.5, d['Small Edged'].ranks_per_hour
    assert_equal 'not learning', d['Small Blunt'].flag
    assert_equal 'locked/capped', d['Large Edged'].flag
    assert_equal 'learning, no rank yet', d['Empathy'].flag
    assert_equal 'missing in one snapshot', d['Only In Before'].flag
    assert_nil d['Only In Before'].ranks_gained
    assert_equal 'rank unknown', d['Unknown Rank Skill'].flag
    assert_equal 15, cmp.tdps_gained
    assert_in_delta 1.5, cmp.total_ranks_gained
  end

  def test_comparison_without_timestamps_has_no_rate_and_rejects_reversed_order
    undated = TrainingAudit::Snapshot.new({ 'skills' => [{ 'name' => 'Small Edged', 'ranks' => 100 }] })
    cmp = TrainingAudit::Comparison.new(undated, undated)
    assert_nil cmp.elapsed_hours
    assert_nil cmp.deltas.first.ranks_per_hour
    assert_nil cmp.tdps_gained
    assert_raises(TrainingAudit::Error) { TrainingAudit::Comparison.new(after, before).elapsed_hours }
  end

  # --- TDP model ---

  def test_tdp_counted_skills_respect_top_x_and_exclusions
    counted = tdp.counted_skills(after, 'Armor', trainers.method(:skillset_of)).map(&:name)
    assert_equal ['Shield Usage', 'Light Armor'], counted, 'Defending is excluded; top 2 by rank per TDP INFO'
    assert_equal ['Empathy'], tdp.counted_skills(after, 'Guild', trainers.method(:skillset_of)).map(&:name)
    refute_includes tdp.counted_skills(after, 'Lore', trainers.method(:skillset_of)).map(&:name), 'Empathy'
    assert_nil tdp.average(after, 'Lore', trainers.method(:skillset_of)), 'fewer skills than X: average unknown'
  end

  # Pool averages and lifetime totals printed by in-game TDP INFO on 2026-12-01.
  # The model must reproduce every pool within 0.2% or its assumptions are wrong.
  def test_tdp_model_reconciles_with_observed_tdp_info_totals
    observed = { 'Armor' => [611, 10_274], 'Weapon' => [544, 8151], 'Magic' => [653, 10_670],
                 'Survival' => [633, 10_030], 'Lore' => [655, 10_740], 'Guild' => [841, 1770] }
    observed.each do |pool, (average, total)|
      estimate = tdp.cumulative(pool, average)
      assert_in_delta total, estimate, total * 0.002, "#{pool}: model #{estimate} vs TDP INFO #{total}"
    end
    assert_nil TrainingAudit::TdpModel.new('usable' => false).cumulative('Armor', 611)
  end

  def test_tdp_estimate_uses_whole_number_average_deposits
    model = TrainingAudit::TdpModel.new('usable' => true, 'pool_points' => 200, 'payouts' => { 'Weapon' => 11 }, 'top_x' => { 'Weapon' => 2 },
                                        'excluded_skills' => [])
    set = ->(_) { 'Weapon' }
    b = TrainingAudit::Snapshot.new({ 'skills' => [{ 'name' => 'A', 'ranks' => 300 }, { 'name' => 'B', 'ranks' => 301 }] })
    a = TrainingAudit::Snapshot.new({ 'skills' => [{ 'name' => 'A', 'ranks' => 303 }, { 'name' => 'B', 'ranks' => 302 }] })
    est = model.estimate(b, a, set).first
    assert_in_delta 300.5, est.average_before
    assert_in_delta 302.5, est.average_after
    assert_equal 301 + 302, est.deposits
    assert_in_delta (603 * 11 / 200.0), est.tdps, 0.01
  end

  def test_tdp_estimates_are_suppressed_when_not_usable_or_invalid
    off = TrainingAudit::TdpModel.new('usable' => false)
    assert_nil off.estimate(before, after, trainers.method(:skillset_of))
    assert_raises(TrainingAudit::Error) { TrainingAudit::TdpModel.new('usable' => true, 'pool_points' => 200, 'payouts' => { 'Weapon' => 11 }, 'top_x' => {}) }
    assert_raises(TrainingAudit::Error) { TrainingAudit::TdpModel.new('usable' => true, 'pool_points' => 0, 'payouts' => {}, 'top_x' => {}) }
  end

  # --- Report and repository profiles ---

  def test_markdown_report_separates_observed_from_estimated_tdps
    cmp = TrainingAudit::Comparison.new(before, after)
    md = TrainingAudit::Report.new(profile: profile, trainer_map: trainers, comparison: cmp, tdp_model: tdp, generated_at: Time.utc(2026, 1, 2)).to_markdown
    assert_includes md, '## Skill coverage matrix'
    assert_includes md, '- Observed (actual) TDP change between snapshots: 15'
    assert_includes md, 'Estimated TDPs from rank gains:'
    assert_includes md, '| Forging | Lore | unknown | unknown | available |'
    assert_includes md, 'NOT supplied (inherited keys unknown)'
    assert_includes md, '- Defending: not learning although scheduled by an enabled block'
    assert_includes md, '- Not scheduled by any enabled block and not learning: Appraisal, Large Edged'
  end

  def test_report_without_tdp_model_says_estimate_unavailable
    md = TrainingAudit::Report.new(profile: profile, trainer_map: trainers, snapshot: after, tdp_model: TrainingAudit::TdpModel.new('usable' => false)).to_markdown
    assert_includes md, 'Estimate: unavailable'
    assert_includes md, 'Current TDPs (observed): 415'
  end

  def test_repository_profiles_have_no_structural_errors
    %w[Zovos-t2.yaml proposed/Zovos-t2.yaml].each do |name|
      files = [File.join(REPO, 'profiles', 'Zovos-setup.yaml'), File.join(REPO, 'profiles', name)]
      repo_profile = TrainingAudit::Profile.load(files)
      errors = TrainingAudit::ConfigAudit.new(repo_profile, trainers).findings.select { |f| f.severity == 'error' }
      assert_empty errors.map(&:message), name
      TrainingAudit::Report.new(profile: repo_profile, trainer_map: trainers, tdp_model: tdp).to_markdown
    end
  end
end
