# frozen_string_literal: true

require_relative 'zovos-block-record'

module ZovosLoot
  class Unverified < StandardError; end

  BANKS = { 'Crossing' => 'kronars', 'Riverhaven' => 'lirums', 'Shard' => 'dokoras' }.freeze
  START = '\A(?:\s|<[^>]*>)*'
  ENCUMBRANCE = /#{START}Encumbrance\s*:/
  WEALTH = /#{START}Wealth:/
  BOX_LIST = /#{START}You rummage\b/i
  CONTAINER = /\A[a-z][a-z '-]*[a-z]\z/i
  FULL_POUCH = /#{START}(?:You think the .* is too full to fit another gem into|(?:You've already got a wealth of gems in there!\s+)?You'd better tie it up before putting)\b/i

  module_function

  def thresholds(config)
    values = config['box_thresholds']
    unless values.is_a?(Array) && values.size == 3 && values.all? { |n| n.is_a?(Integer) && n.positive? } &&
           values.each_cons(2).all? { |left, right| left < right }
      raise Unverified, 'Expected three increasing positive box_thresholds.'
    end

    values
  end

  def verified_shadow_servants?(roster)
    return false unless defined?(Lich::DragonRealms::Creature) && roster.all? { |noun| 'servant'.casecmp?(noun) }

    creatures = Lich::DragonRealms::Creature.in_room(:not_dead)
    creatures.size == roster.size && creatures.all? do |creature|
      /\A(?:a )?morose Shadow Servant\z/i.match?(creature.name) && creature.crtr_flags? && !creature.ever_hostile?
    end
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

  def capture_reply(command, start, **options)
    unless defined?(Lich::Util) && Lich::Util.respond_to?(:capture_command)
      raise Unverified, 'Running Lich lacks the bounded capture API. Fully restart Lich and Genie after the update before retrying.'
    end

    Lich::Util.capture_command(command, start, timeout: 5, use_fput: false, **options)
  end

  def capture(command, start)
    reply = capture_reply(command, start)
    unless reply.complete?
      raise Unverified, "#{command.split.first.upcase} response incomplete; check the game before retrying."
    end

    DRC.strip_xml(reply.lines)
  end

  # Unlike matching a success prefix, keep the whole visible reply: a failure
  # or a second mechanism must not be hidden by a later, familiar sentence.
  def strict_reply(command)
    reply = capture_reply(command, /\S/, include_end: false, usexml: false)
    raise Unverified, "#{command.split.first.upcase} reply incomplete. Check before another action." unless reply.complete?

    lines = reply.lines.map(&:strip).reject(&:empty?)
    lines.pop if lines.last&.match?(/\ARoundtime: \d+ sec\.\z/i)
    lines
  end

  def pouch_route(ready)
    ready.call
    route = strict_reply('store gems')
    name = route.first[/\Agems:\s+an? ([a-z][a-z -]*gem pouch)\z/i, 1] if route.one?
    raise Unverified, 'STORE GEMS did not identify one named gem pouch. Leave routing unchanged.' unless name

    ready.call
    search = capture_reply('inv search pouch', /#{START}You rummage about your person/)
    raise Unverified, 'Pouch inventory search incomplete.' unless search.complete?
    matching = search.lines.select { |line| DRC.strip_xml([line]).first.to_s.match?(/\A(?:an?|some) #{Regexp.escape(name)} is /i) }
    worn = Array(GameObj.inv).select { |obj| obj.name.to_s.casecmp?(name) }
    id = worn.first.id.to_s if worn.one?
    # INV SEARCH upserts GameObj entries, so the cached id must also be the
    # clickable link on this fresh worn row, not just a matching cached name.
    unless matching.one? && id&.match?(/\A[1-9]\d*\z/) &&
           matching.first.match?(%r{<d cmd=['"](?:get|remove) \##{id}['"]>[^<>]+</d> is being worn\.}i)
      raise Unverified, 'STORE destination is not one uniquely identified worn pouch. Check duplicates and XML inventory links.'
    end

    ref = "##{worn.first.id}"
    ready.call
    look = strict_reply("look #{ref}")
    return "STORE GEMS: #{name} (#{ref}) is tied. Stop; use another verified empty, untied pouch." if look.include?("The #{name} has been tied off.")

    unless look == ["The #{name} is made for easy storage of gems, and is used by gemshops everywhere to handle bulk transactions."]
      raise Unverified, 'Pouch construction or tie state unconfirmed. Inspect manually; no route change.'
    end
    ready.call
    contents = strict_reply("look in #{ref}")
    unless contents == ['There is nothing in there.']
      raise Unverified, 'Routed pouch is not confirmed open and completely empty. Inspect manually.'
    end
    "STORE GEMS: #{name} (#{ref}), worn, open and empty. Confirm one ordinary gem by manual STOW before hunting; no route changed."
  end

  def record_session(directory, character, workflow, started, seconds, outcome)
    return unless directory && character.match?(/\A[a-z][a-z'-]*\z/i)

    path = File.join(directory, "zovos-train-#{character}.jsonl")
    record = { 'v' => 2, 'character' => character, 'label' => "Loot: #{workflow}", 'command' => "zovos-loot #{workflow}",
               'suffix' => 't2', 'started_utc' => started.utc.strftime('%Y-%m-%dT%H:%M:%SZ'), 'duration_s' => seconds,
               'maintenance_s' => seconds, 'result' => 'maintenance_session', 'stop_reason' => "#{workflow}: #{outcome}",
               'progress' => 'unknown', 'targets' => [], 'skills' => {} }
    ZovosBlockRecord.append(path, record)
  end
end
