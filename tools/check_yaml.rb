# frozen_string_literal: true

require 'psych'

Dir.chdir(File.expand_path('..', __dir__)) do
  files = Dir.glob('{profiles,character,.github/workflows}/**/*.{yaml,yml}').sort
  files.each { |file| Psych.parse_stream(File.read(file, encoding: 'UTF-8'), filename: file) }

  profile = 'profiles/Zovos-setup.yaml'
  documents = Psych.parse_stream(File.read(profile, encoding: 'UTF-8'), filename: profile).children
  unless documents.size == 1 && Psych.safe_load_file(profile) == {}
    abort "#{profile}: this baseline allows only an empty mapping. Review new keys against pinned upstream first."
  end

  puts "YAML syntax passed for #{files.size} files; starter profile is a single empty mapping."
end
