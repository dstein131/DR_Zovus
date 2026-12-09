# frozen_string_literal: true

module ZovosEmpath
  class Unsafe < StandardError; end

  RIVALS = %w[t2 hunting-buddy combat-trainer go2 attunement crossing-training magic-training buff workorders
              carving shaping tinkering first-aid locksmithing athletics outdoorsmanship zovos-ashu
              healme healer empathylink plantheal performance safe-room pick sell-loot zovos-loot
              zovos-plant zovos-stay zovos-train zovos-guardian zovos-recover zovos-empathy].freeze
  LIMB = /\A(?:left|right) (?:arm|hand|leg)\z/
  ZERO_SHOCK = /\AYour (?:cassava )?root's life force is brimming with unblemished vigor!\z/
  PERCEIVE = /\AYour injuries include\.\.\.\z/
  PASSIVE = %w[dependency drinfomon exp-monitor afk lnet].freeze
  SHOCK_WARNING = /\A(?:\s|<[^>]+>)*You are distinctly aware that completion of this spell pattern may bring you shock\b/

  module_function

  def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)

  def capture(command, start, timeout: 5)
    unless defined?(Lich::Util) && Lich::Util.respond_to?(:capture_command)
      raise Unsafe, 'Running Lich lacks the bounded capture API. Fully restart Lich and Genie after the update before retrying.'
    end

    # With a text-mode capture Lich also matches this terminator against the
    # raw XML, so the prompt closes the reply without becoming a health row.
    reply = Lich::Util.capture_command(command, start, /<prompt/, timeout: timeout, usexml: false, use_fput: false, include_end: false)
    raise Unsafe, "#{command.split.first.upcase}: no complete reply; do not retry." unless reply.complete?

    reply.lines.map(&:strip).reject(&:empty?)
  end

  def verify_shock!
    lines = capture('touch my cassava root', /\AYour (?:cassava )?root's life force\b/)
    raise Unsafe, 'Current shock is nonzero or unknown.' unless lines.size == 1 && ZERO_SHOCK.match?(lines.first)
  end

  def check!(home, self_name, allow_wounds: false)
    raise Unsafe, 'DR Empath stream not confirmed.' unless XMLData.game.to_s.start_with?('DR') && !XMLData.name.to_s.empty? && DRStats.empath?
    raise Unsafe, 'Room unknown or changed.' unless home.is_a?(Integer) && Room.current&.id == home
    active = (Script.running + Script.hidden).map(&:name)
    busy = ((active - [self_name]) & RIVALS).first
    raise Unsafe, "#{busy} is running." if busy
    unless active.count(self_name) == 1 && (active - PASSIVE - [self_name]).empty?
      raise Unsafe, 'Another script is active. Defer the trial; do not disable safety monitors.'
    end
    raise Unsafe, 'Current shock warning; stop.' if Flags["#{self_name}-shock"]
    raise Unsafe, 'Room not confirmed clear of creatures.' unless DRRoom.npcs == []
    raise Unsafe, 'Unsafe posture, condition or vitality.' if dead? || stunned? || bleeding? || diseased? || poisoned? || webbed? ||
                                                            !standing? || checkhidden || checkinvisible || DRStats.health != 100
    # A room/skill cache surviving a stall is not evidence of a live connection.
    age = Time.now.to_f - XMLData.server_time - XMLData.server_time_offset if XMLData.server_time.is_a?(Numeric) && XMLData.server_time_offset.is_a?(Numeric)
    raise Unsafe, 'No recent game prompt.' unless age && (-2..30).cover?(age)
    injuries = XMLData.injuries
    raise Unsafe, 'Wound cache unavailable.' unless injuries.is_a?(Hash) && !injuries.empty?
    hurt = []
    injuries.each do |part, injury|
      unless injury.is_a?(Hash) && injury.values_at('wound', 'scar').all? { |v| v.is_a?(Integer) && v >= 0 }
        raise Unsafe, 'Wound cache unavailable.'
      end
      raise Unsafe, 'Dangerous or uncertain wound/scar.' if injury['scar'].positive? || injury['wound'] > 1
      hurt << part if injury['wound'].positive?
    end
    raise Unsafe, 'Dangerous or uncertain wound/scar.' if hurt.size > 1 || hurt.any? { |p| !/\A(?:left|right)(?:Arm|Hand|Leg)\z/.match?(p) }
    raise Unsafe, 'Wounded; stop at a healing checkpoint.' if !allow_wounds && !hurt.empty?
  end

  def resources?
    [DRStats.mana, DRStats.concentration].all? { |value| value.is_a?(Numeric) && value.between?(80, 100) }
  end

  # The general DRCH parsers intentionally skip unfamiliar lines. For a cast,
  # accept only a complete, recognized envelope as well as their parsed result.
  def diagnosis
    yield
    health = capture('health', /\AYour body feels\b/)
    rows = health.reject { |line| ['Your spirit feels full of life.', 'You feel fully rested.', 'You are strangely full of extra energy.'].include?(line) }
    raise Unsafe, 'HEALTH unsafe or unrecognized.' unless rows.size == 2 && rows.first == 'Your body feels at full strength.'
    clean = rows.last == 'You have no significant injuries.'
    condition = DRCH.parse_health_lines(health)
    unless !condition.poisoned && !condition.diseased && [condition.lodged, condition.parasites, condition.bleeders].all?(&:empty?)
      raise Unsafe, 'Complicated injury; handle manually.'
    end
    visible = condition.wounds.values.flatten
    unless clean || (rows.last.start_with?('You have ') && !rows.last.match?(/,|\band\b(?! bruises)/) &&
                     visible.size == 1 && (1..3).cover?(visible.first.severity) && !visible.first.scar? &&
                     !visible.first.internal? && LIMB.match?(visible.first.body_part))
      raise Unsafe, 'HEALTH did not confirm one minor external limb wound.'
    end

    yield
    lines = capture('perceive health self', PERCEIVE, timeout: 8)
    lines.pop if lines.last&.match?(/\ARoundtime:\s+\d+ sec\.\z/)
    return nil if clean && lines == ['Your injuries include...', '... no injuries to speak of.']

    unless lines.size == 3 && PERCEIVE.match?(lines.first) && lines[1].match?(/\AWounds to the (?:RIGHT|LEFT) (?:ARM|HAND|LEG):\z/) &&
           lines.last.match?(/\AFresh External: .+ -- (?:insignificant|negligible|minor)\z/)
      raise Unsafe, 'Not exactly one fresh, minor external limb wound; stop.'
    end
    wounds = DRCH.parse_perceived_health_lines(lines).wounds.values.flatten
    wound = wounds.first
    unless wounds.size == 1 && (1..3).cover?(wound.severity) && !wound.internal? && !wound.scar? &&
           LIMB.match?(wound.body_part) && (clean || visible.first.body_part == wound.body_part)
      raise Unsafe, 'HEALTH and self-perception did not confirm a recoverable limb.'
    end
    cached = XMLData.injuries.filter_map { |part, i| part if i['wound'].positive? }
    unless cached.empty? || cached == [wound.body_part.sub(/ (.)/) { Regexp.last_match(1).upcase }]
      raise Unsafe, 'Wound cache disagrees with the diagnosed limb.'
    end
    [wound.body_part, wound.severity]
  end
end
