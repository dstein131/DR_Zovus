# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../../tools/lib/training_audit'

# Offline tests of the goal-driven reports, with synthetic ranks and policy.
class PlanTest < Minitest::Test
  REPO = File.expand_path('../..', __dir__)
  DATA = File.join(REPO, 'tools', 'data')
  FIXTURES = File.expand_path('../fixtures', __dir__)
  RANKS = { 'Small Edged' => [101, 50, 10], 'Small Blunt' => [130, 0, 0], 'Large Edged' => [90, 0, 33], 'Shield Usage' => [120, 60, 1],
            'Light Armor' => [118, 5, 0], 'Chain Armor' => [110, 30, 3], 'Brigandine' => [95, 10, 0], 'Defending' => [300, 0, 0],
            'Empathy' => [241, 0, 4], 'Appraisal' => [99, 0, 0], 'Perception' => [88, 0, 26], 'Mystery Skill' => [5, 0, 0] }.freeze
  TITLES = TrainingAudit::TitleData.new(
    'source' => 'synthetic',
    'groups' => { 'edged' => { 'skills' => ['Small Edged', 'Large Edged'], 'verified' => false },
                  'blunt' => { 'skills' => ['Small Blunt'], 'verified' => true }, 'bow' => { 'skills' => ['Bow'] } },
    'titles' => {
      'Blade Title' => { 'weapon_category' => 'edged', 'requirements' => [{ 'type' => 'skill', 'skill' => 'Empathy', 'ranks' => 200 },
                                                                          { 'type' => 'group', 'group' => 'edged', 'ranks' => 100 }] },
      'Stat Title' => { 'weapon_category' => 'blunt', 'requirements' => [{ 'type' => 'group', 'group' => 'blunt', 'ranks' => 100 },
                                                                         { 'type' => 'stat', 'stat' => 'Agility', 'value' => 50 }] },
      'Favor Title' => { 'requirements' => [{ 'type' => 'group', 'group' => 'blunt', 'ranks' => 100 }, { 'type' => 'other', 'text' => 'Last favor from X' }] },
      'Far Title' => { 'weapon_category' => 'edged', 'requirements' => [{ 'type' => 'group', 'group' => 'edged', 'ranks' => 400 }] },
      'Bow Title' => { 'requirements' => [{ 'type' => 'group', 'group' => 'bow', 'ranks' => 10 }] }
    }
  )

  def trainers = @trainers ||= TrainingAudit::TrainerMap.load(File.join(DATA, 'skill-trainers.yaml'))
  def tdp = @tdp ||= TrainingAudit::TdpModel.load(File.join(DATA, 'tdp-assumptions.yaml'))
  def policy = @policy ||= TrainingAudit::Policy.load(File.join(FIXTURES, 'policy_synthetic.yaml'))
  def block(name, skill, start, script) = { 'name' => name, 'skill' => skill, 'start' => start, 'scripts' => [script] }

  def snapshot(changes = {}, at = '2026-01-01T12:00:00Z')
    skills = RANKS.merge(changes).map { |name, (ranks, percent, mind)| { 'name' => name, 'ranks' => ranks, 'progress_percent' => percent, 'mindstate' => mind } }
    TrainingAudit::Snapshot.new({ 'character' => 'Testname', 'captured_utc' => at, 'skills' => skills })
  end

  def profile(extra = {})
    TrainingAudit::Profile.new({
      'training_list' => [block('Weapons', ['Small Edged'], 32, 'zovos-train t2 hunting-buddy t2'),
                          block('Boxes', 'Locksmithing', 0, 'zovos-train t2 max=20 locksmithing')],
      'weapon_training' => { 'Small Edged' => 'sickle' },
      'hunting_info' => [{ zone: 'x', duration: 30, 'args' => ['construct'] }],
      'training_abilities' => { 'Hunt' => 80 },
      'training_spells' => { 'Warding' => { 'name' => 'Fixture Ward' } },
      'gear_sets' => { 'standard' => ['leather cap', 'mail shirt'] }
    }.merge(extra))
  end

  def classification(with_policy = policy)
    TrainingAudit::Classification.new(snapshot: snapshot, profile: profile, trainer_map: trainers, policy: with_policy)
  end

  # --- policy file -----------------------------------------------------------

  def test_policy_rejects_contradictions
    assert_raises(TrainingAudit::Error) { TrainingAudit::Policy.new('classification' => { 'manual' => { 'X' => 'a' }, 'deferred' => { 'X' => 'b' } }) }
    assert_raises(TrainingAudit::Error) { TrainingAudit::Policy.new('armor' => { 'max_types' => 0 }) }
    empty = TrainingAudit::Policy.new({})
    assert_empty empty.circle_requirements
    assert_empty empty.primary_weapons
  end

  # --- six-way classification ------------------------------------------------

  def test_every_skill_lands_in_exactly_one_of_six_classes
    rows = classification.rows.to_h { |row| [row.skill, row] }
    assert_equal 'scheduled', rows['Small Edged'].klass, 'a wrapped hunt block still schedules its weapons'
    assert_equal 'scheduled', rows['Perception'].klass, 'the Hunt ability in an enabled hunt'
    assert_equal 'indirect', rows['Shield Usage'].klass
    assert_equal ['disabled', 'its block has start 0'], rows['Locksmithing'].to_h.values_at(:klass, :note)
    assert_equal ['disabled', 'configured, but no block starts its script'], rows['Warding'].to_h.values_at(:klass, :note)
    assert_equal 'uncovered', rows['First Aid'].klass
    assert_match(/\Aneeds: /, rows['First Aid'].note)
    assert_equal ['deferred', 'no effect'], rows['Forging'].to_h.values_at(:klass, :note)
    assert_equal ['manual', 'legal risk'], rows['Thievery'].to_h.values_at(:klass, :note)
    assert_equal ['uncovered', 'no known DR-Scripts trainer'], rows['Mystery Skill'].to_h.values_at(:klass, :note)
    assert_equal 'unknown', rows['Forging'].rank, 'a skill missing from the snapshot has an unknown rank, not zero'
    assert_equal 'Requires manual or supervised training', rows['Thievery'].label
    assert_equal classification.rows.size, classification.summary.values.sum
    assert_equal TrainingAudit::Classification::CLASSES.keys.sort, classification.summary.keys.sort, 'the fixture exercises all six classes'
  end

  def test_a_scheduled_skill_stays_scheduled_when_the_policy_calls_it_manual
    stale = TrainingAudit::Policy.new('classification' => { 'manual' => { 'Small Edged' => 'old note' } })
    row = classification(stale)['Small Edged']
    assert_equal ['scheduled', 'policy lists it as manual, but a profile schedules it'], [row.klass, row.note]
    assert_equal 'uncovered', classification(nil)['Thievery'].klass, 'without a policy nothing is manual or deferred'
  end

  # --- titles ----------------------------------------------------------------

  def titles(names: nil, stats: {}, from: snapshot) = TrainingAudit::TitleReport.new(data: TITLES, snapshot: from, stats: stats, names: names).results
  def title(name, **options) = titles(names: [name], **options).first

  def test_title_eligibility_from_ranks_groups_stats_and_other_requirements
    blade = title('Blade Title')
    assert_equal ['eligible', 'edged'], [blade.status, blade.weapon_category]
    assert_equal [200, 241, 0, 'met'], blade.checks[0].to_h.values_at(:required, :current, :remaining, :status)
    assert_equal [100, 101, 0, 'met'], blade.checks[1].to_h.values_at(:required, :current, :remaining, :status)
    assert_equal 'highest: Small Edged; group membership not verified in game', blade.checks[1].detail

    assert_equal 'ranks_met', title('Stat Title').status, 'the attribute is not recorded, so the title is not confirmed'
    assert_equal 'unknown', title('Stat Title').checks.last.status
    assert_equal 'not_eligible', title('Stat Title', stats: { 'Agility' => 40 }).status
    assert_equal 'eligible', title('Stat Title', stats: { 'Agility' => 55 }).status
    assert_equal 'highest: Small Blunt', title('Stat Title').checks.first.detail, 'a verified group carries no caveat'

    favor = title('Favor Title')
    assert_equal ['ranks_met', 'not verified'], [favor.status, favor.checks.last.status]
    far = title('Far Title')
    assert_equal ['not_eligible', 299], [far.status, far.checks.first.remaining]
  end

  def test_title_ranks_that_are_not_observed_stay_unknown
    assert_equal 'unknown', title('Blade Title', from: nil).status
    assert_equal 'unknown', title('Bow Title').status, 'no skill of the group is in the snapshot'
    assert_nil title('Bow Title').checks.first.current
    assert_equal ['unknown', []], title('No Such Title').to_h.values_at(:status, :checks)
    assert_equal TITLES.titles.keys, titles.map(&:title), 'no names: every title'
  end

  def test_title_data_is_validated
    assert_raises(TrainingAudit::Error) { TrainingAudit::TitleData.new('titles' => { 'T' => { 'requirements' => [{ 'type' => 'level' }] } }) }
    assert_raises(TrainingAudit::Error) { TrainingAudit::TitleData.new('titles' => { 'T' => { 'requirements' => [{ 'type' => 'group', 'group' => 'axes' }] } }) }
    assert_raises(TrainingAudit::Error) { TrainingAudit::TitleData.new({}) }
  end

  # The numbers on the five Elanthipedia Title pages read on 2026-12-02.
  def test_repository_title_requirements_match_the_recorded_source
    data = TrainingAudit::TitleData.load(File.join(DATA, 'title-requirements.yaml'))
    flat = data.titles.transform_values do |spec|
      spec['requirements'].map { |r| [r['skill'] || r['group'] || r['stat'] || r['type'], r['ranks'] || r['value']] }
    end
    assert_equal [['Empathy', 500], ['edged', 300], ['Agility', 50]], flat['Lifeblade']
    assert_equal [['Targeted Magic', 500], ['edged', 400], ['other', nil]], flat["Asketi's Fang"]
    assert_equal [['Debilitation', 500], ['edged', 400], ['Agility', 50]], flat['Exsanguinator']
    assert_equal [['blunt', 500], ['other', nil]], flat["Hodierna's Hoof"]
    assert_equal [['Targeted Magic', 500], ['defense', 500], ['worn_armor', 400], ['weapon', 400], ['Reflex', 50], ['Strength', 45]], flat['Warrior Empath']
    data.groups.each { |name, group| assert_empty group['skills'] - trainers.names, "#{name} names a skill the trainer map does not know" }
  end

  # --- armor policy ----------------------------------------------------------

  def armor(from: snapshot, with_profile: profile, comparison: nil, armor_policy: policy)
    TrainingAudit::ArmorReport.new(policy: armor_policy, snapshot: from, profile: with_profile, comparison: comparison, tdp_model: tdp,
                                   skillset_of: trainers.method(:skillset_of))
  end

  def test_armor_secondary_comes_from_actual_ranks_not_names
    report = armor
    assert_equal 'Chain Armor', report.primary
    assert_equal ['Light Armor', 'Chain Armor', 'Brigandine'], report.ranked.map(&:name)
    assert_equal 'Light Armor', report.secondary
    top = armor(from: snapshot({ 'Chain Armor' => [200, 0, 0] }))
    assert_equal 'Light Armor', top.secondary, 'the primary is never its own secondary'
    assert_nil armor(from: nil).secondary
    assert_includes armor(from: nil).findings, 'Armor ranks are unknown (no snapshot, or the armor skills are missing from it).'
  end

  def test_armor_findings_cover_rank_worn_pieces_tdps_and_gear_set
    found = armor.findings
    assert_includes found, 'Chain Armor 110 is number 2 of 3 armor skills by rank (Light Armor 118, Chain Armor 110, Brigandine 95).'
    assert_includes found, '1 of 2 worn pieces have no APPRAISE-verified armor skill and coverage: mail shirt.'
    assert_includes found, 'Chain Armor is not one of the 2 armor skills counted for Armor TDPs (Shield Usage 120, Light Armor 118); 9 more ranks puts it past Light Armor.'
    assert_includes found, 'The `standard` gear set (2 items) is kept, so the current armor can be restored.'
    assert_includes found, 'cycle_armors is not set: combat-trainer does not swap armor, so what is worn is what trains.'
    assert_includes found, 'No before/after snapshots: whether the armor skills are learning is unknown.'
    counted = armor(from: snapshot({ 'Chain Armor' => [119, 0, 0] })).findings
    assert_includes counted, 'Chain Armor is one of the 2 armor skills counted for Armor TDPs.'
    assert_includes armor(with_profile: profile('gear_sets' => {})).findings, 'The `standard` gear set is missing from the profile.'
  end

  def test_armor_mixing_and_swapping_are_checked_against_the_policy
    mixed = TrainingAudit::Policy.new('armor' => { 'primary' => 'Chain Armor', 'max_types' => 2, 'skills' => RANKS.keys, 'worn' => [
                                        { 'item' => 'a', 'armor_skill' => 'Light Armor', 'covers' => 'head' },
                                        { 'item' => 'b', 'armor_skill' => 'Brigandine', 'covers' => 'hands' },
                                        { 'item' => 'c', 'armor_skill' => 'Plate Armor', 'covers' => 'eyes' }
                                      ] })
    found = armor(armor_policy: mixed).findings
    assert_includes found, 'The verified pieces use 3 armor skills (Light Armor, Brigandine, Plate Armor); the policy allows 2. Each extra type adds maneuvering hindrance.'
    assert_includes found, 'No worn piece trains Chain Armor.'
    swapping = profile('cycle_armors' => { 'Chain Armor' => ['mail shirt'], 'Light Armor' => ['leather shirt'] }, 'default_armor_type' => 'Light Armor')
    swapped = armor(with_profile: swapping).findings
    assert_includes swapped, 'cycle_armors swaps between Chain Armor, Light Armor; default_armor_type is Light Armor.'
    assert_includes swapped, 'default_armor_type should be Chain Armor so combat-trainer returns to it.'
  end

  def test_armor_learning_is_read_from_two_snapshots
    before = snapshot({}, '2026-01-01T10:00:00Z')
    learning = TrainingAudit::Comparison.new(before, snapshot({ 'Chain Armor' => [110, 60, 5], 'Light Armor' => [118, 10, 1], 'Brigandine' => [95, 20, 1] }))
    found = armor(comparison: learning).findings
    assert_includes found, '3 armor skills gained ranks between the snapshots (Brigandine +0.1, Chain Armor +0.3, Light Armor +0.05), so at least 3 armor types are worn; the policy allows 2.'
    assert_includes found, 'Chain Armor is learning: +0.3 ranks, learning state 5/34; the most of the armor skills.'
    behind = TrainingAudit::Comparison.new(before, snapshot({ 'Chain Armor' => [110, 31, 3], 'Light Armor' => [118, 45, 9] }))
    assert_includes armor(comparison: behind).findings, 'Chain Armor is learning: +0.01 ranks, learning state 3/34; less than Light Armor (+0.4).'
    idle = TrainingAudit::Comparison.new(before, snapshot({ 'Chain Armor' => [110, 30, 0] }))
    assert_includes armor(comparison: idle).findings, 'Chain Armor is not learning: no rank progress and a clear learning state.'
  end

  # --- priorities ------------------------------------------------------------

  def priorities(comparison: nil)
    TrainingAudit::Priorities.new(policy: policy, snapshot: snapshot, classification: classification, tdp_model: tdp,
                                  skillset_of: trainers.method(:skillset_of), comparison: comparison,
                                  titles: TrainingAudit::TitleReport.new(data: TITLES, snapshot: snapshot, names: ['Far Title']).results).items
  end

  def test_priorities_follow_goals_then_tdp_levers_not_lowest_rank
    items = priorities
    by_skill = items.to_h { |item| [item.skill, item] }
    emphasized = items.select { |item| item.tier == 'emphasize' }.map(&:skill)
    assert_equal ['Empathy', 'Shield Usage', 'Chain Armor', 'Small Edged', 'Small Blunt'], emphasized, 'circle, defense, armor, then weapons'
    assert_equal 'circle 43 needs 250 ranks (9 to go; number not confirmed by EXP CIRCLE)', by_skill['Empathy'].reasons.first
    assert_match(/\Anot covered: needs: /, by_skill['Empathy'].reasons.last, 'an emphasized skill that nothing trains says so')
    assert_equal 'maintain', by_skill['Appraisal'].tier, 'a circle requirement that is already met does not raise a skill'
    assert_includes by_skill['Small Edged'].reasons, 'signature weapon'
    assert_includes by_skill['Small Edged'].reasons, 'Far Title needs 299 more ranks'
    assert_includes by_skill['Small Edged'].reasons, 'lowest of the 2 skills counted for Weapon TDPs'
    assert_equal ['Light Armor'], items.select { |item| item.tier == 'lever' }.map(&:skill)
    assert_equal ['lowest of the 2 skills counted for Armor TDPs'], by_skill['Light Armor'].reasons
    assert_equal 'maintain', by_skill['Large Edged'].tier, 'the lowest-ranked weapon is not promoted for being low'
    assert_equal %w[Forging Thievery], items.select { |item| item.tier == 'hold' }.map(&:skill)
    assert_equal ['not currently worth prioritizing: no effect'], by_skill['Forging'].reasons
    assert_includes by_skill['Defending'].reasons, 'monitored defense'
    assert_nil by_skill['Empathy'].observed
  end

  def test_priorities_show_what_the_last_comparison_observed
    comparison = TrainingAudit::Comparison.new(snapshot({}, '2026-01-01T10:00:00Z'), snapshot({ 'Shield Usage' => [121, 10, 4] }))
    by_skill = priorities(comparison: comparison).to_h { |item| [item.skill, item] }
    assert_equal '+0.5 ranks, 0.25/h', by_skill['Shield Usage'].observed
    assert_equal '+0.0 ranks, 0.0/h, not learning', by_skill['Small Blunt'].observed
    assert_equal '+0.0 ranks, 0.0/h, learning, no rank yet', by_skill['Empathy'].observed, 'learning without a rank is not a failure'
  end

  # --- assembled report and repository policy --------------------------------

  def test_plan_report_has_every_section
    sections = TrainingAudit::PlanReport.new(policy: policy, snapshot: snapshot, profile: profile, trainer_map: trainers, tdp_model: tdp,
                                             title_data: TITLES).sections
    text = sections.join("\n\n")
    ['## Policy', '## Skill classification', '## Training priorities', '### Emphasize now', '## Defense monitor', '## Armor policy',
     '## Primary weapons', '## Title progress'].each { |heading| assert_includes text, heading }
    assert_includes text, '| Small Edged | 101 | 10 | yes | signature | sickle |'
    assert_includes text, 'priority_weapons in the profile: not set.'
    assert_includes text, '| **Blade Title** | edged | | | | | **every listed requirement is met** |'
    assert_includes text, '| Shield Usage | 120 | 1 | no comparison |'
    full = TrainingAudit::Report.new(snapshot: snapshot, profile: profile, trainer_map: trainers, tdp_model: tdp, policy: policy, title_data: TITLES,
                                     catalog: TrainingAudit::ScriptCatalog.load(File.join(DATA, 'block-scripts.yaml'))).to_markdown
    assert_includes full, '## Skill classification'
    assert_operator full.index('## Configuration findings'), :<, full.index('## Policy')
  end

  def test_repository_policy_is_consistent_with_the_data_it_refers_to
    repo_policy = TrainingAudit::Policy.load(File.join(REPO, 'profiles', 'policy', 'Zovos-training.yaml'))
    titles_data = TrainingAudit::TitleData.load(File.join(DATA, 'title-requirements.yaml'))
    assert_equal 'Chain Armor', repo_policy.armor['primary']
    assert_equal 'Parry Ability', repo_policy.defenses['priority']
    assert_equal ['Evasion', 'Shield Usage', 'Parry Ability', 'Tactics'], repo_policy.monitored_defenses
    assert_equal ['Twohanded Edged', 'Staves', 'Twohanded Blunt'], repo_policy.primary_weapons, 'flamberge, quarterstaff, akabo, in that order'
    assert_equal 'Twohanded Edged', repo_policy.weapons['signature']
    known = trainers.names
    named = repo_policy.primary_weapons + repo_policy.monitored_defenses + repo_policy.armor['skills'] + repo_policy.manual.keys +
            repo_policy.deferred.keys + repo_policy.circle_requirements.map { |r| r['skill'] }
    assert_empty named - known, 'the policy names a skill the trainer map does not know'
    assert_empty repo_policy.titles - titles_data.titles.keys
    layers = %w[setup t2].map { |suffix| File.join(REPO, 'profiles', "Zovos-#{suffix}.yaml") }
    working = TrainingAudit::Profile.load(layers)
    worn = repo_policy.armor['worn'].map { |piece| piece['item'] } + [repo_policy.armor['shield']]
    assert_equal working['gear_sets'][repo_policy.armor['revert_gear_set']].sort, worn.sort, 'the policy lists exactly the worn set'
    assert(repo_policy.armor['worn'].all? { |piece| piece['armor_skill'].nil? }, 'armor classes stay unset until APPRAISE confirms them')
  end
end
