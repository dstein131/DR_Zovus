# frozen_string_literal: true

module ZovosLoot
  class Unverified < StandardError; end

  BANKS = { 'Crossing' => 'kronars', 'Riverhaven' => 'lirums', 'Shard' => 'dokoras' }.freeze
  START = '\A(?:\s|<[^>]*>)*'
  ENCUMBRANCE = /#{START}Encumbrance\s*:/
  WEALTH = /#{START}Wealth:/
  BOX_LIST = /#{START}You rummage\b/i
  CONTAINER = /\A[a-z][a-z '-]*[a-z]\z/i
  FULL_POUCH = /#{START}(?:You think the .* is too full to fit another gem into|You'd better tie it up before putting)\b/i

  module_function

  def thresholds(config)
    values = config['box_thresholds']
    unless values.is_a?(Array) && values.size == 3 && values.all? { |n| n.is_a?(Integer) && n.positive? } &&
           values.each_cons(2).all? { |left, right| left < right }
      raise Unverified, 'Expected three increasing positive box_thresholds.'
    end

    values
  end

  def snapshot(config)
    burden = capture('encumbrance', ENCUMBRANCE)
      .filter_map { |line| line[/\AEncumbrance\s*:\s*(.+)\z/, 1] }
    unless burden.size == 1 && $ENC_MAP.key?(burden.first)
      raise Unverified, 'Encumbrance category was not confirmed.'
    end

    [burden.first, box_count(config['box_source'])]
  end

  def box_count(source)
    return if source.nil?
    unless source.is_a?(String) && CONTAINER.match?(source)
      raise Unverified, 'box_source must be a verified, unique worn container selector.'
    end

    lines = capture("rummage /B my #{source}", BOX_LIST)
    replies = lines.grep(/\AYou rummage\b/i)
    return 0 if replies.size == 1 && replies.first.end_with?('but there is nothing in there like that.')

    list = replies.first[/ looking for .+? and see (.+)\.\z/, 1] if replies.size == 1
    raise Unverified, 'Dedicated lockbox container or its contents were not confirmed.' unless list

    # Check every entry, not merely the boxes the upstream parser recognized.
    entries = DRC.list_to_array(list)
    unless entries.any? && entries.all? { |entry| entry.lstrip.match?(/\Aan?\s/i) && DRC.box_list_to_adj_and_noun(entry).size == 1 }
      raise Unverified, 'Unrecognized entry in the lockbox census; count manually.'
    end

    entries.size
  end

  def maintenance_reason(config, snapshot)
    encumbrance, boxes = snapshot
    pause_at = config['pause_at_encumbrance']
    unless pause_at.is_a?(Integer) && (1..11).cover?(pause_at)
      raise Unverified, 'pause_at_encumbrance must be an integer from 1 through 11.'
    end

    normal, priority, maximum = thresholds(config)
    reasons = []
    reasons << encumbrance if $ENC_MAP.fetch(encumbrance) >= pause_at
    if boxes && boxes >= normal
      level = if boxes >= maximum then 'maximum'
              elsif boxes >= priority then 'priority'
              else 'normal'
              end
      reasons << "#{level} backlog (#{boxes} boxes)"
    end
    reasons.join('; ') unless reasons.empty?
  end

  def summary(snapshot)
    burden, boxes = snapshot
    "#{burden}; #{boxes.nil? ? 'box count not configured' : "#{boxes} boxes"}"
  end

  def wealth
    lines = capture('wealth', WEALTH)
    if lines.any? { |line| line.match?(/protecting/i) }
      raise Unverified, 'Protected coins are excluded by WEALTH; turn off coin protection yourself before counting or depositing.'
    end

    totals = {}
    lines.each do |line|
      positive = line.match?(/\A\d+\s/) && DRCM::WEALTH_COPPER_REGEX.match(line)
      empty = /\ANo (Kronars|Lirums|Dokoras)\.\z/i.match(line)
      next unless positive || empty

      currency = (positive ? positive[:currency] : empty[1]).downcase
      raise Unverified, 'WEALTH contained duplicate currency rows.' if totals.key?(currency)

      totals[currency] = positive ? positive[:coppers].to_i : 0
    end
    raise Unverified, 'WEALTH did not confirm all three currencies.' unless totals.keys.sort == BANKS.values.sort

    totals
  end

  def money_summary(totals)
    BANKS.values.map { |currency| "#{currency}: #{totals.fetch(currency)} copper" }.join(', ')
  end

  def reserve(config, currency)
    reserves = config['cash_reserve_copper']
    amount = reserves[currency] if reserves.is_a?(Hash)
    return amount if amount.is_a?(Integer) && amount.positive?

    raise Unverified, "Set a positive cash reserve for #{currency} first."
  end

  def deposit(currency, reserve, before, amount, unit)
    value = amount * DRCM::DENOMINATION_VALUES.fetch(unit)
    if before.fetch(currency) - value < reserve
      raise Unverified, "Deposit would leave less than the #{reserve}-copper #{currency} reserve."
    end
    yield

    pattern = DRBanking::Pattern::DEPOSIT_PORTION
    lines = capture("deposit #{amount} #{unit}", pattern)
    receipt = lines.filter_map { |line| pattern.match(line) }
    unless receipt.size == 1 && receipt.first[:currency].casecmp?(currency) &&
           receipt.first[:amount].to_i == amount && receipt.first[:denomination].casecmp?(unit)
      raise Unverified, 'Deposit receipt did not match; check BALANCE and WEALTH before retrying.'
    end

    after = wealth
    unless after == before.merge(currency => before.fetch(currency) - value)
      raise Unverified, "Deposit cash change did not match (#{money_summary(after)}); check BALANCE before retrying."
    end

    after
  end

  def capture(command, start)
    reply = Lich::Util.capture_command(command, start, timeout: 5, use_fput: false)
    unless reply.complete?
      raise Unverified, "#{command.split.first.upcase} response incomplete; check the game before retrying."
    end

    DRC.strip_xml(reply.lines)
  end
end
