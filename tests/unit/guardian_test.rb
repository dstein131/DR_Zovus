# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../support/lich_script'

# Offline: Lich's cached state is a set of stand-ins the test changes between polls.
class Script
  class << self
    attr_accessor :running

    def current = @current ||= Struct.new(:vars).new([])
    def running?(name) = running.include?(name)
  end
end

XMLData = Struct.new(:game, :name).new('DR', 'Testname')
DRSpells = Struct.new(:active_spells).new({})
DRRoom = Struct.new(:npcs, :pcs, :group_members).new([], [], [])

class GuardianTest < Minitest::Test
  SCRIPT_PATH = File.expand_path('../../scripts/custom/zovos-guardian.lic', __dir__)
  UP = { 'Guardian Spirit' => 10 }.freeze

  def setup
    @output = []
    @polls = 0
    @dying = []
    @timeline = {}
    Script.running = ['hunting-buddy']
    Script.current.vars.clear
    XMLData.game = 'DR'
    DRSpells.active_spells = {}
    DRRoom.npcs = []
    DRRoom.pcs = []
    DRRoom.group_members = []
  end

  def respond(line) = @output << line
  def put(*) = flunk('zovos-guardian must not send game commands')
  def fput(*) = flunk('zovos-guardian must not send game commands')
  def before_dying(&block) = @dying << block

  # Each poll is five seconds; @timeline maps a poll number to a state change.
  def pause(seconds)
    assert_equal 5, seconds
    @polls += 1
    @timeline[@polls]&.call
  end

  def at(poll, &change) = @timeline[poll] = change
  def warnings = @output.grep(/\[WARN\]/)

  def run_script(arguments = nil)
    Script.current.vars.replace(arguments ? [arguments] : [])
    eval(LichScript.source(SCRIPT_PATH), binding, SCRIPT_PATH, 1)
    @dying.each(&:call)
    @output.join("\n")
  end

  def summon
    DRSpells.active_spells = UP.dup
    DRRoom.npcs = %w[lachmate warrior]
  end

  def test_warns_once_when_the_spell_is_up_but_the_warrior_is_gone
    summon
    at(2) { DRRoom.npcs = ['lachmate'] }
    at(20) { DRRoom.npcs = %w[lachmate warrior] }
    at(22) { DRRoom.npcs = [] }
    at(40) { Script.running = [] }
    output = run_script
    missing = warnings.grep(/no warrior has been in the room/)
    assert_equal 2, missing.size, 'one warning per absence, not one per poll'
    assert_includes missing.first, 'Guardian Spirit is active but no warrior has been in the room for 30 seconds'
    assert_includes output, 'warrior missing 2 times, spell dropped 0 times, room shared 0 times.'
  end

  def test_a_short_absence_and_an_inactive_spell_are_not_reported
    summon
    at(2) { DRRoom.npcs = [] }
    at(6) { DRRoom.npcs = ['warrior'] }
    at(8) do
      DRSpells.active_spells = {}
      DRRoom.npcs = []
    end
    at(30) { Script.running = [] }
    run_script
    assert_empty warnings, 'under 30 seconds missing, then no spell to lose a warrior from'
  end

  def test_warns_when_the_spell_keeps_dropping
    summon
    [3, 9, 15].each do |poll|
      at(poll) { DRSpells.active_spells = {} }
      at(poll + 2) { DRSpells.active_spells = UP.dup }
    end
    at(30) { Script.running = [] }
    output = run_script
    assert_equal 1, warnings.grep(/has dropped 3 times in 10 minutes/).size
    assert_includes output, 'spell dropped 3 times'
  end

  def test_drops_far_apart_are_counted_but_not_warned_about
    summon
    [3, 150, 300].each do |poll|
      at(poll) { DRSpells.active_spells = {} }
      at(poll + 2) { DRSpells.active_spells = UP.dup }
    end
    at(310) { Script.running = [] }
    output = run_script
    assert_empty warnings.grep(/has dropped/)
    assert_includes output, 'spell dropped 3 times'
  end

  def test_warns_about_another_player_without_naming_them
    summon
    DRRoom.pcs = ['Groupmate']
    DRRoom.group_members = ['Groupmate']
    at(2) { DRRoom.pcs = %w[Groupmate Stranger] }
    at(6) { DRRoom.pcs = ['Groupmate'] }
    at(8) { DRRoom.pcs = %w[Groupmate Stranger Another] }
    at(12) { Script.running = [] }
    output = run_script
    shared = warnings.grep(/other player\(s\) in the room/)
    assert_equal 2, shared.size, 'once per arrival; a group member does not count'
    assert_includes shared.first, '1 other player(s)'
    assert_includes shared.last, '2 other player(s)'
    assert_includes shared.first, 'nothing was sent'
    refute_includes output, 'Stranger'
    refute_includes output, 'Another'
  end

  def test_stops_a_minute_after_the_hunt_scripts_are_gone
    Script.running = ['combat-trainer']
    at(4) { Script.running = [] }
    output = run_script
    assert_equal 15, @polls, 'the hunt scripts are gone from poll 4; twelve idle checks five seconds apart follow'
    assert_includes output, 'No hunt script is running; stopping.'
  end

  def test_stops_after_four_hours_even_if_the_hunt_goes_on
    output = run_script
    assert_equal 4 * 3600 / 5, @polls
    assert_includes output, 'Stopping after 4 hours.'
    assert_includes output, 'Watched for 240 min'
  end

  # Three or more scuttlers in one room can kill outright (profiles/Zovos-def.yaml).
  def test_crowd_limit_ends_the_hunt_once_per_crowd_and_does_not_count_the_warrior
    stops = 0
    $HUNTING_BUDDY = Object.new
    $HUNTING_BUDDY.define_singleton_method(:stop_hunting) { stops += 1 }
    summon
    at(2) { DRRoom.npcs = %w[scuttler scuttler warrior] }
    at(4) { assert_equal 0, stops; DRRoom.npcs = %w[scuttler scuttler scuttler warrior] }
    at(8) { DRRoom.npcs = %w[scuttler warrior] }
    at(10) { DRRoom.npcs = %w[scuttler scuttler scuttler scuttler] }
    at(12) { Script.running = ['combat-trainer'] }
    at(14) { DRRoom.npcs = [] }
    at(16) { DRRoom.npcs = %w[scuttler scuttler scuttler] }
    at(20) { Script.running = [] }
    output = run_script('crowd=3')
    assert_equal 2, stops, 'two scuttlers and a warrior are under the limit; each crowd asks once'
    assert_includes output, '3 creatures in the room (limit 3). Asked hunting-buddy to end the hunt and walk back.'
    assert_includes output, '3 creatures in the room (limit 3) and hunting-buddy is not running: leave by hand.'
    assert_includes output, 'hunt ended for a crowd 3 times.'
  ensure
    $HUNTING_BUDDY = nil
  end

  def test_without_a_crowd_limit_a_full_room_changes_nothing
    stops = 0
    $HUNTING_BUDDY = Object.new
    $HUNTING_BUDDY.define_singleton_method(:stop_hunting) { stops += 1 }
    summon
    DRRoom.npcs = %w[lachmate lachmate lachmate lachmate warrior]
    at(4) { Script.running = [] }
    refute_includes run_script, 'creatures in the room'
    assert_equal 0, stops
  ensure
    $HUNTING_BUDDY = nil
  end

  def test_accepts_only_a_crowd_limit_and_needs_a_dragonrealms_stream
    assert_includes run_script('now'), 'Usage: ;zovos-guardian [crowd=<number>]'
    assert_includes run_script('crowd=0'), 'Usage: ;zovos-guardian [crowd=<number>]'
    XMLData.game = 'GS4'
    assert_includes run_script, 'No active DragonRealms character stream.'
    assert_equal 0, @polls
  end
end
