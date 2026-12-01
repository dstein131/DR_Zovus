# frozen_string_literal: true

# Offline training coverage audit. Reads YAML/text files only; never connects
# to DragonRealms or Lich.
#
#   ruby tools/training_audit.rb import --exp-all exp.txt --character Zovos \
#        --captured-utc 2026-12-01T17:12:00Z --output character/snapshots/2026-12-01T1712Z.yaml
#   ruby tools/training_audit.rb report --snapshot snap.yaml --profile profiles/Zovos-setup.yaml \
#        --profile profiles/Zovos-t2.yaml [--base path/to/base.yaml] [--output report.md]
#   ruby tools/training_audit.rb report --before a.yaml --after b.yaml --profile ...

require 'optparse'
require_relative 'lib/training_audit'

options = { profiles: [] }
command = ARGV.shift
parser = OptionParser.new do |o|
  o.banner = 'Usage: ruby tools/training_audit.rb (import|report) [options]'
  o.on('--exp-all PATH', 'Pasted EXP ALL text to import') { |v| options[:exp_all] = v }
  o.on('--character NAME', 'Character name recorded in an imported snapshot') { |v| options[:character] = v }
  o.on('--captured-utc TIME', 'ISO-8601 UTC capture time for an imported snapshot') { |v| options[:captured_utc] = v }
  o.on('--snapshot PATH', 'Snapshot YAML for a single-point report') { |v| options[:snapshot] = v }
  o.on('--before PATH', 'Earlier snapshot YAML') { |v| options[:before] = v }
  o.on('--after PATH', 'Later snapshot YAML') { |v| options[:after] = v }
  o.on('--profile PATH', 'Profile YAML in load order (repeatable)') { |v| options[:profiles] << v }
  o.on('--base PATH', 'Installed base.yaml, read-only, to include inherited defaults') { |v| options[:base] = v }
  o.on('--trainers PATH', 'Skill trainer map (default tools/data/skill-trainers.yaml)') { |v| options[:trainers] = v }
  o.on('--tdp PATH', 'TDP assumptions (default tools/data/tdp-assumptions.yaml)') { |v| options[:tdp] = v }
  o.on('--output PATH', 'Write output here instead of stdout') { |v| options[:output] = v }
end
parser.parse!(ARGV)

data_dir = File.join(__dir__, 'data')
write = lambda do |text|
  if options[:output]
    File.write(options[:output], text, encoding: 'UTF-8')
    warn "Wrote #{options[:output]}"
  else
    puts text
  end
end

begin
  case command
  when 'import'
    abort 'import requires --exp-all PATH' unless options[:exp_all]
    warn 'WARN: no --captured-utc given; the snapshot will have an unknown capture time' unless options[:captured_utc]
    Time.iso8601(options[:captured_utc]) if options[:captured_utc]
    snapshot = TrainingAudit::ExpAllParser.parse(File.read(options[:exp_all], encoding: 'UTF-8'),
                                                 character: options[:character], captured_utc: options[:captured_utc])
    write.call(Psych.dump(snapshot))
  when 'report'
    abort 'report requires at least one --profile' if options[:profiles].empty?
    trainers = TrainingAudit::TrainerMap.load(options[:trainers] || File.join(data_dir, 'skill-trainers.yaml'))
    tdp = TrainingAudit::TdpModel.load(options[:tdp] || File.join(data_dir, 'tdp-assumptions.yaml'))
    profile = TrainingAudit::Profile.load(options[:profiles], base: options[:base])
    comparison = nil
    snapshot = nil
    if options[:before] || options[:after]
      abort 'report needs both --before and --after for a comparison' unless options[:before] && options[:after]
      comparison = TrainingAudit::Comparison.new(TrainingAudit::Snapshot.load(options[:before]),
                                                 TrainingAudit::Snapshot.load(options[:after]))
    elsif options[:snapshot]
      snapshot = TrainingAudit::Snapshot.load(options[:snapshot])
    else
      warn 'WARN: no snapshot supplied; ranks and learning states will be unknown'
    end
    report = TrainingAudit::Report.new(snapshot: snapshot, profile: profile, trainer_map: trainers,
                                       comparison: comparison, tdp_model: tdp)
    write.call(report.to_markdown)
  else
    abort parser.help
  end
rescue TrainingAudit::Error, Psych::Exception, Errno::ENOENT, ArgumentError => e
  abort "ERROR: #{e.message}"
end
