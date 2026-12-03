# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../support/lich_script'

Script = Struct.new(:vars) unless defined?(Script)
def Script.current = @current ||= new([])

XMLData = Struct.new(:game, :name, :room_count, :room_name, :health, :max_health, :mana, :max_mana,
                     :concentration, :max_concentration, :stamina, :max_stamina)
                .new('DR', 'Testname', 1, '[Test Room]', 0, 100, 0, 0, 35, 40, 100, 100)

module Lich
  module DragonRealms
    DRStats = Struct.new(:race, :guild, :circle, :strength, :reflex, :agility, :charisma,
                         :discipline, :wisdom, :intelligence, :stamina)
                    .new('Elf', 'Empath', 42, 30, 0, 40, 25, 30, 40, 50, 30)
    DRSpells = Struct.new(:known_spells, :active_spells).new({ 'Fixture Spell' => true }, {})
    DRSkill = Struct.new(:list).new([Struct.new(:name, :rank, :percent, :exp).new('Empathy', 42, 75, 12)])
    DRInfomon = Struct.new(:startup_complete?).new(true)
  end
end

class StatusTest < Minitest::Test
  SCRIPT_PATH = File.expand_path('../../scripts/custom/zovos-status.lic', __dir__)

  def setup
    @output = []
    XMLData.game = 'DR'
    XMLData.room_count = 1
    Script.current.vars.clear
    Lich::DragonRealms::DRInfomon[:startup_complete?] = true
  end

  def respond(line) = @output << line
  def put(*) = flunk('Should never send a game command')
  def fput(*) = flunk('Should never send a game command')
  def sleep(*) = flunk('Should never wait')

  def run_script
    eval(LichScript.source(SCRIPT_PATH), binding, SCRIPT_PATH, 1)
    @output.join("\n")
  end

  def test_reports_available_values_without_inventing_missing_ones
    output = run_script
    assert_includes output, 'Skill "Empathy": 42 ranks, 75% to next, 12/34 learning'
    assert_includes output, 'health: 0/100'
    assert_includes output, 'mana: unknown'
    assert_includes output, 'reflex=unknown'
    assert_includes output, 'Known spells: "Fixture Spell"'
    assert_includes output, 'Active spells: not observed'
    assert_includes output, 'Not a readiness check'
  end

  def test_rejects_arguments
    Script.current.vars << 'invalid'
    assert_includes run_script, 'Usage: ;zovos-status (no arguments)'
    assert_equal 1, @output.length
  end

  def test_rejects_other_games
    XMLData.game = 'GS4'
    assert_includes run_script, 'No active DragonRealms character stream'
    assert_equal 1, @output.length
  end

  def test_unready_state_does_not_wait
    Lich::DragonRealms::DRInfomon[:startup_complete?] = false
    assert_includes run_script, 'Lich startup state is not ready'
    assert_equal 1, @output.length
  end

  def test_discards_snapshot_if_room_changes
    stats = Lich::DragonRealms::DRStats
    stats.define_singleton_method(:race) { XMLData.room_count += 1; self[:race] }
    assert_includes run_script, 'no summary emitted'
    assert_equal 1, @output.length
  ensure
    stats.singleton_class.remove_method(:race)
  end
end
