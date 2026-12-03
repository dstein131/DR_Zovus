# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../support/lich_script'

Script = Struct.new(:vars) unless defined?(Script)
def Script.current = @current ||= new([])

XMLData = Struct.new(:game, :name).new('DR', 'Testname')
UserVars = Struct.new(:zovos_titles, :zovos_titles_scanned_at).new(nil, nil)

# Stands in for the game: each TITLE PRE LIST command pops a scripted reply.
module DRC
  class << self
    attr_accessor :replies, :sent

    def bput(command, *_patterns)
      sent << command
      replies.fetch(command.split.last, 'There are no titles')
    end
  end
end

class TitlesTest < Minitest::Test
  SCRIPT_PATH = File.expand_path('../../scripts/custom/zovos-titles.lic', __dir__)

  def setup
    @output = []
    @lines = []
    @commands = []
    @polls = 0
    DRC.replies = {}
    DRC.sent = []
    XMLData.game = 'DR'
    UserVars.zovos_titles = nil
    UserVars.zovos_titles_scanned_at = nil
    Script.current.vars.clear
  end

  def respond(line) = @output << line
  def get? = @lines.shift
  def pause(*) = @polls += 1
  def fput(command) = @commands << command
  def put(*) = flunk('Only fput and DRC.bput may send commands')

  def run_script(arguments = nil)
    Script.current.vars.replace(arguments ? [arguments] + arguments.split : [])
    eval(LichScript.source(SCRIPT_PATH), binding, SCRIPT_PATH, 1)
    @output.join("\n")
  end

  def remember(titles) = UserVars.zovos_titles = titles

  def test_scan_saves_lists_empty_categories_and_reports_unknown_ones
    DRC.replies = { 'empath' => 'The following titles', 'lore' => 'The following titles', 'bard' => 'I could not find that category' }
    @lines = ['', 'Scholar, Sage', 'Healer, Empath of the Vale.']
    output = run_script('scan')
    assert_equal 51, DRC.sent.size
    assert_equal 'title pre list blunt', DRC.sent.first
    assert_equal ['Healer', 'Empath of the Vale'], UserVars.zovos_titles['empath']
    assert_equal %w[Scholar Sage], UserVars.zovos_titles['lore']
    assert_equal [], UserVars.zovos_titles['blunt']
    refute UserVars.zovos_titles.key?('bard')
    assert_includes output, 'Saved 4 titles in 2 of 51 categories.'
    assert_includes output, 'The game did not recognize: bard'
    refute_nil UserVars.zovos_titles_scanned_at
  end

  def test_scan_stops_without_saving_when_the_list_never_arrives
    remember('lore' => ['Scholar'])
    DRC.replies = { 'blunt' => 'The following titles' }
    output = run_script('scan')
    assert_equal ['title pre list blunt'], DRC.sent, 'stops at the first failure'
    assert_equal 40, @polls, 'waits a bounded number of polls'
    assert_includes output, 'no list followed within 2 seconds. Scan stopped; nothing was saved.'
    assert_equal({ 'lore' => ['Scholar'] }, UserVars.zovos_titles)
  end

  def test_scan_stops_on_an_unexpected_reply
    DRC.replies = { 'blunt' => '' }
    output = run_script('scan')
    assert_equal 1, DRC.sent.size
    assert_includes output, 'Unexpected reply while listing blunt. Scan stopped; nothing was saved.'
    assert_nil UserVars.zovos_titles
  end

  def test_single_category_scan_keeps_other_remembered_categories
    remember('lore' => ['Scholar'])
    DRC.replies = { 'empath' => 'The following titles' }
    @lines = ['Healer']
    run_script('scan empath')
    assert_equal ['title pre list empath'], DRC.sent
    assert_equal({ 'lore' => ['Scholar'], 'empath' => ['Healer'] }, UserVars.zovos_titles)
    assert_includes run_script('scan nonsense'), 'Unknown category "nonsense"'
  end

  def test_find_and_list_read_memory_without_sending_commands
    remember('empath' => ['Healer', 'Battle Healer'], 'lore' => ['Scholar'], 'blunt' => [])
    found = run_script('find heal')
    assert_includes found, '2 remembered titles contain "heal".'
    assert_includes found, 'empath: Battle Healer'
    listed = run_script('list')
    assert_includes listed, 'lore (1): Scholar'
    refute_includes listed, 'blunt'
    assert_empty DRC.sent
    assert_empty @commands
  end

  def test_choosing_sends_one_command_only_for_an_unambiguous_title
    remember('empath' => ['Healer', 'Battle Healer'], 'lore' => ['Scholar'])
    run_script('pre healer')
    assert_equal ['title pre choose empath Healer'], @commands, 'an exact match wins over a longer one'
    run_script('post schol')
    assert_equal 'title post choose lore Scholar', @commands.last, 'a single partial match is accepted'
    ambiguous = run_script('pre heal')
    assert_includes ambiguous, '2 titles match "heal"; use the full title. Nothing was sent.'
    assert_includes run_script('pre knight'), 'No remembered title matches "knight"'
    assert_equal 2, @commands.size
  end

  def test_needs_a_scan_and_a_dragonrealms_stream
    %w[list find\ x pre\ x].each { |arguments| assert_includes run_script(arguments), 'Run ;zovos-titles scan first.' }
    assert_includes run_script, 'Usage: ;zovos-titles scan'
    XMLData.game = 'GS4'
    assert_includes run_script('scan'), 'No active DragonRealms character stream.'
    assert_empty DRC.sent
    assert_empty @commands
  end
end
