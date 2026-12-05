# frozen_string_literal: true

require 'minitest/autorun'
require 'ostruct'
require 'yaml'
require_relative '../support/lich_script'

class AshuTrialTest < Minitest::Test
  ROOT = File.expand_path('../..', __dir__)
  ENTRY = File.join(ROOT, 'scripts/custom/zovos-ashu.lic')
  Script = Struct.new(:current, :list).new
  XMLData = Struct.new(:game, :name, :room_id, :room_title, :nav_count, :room_count,
                       :server_time, :server_time_offset, :injuries).new
  DRStats = Struct.new(:health, :encumbrance, :mana, :fatigue, :concentration) { def empath? = true }.new
  DRRoom = Struct.new(:pcs, :npcs).new
  Room = Struct.new(:uids, :room) do
    def ids_from_uid(uid) = uids.fetch(uid, [])
    def loaded? = true
    def [](id) = room.fetch(id)
  end.new
  DRSpells = Struct.new(:active_spells).new
  DRSkill = Struct.new(:states) { def find_skill(name) = states[name] }.new
  Mob = Struct.new(:name, :noun, :id, :enriched_at) { def valid_target? = true }

  module Lich
    module DragonRealms
      DRInfomon = Object.new
      def DRInfomon.startup_complete? = true
      Creature = Struct.new(:in_room).new
    end
  end

  def profile(suffix)
    YAML.safe_load_file(File.join(ROOT, "profiles/Zovos-#{suffix}.yaml"), permitted_classes: [Symbol])
  end

  def setup
    @log = []
    @seconds = 0
    Script.current = Struct.new(:name, :vars).new('zovos-ashu', ['observe', 'observe'])
    Script.list = [Script.current]
    XMLData.game, XMLData.name = 'DR', 'Zovos'
    XMLData.room_id, XMLData.room_title = 100_001, '[Synthetic dunes]'
    XMLData.nav_count, XMLData.room_count = 1, 2
    XMLData.server_time, XMLData.server_time_offset = Time.now.to_i, 0
    XMLData.injuries = { 'back' => { 'wound' => 0 } }
    DRStats.health, DRStats.encumbrance = 100, 'None'
    DRStats.mana, DRStats.fatigue, DRStats.concentration = 100, 100, 100
    DRSpells.active_spells = {}
    Room.uids = { XMLData.room_id => [42] }
    Room.room = { 42 => Struct.new(:title).new([XMLData.room_title]) }
    DRRoom.pcs, DRRoom.npcs = [], ['hhinvi']
    @ashu = Mob.new('an ashu hhinvi', 'hhinvi', 123, Time.now)
    Lich::DragonRealms::Creature.in_room = [@ashu]
    DRSkill.states = ['Parry Ability', 'Shield Usage', 'Evasion'].to_h { |s| [s, Struct.new(:exp).new(0)] }
    @settings = { 'stop_hunting_if_bleeding' => true, 'permashocked' => false }
                .merge(profile('setup')).merge(profile('t2')).merge(profile('ashu'))
  end

  def respond(line) = @log << line
  def put(*) = flunk('observer must not send game commands')
  def fput(*) = flunk('observer must not send game commands')
  def start_script(*) = flunk('observer must not start a child')
  def dead? = false
  def stunned? = false
  def bleeding? = false
  def standing? = true
  def get_settings(suffixes)
    assert_equal %w[t2 ashu], suffixes
    OpenStruct.new(@settings)
  end
  def get_data(name)
    assert_equal 'hunting', name
    Struct.new(:hunting_zones).new({ 'ashu_hhinvi' => [42] })
  end
  def pause(seconds)
    @seconds += seconds
    flunk('observer outlived its window') if @seconds > 60
    @change&.call if @seconds == 1
  end

  def run_observer(&change)
    @change = change
    eval(LichScript.source(ENTRY), binding, ENTRY, 1)
    @log.last
  end

  def test_defense_window_reports_change_without_a_combat_or_travel_child
    assert_match(/Window ended: Parry Ability: 2\/34/, run_observer { DRSkill.states['Parry Ability'].exp = 2 })
    assert_equal 60, @seconds
    assert @log.any? { |line| line.include?('cached start: Parry Ability: 0/34') }
    assert_empty @settings['hunting_info']
    assert_empty @settings['training_list']
    inherited = profile('setup').merge(profile('t2'))
    protected_keys = %w[gear gear_sets waggle_sets buff_spells priority_defense health_threshold loot_maintenance]
    assert_equal inherited.values_at(*protected_keys), @settings.values_at(*protected_keys)
  end

  def test_unknown_or_offensive_invocations_print_checklist_instead_of_starting
    Script.current.vars = %w[attack attack]
    assert_match(/no attack is authorized/, run_observer)
    assert_equal 0, @seconds
  end

  def test_wrong_full_name_with_same_noun_or_stale_assessment_cannot_start
    @ashu.name = 'a false hhinvi'
    assert_match(/not one exact Ashu/, run_observer)
    @ashu.name = 'an ashu hhinvi'
    @ashu.enriched_at = Time.now - 60
    assert_match(/no fresh ASSESS/, run_observer)
    assert_equal 0, @seconds
  end

  def test_similar_new_individual_and_crowd_each_interrupt_immediately
    assert_match(/original creature changed/, run_observer { Lich::DragonRealms::Creature.in_room = [@ashu.dup] })
    assert_equal 1, @seconds
    @seconds = 0
    assert_match(/crowd/, run_observer { DRRoom.npcs << 'hhinvi' })
    assert_equal 1, @seconds
  end

  def test_unresolved_location_stale_stream_and_other_automation_refuse
    Room.uids[XMLData.room_id] << 99
    assert_match(/match the game room UID/, run_observer)
    Room.uids[XMLData.room_id].pop
    XMLData.server_time -= 30
    assert_match(/no recent stream prompt/, run_observer)
    XMLData.server_time = Time.now.to_i
    Script.list << Struct.new(:name).new('combat-trainer')
    assert_match(/another script is running/, run_observer)
    assert_equal 0, @seconds
  end

  def test_wound_at_full_vitality_interrupts_without_recovery_actions
    assert_match(/Trial interrupted: wound/, run_observer { XMLData.injuries['back']['wound'] = 1 })
    assert_equal 1, @seconds
  end

  def test_resource_loss_or_a_supplied_hunt_queue_fails_closed
    assert_match(/Trial interrupted: mana, fatigue or concentration fell/, run_observer { DRStats.fatigue = 90 })
    assert_equal 1, @seconds
    @settings['hunting_info'] = [{ zone: 'ashu_hhinvi' }]
    assert_match(/unreviewed observer profile/, run_observer)
    assert_equal 1, @seconds
  end
end
