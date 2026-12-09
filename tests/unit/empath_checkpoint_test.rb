# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../support/lich_script'
require 'tmpdir'
require 'fileutils'
require 'json'

SCRIPT_DIR = File.expand_path('../../scripts', __dir__)
DATA_DIR = Dir.mktmpdir('empath-test-', __dir__)
Minitest.after_run { FileUtils.remove_entry(DATA_DIR) }
require_relative '../../scripts/custom/zovos-empath-support'

XMLData = Struct.new(:game, :name, :prepared_spell, :injuries, :server_time, :server_time_offset).new
DRStats = Struct.new(:empath?, :health, :mana, :concentration).new
DRSpells = Struct.new(:known_spells, :active_spells).new({ 'Heal Wounds' => true }, { "Embrace of the Vela'Tohr" => 12 })
DRSkill = Struct.new(:list).new([])
DRRoom = Struct.new(:npcs, :pcs).new
Room = Struct.new(:current).new(Struct.new(:id).new)
UserVars = Struct.new(:zovos_recovery_pending).new
Flags = {}.tap { |h| def h.add(key, _pattern) = self[key] = false }

class Script
  def self.current = @current ||= Struct.new(:vars, :want_downstream, :name).new
  def self.running = [current]
  def self.hidden = []
  def self.running?(name) = current.name == name
end

module Lich
  class Util
    class << self
      attr_accessor :on_command
      def capture_command(command, start, terminator, usexml:, timeout:, use_fput:, include_end:)
        raise 'unsafe capture' unless !usexml && !use_fput && !include_end && timeout.between?(1, 8) && terminator.match?('<prompt time="123">')
        lines = on_command.call(command)
        i = lines.index { |line| start.match?(line) }
        Struct.new(:complete?, :lines).new(!i.nil?, i ? lines.drop(i) : [])
      end
    end
  end
end

module DRCH
  Wound = Struct.new(:body_part, :severity, :internal?, :scar?)
  Result = Struct.new(:wounds, :poisoned, :diseased, :lodged, :parasites, :bleeders)

  def self.parse_health_lines(lines)
    visible = lines.last == 'You have no significant injuries.' ? {} : { 2 => [Wound.new('left arm', 2, false, false)] }
    Result.new(visible, false, false, {}, {}, {})
  end

  def self.parse_perceived_health_lines(_lines) = Result.new({ 2 => [Wound.new('left arm', 2, false, false)] })
end

class << ZovosEmpath
  attr_accessor :clock
  def now = clock
  def dead? = false
  def stunned? = false
  def bleeding? = false
  def diseased? = false
  def poisoned? = false
  def webbed? = false
  def standing? = true
  def checkhidden = false
  def checkinvisible = false
end

