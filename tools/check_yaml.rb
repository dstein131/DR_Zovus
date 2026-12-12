# frozen_string_literal: true

require 'psych'

Dir.chdir(File.expand_path('..', __dir__)) do
  files = Dir.glob('{profiles,character,.github/workflows}/**/*.{yaml,yml}').sort
  files.each { |file| Psych.parse_stream(File.read(file, encoding: 'UTF-8'), filename: file) }

  # Zovos-setup.yaml is read by every script, so each top-level key is reviewed
  # against the installed DR-Scripts before it is allowed here.
  reviewed_keys = %w[bankbot_enabled buff_spells cambrinth cambrinth_cap friends gear gear_sets gem_pouch_adjective gem_pouch_noun
                     magic_training_room perceive_health_rooms pick_live_boxes sell_loot_bundle sell_loot_money_on_hand sell_loot_pouch
                     sell_loot_skip_bank sell_loot_skip_exchange textbook training_box_list training_spells waggle_sets]
  %w[profiles/Zovos-setup.yaml].each do |profile|
    documents = Psych.parse_stream(File.read(profile, encoding: 'UTF-8'), filename: profile).children
    settings = Psych.safe_load_file(profile, permitted_classes: [Symbol], permitted_symbols: %i[name adjective is_worn])
    abort "#{profile}: expected a single mapping." unless documents.size == 1 && settings.is_a?(Hash)

    unreviewed = settings.keys - reviewed_keys
    unless unreviewed.empty?
      abort "#{profile}: unreviewed keys #{unreviewed.join(', ')}. Review them against installed DR-Scripts, then add them to tools/check_yaml.rb."
    end
  end

  puts "YAML syntax passed for #{files.size} files; starter profile uses only reviewed keys."
end
