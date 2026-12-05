# frozen_string_literal: true

require 'minitest/autorun'
require 'tmpdir'
require_relative '../../tools/lib/training_audit'
require_relative '../../scripts/custom/zovos-block-record'

# Offline tests of the block-log summary, with a synthetic log.
class BlockLogTest < Minitest::Test
  FIXTURE = File.expand_path('../fixtures/block_log_synthetic.jsonl', __dir__)

  def log = @log ||= TrainingAudit::BlockLog.load(FIXTURE)
  def summary(label) = log.summaries.find { |s| s.label == label }

  def test_reads_good_lines_and_reports_bad_ones_by_line_number
    assert_equal 9, log.records.size
    assert_equal [[10, 'not JSON'], [11, 'unknown result "exploded"'], [12, 'not an object'], [13, 'no label']], log.rejected
    first = log.records.first
    assert_equal Time.utc(2026, 1, 1, 12), first.started_utc
    assert_equal [[841, 9, 3], 3], first.skills.first.to_h.values_at(:after, :peak)
    assert_equal 1, first.line
  end

  def test_loose_fields_become_unknown_instead_of_guesses
    loose = log.records.last
    assert_equal 'unknown', loose.progress
    assert_nil loose.duration, 'a duration that is not a number'
    assert_nil loose.started_utc
    assert_equal ['Warding'], loose.targets
    assert_equal ['Utility'], loose.skills.map(&:name), 'a skill entry that is not a mapping is dropped'
    assert_nil loose.skills.first.before, 'a before value that is not rank, percent, state'
    assert_nil loose.skills.first.ranks
    assert_empty loose.hands, 'a time that is not a number'
  end

  # The words stored in a record are ignored: older logs used other words, and
  # called a rank fraction that rose from the existing pool progress.
  def test_progress_is_worked_out_again_from_the_recorded_numbers
    assert_equal %w[learned learned drained none none learned unknown unknown unknown], log.records.map(&:progress)
    hunt = log.records[1]
    assert_equal({ 'Staves' => 'learned', 'Small Edged' => 'drained' }, hunt.judged.to_h { |skill| [skill.name, skill.outcome] })
    assert_equal 11, hunt.judged.first.rise, 'the highest state during the hunt, though it ended where it began'
    full = TrainingAudit::BlockLog.build({ 'label' => 'x', 'result' => 'completed', 'targets' => ['Small Edged'],
                                           'skills' => { 'Small Edged' => { 'before' => [519, 93, 33], 'after' => [520, 5, 33] } } }, 1)
    assert_equal 'full', full.progress
    refute full.miss?, 'a skill that started nearly full says nothing against the block'
    assert log.records[2].miss?, 'draining the pool is not teaching'
  end

  def test_summarizes_each_block_and_counts_an_interrupted_hunt_s_skills_but_not_its_outcome
    walk = summary('Empathy walk')
    assert_equal [4, 4, { 'learned' => 1, 'drained' => 1, 'none' => 2 }, 1160, 120, 3], walk.to_h.values_at(:runs, :ran, :by_progress, :seconds, :travel, :miss_streak)
    assert_equal [{ 'Empathy' => 0.03 }, { 'Empathy' => 3 }], [walk.ranks, walk.rises]
    hunt = summary('Weapons')
    assert_equal [2, 1, { 'learned' => 1 }, { 'completed' => 1, 'interrupted' => 1 }, 2100, 1200, 0],
                 hunt.to_h.values_at(:runs, :ran, :by_progress, :by_result, :seconds, :combat, :miss_streak)
    assert_equal [{ 'Staves' => 0.66, 'Small Edged' => 0.12 }, { 'Staves' => 14, 'Small Edged' => 0 }], [hunt.ranks, hunt.rises], 'Perception is not one of the hunt\'s skills'
    assert_equal ['Empathy walk'], log.ineffective.map(&:label)
    assert_equal 1, summary('Climb').miss_streak, 'a script that could not start counts'
    assert_equal 0, summary('Magic').miss_streak, 'giving way does not'
  end

  def test_reports_measured_lengths_idle_time_and_weapon_time
    assert_equal({ 'Empathy walk' => 4.8, 'Weapons' => 25.0 }, log.measured_minutes, 'finished runs only; the loose record has no length')
    assert_equal 300, log.between_blocks, '10 s and 290 s between blocks; longer pauses are breaks in play'
    assert_equal({ 'glaes flamberge' => 700, 'Damaris quarterstaff' => 300, 'empty' => 200 }, log.hands)
  end

  def test_markdown_report
    text = log.to_markdown
    assert_includes text, '9 block records; 4 unreadable lines.'
    assert_includes text, '| Empathy walk | 4 | 4 | 1 | 1 | 2 | 0 | 0 |  | 19.3 | 2.0 | 0.0 | 3 |'
    assert_includes text, '| Weapons | 2 | 1 | 1 | 0 | 0 | 0 | 0 | interrupted 1 | 35.0 | 4.0 | 20.0 | 0 |'
    assert_includes text, 'Recorded time: 54.3 minutes in blocks (6.0 walking with go2, 20.0 with combat-trainer running) and 5.0 minutes between blocks'
    assert_includes text, '- Empathy walk: 3 runs in a row taught nothing (`attunement health rooms=10`)'
    assert_includes text, '| Weapons | Staves | 0.66 | 1.13 | 14 |'
    assert_includes text, '| glaes flamberge | 11.7 | 58% |'
    assert_includes text, '| 2026-01-01T14:00:00Z | Weapons | interrupted | learned | zovos-train was stopped | 600 |'
    assert_includes text, '- line 11: unknown result "exploded"'
    assert_includes TrainingAudit::BlockLog.parse('').to_markdown, 'No blocks recorded.'
  end

  def test_maintenance_results_are_not_misses_or_normal_completions
    data = [
      { result: 'blocked_maintenance', stop_reason: 'Light Burden' },
      { result: 'maintenance_due', stop_reason: 'pouch full', duration_s: 900, combat_s: 600, travel_s: 200 },
      { result: 'manual_stop', stop_reason: 'operator requested' },
      { result: 'failed_to_start', stop_reason: 'child missing' },
      { result: 'maintenance_session', label: 'Loot', maintenance_s: 90, duration_s: 90 }
    ]
    report = TrainingAudit::BlockLog.parse(data.map { |d| { label: 'Weapons' }.merge(d).to_json }.join("\n"))
    assert_empty report.rejected
    assert_equal [false, false], report.records.first(2).map(&:miss?)
    assert_includes report.to_markdown, 'Weapons: 0/4 (0.0%)'
    assert_includes report.to_markdown, 'Measured maintenance: 1.5 minutes'
    assert_includes report.to_markdown, 'runtime failure/timeout: child missing (1x)'
    assert_includes report.to_markdown, 'operator requested: operator requested (1x)'
  end

  def test_goals_use_latest_identified_observation_not_a_partial_log_for_pool_membership
    dir = File.dirname(FIXTURE)
    snap = TrainingAudit::Snapshot.load(File.join(dir, 'snapshot_after.yaml'))
    options = { snapshot: snap, policy: TrainingAudit::Policy.load(File.join(dir, 'policy_synthetic.yaml')),
                tdp: TrainingAudit::TdpModel.load(File.expand_path('../../tools/data/tdp-assumptions.yaml', __dir__)),
                trainers: TrainingAudit::TrainerMap.load(File.expand_path('../../tools/data/skill-trainers.yaml', __dir__)) }
    # Use a late sample crossing a whole rank, with an earlier sample last in file.
    row = { label: 'Walk', character: 'Testname', result: 'completed', duration_s: 60 }
    sample = ->(time, percent) { row.merge(started_utc: time, skills: { 'Empathy' => { after: [248, percent, 2] } }).to_json }
    two = TrainingAudit::BlockLog.parse([sample.call('2026-01-01T12:02:00Z', 90), sample.call('2026-01-01T12:00:00Z', 8)].join("\n"))
    text = two.goals_markdown(**options)
    assert_includes text, '| 43 | Empathy | 248.9 | 2026-01-01T12:03:00Z | 1.1 |'
    assert_includes text, 'Contributors unknown'
    assert_raises(TrainingAudit::Error) { log.goals_markdown(**options) } # fixture also has an unidentified entry
  end

  def test_shared_writer_preserves_newest_complete_lines_when_compacting
    Dir.mktmpdir do |dir|
      path = File.join(dir, 'synthetic.jsonl')
      File.open(path, 'w') { |f| 502.times { |i| f.puts({ id: i, payload: 'x' * 2048 }.to_json) } }
      ZovosBlockRecord.append(path, { id: 502, result: 'maintenance_session' })
      ids = File.readlines(path).map { |line| JSON.parse(line).fetch('id') }
      assert_equal (3..502).to_a, ids
    end
  end

  def test_rates_exclude_unobserved_time_and_unknown_duration_without_discarding_known_rank_gains
    row = { label: 'Probe', result: 'completed', skills: { 'Warding' => { before: [1, 20, 2], after: [1, 30, 4] } } }
    rows = [row.merge(duration_s: 60, engaged_s: 5), row, row.merge(duration_s: 600, skills: {})]
    report = TrainingAudit::BlockLog.parse(rows.map(&:to_json).join("\n")).to_markdown
    assert_includes report, '| Probe | Warding | 0.2 | 6.0 | 4 | 2.0 |'
    assert_includes report, 'Sampled active engagement: 0.1 minutes'
    assert_includes log.to_markdown, 'Sampled active engagement: unknown'
  end
end
