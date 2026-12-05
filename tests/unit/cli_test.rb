# frozen_string_literal: true

require 'minitest/autorun'
require 'open3'
require 'rbconfig'
require 'tmpdir'
require 'json'
require 'fileutils'

# Runs the offline command-line tool against synthetic fixtures only.
class CliTest < Minitest::Test
  REPO = File.expand_path('../..', __dir__)
  TOOL = File.join(REPO, 'tools', 'training_audit.rb')
  FIXTURES = File.expand_path('../fixtures', __dir__)

  def fixture(name) = File.join(FIXTURES, name)

  def tool(*arguments)
    output, error, status = Open3.capture3(RbConfig.ruby, TOOL, *arguments)
    [output, error, status.success?]
  end

  def test_schedule_replays_the_repository_profile_and_can_use_measured_lengths
    profiles = %w[Zovos-setup.yaml Zovos-t2.yaml].flat_map { |name| ['--profile', File.join(REPO, 'profiles', name)] }
    output, _, ok = tool('schedule', *profiles, '--hours', '24')
    assert ok
    assert_includes output, '24 hours replayed offline'
    assert_includes output, 'Every block runs.'
    measured, = tool('schedule', *profiles, '--log', fixture('block_log_synthetic.jsonl'))
    refute_equal output, measured
    _, error, ok = tool('schedule')
    refute ok
    assert_includes error, 'schedule requires at least one --profile'
  end

  def test_blocks_summarizes_a_log
    output, _, ok = tool('blocks', '--log', fixture('block_log_synthetic.jsonl'))
    assert ok
    assert_includes output, '# Training block log'
    assert_includes output, '- Empathy walk: 3 runs in a row taught nothing'
    Dir.mktmpdir do |dir|
      config = File.join(dir, 'environment.json')
      File.write(config, { 'lichRoot' => 'wrong', 'lichDataDir' => dir, 'characterName' => 'Testname' }.to_json)
      FileUtils.cp(fixture('block_log_synthetic.jsonl'), File.join(dir, 'zovos-train-Testname.jsonl'))
      discovered, _, ok = tool('blocks', '--environment', config)
      assert ok
      assert_equal output, discovered
      File.write(config, '{}')
      _, error, ok = tool('blocks', '--environment', config)
      refute ok
      assert_includes error, 'Set lichDataDir'
    end
    _, error, ok = tool('blocks', '--log', fixture('no-such-file.jsonl'))
    refute ok
    assert_includes error, 'ERROR:'
  end

  def test_titles_reports_against_a_snapshot
    output, _, ok = tool('titles', '--snapshot', fixture('snapshot_after.yaml'))
    assert ok
    assert_includes output, '## Title progress'
    assert_includes output, '| **Lifeblade** | edged | | | | | **a skill requirement is not met** |'
    assert_includes output, '| | | Empathy | 500 | 241 | 259 | not met |'
    output, error, ok = tool('titles')
    assert ok, 'no snapshot is allowed: every rank is then unknown'
    assert_includes error, 'WARN: no snapshot supplied'
    assert_includes output, '**ranks unknown**'
  end

  def test_plan_and_report_take_a_policy
    arguments = ['--before', fixture('snapshot_before.yaml'), '--after', fixture('snapshot_after.yaml'),
                 '--profile', fixture('profile_synthetic.yaml'), '--policy', fixture('policy_synthetic.yaml')]
    plan, _, ok = tool('plan', *arguments)
    assert ok
    ['# Training plan', '## Skill classification', '## Training priorities', '## Armor policy', '## Title progress', '## Configuration findings'].each do |heading|
      assert_includes plan, heading
    end
    assert_includes plan, '- **ERROR** Town: crossing-training never exits'
    assert_includes plan, 'Chain Armor is learning: +0.0 ranks, learning state 3/34'
    report, _, ok = tool('report', *arguments)
    assert ok
    assert_includes report, '## Progression between snapshots'
    assert_includes report, '## Circle progress'
    assert_includes report, '| 43 | Empathy | 250 | 241.0 | 9.0 |'
    assert_includes report, '| Final pool | Contributing skill | Observed permanent rank change |'
    assert_includes report, '## Skill classification'
    _, error, ok = tool('plan', '--profile', fixture('profile_synthetic.yaml'))
    refute ok
    assert_includes error, 'plan requires --policy PATH'
    _, error, ok = tool('plan', '--policy', fixture('policy_synthetic.yaml'))
    refute ok
    assert_includes error, 'plan requires at least one --profile'
  end
end