class EmpathCheckpointTest < Minitest::Test
  def setup
    XMLData.game, XMLData.name, XMLData.prepared_spell = 'DR', 'Testname', 'None'
    XMLData.server_time, XMLData.server_time_offset = Time.now.to_i, 0
    XMLData.injuries = { 'leftArm' => { 'scar' => 0, 'wound' => 0 } }
    DRStats[:empath?], DRStats.health, DRStats.mana, DRStats.concentration = true, 100, 99, 95
    DRSkill.list = %w[Empathy Engineering Warding].map { |name| Struct.new(:name, :rank, :percent, :exp).new(name, 842, 87, 4) }
    Room.current.id = 5713
    DRRoom.npcs, DRRoom.pcs = [], ['Somebody']
    @settings = Struct.new(:magic_training_room, :safe_room, :attended_recovery, :patient_empathy_threshold,
                           :plantheal_settings).new(5713, 851, true, 24, { 'plant_room' => 5713, 'empathy_threshold' => 24 })
    @commands, @messages, @hooks, @events = [], [], [], []
    @injured = false
    @recover = true
    @shock = "Your root's life force is brimming with unblemished vigor!"
    UserVars.zovos_recovery_pending = false
    Flags.clear
    ZovosEmpath.clock = 0
    FileUtils.rm_f(log_path)
    Lich::Util.on_command = method(:command)
  end

  def log_path = File.join(DATA_DIR, 'zovos-train-Testname.jsonl')
  def record = JSON.parse(File.readlines(log_path).last)
  def respond(msg) = @messages << msg
  def checkrt = 0
  def checkcastrt = 0
  def get_settings(*) = @settings
  def before_dying(&hook) = @hooks << hook
  def unique_get? = @events.shift
  def pause(n)
    ZovosEmpath.clock += n
    @tick&.call
  end
  def command(cmd)
    @commands << cmd
    case cmd
    when 'touch my cassava root' then [@shock]
    when 'health'
      ['Your body feels at full strength.', 'Your spirit feels full of life.',
       @injured ? 'You have some tiny scratches to the left arm.' : 'You have no significant injuries.']
    when 'perceive health self'
      ['Your injuries include...', *(@injured ? ['Wounds to the LEFT ARM:', 'Fresh External:  light scratches -- negligible'] : ['... no injuries to speak of.']), *@unexpected]
    when 'mana' then ['You are holding no mana in localized streams around you.']
    when 'cast left arm external'
      XMLData.prepared_spell = 'None'
      @injured = false if @recover
      ['You gesture.', 'The external wounds on your left arm appear completely healed.']
    else flunk("Unexpected game action: #{cmd}")
    end
  end

  def run_entry(name, args)
    Script.current.name, Script.current.vars = "zovos-#{name}", [args]
    file = File.join(SCRIPT_DIR, 'custom', "#{Script.current.name}.lic")
    eval(LichScript.source(file), binding, file, 1)
  ensure
    @hooks.reverse_each(&:call)
    @hooks.clear
  end

  def prepare
    @injured = true
    @tick = lambda do
      XMLData.prepared_spell = 'Heal Wounds'
      Flags['zovos-recover-ready'] = true
    end
  end

  def test_one_manual_prep_one_cast_then_two_independent_recovery_checks
    prepare
    run_entry('recover', 'once')
    assert_equal ['cast left arm external'], @commands.grep(/^cast /)
    assert_equal ['touch my cassava root', 'health', 'perceive health self'], @commands.last(3)
    refute UserVars.zovos_recovery_pending
    assert_includes @messages.last, 'full recovery verified'
  end

  def test_recovery_check_stops_when_the_running_lich_lacks_capture
    capture = Lich::Util.method(:capture_command)
    Lich::Util.singleton_class.undef_method(:capture_command)

    run_entry('recover', 'check')
    assert_empty @commands
    assert_includes @messages.last, 'Fully restart Lich and Genie'
    refute UserVars.zovos_recovery_pending
  ensure
    Lich::Util.define_singleton_method(:capture_command, capture)
  end

  def test_failed_postcondition_latches_against_another_attempt
    prepare
    @recover = false
    run_entry('recover', 'once')
    assert UserVars.zovos_recovery_pending
    initial = @commands.dup
    run_entry('recover', 'once')
    assert_equal initial, @commands
    assert_includes @messages.last, 'previous trial is unresolved'
    @injured = false
    run_entry('recover', 'check')
    refute UserVars.zovos_recovery_pending
    assert_equal 1, @commands.grep(/^cast /).size
  end

  def test_nonzero_shock_and_ambiguous_or_dangerous_diagnosis_never_arm
    prepare
    @shock = "Your root's life force remains largely robust, though several small deadened areas have formed."
    run_entry('recover', 'once')
    assert_equal ['touch my cassava root'], @commands
    @shock = "Your root's life force is brimming with unblemished vigor!"
    [['Fresh Internal:  slightly tender -- negligible'], ['Unknown diagnostic row.'], ['Wounds to the HEAD:']].each do |extra|
      @unexpected = extra
      run_entry('recover', 'once')
      assert_empty @commands.grep(/^cast/)
      refute UserVars.zovos_recovery_pending
    end
  end

  def test_disabled_mode_and_low_mana_and_prep_timeout
    prepare
    @settings.attended_recovery = false
    run_entry('recover', 'once')
    assert_empty @commands
    @settings.attended_recovery = true
    DRStats.mana = 12
    run_entry('recover', 'once')
    assert_includes @messages.last, 'below 80%'
    DRStats.mana = 90
    @tick = nil
    run_entry('recover', 'once')
    assert UserVars.zovos_recovery_pending
    assert_includes @messages.last, 'not confirmed in time'
    assert_empty @commands.grep(/^cast/)
  end

  def test_observer_records_real_duration_before_peak_after_without_starting_an_action
    @tick = lambda do
      s = DRSkill.list.first
      if ZovosEmpath.clock < 1
        s.exp = 9
      else
        s.exp, s.percent = 5, 88
        @events << 'done'
      end
    end
    run_entry('empathy', 'patient 30')
    assert_equal ['completed', 'Testname', 'Empathy patient', 1.0], record.values_at('result', 'character', 'label', 'duration_s')
    change = record.dig('skills', 'Empathy')
    assert_equal [[842, 87, 4], [842, 87, 9], [842, 88, 5], 9, 0.01], change.values_at('before', 'peak_sample', 'after', 'peak', 'ranks')
    assert_empty @commands - ['touch my cassava root', 'health', 'perceive health self']
    refute_includes File.read(log_path), 'Somebody'
    assert_equal 1, File.readlines(log_path).size, 'before_dying did not append a second record'
  end

  def test_plant_with_cutoff_or_missing_proof_cannot_start
    DRSkill.list.first.exp = 24
    run_entry('empathy', 'plant 12')
    refute File.exist?(log_path)
    assert_includes @messages.last, 'already at/above'
    DRSkill.list.first.exp = 0
    @shock = 'You thumb your root.'
    run_entry('empathy', 'plant 12')
    refute File.exist?(log_path)
    assert_includes @messages.last, 'no complete reply'
  end

  def test_engineering_and_magic_trials_require_explicit_completion
    @tick = -> { @events << 'done' }
    run_entry('empathy', 'workorder 30')
    assert_equal ['Engineering'], record['targets']
    run_entry('empathy', 'warding-trial 30')
    assert_equal ['Warding'], record['targets']
    @tick = nil
    run_entry('empathy', 'craft 1')
    assert_equal 'interrupted', record['result']
    @tick = -> { Room.current.id = 9999 }
    run_entry('empathy', 'plant 30')
    assert_equal ['interrupted', 'Room unknown or changed.'], record.values_at('result', 'stop_reason')
  end

  def test_expected_transfer_freezes_timer_checks_wound_then_requires_positive_finish
    @tick = lambda do
      @injured = true
      XMLData.injuries['leftArm']['wound'] = 1
      @events << 'done' if ZovosEmpath.clock >= 1
    end
    run_entry('empathy', 'patient 30')
    assert_equal ['completed', 0.5], record.values_at('result', 'duration_s')
    assert_empty @commands - ['touch my cassava root', 'health', 'perceive health self']
    assert_includes @messages.join, 'separate recovery checkpoint'
  end

  def test_character_swap_never_logs_second_character_data
    @tick = lambda do
      XMLData.name = 'Other'
      DRSkill.list.first.rank = 1
    end
    run_entry('empathy', 'plant 12')
    assert_equal ['Testname', 'interrupted'], record.values_at('character', 'result')
    assert_nil record.dig('skills', 'Empathy', 'after')
    refute File.exist?(File.join(DATA_DIR, 'zovos-train-Other.jsonl'))
  end
end
