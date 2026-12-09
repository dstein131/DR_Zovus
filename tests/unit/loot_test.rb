# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../support/lich_script'
require_relative '../../tools/lib/training_audit'

SCRIPT_DIR = File.expand_path('../../scripts', __dir__)
require_relative '../../scripts/custom/zovos-loot-support'
require_relative '../../scripts/custom/zovos-empath-support'

$ENC_MAP = { 'None' => 0, 'Light Burden' => 1, 'Somewhat Burdened' => 2 }.freeze
XMLData = Struct.new(:game, :injuries, :name, :server_time, :server_time_offset).new('DR', {}, 'Testname', 0, 0)
DRStats = Struct.new(:health, :empath?).new(100, true)
DRRoom = Struct.new(:npcs, :pcs).new([], [])
Room = Struct.new(:current).new(Struct.new(:id).new(1900))
GameObj = Struct.new(:right_hand, :left_hand, :inv).new
LootItem = Struct.new(:id, :name, :noun)
Flags = {}
def Flags.add(name, _pattern) = self[name] = false

module LootCondition
  def dead? = false
  def stunned? = false
  def bleeding? = false
  def webbed? = false
  def standing? = true
  def diseased? = false
  def poisoned? = false
  def checkrt = 0
  def checkhidden = false
  def checkinvisible = false
end
ZovosEmpath.extend(LootCondition)

class Script
  def self.current = (@current ||= Struct.new(:vars, :name).new([], 'zovos-loot'))
  def self.running?(_name) = false
  def self.running = [current]
  def self.hidden = []
end

