# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../support/lich_script'
require_relative '../../tools/lib/training_audit'

XMLData = Struct.new(:game, :injuries).new('DR', {})
DRStats = Struct.new(:health, :empath?).new(100, true)
DRSkill = Struct.new(:list).new([Struct.new(:name, :exp).new('Empathy', 6)])
DRSpells = Struct.new(:active_spells).new({})
DRRoom = Struct.new(:npcs).new([])
UserVars = Struct.new(:zovos_recovery_pending).new
Room = Struct.new(:current).new(Struct.new(:id).new(5713))

class Script
  def self.current = Struct.new(:vars).new([])
  def self.running?(_name) = false
end

class PlantTest < Minitest::Test
  SCRIPT = File.expand_path('../../scripts/custom/zovos-plant.lic', __dir__)
  PROFILE = File.expand_path('../../profiles/Zovos-plant.yaml', __dir__)
  EV = "Embrace of the Vela'Tohr"
  Settings = Struct.new(:plantheal_settings, :waggle_sets)

  def setup
    @messages = []
    @profile = TrainingAudit.load_yaml(PROFILE)
    Room.current.id = 5713
    DRStats.health = 100
    XMLData.injuries = { 'leftArm' => { 'wound' => 0, 'scar' => 0 } }
    DRSkill.list.first.exp = 6
    DRSpells.active_spells = {}
  end

  def get_settings(suffix)
    assert_equal 'plant', suffix
    Settings.new(*@profile.values_at('plantheal_settings', 'waggle_sets'))
  end

  def respond(message) = @messages << message
  def put(*) = flunk('plant preflight must not send commands')
  def fput(*) = flunk('plant preflight must not send commands')
  def start_script(*) = flunk('plant preflight must not start gameplay')
  def dead? = false
  def stunned? = false
  def bleeding? = false
  def standing? = true

  def report
    @messages.clear
    eval(LichScript.source(SCRIPT), binding, SCRIPT, 1)
    @messages.join("\n")
  end

  def test_reports_one_manual_transfer_and_blocks_casting_without_a_focus
    DRSpells.active_spells = { EV => 12 }
    output = report
    assert_includes output, 'At most one manual TAP'
    assert_includes output, 'do not recast or relocate it'
    assert_includes output, 'No compatible focus verified'
  end

  def test_threshold_wound_and_wrong_room_suppress_transfer_prompt
    DRSkill.list.first.exp = 24
    assert_match(/No transfer\./, report)
    refute_includes @messages.join, 'At most one'
    DRSkill.list.first.exp = 6
    XMLData.injuries = { 'abdomen' => { 'wound' => 1 } }
    assert_includes report, 'Check HEALTH'
    Room.current.id = 5992
    assert_includes report, 'No travel attempted'
    refute_includes @messages.join, 'At most one'
  end
end
