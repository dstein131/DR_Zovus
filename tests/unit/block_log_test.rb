# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../../tools/lib/training_audit'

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
    assert_equal [241, 9, 3], first.skills.first.after
    assert_equal 1, first.line
  end

  def test_loose_fields_become_unknown_instead_of_guesses
    loose = log.records.last
    assert_equal 'unknown', loose.progress, 'an unrecognised progress value'
    assert_nil loose.duration, 'a duration that is not a number'
    assert_nil loose.started_utc
    assert_equal ['Warding'], loose.targets
    assert_equal ['Utility'], loose.skills.map(&:name), 'a skill entry that is not a mapping is dropped'
    assert_nil loose.skills.first.before, 'a before value that is not rank, percent, state'
    assert_nil loose.skills.first.ranks
  end

  def test_summary_separates_rank_state_earned_and_no_progress
    walk = summary('Empathy walk')
    assert_equal [5, 3], [walk.runs, walk.ran]
    assert_equal({ 'state_gain' => 1, 'none' => 2 }, walk.by_progress)
    assert_equal({ 'completed' => 3, 'failed_to_start' => 1, 'skipped_backoff' => 1 }, walk.by_result)
    assert_equal 870, walk.seconds, 'only blocks that ran count toward time'
    assert_equal({ 'Empathy' => 0.02 }, walk.ranks)
    assert_equal({ 'Empathy' => 3 }, walk.states, 'falling states are not netted against rising ones')

    hunt = summary('Weapons')
    assert_equal({ 'rank_gain' => 1 }, hunt.by_progress)
    assert_equal({ 'Small Edged' => 0.12, 'Staves' => 0.06 }, hunt.ranks, 'only the block\'s own skills are credited to it')
    assert_equal({ 'earned_only' => 1 }, summary('Athletics').by_progress, 'earned experience without a rising state is not a failure')
  end

  def test_miss_streak_counts_trailing_misses_and_passes_over_skips
    assert_equal 3, summary('Empathy walk').miss_streak, 'two runs with no progress, then a failure to start; the skip is passed over'
    assert_equal 0, summary('Weapons').miss_streak, 'an interrupted block says nothing either way'
    assert_equal 0, summary('Athletics').miss_streak
    assert_equal ['Empathy walk'], log.ineffective.map(&:label)
    assert_empty log.ineffective(4)
  end

  def test_a_later_gain_ends_the_streak
    lines = File.readlines(FIXTURE).first(3) + [File.readlines(FIXTURE).first]
    streak = TrainingAudit::BlockLog.parse(lines.join).summaries.first.miss_streak
    assert_equal 0, streak
  end

  def test_markdown_names_the_block_that_is_not_teaching
    text = log.to_markdown
    assert_includes text, '9 block records; 4 unreadable lines.'
    assert_includes text, 'nothing is estimated from elapsed time'
    assert_includes text, '| Empathy walk | 5 | 3 | 0 | 1 | 0 | 2 | 0 | failed_to_start 1, skipped_backoff 1 | 14.5 | 3 |'
    assert_includes text, '- Empathy walk: 3 runs in a row with no measurable progress (`attunement health rooms=10`)'
    assert_includes text, '| Weapons | Small Edged | 0.12 | 4 |'
    assert_includes text, '| 2026-01-01T14:20:00Z | Athletics | timed_out | rank fraction rose, learning state did not | time limit of 20 min reached | 1200 |'
    assert_includes text, '- line 10: not JSON'
  end

  def test_empty_log_says_so
    empty = TrainingAudit::BlockLog.parse("\n\n")
    assert_empty empty.summaries
    assert_includes empty.to_markdown, 'No blocks recorded.'
  end
end