module Lich
  module Util
    Reply = Struct.new(:lines, :complete?)
    class << self
      attr_accessor :calls, :replies, :after_command

      def capture_command(command, pattern, _finish = /<prompt/, use_fput:, timeout:, **_options)
        calls << [command, use_fput, timeout]
        lines, complete = replies.fetch(command).shift || raise("Unscheduled command: #{command}")
        after_command&.call(command)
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
  include LootCondition

  SCRIPT_PATH = File.expand_path('../../scripts/custom/zovos-loot.lic', __dir__)

  def setup
    Room.current.id = 1900
    DRRoom.pcs = []
    XMLData.game = 'DR'
    XMLData.server_time = Time.now.to_f
    XMLData.injuries = { 'rightArm' => { 'wound' => 0, 'scar' => 0 } }
    @output = []
    @blacklist = []
    @handoff = nil
    Flags.clear
    GameObj.right_hand = LootItem.new('41', 'wooden strongbox', 'strongbox')
    GameObj.left_hand = LootItem.new(nil, 'Empty', nil)
    GameObj.inv = []
    @config = { 'box_source' => nil, 'pause_at_encumbrance' => 1, 'box_thresholds' => [10, 15, 20],
                'cash_reserve_copper' => { 'kronars' => 300, 'lirums' => 300, 'dokoras' => 300 } }
    Lich::Util.calls = []
    Lich::Util.after_command = nil
    Lich::Util.replies = Hash.new { |hash, key| hash[key] = [] }
  end

  def respond(line)
    @output << line
    @handoff&.call if line.include?('Within 20 seconds')
  end

  def get_settings(_suffixes)
    Struct.new(:loot_maintenance, :safe_room, :pick).new(@config, 1900, { 'trap_blacklist' => @blacklist })
  end

  def get_data(name)
    if name == 'picking'
      return Struct.new(:picking).new({ 'disarm_succeeded' => { 'laughgas' => 'you wedge a small stick between the tiny hammer and the tube' },
                                        'trap_sprung' => ['liquid shadows'], 'disarm_retry' => ['You doubt you\'ll be this lucky every time'],
                                        'disarm_identify_failed' => ['something to shift'], 'pick_retry' => ['fails to teach you anything'] })
    end
    { 'Crossing' => { 'currency' => 'kronars', 'deposit' => { 'id' => 1900 } } }
  end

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

  def test_report_and_pouch_check_stop_when_the_running_lich_lacks_capture
    capture = Lich::Util.method(:capture_command)
    Lich::Util.singleton_class.undef_method(:capture_command)

    assert_includes run_script, 'Fully restart Lich and Genie'
    @output.clear
    assert_includes run_script('pouch'), 'Fully restart Lich and Genie'
    assert_empty commands
  ensure
    Lich::Util.define_singleton_method(:capture_command, capture)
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

  def glance(left = 'nothing')
    reply('glance', "You glance down to see a reinforced wooden strongbox in your right hand and #{left} in your left hand.")
  end

  def shock
    reply('touch my cassava root', "Your cassava root's life force is brimming with unblemished vigor!")
  end

  GAS = 'Examining the box for traps reveals a tiny glass tube filled with a black gaseous substance of some sort and a tiny hammer at the ready to do what it was designed for.'
  CLEAR = 'You see a shattered glass tube with a tiny hammer inside the lock. You deem it quite safe.'
  TRAP_ID = 'disarm #41 identify'
  LOCK_ID = 'pick #41 identify with lockpick'

  def start_with_disarmed_box
    glance
    shock
    reply(TRAP_ID, CLEAR)
    @handoff = -> { GameObj.left_hand = LootItem.new('72', 'ordinary lockpick', 'lockpick') }
    glance('an ordinary lockpick')
    shock
    reply(TRAP_ID, CLEAR)
  end

  def test_one_approved_box_process_never_advances_to_looting_or_disposal
    glance
    shock
    reply(TRAP_ID, GAS, 'An aged grandmother could defeat this trap in her sleep.', 'Roundtime: 2 sec.')
    reply('disarm #41 careful', 'You wedge a small stick between the tiny hammer and the tube.')
    reply(TRAP_ID, CLEAR)
    @handoff = -> { GameObj.left_hand = LootItem.new('72', 'ordinary lockpick', 'lockpick') }
    glance('an ordinary lockpick')
    shock
    reply(TRAP_ID, CLEAR)
    reply(LOCK_ID, 'This lock is a laughable matter, you could do it blindfolded!')
    reply('pick #41 careful with lockpick', 'You remove your lockpick and open and remove the lock.')
    reply(TRAP_ID, CLEAR)
    reply(LOCK_ID, "It's not even locked, why bother?")
    contents = 'In the wooden strongbox you see a gemstone.'
    reply('open #41', contents)
    reply('look in #41', contents)
    assert_includes run_script('box process 41'), "Not empty: #{contents}"
    assert_equal ['glance', 'touch my cassava root', TRAP_ID, 'disarm #41 careful', TRAP_ID, 'glance', 'touch my cassava root',
                  TRAP_ID, LOCK_ID, 'pick #41 careful with lockpick', TRAP_ID, LOCK_ID, 'open #41', 'look in #41'], commands
    assert Lich::Util.calls.all? { |_, fput, timeout| fput == false && timeout == 5 }
  end

  def test_disarmed_box_with_another_lock_is_never_opened
    start_with_disarmed_box
    reply(LOCK_ID, 'An aged grandmother could open this in her sleep.')
    reply('pick #41 careful with lockpick', 'You remove your lockpick and open and remove the lock.', 'You discover another lock protecting the strongbox.')
    assert_includes run_script('box process 41'), 'Pick result uncertain'
    refute_includes commands, 'open #41'
    assert_equal 1, commands.count('pick #41 careful with lockpick')
  end

  def test_conflicting_disarm_receipt_never_reaches_the_handoff
    glance
    shock
    reply(TRAP_ID, GAS, 'An aged grandmother could defeat this trap in her sleep.')
    reply('disarm #41 careful', 'You wedge a small stick between the tiny hammer and the tube. You doubt you\'ll be this lucky every time.')
    assert_includes run_script('box process 41'), 'Disarm result uncertain'
    assert_equal 1, commands.count(TRAP_ID)
    refute_includes @output.join, 'Within 20 seconds'
  end

  def test_unrecognized_or_unsafe_identification_is_not_a_disarm
    [[GAS, 'You think this trap is precisely at your skill level.'],
     [GAS, 'An aged grandmother could defeat this trap in her sleep.', 'The trap shifts.'],
     ['A voice says, "An aged grandmother could defeat this trap in her sleep."']].each do |lines|
      glance
      shock
      reply(TRAP_ID, *lines)
      assert_includes run_script('box process 41'), 'Leave the box intact'
    end
    @blacklist << 'laughgas'
    glance
    shock
    reply(TRAP_ID, GAS, 'An aged grandmother could defeat this trap in her sleep.')
    assert_includes run_script('box process 41'), 'Blacklisted'
    refute_includes commands, 'disarm #41 careful'
  end

  def test_same_name_box_swap_during_handoff_does_not_rebind_or_pick
    glance
    shock
    reply(TRAP_ID, CLEAR)
    @handoff = -> { GameObj.right_hand.id = '99'; GameObj.left_hand = LootItem.new('72', 'ordinary lockpick', 'lockpick') }
    assert_includes run_script('box process 41'), 'Right-hand box changed'
    assert_equal ['glance', 'touch my cassava root', TRAP_ID], commands
  end

  def test_lockpick_handoff_expires_without_fetching_equipment_or_touching_the_lock
    glance
    shock
    reply(TRAP_ID, CLEAR)
    define_singleton_method(:pause) { |_seconds| }
    assert_includes run_script('box process 41'), 'handoff expired'
    assert_equal ['glance', 'touch my cassava root', TRAP_ID], commands
    refute Flags.key?('zovos-loot-shock')
  end

  def test_room_shock_and_injury_interrupt_box_work
    DRRoom.pcs = ['Guest']
    assert_includes run_script('box process 41'), 'no other PCs'
    DRRoom.pcs.clear
    glance
    reply('touch my cassava root', "Your cassava root's life force is waning.")
    assert_includes run_script('box process 41'), 'shock'
    refute_includes commands, TRAP_ID
    glance
    shock
    reply(TRAP_ID, GAS, 'An aged grandmother could defeat this trap in her sleep.')
    Lich::Util.after_command = ->(cmd) { XMLData.injuries['rightArm']['wound'] = 1 if cmd == TRAP_ID }
    assert_includes run_script('box process 41'), 'unsafe'
    refute_includes commands, 'disarm #41 careful'
  end

  def test_look_requires_same_held_id_and_exact_empty_reply
    assert_includes run_script('box inspect 42'), 'numeric ID must match'
    assert_empty commands
    glance
    reply('look in #41', 'There is nothing in there like that.')
    assert_includes run_script('box inspect 41'), 'Cannot verify'
    glance
    reply('look in #41', 'There is nothing in there.')
    assert_includes run_script('box inspect 41'), 'empty. Box retained'
    assert_equal ['glance', 'look in #41'] * 2, commands
  end

  def routed_pouch(*extra, id: '88')
    reply('store gems', '            gems:  a purple gem pouch')
    reply('inv search pouch', 'You rummage about your person, looking for something...',
          "<d cmd='get ##{id}'>A purple gem pouch</d> is being worn.", *extra)
    GameObj.inv = [LootItem.new('88', 'purple gem pouch', 'pouch')]
  end

  def test_tied_pouch_is_not_opened_and_duplicate_or_stale_routes_are_not_verified
    routed_pouch
    reply('look #88', 'The purple gem pouch has been tied off.', 'The purple gem pouch is made for easy storage of gems, and is used by gemshops everywhere to handle bulk transactions.')
    assert_includes run_script('pouch'), 'is tied'
    routed_pouch("<d cmd='get #89 in #77'>A purple gem pouch</d> is in a woven backpack.")
    assert_includes run_script('pouch'), 'not one uniquely identified'
    routed_pouch(id: '89')
    run_script('pouch')
    assert_equal 1, commands.count('look #88')
    refute_includes commands, 'look in #88'
  end

  def test_only_open_empty_verified_pouch_can_proceed_to_a_manual_stow_test
    routed_pouch
    reply('look #88', 'The purple gem pouch is made for easy storage of gems, and is used by gemshops everywhere to handle bulk transactions.')
    reply('look in #88', 'There is nothing in there.')
    assert_includes run_script('pouch'), 'worn, open and empty'
    assert_equal ['store gems', 'inv search pouch', 'look #88', 'look in #88'], commands
  end

  def test_maintenance_time_uses_training_schema_without_recording_command_arguments
    records = []
    original = ZovosBlockRecord.method(:append)
    ZovosBlockRecord.define_singleton_method(:append) { |path, record| records << [path, record] }
    Object.const_set(:DATA_DIR, __dir__)
    Room.current.id = 1
    run_script('deposit 1234 gold')
    path, record = records.fetch(0)
    assert_equal 'zovos-train-Testname.jsonl', File.basename(path)
    assert_equal ['maintenance_session', 'zovos-loot deposit', 'deposit: stopped at guard or unverified response'],
                 record.values_at('result', 'command', 'stop_reason')
    assert_kind_of Numeric, record['duration_s']
    assert_equal record['duration_s'], record['maintenance_s']
    refute_includes record.to_s, '1234'
    XMLData.game = 'GS'
    run_script
    assert_equal 1, records.size
  ensure
    Object.send(:remove_const, :DATA_DIR)
    ZovosBlockRecord.define_singleton_method(:append, original)
  end
end
