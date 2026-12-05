# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../support/lich_script'
require_relative '../../scripts/custom/zovos-empath-support'

SCRIPT_DIR = File.expand_path('../../scripts', __dir__)

class Flags
  def self.add(key, _) = (@flags ||= {})[key] = false
  def self.delete(key) = @flags.delete(key)
end

module ZovosEmpath
  class << self
    attr_accessor :shock_verified
    def check!(_room, _owner) = true
    def verify_shock!
      raise Unsafe, 'Current shock is nonzero or unknown.' unless shock_verified
    end
  end
end

# Offline: Lich, the spell-casting helpers and the clock are stand-ins.
class Script
  class << self
    attr_accessor :running, :known

    def current = @current ||= Struct.new(:vars).new([])
    def running?(name) = running.include?(name)
    def exists?(name) = known.include?(name)
  end
end

XMLData = Struct.new(:game, :name, :prepared_spell).new('DR', 'Testname', 'None')
DRStats = Struct.new(:health, :mana, :concentration).new(100, 100, 100)
DRRoom = Struct.new(:npcs).new([])
DRSpells = Struct.new(:known_spells).new({})

module DRSkill
  class << self
    attr_accessor :xp, :ranks

    def getxp(name) = xp.fetch(name)
    def getrank(name) = ranks.fetch(name, 500)
    def find_skill(name) = xp[name]
  end
end

module DRCA
  class << self
    attr_accessor :calls, :on_cast, :discern_mana

    def check_discern(data, _settings)
      calls << [:discern, data['name']]
      data['mana'] = discern_mana
    end

    def cast_spell?(spell, _settings, force_cambrinth, lifecycle)
      calls << [:cast, spell['name'], force_cambrinth]
      lifecycle.call('pre-prep', spell, nil)
      XMLData.prepared_spell = spell['name']
      on_cast&.call(spell)
      lifecycle.call('pre-cast', spell, nil)
      XMLData.prepared_spell = 'None'
      true
    end
  end
end

module Room
  class << self
    attr_accessor :id

    def current = Struct.new(:id).new(id)
  end
end

