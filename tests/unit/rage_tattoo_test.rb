# frozen_string_literal: true

require 'minitest/autorun'
require 'ostruct'

class CombatTrainer
  def self.register_plugin(plugin) = (@plugin = plugin)

  def initialize
    @stop = false
  end

  def stop = (@stop = true)
  def stopping? = @stop
end

module CTGameLine
  def self.matcher(message) = "^(?:<[^>]+>)*#{message.delete_prefix('^')}"
end

class Flags
  def self.clear
    @values = {}
    @matchers = {}
  end

  def self.[](key) = @values[key]
  def self.[]=(key, value)
    @values[key] = value
  end

  def self.add(key, pattern) = (@matchers[key] = Regexp.new(pattern, Regexp::IGNORECASE))
  def self.reset(key) = (@values[key] = false)

  def self.delete(key)
    @values.delete(key)
    @matchers.delete(key)
  end

  def self.receive(line)
    @matchers.each { |key, pattern| @values[key] = pattern.match(line) if pattern.match?(line) }
  end
end

class Script
  def self.current = (@current ||= Struct.new(:vars).new([]))
  def self.running?(_name) = true
end

DRC = Struct.new(:messages) { def message(text) = messages << text }.new([])
DRStats = Struct.new(:health, :mana, :concentration).new
DRSpells = Struct.new(:active_spells).new
XMLData = Struct.new(:injuries).new

require_relative '../../scripts/custom/combat-trainer-plugin-zovos-rage'

