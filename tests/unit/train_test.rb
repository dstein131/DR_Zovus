# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../support/lich_script'
require 'json'
require 'tmpdir'
require 'fileutils'

# Offline: Lich, T2 and the child scripts are stand-ins. Nothing connects to a game.
DATA_DIR = Dir.mktmpdir('zovos-train-test')
Minitest.after_run { FileUtils.remove_entry(DATA_DIR) }

class Script
  class << self
    attr_accessor :running, :known

    def current = @current ||= Struct.new(:vars).new([])
    def running?(name) = running.include?(name)
    def exists?(name) = known.include?(name)
  end
end

XMLData = Struct.new(:game, :name).new('DR', 'Testname')
UserVars = Struct.new(:zovos_train).new(nil)
DRSkill = Struct.new(:list).new([])
DRStats = Struct.new(:health).new(100)

class TrainTest < Minitest::Test
  SCRIPT_PATH = File.expand_path('../../scripts/custom/zovos-train.lic', __dir__)
  LOG_PATH = File.join(DATA_DIR, 'zovos-train-Testname.jsonl')
  Skill = Struct.new(:name, :rank, :percent, :exp)
  Settings = Struct.new(:training_list, :exp_timers, :health_threshold, keyword_init: true)
  FakeT2 = Struct.new(:shutdowns) do
    def shutdown = self.shutdowns += 1
  end
  WALK = 'zovos-train t2 max=20 attunement health rooms=10'
  HUNT = 'zovos-train t2 hunting-buddy t2'
  WEAPONS = ['Small Edged', 'Staves'].freeze

  def setup
    FileUtils.rm_f(LOG_PATH)
    @output = []
    @pauses = []
    @started = []
    @stopped = []
    @dying = []
    @tick = nil
    @start_result = true
    @bleeding = @stunned = @dead = false
    @settings = Settings.new(
      training_list: [
        { 'name' => 'Empathy walk', 'skill' => 'Empathy', 'start' => 25, 'scripts' => [WALK] },
        { 'name' => 'Weapons', 'skill' => WEAPONS.dup, 'start' => 32, 'scripts' => [HUNT] }
      ],
      exp_timers: { 'Empathy' => 600 }, health_threshold: 60
    )
    Script.running = []
    Script.known = %w[attunement hunting-buddy athletics]
    Script.current.vars.clear
    XMLData.game = 'DR'
    UserVars.zovos_train = nil
    DRStats.health = 100
    $T2 = FakeT2.new(0)
    $HUNTING_BUDDY = nil
    skills('Empathy' => [841, 7, 0], 'Small Edged' => [519, 93, 10], 'Staves' => [495, 14, 9], 'Athletics' => [614, 31, 1])
  end

  # --- stand-ins for Lich's global helpers -----------------------------------
  def respond(line) = @output << line
  def put(*) = flunk('zovos-train must not send game commands')
  def fput(*) = flunk('zovos-train must not send game commands')
  def dead? = @dead
  def stunned? = @stunned
  def bleeding? = @bleeding
  def before_dying(&block) = @dying << block
  def stop_script(name) = (@stopped << name; Script.running.delete(name))

  def get_settings(suffixes)
    @suffixes = suffixes
    @settings
  end

  def start_script(name, arguments)
    @started << [name, arguments]
    Script.running << name if @start_result
    @start_result
  end

  def pause(seconds = 1)
    @pauses << seconds
    @tick&.call
  end

  # --- helpers ---------------------------------------------------------------
  def skills(values) = DRSkill.list = values.map { |name, (rank, percent, exp)| Skill.new(name, rank, percent, exp) }
  def set(name, rank, percent, exp) = DRSkill.list.find { |skill| skill.name == name }.then { |s| s.rank, s.percent, s.exp = rank, percent, exp }
  def records
    return [] unless File.exist?(LOG_PATH)

    File.readlines(LOG_PATH).filter_map do |line|
      JSON.parse(line)
    rescue JSON::ParserError
      nil
    end
  end
  def output = @output.join("\n")

  # The started script exits on the given pause, after the block has changed the game state.
  def child_ends_after(pauses, name = 'attunement')
    count = 0
    @tick = lambda do
      count += 1
      next unless count == pauses

      yield if block_given?
      Script.running.delete(name)
    end
  end

  def run_script(arguments = nil)
    @tick ||= -> { Script.running.clear }
    Script.current.vars.replace(arguments ? [arguments] : [])
    eval(LichScript.source(SCRIPT_PATH), binding, SCRIPT_PATH, 1)
    @tick = nil
    records.last
  end

  def walk = run_script(WALK.delete_prefix('zovos-train '))

  # --- recording -------------------------------------------------------------

  def test_records_what_a_scheduled_block_taught
    child_ends_after(3) { set('Empathy', 841, 9, 3) }
    record = walk
    assert_equal [['attunement', %w[health rooms=10]]], @started
    assert_equal ['t2'], @suffixes
    assert_equal 'Empathy walk', record['label']
    assert_equal 'attunement health rooms=10', record['command']
    assert_equal %w[completed state_gain], record.values_at('result', 'progress')
    assert_equal 'script ended below the start threshold', record['stop_reason']
    assert_equal [['Empathy'], 25, 600, 20], record.values_at('targets', 'start_threshold', 'cooldown_s', 'max_minutes')
    assert_equal({ 'before' => [841, 7, 0], 'after' => [841, 9, 3], 'outcome' => 'state_gain', 'ranks' => 0.02, 'state' => 3 }, record['skills']['Empathy'])
    assert_kind_of Integer, record['duration_s']
    assert_match(/\A\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ\z/, record['started_utc'])
    assert_includes output, '[INFO] [zovos-train] Empathy walk: completed, state gain'
    assert_includes output, 'Empathy +0.02 ranks, 0->3/34'
    assert_equal 0, $T2.shutdowns
    assert_empty @stopped
  end

  def test_tells_a_rank_from_a_rising_state_from_earned_experience_from_nothing
    child_ends_after(1) { set('Empathy', 842, 1, 5) }
    assert_equal 'rank_gain', walk['progress']
    child_ends_after(1) { set('Empathy', 842, 3, 4) }
    earned = walk
    assert_equal 'earned_only', earned['progress'], 'the rank fraction rose while the learning state fell'
    assert_equal [0.02, -1], earned['skills']['Empathy'].values_at('ranks', 'state')
    child_ends_after(1) { set('Empathy', 842, 3, 25) }
    assert_equal 'start threshold reached', walk['stop_reason']
    child_ends_after(1)
    nothing = walk
    assert_equal 'none', nothing['progress']
    assert_equal 1, nothing['misses']
    assert_includes @output.last, '[WARN]'
  end

  def test_unobserved_skills_are_unknown_and_never_counted_as_no_progress
    DRSkill.list = []
    record = walk
    assert_equal 'unknown', record['progress']
    assert_equal({ 'before' => nil, 'after' => nil, 'outcome' => 'unknown' }, record['skills']['Empathy'])
    assert_nil UserVars.zovos_train
    assert_includes output, 'Empathy not observed'
  end

  def test_a_line_run_by_hand_records_every_changed_skill_and_is_never_backed_off
    4.times do
      child_ends_after(1, 'athletics')
      assert_equal 'none', run_script('t2 athletics skip_magic')['progress']
    end
    assert_equal 4, @started.size
    assert_nil UserVars.zovos_train
    child_ends_after(1, 'athletics') { set('Athletics', 614, 33, 4) }
    record = run_script('t2 athletics skip_magic')
    assert_equal ['athletics skip_magic', [], 'state_gain'], record.values_at('label', 'targets', 'progress')
    assert_equal ['Athletics'], record['skills'].keys
    assert_equal 'script ended', record['stop_reason']
  end

  # --- blocks that do not teach ----------------------------------------------

  def test_three_runs_without_progress_back_the_block_off_until_it_teaches_again
    3.times { walk }
    assert_equal 3, UserVars.zovos_train['Empathy walk']['misses']
    assert_includes output, 'Empathy walk has had 3 runs in a row with no measurable progress; skipping it for 30 minutes.'
    @pauses.clear
    skipped = walk
    assert_equal 3, @started.size, 'a backed-off block is not started'
    assert_equal %w[skipped_backoff unknown], skipped.values_at('result', 'progress')
    assert_match(/no progress in 3 runs; next try in 30 min/, skipped['stop_reason'])
    assert_empty @pauses, 'T2 applies this block\'s exp_timers cooldown, so there is nothing to wait for'

    UserVars.zovos_train['Empathy walk']['retry_after'] = Time.now.to_f - 1
    child_ends_after(1) { set('Empathy', 841, 7, 2) }
    assert_equal 'state_gain', walk['progress']
    assert_equal({}, UserVars.zovos_train, 'progress clears the count')
  end

  def test_a_backed_off_block_without_a_t2_cooldown_waits_instead_of_spinning
    3.times do
      child_ends_after(1, 'hunting-buddy')
      run_script(HUNT.delete_prefix('zovos-train '))
    end
    @pauses.clear
    record = run_script(HUNT.delete_prefix('zovos-train '))
    assert_equal 'skipped_backoff', record['result']
    assert_nil record['cooldown_s'], 'T2 has no cooldown for a block with a list of skills'
    assert_equal [60], @pauses
    assert_equal 3, @started.size
  end

  def test_a_script_that_cannot_start_counts_as_a_miss
    Script.known = []
    missing = walk
    assert_equal ['failed_to_start', 'no script named attunement'], missing.values_at('result', 'stop_reason')
    Script.known = %w[attunement]
    @start_result = false
    refused = walk
    assert_equal ['failed_to_start', 'attunement did not start'], refused.values_at('result', 'stop_reason')
    assert_equal 2, UserVars.zovos_train['Empathy walk']['misses']
    assert_empty @stopped
  end

  # --- safety ----------------------------------------------------------------

  def test_does_not_start_while_hurt_and_asks_t2_to_shut_down
    @bleeding = true
    DRStats.health = 55
    record = walk
    assert_empty @started
    assert_equal ['blocked_unsafe', 'unsafe: bleeding, health 55% is below 60%'], record.values_at('result', 'stop_reason')
    assert_equal 1, $T2.shutdowns
    assert_includes output, 'Asked T2 to shut down before it starts another block.'
    assert_nil UserVars.zovos_train, 'being hurt is not a training miss'

    @bleeding = false
    DRStats.health = 100
    @stunned = true
    $T2 = nil
    assert_equal 'unsafe: stunned', walk['stop_reason']
    assert_includes output, 'T2 is not running, so nothing else was stopped.'
  end

  def test_asks_t2_to_shut_down_when_the_block_ends_with_the_character_hurt
    child_ends_after(2) do
      set('Empathy', 841, 8, 2)
      @bleeding = true
    end
    record = walk
    assert_equal %w[completed state_gain], record.values_at('result', 'progress')
    assert_equal 'unsafe: bleeding', record['stop_reason']
    assert_equal 1, $T2.shutdowns
  end

  def test_does_not_start_beside_a_running_copy_or_a_running_go2
    Script.running = ['go2']
    @tick = -> {}
    record = walk
    assert_equal ['not_owned', 'go2 is already running'], record.values_at('result', 'stop_reason')
    Script.running = ['attunement']
    assert_equal 'attunement is already running', walk['stop_reason']
    assert_empty @started
    assert_empty @stopped, 'never stops a script it did not start'
    assert_nil UserVars.zovos_train
  end

  # --- time limits and stopping ----------------------------------------------

  def test_time_limit_stops_the_script_and_the_go2_it_started
    @tick = -> { Script.running << 'go2' unless Script.running.include?('go2') }
    record = run_script('t2 max=1 attunement health rooms=10')
    assert_equal %w[attunement go2], @stopped
    assert_equal ['timed_out', 'time limit of 1 min reached'], record.values_at('result', 'stop_reason')
    assert_equal 60, @pauses.sum, 'stops at the limit, not after it'
    assert_equal 'attunement health rooms=10', record['label'], 'a line that is not in the training_list names itself'
  end

  def test_time_limit_is_never_applied_to_a_hunt
    hunt = Struct.new(:hunt_stop_reason).new(:duration)
    child_ends_after(200, 'hunting-buddy') do
      set('Staves', 495, 30, 12)
      $HUNTING_BUDDY = hunt
    end
    record = run_script('t2 max=1 hunting-buddy t2')
    assert_includes output, 'max= is ignored for hunting-buddy'
    assert_empty @stopped
    assert_equal ['completed', 'hunt ended: duration', nil], record.values_at('result', 'stop_reason', 'max_minutes')
    @output.clear
    run_script('t2 max=0 attunement')
    assert_includes output, 'Usage: ;zovos-train'
    assert_equal 1, @started.size
  end

  def test_killing_it_stops_the_script_it_started_and_records_the_interruption
    count = 0
    @tick = lambda do
      count += 1
      next unless count == 3

      set('Empathy', 841, 8, 1)
      Script.running << 'go2'
      @dying.each(&:call)
      throw :killed
    end
    catch(:killed) { walk }
    record = records.last
    assert_equal %w[attunement go2], @stopped
    assert_equal ['interrupted', 'zovos-train was stopped', 'unknown'], record.values_at('result', 'stop_reason', 'progress')
    assert_equal [841, 8, 1], record['skills']['Empathy']['after']
    assert_nil UserVars.zovos_train, 'an interrupted block says nothing about whether it teaches'
  end

  def test_exit_hook_does_nothing_after_a_normal_end
    walk
    @dying.each(&:call)
    assert_equal 1, records.size
    assert_empty @stopped
  end

  # --- report, reset, preconditions ------------------------------------------

  def test_report_lists_recent_blocks_and_reset_clears_a_back_off
    3.times { walk }
    File.write(LOG_PATH, "not json\n", mode: 'a')
    @output.clear
    run_script('report 2')
    assert_includes output, 'Last 2 of 3 recorded blocks'
    assert_equal 2, @output.count { |line| line.match?(/\A\d{4}-.* Empathy walk: completed, none/) }
    assert_includes output, 'Backed off: Empathy walk until'
    assert_includes output, '1 unreadable lines were skipped.'
    run_script('reset Nothing')
    assert_includes output, 'No back-off is recorded for "Nothing". Recorded: Empathy walk'
    run_script('reset Empathy walk')
    assert_equal({}, UserVars.zovos_train)
    run_script('reset all')
    assert_equal 3, @started.size, 'report and reset start nothing'
  end

  def test_needs_arguments_and_a_dragonrealms_stream
    assert_nil run_script
    assert_includes output, 'Usage: ;zovos-train'
    run_script('t2')
    run_script('report')
    assert_includes output, 'No blocks recorded yet.'
    XMLData.game = 'GS4'
    run_script(WALK.delete_prefix('zovos-train '))
    assert_includes output, 'No active DragonRealms character stream.'
    assert_empty @started
    assert_empty records
  end
end