class StayTest < Minitest::Test
  SCRIPT_PATH = File.expand_path('../../scripts/custom/zovos-stay.lic', __dir__)
  Settings = Struct.new(:training_spells, :magic_exp_training_max_threshold, :health_threshold, :waggle_force_cambrinth,
                        :training_spell_mana_threshold, :waggle_spells_concentration_threshold, :magic_training_room, keyword_init: true)
  SPELLS = { 'Augmentation' => { 'name' => 'Refresh', 'abbrev' => 'ref', 'use_auto_mana' => true },
             'Warding' => { 'name' => 'Manifest Force', 'abbrev' => 'maf', 'use_auto_mana' => true },
             'Utility' => { 'name' => 'Blood Staunching', 'abbrev' => 'bs' } }.freeze
  SKILL_OF = SPELLS.to_h { |skill, spell| [spell['name'], skill] }.freeze

  def setup
    @output = []
    @sent = []
    @started = []
    @stopped = []
    @dying = []
    @now = 1000.0
    @ticks = {}
    @pauses = 0
    @bleeding = @stunned = @dead = false
    @settings = Settings.new(training_spells: SPELLS.transform_values(&:dup), magic_exp_training_max_threshold: 32, health_threshold: 60,
                             waggle_force_cambrinth: false, training_spell_mana_threshold: 50, waggle_spells_concentration_threshold: 80)
    Script.running = []
    Script.known = %w[performance]
    Script.current.vars.clear
    XMLData.game = 'DR'
    XMLData.prepared_spell = 'None'
    DRStats.health = 100
    DRStats.mana = DRStats.concentration = 100
    DRRoom.npcs = []
    DRSkill.xp = { 'Augmentation' => 5, 'Warding' => 2, 'Utility' => 9, 'Performance' => 0 }
    DRSkill.ranks = { 'Augmentation' => 592, 'Warding' => 579, 'Utility' => 572 }
    DRCA.calls = []
    ZovosEmpath.shock_verified = true
    DRSpells.known_spells = SPELLS.values.to_h { |s| [s['name'], true] }
    DRCA.discern_mana = 10
    DRCA.on_cast = lambda do |spell|
      @now += 19
      DRSkill.xp[SKILL_OF.fetch(spell['name'])] += 10
    end
    Room.id = 851
  end

  # --- stand-ins for Lich's global helpers -----------------------------------
  def respond(line) = @output << line
  def fput(*) = flunk('zovos-stay sends game commands only through DRCA and one RELEASE')
  def put(command) = @sent << command
  def move(*) = flunk('zovos-stay must never move the character')
  def walk(*) = flunk('zovos-stay must never move the character')
  def waitrt? = nil
  def dead? = @dead
  def stunned? = @stunned
  def bleeding? = @bleeding
  def before_dying(&block) = @dying << block
  def get_settings(*) = @settings
  def stop_script(name) = (@stopped << name; Script.running.delete(name))

  def start_script(name, arguments = [])
    flunk("zovos-stay must not start #{name}") unless name == 'performance'
    @started << [name, arguments]
    Script.running << name
    true
  end

  def pause(seconds = 1)
    @now += seconds
    @pauses += 1
    @ticks.delete(@pauses)&.call
  end

  def at(pause_number, &change) = @ticks[pause_number] = change
  def output = @output.join("\n")
  def casts = DRCA.calls.select { |call| call.first == :cast }.map { |call| call[1] }

  def run_script(arguments = nil)
    Script.current.vars.replace(arguments ? [arguments] : [])
    with_test_clock do
      eval(LichScript.source(SCRIPT_PATH), binding, SCRIPT_PATH, 1)
      @dying.each(&:call)
    end
    output
  end

  # The script reads the monotonic clock; here pauses and casts move it.
  def with_test_clock
    real = Process.method(:clock_gettime)
    test = self
    Process.define_singleton_method(:clock_gettime) { |*| test.instance_variable_get(:@now) }
    yield
  ensure
    Process.define_singleton_method(:clock_gettime, real)
  end

  def test_casts_for_the_skill_learning_least_in_place_until_the_time_is_up
    run_script('2')
    assert_equal ['Manifest Force', 'Refresh', 'Blood Staunching', 'Manifest Force', 'Refresh', 'Blood Staunching'], casts
    assert_equal [[:discern, 'Manifest Force'], [:cast, 'Manifest Force', false], [:discern, 'Refresh'], [:cast, 'Refresh', false],
                  [:cast, 'Blood Staunching', false]], DRCA.calls.first(5), 'DISCERN only for spells that use it, as magic-training does'
    assert_includes output, 'Training Augmentation, Warding, Utility here for 2 minutes. This script does not move the character.'
    assert_includes output, '[INFO] [zovos-stay] Done: time is up.'
    assert_includes output, 'Confirmed casts: Warding 2, Augmentation 2, Utility 2.'
    assert_empty @sent
    assert_empty @started
  end

  def test_named_profile_refuses_wrong_room_without_casting_or_starting_music
    @settings.magic_training_room = 5713
    assert_includes run_script('1 guild'), 'Not in the guild profile'
    assert_empty casts
    assert_empty @started
  end

  def test_one_targeted_magic_cast_reports_measured_rate_and_requires_observed_spell
    @settings.magic_training_room = 851
    assert_includes run_script('magic Augmentation'), 'Refresh Augmentation: 5->15/34 in 19.0 s; net mindstates/min 31.579.'
    assert_equal ['Refresh'], casts
    DRSpells.known_spells.delete('Manifest Force')
    assert_includes run_script('magic Warding'), 'not in the observed spellbook'
    assert_equal ['Refresh'], casts
  end

  def test_unconfirmed_shock_refuses_even_a_known_magic_trial_spell
    @settings.magic_training_room = 851
    ZovosEmpath.shock_verified = false
    assert_includes run_script('magic Warding'), 'shock is nonzero or unknown'
    assert_empty DRCA.calls
  end

  def test_resource_loss_during_preparation_aborts_before_cast
    @settings.magic_training_room = 851
    DRCA.on_cast = ->(_) { DRStats.concentration = 5 }
    assert_includes run_script('magic Warding'), 'resources are not ready or unknown'
    assert_includes output, 'Confirmed casts: none'
    assert_equal ['release spell'], @sent
  end

  def test_magic_profile_stops_when_magic_goals_are_met_without_starting_music
    @settings.magic_training_room = 851
    DRSkill.xp.merge!('Augmentation' => 33, 'Warding' => 33, 'Utility' => 33)
    assert_includes run_script('1 magic'), 'magic training goals met'
    assert_empty @started
  end

  def test_named_profiles_require_a_new_start_for_each_cast
    %w[guild magic].each do |mode|
      setup
      @settings.magic_training_room = Room.id = mode == 'guild' ? 5713 : 851
      assert_includes run_script(mode), 'one supervised cast complete'
      assert_equal ['Manifest Force'], casts
      assert_empty @started
    end
  end

  def test_named_profile_does_not_wait_to_cast_after_resources_recover
    @settings.magic_training_room = 851
    DRStats.mana = 25
    at(1) { DRStats.mana = 100 }
    assert_includes run_script('magic'), 'resources are not ready'
    assert_empty casts
  end

  def test_plays_once_the_magic_skills_are_learning_well_and_stops_the_song_to_cast_again
    DRSkill.xp.merge!('Augmentation' => 33, 'Warding' => 33, 'Utility' => 33)
    at(3) { DRSkill.xp['Utility'] = 10 }
    DRCA.on_cast = lambda do |_spell|
      assert_empty Script.running, 'the song is stopped before a spell is prepared'
      DRSkill.xp['Utility'] = 33
      DRSkill.xp['Performance'] = 30
    end
    run_script
    assert_equal [['performance', ['noclean']]], @started, 'started once, not on every look'
    assert_equal ['performance'], @stopped
    assert_equal ['Blood Staunching'], casts
  end

  def test_waits_without_playing_when_everything_is_learning_well
    DRSkill.xp.merge!('Augmentation' => 33, 'Warding' => 33, 'Utility' => 33, 'Performance' => 30)
    run_script('1')
    assert_empty DRCA.calls
    assert_empty @started
    assert_equal 12, @pauses
  end

  def test_stops_when_hurt_or_when_the_room_changes_and_releases_a_prepared_spell
    DRCA.on_cast = lambda do |_spell|
      @bleeding = true
      XMLData.prepared_spell = 'Manifest Force'
    end
    assert_includes run_script, '[WARN] [zovos-stay] Done: bleeding. Confirmed casts: none.'
    assert_equal 1, casts.size
    assert_equal ['release spell'], @sent

    setup
    DRCA.on_cast = lambda do |_spell|
      Room.id = 852
      XMLData.prepared_spell = 'Heal'
    end
    assert_includes run_script, '[WARN] [zovos-stay] Done: the room changed.'
    assert_equal 1, casts.size
    assert_empty @sent
  end

  def test_leaves_a_spell_someone_else_prepared_alone
    XMLData.prepared_spell = 'Heal'
    run_script('1')
    assert_empty casts
    assert_empty @sent, 'does not release a spell the operator prepared'
  end

  def test_stops_before_casting_if_a_creature_appears
    DRCA.on_cast = ->(_spell) { DRRoom.npcs = ['lachmate'] }
    assert_includes run_script, 'Done: a creature is present. Confirmed casts: none.'
    assert_equal 1, casts.size
  end

  def test_does_not_cast_at_the_unconfirmed_discern_fallback
    DRCA.discern_mana = 1
    assert_includes run_script, 'DISCERN did not confirm mana for Manifest Force'
    assert_empty casts
  end

  def test_does_not_cast_or_release_a_replacement_spell
    DRCA.on_cast = ->(_spell) { XMLData.prepared_spell = 'Heal' }
    assert_includes run_script, 'prepared spell no longer matches. Confirmed casts: none.'
    assert_empty @sent
  end

  def test_refuses_to_start_beside_training_scripts_or_while_hurt_or_with_bad_arguments
    %w[t2 hunting-buddy combat-trainer magic-training go2 zovos-train].each do |name|
      Script.running = [name]
      assert_includes run_script, "Not starting: #{name} is running."
    end
    Script.running = []
    DRStats.health = 40
    assert_includes run_script, 'Not starting: health 40% is below 60%.'
    DRStats.health = 100
    %w[0 241 soon].each { |argument| assert_includes run_script(argument), 'Usage: ;zovos-stay [minutes] (1 to 240, default 30)' }
    @settings.training_spells = {}
    assert_includes run_script, 'Expected configured noncyclic'
    XMLData.game = 'GS4'
    assert_includes run_script, 'No active DragonRealms character stream.'
    assert_empty DRCA.calls
    assert_empty @dying, 'nothing to clean up when it never started'
  end
end