class RageTattooTest < Minitest::Test
  SPELL = ZovosRageTattoo::SPELL
  State = Struct.new(:casting, :danger, :cleaning_up?, :is_offense_allowed?, :is_permashocked?)
  T2 = Struct.new(:stopped) { def shutdown = (self.stopped = true) }
  Hunt = Struct.new(:stopped) { def stop_hunting = (self.stopped = true) }

  def setup
    Flags.clear
    DRC.messages.clear
    DRStats.health = DRStats.mana = DRStats.concentration = 100
    DRSpells.active_spells = {}
    XMLData.injuries = {}
    Script.current.vars = ['construct t2 sig']
    $T2 = T2.new(false)
    $HUNTING_BUDDY = Hunt.new(false)
    @trainer = CombatTrainer.new
    @state = State.new(false, false, false, true, false)
    @config = { 'enabled' => true, 'prep_mana_verified' => true, 'prep_mana' => 1,
                'total_mana' => 20, 'recast_minutes' => 1 }
    @now = 0.0
    @commands = []
    @prep = 'None'
    @held = 0
    @reply = method(:success_reply)
  end

  def plugin
    instance = ZovosRageTattoo.new
    test = self
    instance.define_singleton_method(:get_settings) do |*|
      OpenStruct.new(rage_tattoo: test.config, buff_spell_mana_threshold: 40, health_threshold: 60, safety_concentration_minimum: 10)
    end
    {
      checkprep: -> { @prep }, checkrt: -> { 0 }, dead?: -> { false }, stunned?: -> { false },
      bleeding?: -> { false }, standing?: -> { true }, webbed?: -> { false },
      checkhidden: -> { @hidden }, checkinvisible: -> { @invisible },
      pause: ->(seconds) { @now += seconds }, monotonic_now: -> { @now },
      put: ->(command) { @commands << command; @reply.call(command) }
    }.each { |name, action| instance.define_singleton_method(name) { |*args| action.call(*args) } }
    instance.after_initialize(@trainer)
    instance
  end

  attr_reader :config

  def tick(instance)
    instance.combat_tick(@trainer, @state, counter: 1)
  end

  def success_reply(command)
    case command
    when 'mana'
      Flags.receive(@held.zero? ? 'You are holding no mana in localized streams around you.' :
                    "You are currently holding #{@held} of mana in localized streams around you.")
    when 'invoke tattoo'
      @prep = SPELL
      Flags.receive('Closing your eyes, you carefully bend some mana streams through the tattoo on your left palm.')
    when /^harness (\d+)/
      @held += Regexp.last_match(1).to_i
      Flags.receive('You tap into the surrounding mana.')
      Flags.receive('You feel fully prepared to cast your spell.')
    when 'cast'
      @held = 0
      @prep = 'None'
      DRSpells.active_spells[SPELL] = 10
      Flags.receive('Your blood rises as images of ferocious battles play across your mind.')
    when 'release spell'
      @prep = 'None'
    end
  end

  def test_casts_only_when_due_with_the_verified_additional_mana
    @config['prep_mana'] = 3
    instance = plugin
    DRSpells.active_spells[SPELL] = 2
    tick(instance)
    assert_empty @commands
    DRSpells.active_spells[SPELL] = 1
    tick(instance)
    tick(instance)
    assert_equal ['mana', 'invoke tattoo', 'harness 17', 'mana', 'cast'], @commands
    refute @trainer.stopping?
  end

  def test_initial_cast_needs_confirmed_preparation
    instance = plugin
    @reply = ->(command) { success_reply(command) unless command.start_with?('harness') }
    tick(instance)
    assert_equal ['mana', 'invoke tattoo', 'harness 19', 'release spell', 'release mana'], @commands
    assert @trainer.stopping?
    assert_includes DRC.messages.join, 'harness not confirmed'
  end

  def test_expired_buff_is_recast_and_mana_reserve_is_checked_again_after_harness
    @reply = lambda do |command|
      success_reply(command)
      DRStats.mana = 39 if command.start_with?('harness')
    end
    tick(plugin)
    assert_equal ['mana', 'invoke tattoo', 'harness 19', 'release spell', 'release mana'], @commands
    assert @trainer.stopping?
  end

  def test_refuses_to_invoke_with_mana_concealment_prep_or_safety_conflicts
    instance = plugin
    DRStats.mana = 39
    tick(instance)
    DRStats.mana = 100
    @hidden = true
    tick(instance)
    @hidden = false
    @invisible = true
    tick(instance)
    @invisible = false
    @prep = 'Refresh'
    tick(instance)
    @prep = 'None'
    @state.casting = true
    tick(instance)
    @state.casting = false
    @state[:is_offense_allowed?] = false
    tick(instance)
    assert_empty @commands
    refute @trainer.stopping?
  end

  def test_failed_concentration_never_casts_or_retries_on_another_leg
    instance = plugin
    @reply = lambda do |command|
      command == 'invoke tattoo' ? Flags.receive('You fail to concentrate on invoking the tattoo.') : success_reply(command)
    end
    tick(instance)
    instance.cleanup(@trainer)
    @trainer = CombatTrainer.new
    tick(plugin)
    assert_equal ['mana', 'invoke tattoo'], @commands
    assert_includes DRC.messages.join, 'You fail to concentrate'
    assert $T2.stopped
    assert $HUNTING_BUDDY.stopped
  end

  def test_backlash_wins_even_with_a_cast_success_reply
    instance = plugin
    @reply = lambda do |command|
      success_reply(command)
      Flags.receive('Your mistglass tetrahedron shudders violently.') if command == 'cast'
    end

    tick(instance)
    tick(instance)
    assert_equal 1, @commands.count('invoke tattoo')
    assert @trainer.stopping?
    assert $HUNTING_BUDDY.stopped
    assert_includes DRC.messages.join, 'backlash or absorber response'
    refute_includes DRC.messages.join, 'Clans confirmed'
    refute_includes @commands, 'release mana'
  end

  def test_shock_warning_after_invoke_stops_without_harness_or_cast
    @reply = lambda do |command|
      success_reply(command)
      Flags.receive('You are distinctly aware that completion of this spell pattern may bring you shock.') if command == 'invoke tattoo'
    end
    tick(plugin)
    assert_equal ['mana', 'invoke tattoo', 'release spell'], @commands
    assert $T2.stopped
    assert_includes DRC.messages.join, 'Empathic Shock warning'
  end

  def test_already_held_mana_blocks_the_attempt_without_releasing_it
    @held = 5
    tick(plugin)
    assert_equal ['mana'], @commands
    assert_equal 5, @held
    assert_includes DRC.messages.join, 'empty held-mana pool'
  end

  def test_cast_requires_the_exact_additional_mana_to_remain_after_preparation
    @reply = lambda do |command|
      success_reply(command)
      @held -= 1 if command.start_with?('harness')
    end
    tick(plugin)
    assert_equal ['mana', 'invoke tattoo', 'harness 19', 'mana', 'release spell', 'release mana'], @commands
    assert_includes DRC.messages.join, 'does not match the configured amount'
  end

  def test_pending_stop_prevents_any_commands
    instance = plugin
    @trainer.stop
    tick(instance)
    assert_empty @commands
  end

  def test_out_of_scope_and_unverified_profiles_do_not_cast
    %w[def undead].each do |suffix|
      Script.current.vars = ["construct t2 #{suffix}"]
      tick(plugin)
    end
    Script.current.vars = ['construct t2']
    @config['prep_mana_verified'] = false
    tick(plugin)
    assert_empty @commands
    assert_includes DRC.messages.join, 'verify tattoo prep'
  end
end
