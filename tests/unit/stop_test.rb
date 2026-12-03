# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../support/lich_script'

# Offline: T2 and hunting-buddy are stand-ins.
class Script
  class << self
    attr_accessor :running

    def running?(name) = running.include?(name)
  end
end

class StopTest < Minitest::Test
  SCRIPT_PATH = File.expand_path('../../scripts/custom/zovos-stop.lic', __dir__)
  Asked = Struct.new(:count) do
    def stop_hunting = self.count += 1
    def shutdown = self.count += 1
  end

  def setup
    @output = []
    $HUNTING_BUDDY = Asked.new(0)
    $T2 = Asked.new(0)
  end

  def teardown
    $HUNTING_BUDDY = nil
    $T2 = nil
  end

  def respond(line) = @output << line
  def put(*) = flunk('zovos-stop must not send game commands')
  def fput(*) = flunk('zovos-stop must not send game commands')
  def stop_script(*) = flunk('zovos-stop asks; it does not kill scripts')

  def run_script
    eval(LichScript.source(SCRIPT_PATH), binding, SCRIPT_PATH, 1)
    @output.join("\n")
  end

  def test_asks_the_hunt_to_end_and_t2_to_stop_after_the_block
    Script.running = %w[t2 zovos-train hunting-buddy combat-trainer]
    assert_includes run_script, 'Asked T2 to stop after the current block and hunting-buddy to end the hunt and walk back.'
    assert_equal [1, 1], [$HUNTING_BUDDY.count, $T2.count]
  end

  def test_asks_only_what_is_running_and_ignores_stale_handles
    Script.running = %w[t2 zovos-train attunement]
    assert_includes run_script, 'Asked T2 to stop after the current block.'
    assert_equal [0, 1], [$HUNTING_BUDDY.count, $T2.count], 'a finished hunt leaves $HUNTING_BUDDY behind'
    Script.running = []
    assert_includes run_script, 'Neither T2 nor hunting-buddy is running; nothing to stop.'
    assert_equal [0, 1], [$HUNTING_BUDDY.count, $T2.count]
  end

  def test_warns_when_a_running_script_has_no_shutdown_handle
    Script.running = %w[t2 hunting-buddy]
    $HUNTING_BUDDY = nil
    report = run_script
    assert_includes report, 'Asked T2 to stop after the current block.'
    assert_includes report, '[WARN] [zovos-stop] Could not request an orderly stop from hunting-buddy'
    refute_includes report, 'nothing to stop'
  end
end
