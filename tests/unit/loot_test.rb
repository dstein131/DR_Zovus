# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../support/lich_script'
require_relative '../../tools/lib/training_audit'

SCRIPT_DIR = File.expand_path('../../scripts', __dir__)
require_relative '../../scripts/custom/zovos-loot-support'

$ENC_MAP = { 'None' => 0, 'Light Burden' => 1, 'Somewhat Burdened' => 2 }.freeze
XMLData = Struct.new(:game, :injuries).new('DR', {})
DRStats = Struct.new(:health).new(100)
DRRoom = Struct.new(:npcs).new([])
Room = Struct.new(:current).new(Struct.new(:id).new(1900))

class Script
  def self.current = (@current ||= Struct.new(:vars).new([]))
  def self.running?(_name) = false
end

module Lich
  module Util
    Reply = Struct.new(:lines, :complete?)
    class << self
      attr_accessor :calls, :replies

      def capture_command(command, pattern, use_fput:, timeout:)
        calls << [command, use_fput, timeout]
        lines, complete = replies.fetch(command).shift
        Reply.new(lines, complete && lines.any? { |line| pattern.match?(line) })
      end
    end
  end
end

module DRC
  def self.strip_xml(lines) = lines.map { |line| line.gsub(/<[^>]*>/, '').strip }
  def self.list_to_array(list) = list.split(/, | and /)
  def self.box_list_to_adj_and_noun(entry) = entry.include?('wooden strongbox') ? ['wooden strongbox'] : []
end

module DRCM
  WEALTH_COPPER_REGEX = /\((?<coppers>\d+) copper (?<currency>kronars|lirums|dokoras)\)/i
  DENOMINATION_VALUES = { 'gold' => 1000, 'silver' => 100 }.freeze
end

module DRBanking
  module Pattern
    DEPOSIT_PORTION = /\AThe clerk slides a small metal box across the counter into which you drop (?<amount>\d+) (?<denomination>\w+) (?<currency>Kronars|Lirums|Dokoras)/i
  end
end

