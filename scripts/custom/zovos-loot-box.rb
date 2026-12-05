# frozen_string_literal: true

module ZovosLoot
  # One approved right-hand box; no shared trap/lock state, bulk operations
  # or cleanup commands. All outcomes other than a positive match stop here.
  class HeldBox
    ID = /\A[1-9]\d{0,15}\z/
    ACTIONS = %w[identify process inspect].freeze
    EASY_TRAP = ['An aged grandmother could defeat this trap in her sleep.',
                 'This trap is a laughable matter, you could do it blindfolded!'].freeze
    EASY_LOCK = ['An aged grandmother could open this in her sleep.',
                 'This lock is a laughable matter, you could do it blindfolded!'].freeze
    UNLOCKED = ["It's not even locked, why bother?"].freeze

    def initialize(action, id, blacklist:, picking:, guard:, ready:, log:, sleep:)
      @action, @id, @blacklist, @picking = action, id, blacklist, picking
      @guard, @ready, @log, @sleep = guard, ready, log, sleep
    end

    def run
      @guard.call
      @right, @left = hands
      id, name, noun = @right
      unless ID.match?(id) && (@id.nil? || id == @id) && name.split.last == noun &&
             DRC.box_list_to_adj_and_noun(name).size == 1
        raise Unverified, 'Hold the exact hunting box from the verified source in your right hand; its numeric ID must match.'
      end
      @ref = "##{id}"
      check_glance
      return "Held hunting-box candidate: #{name}, ID #{id}. Verify its origin and identity yourself." unless @action
      return inspect_contents if @action == 'inspect'
      raise Unverified, 'Start trap work with an empty left hand.' unless empty?(@left)

      check_shock
      trap = identify_trap
      return "Trap identification only: #{trap}. No disarm attempted." if @action == 'identify'

      if trap != :clear
        raise Unverified, "Blacklisted #{trap} trap. Leave box intact." if @blacklist.include?(trap)
        key = trap == 'frog' ? 'curse' : trap # base-picking shares the rune response
        success = @picking['disarm_succeeded'][key]
        raise Unverified, 'Installed trap success data unavailable; no disarm.' unless success.is_a?(String) && !success.empty?

        result = command("disarm #{@ref} careful")
        one_acknowledgment!(result, success, 'Disarm')
        require_clear_trap
      end

      wait_for_pick
      check_shock
      require_clear_trap
      lock = command("pick #{@ref} identify with lockpick")
      unless lock == UNLOCKED
        raise Unverified, 'Lock difficulty unknown or above the two easiest bands. No pick attempt.' unless EASY_LOCK.include?(lock.join(' '))

        result = command("pick #{@ref} careful with lockpick")
        one_acknowledgment!(result, 'you remove your lockpick and open and remove the lock', 'Pick')
        require_clear_trap
        unless command("pick #{@ref} identify with lockpick") == UNLOCKED
          raise Unverified, 'Another lock or unverified unlock. No OPEN.'
        end
      end
      opened = command("open #{@ref}")
      unless opened.one? && (opened.first == 'That is already open.' || contents_line?(opened.first))
        raise Unverified, 'Open result uncertain. Check the held box manually.'
      end
      inspect_contents
    end

    private

    def hands
      [GameObj.right_hand, GameObj.left_hand].map { |obj| [obj&.id.to_s, obj&.name.to_s, obj&.noun.to_s] }
    end

    def empty?(hand) = hand[0].empty? && hand[1] == 'Empty'
    def pick?(hand) = ID.match?(hand[0]) && hand[0] != @right[0] && hand[2] == 'lockpick'

    def check_glance
      lines = command('glance')
      held = lines.first&.match(/\AYou glance down to see an? (.+?) in your right hand(?: and (.+?) in your left hand)?\.\z/) if lines.one?
      left = held && held[2]
      unless held && held[1].split.last(2) == @right[1].split.last(2) && DRC.box_list_to_adj_and_noun(held[1]) == DRC.box_list_to_adj_and_noun(@right[1]) &&
             ((empty?(@left) && [nil, 'nothing'].include?(left)) || (pick?(@left) && left.to_s.split.last == 'lockpick'))
        raise Unverified, 'Fresh GLANCE and held box/pick identity did not agree. Check both hands.'
      end
      raise Unverified, 'Full description of the box changed.' if @display && @display != held[1]
      @display = held[1]
    end

    def command(text)
      @ready.call
      raise Unverified, 'Held item identity changed. No further commands.' unless hands == [@right, @left]
      lines = ZovosLoot.strict_reply(text)
      @guard.call
      raise Unverified, 'Held item identity changed. No further commands.' unless hands == [@right, @left]
      lines
    end

    def check_shock
      @ready.call
      ZovosEmpath.verify_shock!
    rescue ZovosEmpath::Unsafe => e
      raise Unverified, e.message
    end

    def wait_for_pick
      @ready.call
      raise Unverified, 'Hands changed before lockpick handoff.' unless hands == [@right, @left]
      @log.call("Keep #{@ref} in your right hand. Within 20 seconds put your chosen loose lockpick in your empty LEFT hand, or cancel.")
      until_time = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 20
      100.times do
        @guard.call
        raise Unverified, 'Lockpick handoff expired. Box retained.' if Process.clock_gettime(Process::CLOCK_MONOTONIC) >= until_time
        right, left = hands
        raise Unverified, 'Right-hand box changed during handoff.' unless right == @right
        if pick?(left)
          @left = left
          check_glance
          return
        end
        raise Unverified, 'Unexpected left-hand item during handoff.' unless empty?(left)
        @sleep.call(0.2)
      end
      raise Unverified, 'Lockpick handoff expired. Box retained.'
    end

    def identify_trap
      text = command("disarm #{@ref} identify").join(' ').gsub(/ +/, ' ')
      # Limit variable text to this box's display name, material+noun or noun.
      box = Regexp.union([@display, @right[1], @right[1].split.last(2).join(' '), @right[2], 'box'].uniq)
      cleared = [
        /\AA bent needle sticks harmlessly out from its hidden compartment near the lock\.\z/,
        /\AYou notice a tiny hole near the lock which has been stuffed with dirt rendering the trap harmless\.\z/,
        /\AYou see a shattered glass tube with a tiny hammer inside the lock\. You deem it quite safe\.\z/,
        /\AYou see a lumpy green rune pushed deep within the #{box}\. It seems far enough away from the lock to be harmless\.\z/,
        /\AYou see nothing of interest in the #{box}\. It seems harmless\.\z/
      ]
      return :clear if cleared.any? { |pattern| pattern.match?(text) }

      easy = EASY_TRAP.find { |difficulty| text.end_with?(" #{difficulty}") }
      if easy
        description = text.delete_suffix(" #{easy}")
        supported = {
          'laughgas' => /\AExamining the #{box} for traps reveals a tiny glass tube filled with a black gaseous substance of some sort and a tiny hammer at the ready to do what it was designed for\.\z/,
          'frog' => /\AWhile checking the #{box} with a careful eye, you notice a lumpy green rune hidden inside the #{box} near the lock\.\z/,
          'shadowling' => /\AWhile scanning the #{box} with a careful eye, you notice a small black crystal deep in the shadows of the #{box}\.\z/
        }
        type = supported.find { |_key, pattern| pattern.match?(description) }
        return type.first if type
      end
      raise Unverified, 'Trap unknown, higher difficulty, injurious or multiple. Leave the box intact.'
    end

    def require_clear_trap
      raise Unverified, 'Fresh identification did not confirm a disarmed trap. No further lock/open attempt.' unless identify_trap == :clear
    end

    def one_acknowledgment!(lines, phrase, step)
      if lines.one?
        line = lines.first.downcase
        warning = %w[trap_sprung disarm_retry disarm_identify_failed pick_retry].any? do |key|
          @picking[key].any? { |text| line.include?(text.downcase) }
        end
        return if !warning && line.match?(/\A(?:you|with|using|carefully|feeling|moving|after)\b/) &&
                  !line.match?(/"|\b(?:but|however)\b|not (?:yet )?fully disarmed|another (?:lock|trap)|more to torment|something to shift/) &&
                  line.include?(phrase.downcase)
      end

      raise Unverified, "#{step} result uncertain or additional mechanism. Check the box manually; no retry."
    end

    def contents_line?(line)
      name = Regexp.union([@display, @right[1], @right[1].split.last(2).join(' '), @right[2]].uniq)
      line.match?(/\AIn the #{name} you see .+\.\z/i)
    end

    def inspect_contents
      lines = command("look in #{@ref}")
      if lines == ['There is nothing in there.']
        "Fresh LOOK IN confirms #{@ref} empty. Box retained; no disposal."
      elsif lines.one? && contents_line?(lines.first)
        "Not empty: #{lines.first} Nothing removed. Inspect and approve each item yourself."
      else
        raise Unverified, 'Cannot verify open contents or emptiness. Leave the box and contents intact.'
      end
    end
  end
end
