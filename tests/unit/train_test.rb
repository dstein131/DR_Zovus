# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../support/lich_script'
require 'json'
require 'tmpdir'
require 'fileutils'

# Offline: Lich, T2 and the child scripts are stand-ins. Nothing connects to a game.
DATA_DIR = Dir.mktmpdir('zovos-train-test')
SCRIPT_DIR = File.expand_path('../../scripts', __dir__)
Minitest.after_run { FileUtils.remove_entry(DATA_DIR) }

class Script
  class << self
    attr_accessor :running, :known

    def current = @current ||= Struct.new(:vars).new([])
    def running?(name) = running.include?(name)
    def exists?(name) = known.include?(name)
  end
end

XMLData = Struct.new(:game, :name, :injuries).new('DR', 'Testname', {})
UserVars = Struct.new(:zovos_train, :t2_timers, :zovos_recovery_pending).new
DRSkill = Struct.new(:list).new([])
DRStats = Struct.new(:health).new(100)
DRC = Struct.new(:right_hand).new(nil)
DRRoom = Struct.new(:npcs).new([])
Room = Struct.new(:current).new(Struct.new(:id).new(851))
$ENC_MAP = { 'None' => 0, 'Light Burden' => 1, 'Somewhat Burdened' => 2 }.freeze

class Flags
  class << self
    def add(key, pattern)
      (@patterns ||= {})[key] = pattern
      (@flags ||= {})[key] = false
    end
    def receive(line)
      @patterns.each { |key, pattern| @flags[key] = true if pattern.match?(line) }
    end
    def [](key) = @flags[key]
    def []=(key, value)
      @flags[key] = value
    end
    def delete(key)
      @patterns.delete(key)
      @flags.delete(key)
    end
  end
end

module Lich
  module DragonRealms
    Creature = Struct.new(:roster) { def in_room(*) = roster }.new([])
  end

  class Util
    class << self
      attr_accessor :burdens

      def capture_command(command, _pattern, **)
        raise "Unexpected command: #{command}" unless command == 'encumbrance'

        burden = burdens.shift
        Struct.new(:complete?, :lines).new(!burden.nil?, ["Encumbrance : #{burden}"])
      end
    end
  end
end

def DRC.strip_xml(lines) = lines