class LootTest < Minitest::Test
  SCRIPT_PATH = File.expand_path('../../scripts/custom/zovos-loot.lic', __dir__)

  def setup
    Room.current.id = 1900
    XMLData.injuries = {}
    @output = []
    @config = { 'box_source' => nil, 'pause_at_encumbrance' => 1, 'box_thresholds' => [10, 15, 20],
                'cash_reserve_copper' => { 'kronars' => 300, 'lirums' => 300, 'dokoras' => 300 } }
    Lich::Util.calls = []
    Lich::Util.replies = Hash.new { |hash, key| hash[key] = [] }
  end

  def respond(line) = @output << line
  def dead? = false
  def stunned? = false
  def bleeding? = false
  def webbed? = false
  def standing? = true
  def checkrt = 0
  def checkhidden = false
  def checkinvisible = false
  def get_settings(_suffixes) = Struct.new(:loot_maintenance).new(@config)
  def get_data(_name) = { 'Crossing' => { 'currency' => 'kronars', 'deposit' => { 'id' => 1900 } } }

  def reply(command, *lines, complete: true)
    Lich::Util.replies[command] << [lines, complete]
  end

  def encumbrance(value = 'None')
    reply('encumbrance', "<output>Encumbrance : #{value}</output>")
  end

  def wealth(kronars = 2300, *extra)
    reply('wealth', 'Wealth:', "#{kronars / 100} silver Kronars (#{kronars} copper Kronars).",
          '4 silver Lirums (400 copper Lirums).', 'No Dokoras.', *extra)
  end

  def run_script(argument = '')
    Script.current.vars = [argument]
    eval(LichScript.source(SCRIPT_PATH), binding, SCRIPT_PATH, 1)
    @output.join("\n")
  end

  def commands = Lich::Util.calls.map(&:first)

  def test_reports_distinct_currencies_and_encumbrance_without_transactions
    encumbrance('Light Burden')
    wealth(2300, 'You owe a fine in Zoluren. (500 copper Kronars)')
    output = run_script
    assert_includes output, 'kronars: 2300 copper, lirums: 400 copper, dokoras: 0 copper'
    assert_includes output, 'Maintenance needed: Light Burden'
    assert_equal %w[encumbrance wealth], commands
  end

  def test_backlog_counts_identical_boxes_but_rejects_an_ambiguous_list
    profile = File.expand_path('../../profiles/Zovos-t2.yaml', __dir__)
    @config = TrainingAudit.load_yaml(profile).fetch('loot_maintenance')
    cmd = 'rummage /B my back'
    encumbrance
    boxes = Array.new(34, 'a wooden strongbox').join(', ') + ' and a wooden strongbox'
    reply(cmd, "You rummage through a fae-woven silk backpack looking for boxes and see #{boxes}.")
    wealth
    assert_includes run_script, 'maximum backlog (35 boxes)'
    assert_equal ['encumbrance', cmd, 'wealth'], commands
    assert_equal 'normal backlog (10 boxes)', ZovosLoot.maintenance_reason(@config, ['None', 10])
    assert_equal 'priority backlog (15 boxes)', ZovosLoot.maintenance_reason(@config, ['None', 15])
    assert_equal 'maximum backlog (20 boxes)', ZovosLoot.maintenance_reason(@config, ['None', 20])

    encumbrance
    reply(cmd, 'You rummage through your backpack looking for boxes and see some wooden strongboxes.')
    assert_includes run_script, 'Unrecognized entry'
    assert_equal 1, commands.count('wealth')
  end

  def test_incomplete_or_protected_wealth_blocks_deposit
    encumbrance
    reply('wealth', 'Wealth:', 'No Kronars.', complete: false)
    assert_includes run_script('deposit 1 gold'), 'WEALTH response incomplete'
    encumbrance
    wealth(2300, "You're currently protecting:", '3 silver Kronars.')
    assert_includes run_script('deposit 1 gold'), 'Protected coins are excluded'
    refute_includes commands, 'deposit 1 gold'
  end

  def test_deposit_matches_exact_receipt_and_leaves_other_currencies_untouched
    encumbrance('Light Burden')
    wealth
    reply('deposit 2 gold', 'The clerk slides a small metal box across the counter into which you drop 2 gold Kronars.')
    wealth(300)
    encumbrance('Light Burden')
    output = run_script('deposit 2 gold')
    assert_includes output, 'Verified deposit of 2 gold kronars'
    assert_includes output, 'After: Light Burden'
    assert_equal ['encumbrance', 'wealth', 'deposit 2 gold', 'wealth', 'encumbrance'], commands
    assert Lich::Util.calls.all? { |_, retry_with_fput, _| !retry_with_fput }
  end

  def test_failed_or_mismatched_deposit_does_not_retry
    encumbrance
    wealth
    reply('deposit 2 gold', 'There is no teller here.')
    assert_includes run_script('deposit 2 gold'), 'DEPOSIT response incomplete'
    assert_equal 1, commands.count('deposit 2 gold')

    encumbrance
    wealth
    reply('deposit 2 gold', 'The clerk slides a small metal box across the counter into which you drop 2 gold Kronars.')
    wealth(1300)
    assert_includes run_script('deposit 2 gold'), 'Deposit cash change did not match'
    assert_equal 2, commands.count('deposit 2 gold')
    refute_includes @output.join, 'Verified deposit'
  end

  def test_wrong_room_and_reserve_underflow_never_send_a_deposit
    Room.current.id = 851
    assert_includes run_script('deposit 1 gold'), 'No travel attempted'
    assert_empty commands
    Room.current.id = 1900
    encumbrance
    wealth(1200)
    assert_includes run_script('deposit 1 gold'), 'less than the 300-copper'
    assert_equal %w[encumbrance wealth], commands
  end
end