class TrainTest < Minitest::Test
  SCRIPT_PATH = File.expand_path('../../scripts/custom/zovos-train.lic', __dir__)
  LOG_PATH = File.join(DATA_DIR, 'zovos-train-Testname.jsonl')
  Skill = Struct.new(:name, :rank, :percent, :exp)
  RoomCreature = Struct.new(:name, :crtr_flags?, :ever_hostile?)
  Settings = Struct.new(:training_list, :exp_timers, :health_threshold, :hunting_info, :stop_on_high_threshold,
                        :loot_maintenance, :safe_room, :scuttler_trial_verified, keyword_init: true)
  FakeT2 = Struct.new(:shutdowns) do
    def shutdown = self.shutdowns += 1
  end
  WALK = 'zovos-train t2 max=20 attunement health rooms=10'
  CLIMB = 'zovos-train t2 max=20 fair athletics skip_magic'
  MAGIC = 'zovos-train t2 fair max=20 also=Augmentation,Utility magic-training 15'
  HUNT = 'zovos-train t2 restart=Empathy hunting-buddy t2'
  SCUTTLER_HUNT = 'zovos-train t2 hunting-buddy def'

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
    @roundtime = 0
    @scuttler_settings = nil
    @settings = Settings.new(
      training_list: [
        { 'name' => 'Empathy walk', 'skill' => 'Empathy', 'start' => 25, 'scripts' => [WALK] },
        { 'name' => 'Climb', 'skill' => 'Athletics', 'start' => 20, 'scripts' => [CLIMB] },
        { 'name' => 'Magic', 'skill' => 'Warding', 'start' => 20, 'scripts' => [MAGIC] },
        { 'name' => 'Weapons', 'skill' => 'Staves', 'start' => 35, 'scripts' => [HUNT] }
      ],
      exp_timers: { 'Empathy' => 600, 'Athletics' => 3600, 'Warding' => 3600 }, health_threshold: 60,
      hunting_info: [{ :zone => 'somewhere', 'stop_on' => ['Small Edged', 'Staves'] }]
    )
    Script.running = []
    Script.known = %w[attunement hunting-buddy athletics magic-training]
    Script.current.vars.clear
    XMLData.game = 'DR'
    XMLData.injuries = { 'leftArm' => { 'wound' => 0, 'scar' => 0 } }
    UserVars.zovos_recovery_pending = nil
    UserVars.zovos_train = nil
    UserVars.t2_timers = {}
    DRStats.health = 100
    DRC.right_hand = nil
    Room.current.id = 851
    DRRoom.npcs = []
    Lich::DragonRealms::Creature.roster = []
    $T2 = FakeT2.new(0)
    $HUNTING_BUDDY = nil
    skills('Empathy' => [841, 7, 0], 'Small Edged' => [519, 93, 10], 'Staves' => [495, 14, 9], 'Athletics' => [614, 31, 1],
           'Warding' => [579, 0, 0], 'Augmentation' => [592, 0, 0], 'Utility' => [572, 0, 0])
  end

  # --- stand-ins for Lich's global helpers -----------------------------------
  def respond(line) = @output << line
  def put(*) = flunk('zovos-train must not send game commands')
  def fput(*) = flunk('zovos-train must not send game commands')
  def dead? = @dead
  def stunned? = @stunned
  def bleeding? = @bleeding
  def standing? = true
  def checkrt = @roundtime
  def checkhidden = false
  def checkinvisible = false
  def before_dying(&block) = @dying << block
  def stop_script(name) = (@stopped << name; Script.running.delete(name))

  def get_settings(suffixes)
    @suffixes = suffixes
    suffixes == ['def'] ? @scuttler_settings : @settings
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

  def run_line(line) = run_script(line.delete_prefix('zovos-train '))
  def walk = run_line(WALK)

  def enable_loot_guard(*burdens)
    Lich::Util.burdens = burdens
    @settings.safe_room = 851
    @settings.loot_maintenance = { 'enabled' => true, 'pause_at_encumbrance' => 1, 'box_thresholds' => [10, 15, 20] }
  end

  def test_hunt_starts_unburdened_but_returns_to_manual_maintenance_at_light_burden
    enable_loot_guard('None', 'Light Burden')
    child_ends_after(1, 'hunting-buddy')
    record = run_line(HUNT)
    assert_equal [['hunting-buddy', ['t2']]], @started
    assert_equal 'maintenance_due', record['result']
    assert_equal({ 'before' => ['None', nil], 'after' => ['Light Burden', nil] }, record['loot'])
    assert_equal 1, $T2.shutdowns
  end

  def test_unverified_scuttler_hunt_stops_t2_without_inspection_travel_or_fallback
    enable_loot_guard('None')
    @scuttler_settings = Settings.new(health_threshold: 75, scuttler_trial_verified: false)

    record = run_line(SCUTTLER_HUNT)
    assert_equal 'blocked_unsafe', record['result']
    assert_includes record['stop_reason'], 'combat setup are not verified'
    assert_empty @started
    assert_equal ['None'], Lich::Util.burdens
    assert_equal 1, $T2.shutdowns
  end

  def test_verified_scuttler_hunt_uses_defense_targets_and_keeps_the_loot_guard
    enable_loot_guard('None', 'Light Burden')
    @settings.training_list << { 'name' => 'Scuttlers', 'skill' => 'Staves', 'start' => 35, 'scripts' => [SCUTTLER_HUNT] }
    defenses = ['Parry Ability', 'Shield Usage', 'Evasion']
    @scuttler_settings = Settings.new(health_threshold: 75, safe_room: 851, scuttler_trial_verified: true,
                                       hunting_info: [{ :zone => 'crauyarin_scuttler', 'stop_on' => defenses }])
    child_ends_after(1, 'hunting-buddy')

    record = run_line(SCUTTLER_HUNT)
    assert_equal [['hunting-buddy', ['def']]], @started
    assert_equal defenses, record['targets']
    assert_equal 'maintenance_due', record['result']
    assert_equal({ 'before' => ['None', nil], 'after' => ['Light Burden', nil] }, record['loot'])
    assert_equal 1, $T2.shutdowns
  end

  def test_records_confirmed_operator_request_only_for_current_hunt
    child_ends_after(1, 'hunting-buddy') { $zovos_operator_stopped_hunt = $HUNTING_BUDDY = Object.new }
    assert_equal 'manual_stop', run_line(HUNT)['result']
    child_ends_after(1, 'hunting-buddy') { $HUNTING_BUDDY = Object.new }
    assert_equal 'completed', run_line(HUNT)['result']
  end

  def test_depleted_collect_site_ends_only_the_current_block_without_relocating
    Script.known << 'outdoorsmanship'
    @tick = -> { Flags['zovos-collect-depleted'] = true }
    record = run_script('t2 max=15 outdoorsmanship 10 skip_magic room=851')
    assert_equal 'interrupted', record['result']
    assert_match(/site depleted/, record['stop_reason'])
    assert_equal ['outdoorsmanship'], @stopped
    assert_equal 0, $T2.shutdowns
  end

  def test_hunt_guard_prevents_travel_when_starting_burdened_or_the_reply_is_missing
    [[['Light Burden'], 'Light Burden'], [[], 'response incomplete']].each do |burdens, reason|
      setup
      enable_loot_guard(*burdens)
      record = run_line(HUNT)
      assert_equal 'blocked_maintenance', record['result']
      assert_includes record['stop_reason'], reason
      assert_empty @started
      assert_equal 1, $T2.shutdowns
    end
  end

  def test_fallback_hunt_shuts_down_t2_when_the_running_lich_lacks_capture
    enable_loot_guard('None')
    capture = Lich::Util.method(:capture_command)
    Lich::Util.singleton_class.undef_method(:capture_command)

    record = run_line(HUNT)
    assert_equal 'blocked_maintenance', record['result']
    assert_includes record['stop_reason'], 'Fully restart Lich and Genie'
    assert_empty @started
    assert_equal ['None'], Lich::Util.burdens
    assert_equal 1, $T2.shutdowns
  ensure
    Lich::Util.define_singleton_method(:capture_command, capture)
  end

  def test_hunt_guard_reports_creatures_and_roundtime_without_inspecting_or_hunting
    enable_loot_guard('None')
    DRRoom.npcs = ['thrall']
    @roundtime = 2.5

    record = run_line(HUNT)
    assert_equal 'blocked_maintenance', record['result']
    assert_includes record['stop_reason'], 'Lich detects creatures or other NPCs'
    assert_includes record['stop_reason'], 'still in roundtime'
    assert_equal ['None'], Lich::Util.burdens
    assert_empty @started
    assert_equal 1, $T2.shutdowns
  end

  def test_hunt_guard_reports_unknown_room_state_and_leaves_the_loot_uninspected
    enable_loot_guard('None')
    Room.current.id = nil
    DRRoom.npcs = nil

    record = run_line(HUNT)
    assert_equal 'blocked_maintenance', record['result']
    assert_includes record['stop_reason'], 'current room is not mapped'
    assert_includes record['stop_reason'], 'room creature list is unconfirmed'
    assert_equal ['None'], Lich::Util.burdens
    assert_empty @started
  end

  def test_hunt_checks_proceed_in_the_safe_room_with_the_verified_shadow_servant
    enable_loot_guard('None', 'None')
    DRRoom.npcs = ['Servant']
    Lich::DragonRealms::Creature.roster = [RoomCreature.new('a morose Shadow Servant', true, false)]
    child_ends_after(1, 'hunting-buddy')

    record = run_line(HUNT)
    assert_equal [['hunting-buddy', ['t2']]], @started
    assert_equal 'completed', record['result']
    assert_equal({ 'before' => ['None', nil], 'after' => ['None', nil] }, record['loot'])
    assert_equal 0, $T2.shutdowns
  end

  def test_hunt_checks_still_block_when_the_servant_is_not_the_only_verified_safe_room_npc
    servant = RoomCreature.new('a morose Shadow Servant', true, false)
    [
      [852, ['Servant'], [servant]],
      [851, ['Servant'], []],
      [851, ['Servant'], [RoomCreature.new('a house servant', true, false)]],
      [851, ['Servant'], [RoomCreature.new('a morose Shadow Servant', false, false)]],
      [851, ['Servant'], [RoomCreature.new('a morose Shadow Servant', true, true)]],
      [851, ['Servant', 'goblin'], [servant]]
    ].each do |room, nouns, creatures|
      setup
      enable_loot_guard('None')
      Room.current.id = room
      DRRoom.npcs = nouns
      Lich::DragonRealms::Creature.roster = creatures

      record = run_line(HUNT)
      assert_equal 'blocked_maintenance', record['result']
      assert_includes record['stop_reason'], 'Lich detects creatures or other NPCs'
      assert_equal ['None'], Lich::Util.burdens
      assert_empty @started
      assert_equal 1, $T2.shutdowns
    end
  end

  def test_hunt_guard_reports_a_wrong_return_room_without_inspecting_again
    enable_loot_guard('None', 'None')
    child_ends_after(1, 'hunting-buddy') { Room.current.id = 5713 }

    record = run_line(HUNT)
    assert_equal 'maintenance_due', record['result']
    assert_includes record['stop_reason'], 'not back in safe room 851 (current room 5713)'
    assert_equal({ 'before' => ['None', nil], 'after' => nil }, record['loot'])
    assert_equal ['None'], Lich::Util.burdens
    assert_equal 1, $T2.shutdowns
  end

  def test_full_pouch_requests_orderly_hunt_stop_without_killing_the_trainer
    enable_loot_guard('None', 'None')
    hunt = Struct.new(:stop_count, :hunt_stop_reason) { def stop_hunting = self.stop_count += 1 }.new(0, :manual_stop)
    child_ends_after(3, 'hunting-buddy')
    original_tick = @tick
    @tick = lambda do
      $HUNTING_BUDDY = hunt
      Flags.receive("You've already got a wealth of gems in there!  You'd better tie it up before putting more gems inside.")
      original_tick.call
    end
    record = run_line(HUNT)
    assert_equal 'maintenance_due', record['result']
    assert_equal 1, hunt.stop_count
    assert_equal 1, $T2.shutdowns
    assert_empty @stopped
  end

  def test_upstream_encumbrance_stop_is_not_treated_as_a_normal_return
    enable_loot_guard('None', 'None')
    child_ends_after(1, 'hunting-buddy') { $HUNTING_BUDDY = Struct.new(:hunt_stop_reason).new(:encumbrance) }
    record = run_line(HUNT)
    assert_equal 'maintenance_due', record['result']
    assert_includes record['stop_reason'], 'hunting-buddy stopped for encumbrance'
    assert_equal 1, $T2.shutdowns
  end

  # --- recording -------------------------------------------------------------

  def test_records_what_a_scheduled_block_taught
    child_ends_after(3) { set('Empathy', 841, 9, 3) }
    record = walk
    assert_equal [['attunement', %w[health rooms=10]]], @started
    assert_equal ['t2'], @suffixes
    assert_equal ['Empathy walk', 'attunement health rooms=10', 2], record.values_at('label', 'command', 'v')
    assert_equal %w[completed learned], record.values_at('result', 'progress')
    assert_equal 'script ended below the start threshold', record['stop_reason']
    assert_equal [['Empathy'], 25, 600, 20], record.values_at('targets', 'start_threshold', 'cooldown_s', 'max_minutes')
    assert_equal({ 'before' => [841, 7, 0], 'after' => [841, 9, 3], 'peak' => 3, 'ranks' => 0.02 }, record['skills']['Empathy'])
    assert_equal [[100, 100], 0, 0, {}], record.values_at('health', 'travel_s', 'combat_s', 'hands')
    assert_kind_of Integer, record['duration_s']
    assert_match(/\A\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ\z/, record['started_utc'])
    assert_includes output, '[INFO] [zovos-train] Empathy walk: completed, learned'
    assert_includes output, 'Empathy +0.02 ranks, 0->3/34'
    assert_equal 0, $T2.shutdowns
    assert_empty @stopped
    assert_equal [2, 1, 1], @pauses, 'T2 applies this block\'s cooldown, so a short run needs no wait'
  end

  def test_only_a_rising_learning_state_counts_as_teaching
    child_ends_after(1) { set('Empathy', 842, 1, 5) }
    assert_equal 'learned', walk['progress']
    child_ends_after(1) { set('Empathy', 842, 3, 4) }
    drained = walk
    assert_equal 'drained', drained['progress'], 'the rank fraction rose from the pool while the learning state fell'
    assert_equal 1, drained['misses']
    assert_includes @output.last, '[WARN]'
    child_ends_after(1)
    assert_equal ['none', 2], walk.values_at('progress', 'misses')
    set('Empathy', 842, 3, 33)
    child_ends_after(1)
    full = walk
    assert_equal ['full', 2], full.values_at('progress', 'misses'), 'a skill that starts nearly full cannot show whether the block teaches'
    assert_equal 'start threshold reached', full['stop_reason']
  end

  def test_a_state_that_rose_and_drained_again_within_the_block_still_counts
    count = 0
    @tick = lambda do
      count += 1
      set('Empathy', 841, 7, 6) if count == 2
      set('Empathy', 841, 7, 0) if count == 5
      Script.running.delete('attunement') if count == 6
    end
    record = walk
    assert_equal 'learned', record['progress']
    assert_equal [[841, 7, 0], [841, 7, 0], 6], record['skills']['Empathy'].values_at('before', 'after', 'peak')
    assert_includes output, 'Empathy +0.00 ranks, 0->0/34 (peak 6)'
  end

  def test_also_adds_skills_that_count_as_progress
    child_ends_after(1, 'magic-training') { set('Utility', 572, 1, 4) }
    record = run_line(MAGIC)
    assert_equal [['magic-training', ['15']]], @started
    assert_equal ['Magic', %w[Warding Augmentation Utility], 'learned', 20], record.values_at('label', 'targets', 'progress', 'max_minutes')
    assert_equal 'script ended below the start threshold', record['stop_reason'], 'the start threshold is still the block\'s own skill'
  end

  def test_a_hunt_is_judged_by_its_stop_on_skills_and_times_travel_combat_and_the_weapon_in_hand
    hunt = Struct.new(:hunt_stop_reason).new(:duration)
    DRC.right_hand = 'glaes flamberge'
    count = 0
    @tick = lambda do
      count += 1
      Script.running << 'go2' if count == 1
      Script.running.replace(%w[hunting-buddy combat-trainer]) if count == 6
      if count == 6
        Lich::DragonRealms::Creature.roster = [Struct.new(:enriched_at, :target).new(Time.now, 'you')]
      elsif count == 12
        Lich::DragonRealms::Creature.in_room.first.enriched_at = Time.now - 30
      end
      DRC.right_hand = nil if count == 12
      next unless count == 20

      set('Small Edged', 519, 95, 12)
      $HUNTING_BUDDY = hunt
      Script.running.clear
    end
    record = run_line(HUNT)
    assert_equal ['Weapons', ['Staves', 'Small Edged'], 'learned', 'hunt ended: duration'], record.values_at('label', 'targets', 'progress', 'stop_reason')
    assert_equal [5, 15, { 'glaes flamberge' => 5, 'empty' => 10 }], record.values_at('travel_s', 'combat_s', 'hands')
    assert_equal 5, record['engaged_s'], 'only fresh ASSESS samples count; script uptime is not engagement'
    assert_nil record['cooldown_s']
    assert_kind_of Time, UserVars.t2_timers['Empathy'], 'restart= restarts the named T2 cooldown'
    assert_equal 60, @pauses.last, 'a block without a cooldown takes at least a minute, so T2 cannot spin on it'
    assert_empty @stopped
  end

  def test_unobserved_skills_are_unknown_and_never_counted_as_no_progress
    DRSkill.list = []
    record = walk
    assert_equal 'unknown', record['progress']
    assert_equal({ 'before' => nil, 'after' => nil }, record['skills']['Empathy'])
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
    assert_equal ['athletics skip_magic', [], 'learned'], record.values_at('label', 'targets', 'progress')
    assert_equal ['Athletics'], record['skills'].keys
    assert_equal 'script ended', record['stop_reason']
  end

  # --- taking turns ----------------------------------------------------------

  def test_a_fair_block_gives_way_to_a_lower_block_that_is_due_and_has_waited_longer
    now = Time.now
    UserVars.t2_timers = { 'Athletics' => now - 4000, 'Warding' => now - 8000 }
    record = run_line(CLIMB)
    assert_equal ['yielded', 'Magic is due and has waited longer', 'unknown'], record.values_at('result', 'stop_reason', 'progress')
    assert_empty @started
    assert_empty @pauses, 'T2 restarts this block\'s cooldown, so there is nothing to wait for'
    assert_nil UserVars.zovos_train, 'giving way is not a miss'
    assert_includes @output.last, '[INFO]'

    UserVars.t2_timers = { 'Athletics' => now - 4000 }
    assert_equal 'yielded', run_line(CLIMB)['result'], 'a block that has never run has waited longest'
  end

  def test_a_fair_block_runs_when_nothing_lower_has_a_better_claim
    now = Time.now
    cases = {
      'the lower block ran more recently' => -> { UserVars.t2_timers = { 'Athletics' => now - 4000, 'Warding' => now - 3700 } },
      'the lower block is still cooling down' => -> { UserVars.t2_timers = { 'Athletics' => now - 100, 'Warding' => now - 200 } },
      'the lower block is still learning' => -> { UserVars.t2_timers = { 'Athletics' => now - 4000 }; set('Warding', 579, 0, 20) },
      'this block has never run' => -> { UserVars.t2_timers = { 'Warding' => now - 8000 } },
      'the lower block is backed off' => lambda do
        UserVars.t2_timers = { 'Athletics' => now - 4000 }
        UserVars.zovos_train = { 'Magic' => { 'misses' => 3, 'retry_after' => Time.now.to_f + 600 } }
      end
    }
    cases.each do |why, arrange|
      set('Warding', 579, 0, 0)
      UserVars.zovos_train = nil
      arrange.call
      child_ends_after(1, 'athletics') { set('Athletics', 614, 31, DRSkill.list.find { |s| s.name == 'Athletics' }.exp + 1) }
      assert_equal 'completed', run_line(CLIMB)['result'], why
    end
    UserVars.t2_timers = { 'Empathy' => now - 4000 }
    child_ends_after(1) { set('Empathy', 841, 7, 2) }
    assert_equal 'completed', walk['result'], 'a block without `fair` never gives way'
  end

  # --- blocks that do not teach ----------------------------------------------

  def test_three_runs_without_progress_back_the_block_off_until_it_teaches_again
    3.times { walk }
    assert_equal 3, UserVars.zovos_train['Empathy walk']['misses']
    assert_includes output, 'Empathy walk has had 3 runs in a row that taught nothing; skipping it for 30 minutes.'
    @pauses.clear
    skipped = walk
    assert_equal 3, @started.size, 'a backed-off block is not started'
    assert_equal %w[skipped_backoff unknown], skipped.values_at('result', 'progress')
    assert_match(/taught nothing in 3 runs; next try in 30 min/, skipped['stop_reason'])
    assert_empty @pauses, 'T2 applies this block\'s exp_timers cooldown, so there is nothing to wait for'

    UserVars.zovos_train['Empathy walk']['retry_after'] = Time.now.to_f - 1
    child_ends_after(1) { set('Empathy', 841, 7, 2) }
    assert_equal 'learned', walk['progress']
    assert_equal({}, UserVars.zovos_train, 'progress clears the count')
  end

  def test_a_backed_off_block_without_a_t2_cooldown_waits_instead_of_spinning
    3.times do
      child_ends_after(1, 'hunting-buddy')
      run_line(HUNT)
    end
    @pauses.clear
    record = run_line(HUNT)
    assert_equal 'skipped_backoff', record['result']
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

  def test_fallback_does_not_start_a_hunt_that_would_immediately_skip
    @settings.stop_on_high_threshold = 32
    set('Small Edged', 519, 93, 32)
    set('Staves', 495, 14, 33)

    record = run_line(HUNT)
    assert_equal 'skipped_full', record['result']
    assert_empty @started
    assert_equal [60], @pauses
  end

  # --- safety ----------------------------------------------------------------

  def test_unresolved_single_cast_blocks_scheduler_and_no_script_owns_recovery
    UserVars.zovos_recovery_pending = true
    assert_includes walk['stop_reason'], 'previous self-healing trial unresolved'
    UserVars.zovos_recovery_pending = nil
    XMLData.injuries = {}
    assert_includes walk['stop_reason'], 'wound state not observed'
    XMLData.injuries = { 'leftArm' => { 'wound' => 1 } }
    assert_includes walk['stop_reason'], 'wounded'
    assert_includes output, 'use ;zovos-recover check'
    assert_empty @started
  end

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
      DRStats.health = 70
    end
    record = walk
    assert_equal %w[completed learned], record.values_at('result', 'progress')
    assert_equal ['unsafe: bleeding', [100, 70]], record.values_at('stop_reason', 'health')
    assert_equal 1, $T2.shutdowns
  end

  def test_stops_a_town_trainer_in_place_when_an_unsafe_condition_appears_mid_block
    @tick = lambda do
      Script.running << 'go2'
      @stunned = true
    end
    record = walk
    assert_equal ['interrupted', 'unsafe: stunned'], record.values_at('result', 'stop_reason')
    assert_equal %w[attunement go2], @stopped
    assert_equal 1, $T2.shutdowns
    assert_nil UserVars.zovos_train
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
    assert_equal 60, record['travel_s'], 'go2 was running at each of the twelve five-second samples'
    assert_equal 'attunement health rooms=10', record['label'], 'a line that is not in the training_list names itself'
  end

  def test_time_limit_is_never_applied_to_a_hunt
    child_ends_after(200, 'hunting-buddy') { set('Staves', 495, 30, 12) }
    record = run_script('t2 max=1 hunting-buddy t2')
    assert_includes output, 'max= is ignored for hunting-buddy'
    assert_empty @stopped
    assert_equal ['completed', nil, ['Small Edged', 'Staves']], record.values_at('result', 'max_minutes', 'targets')
    @output.clear
    run_script('t2 max=0 attunement')
    run_script('t2 max=soon attunement')
    assert_equal 2, @output.grep(/Usage: ;zovos-train/).size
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

  def test_report_lists_recent_blocks_including_older_records_and_reset_clears_a_back_off
    old = { 'v' => 1, 'label' => 'Old block', 'result' => 'completed', 'progress' => 'state_gain', 'started_utc' => '2026-01-01T00:00:00Z',
            'targets' => ['Empathy'], 'skills' => { 'Empathy' => { 'before' => [1, 0, 0], 'after' => [1, 2, 3], 'outcome' => 'state_gain', 'ranks' => 0.02, 'state' => 3 } } }
    File.write(LOG_PATH, "#{JSON.generate(old)}\n")
    3.times { walk }
    File.write(LOG_PATH, "not json\n", mode: 'a')
    @output.clear
    run_script('report 4')
    assert_includes output, 'Last 4 of 4 recorded blocks'
    assert_includes output, '2026-01-01T00:00:00Z Old block: completed, state_gain, ? s,  | Empathy +0.02 ranks, 0->3/34'
    assert_equal 3, @output.count { |line| line.match?(/\A\d{4}-.* Empathy walk: completed, none/) }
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
