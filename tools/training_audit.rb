# frozen_string_literal: true

# Offline training coverage audit. Reads YAML/text files only; never connects
# to DragonRealms or Lich.
#
#   ruby tools/training_audit.rb import --exp-all exp.txt --character Zovos \
#        --captured-utc 2026-12-01T17:12:00Z --output character/snapshots/2026-12-01T1712Z.yaml
#   ruby tools/training_audit.rb report --snapshot snap.yaml --profile profiles/Zovos-setup.yaml \
#        --profile profiles/Zovos-t2.yaml [--base path/to/base.yaml] [--output report.md]
#   ruby tools/training_audit.rb report --before a.yaml --after b.yaml --profile ...
#   ruby tools/training_audit.rb plan --snapshot snap.yaml --profile ... --policy profiles/policy/Zovos-training.yaml
#   ruby tools/training_audit.rb titles --snapshot snap.yaml [--policy profiles/policy/Zovos-training.yaml]
#   ruby tools/training_audit.rb blocks --log zovos-train-Zovos.jsonl
#   ruby tools/training_audit.rb schedule --profile profiles/Zovos-setup.yaml --profile profiles/Zovos-t2.yaml \
#        [--hours 12] [--worst-case] [--log zovos-train-Zovos.jsonl]
#
# `report --policy` adds the plan sections to the full report. `blocks` reads
# a copy of the log scripts/custom/zovos-train.lic writes in Lich's data
# folder. `schedule` replays the training_list the way T2 orders it; with
# --log it uses each block's measured length.

require 'optparse'
require_relative 'lib/training_audit'

options = { profiles: [] }
command = ARGV.shift
parser = OptionParser.new do |o|
  o.banner = 'Usage: ruby tools/training_audit.rb (import|report|plan|titles|blocks|schedule) [options]'
  o.on('--hours N', Integer, 'Hours to replay with `schedule` (default 12)') { |v| options[:hours] = v }
  o.on('--worst-case', 'Replay with every town block running to its max= limit') { options[:worst_case] = true }
  o.on('--exp-all PATH', 'Pasted EXP ALL text to import') { |v| options[:exp_all] = v }
  o.on('--character NAME', 'Character name recorded in an imported snapshot') { |v| options[:character] = v }
  o.on('--captured-utc TIME', 'ISO-8601 UTC capture time for an imported snapshot') { |v| options[:captured_utc] = v }
  o.on('--snapshot PATH', 'Snapshot YAML for a single-point report') { |v| options[:snapshot] = v }
  o.on('--before PATH', 'Earlier snapshot YAML') { |v| options[:before] = v }
  o.on('--after PATH', 'Later snapshot YAML') { |v| options[:after] = v }
  o.on('--profile PATH', 'Profile YAML in load order (repeatable)') { |v| options[:profiles] << v }
  o.on('--base PATH', 'Installed base.yaml, read-only, to include inherited defaults') { |v| options[:base] = v }
  o.on('--policy PATH', 'Training policy YAML (goals, armor, weapons, titles)') { |v| options[:policy] = v }
  o.on('--log PATH', 'Block log written by zovos-train.lic (JSON lines)') { |v| options[:log] = v }
  o.on('--environment PATH', 'Local configuration containing lichDataDir and characterName (blocks)') { |v| options[:environment] = v }
  o.on('--trainers PATH', 'Skill trainer map (default tools/data/skill-trainers.yaml)') { |v| options[:trainers] = v }
  o.on('--tdp PATH', 'TDP assumptions (default tools/data/tdp-assumptions.yaml)') { |v| options[:tdp] = v }
  o.on('--titles PATH', 'Title requirements (default tools/data/title-requirements.yaml)') { |v| options[:titles] = v }
  o.on('--scripts PATH', 'Block script catalog (default tools/data/block-scripts.yaml)') { |v| options[:scripts] = v }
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
# Snapshot or before/after pair from the options: [snapshot, comparison].
load_observations = lambda do
  if options[:before] || options[:after]
    abort "#{command} needs both --before and --after for a comparison" unless options[:before] && options[:after]
    comparison = TrainingAudit::Comparison.new(TrainingAudit::Snapshot.load(options[:before]), TrainingAudit::Snapshot.load(options[:after]))
    [comparison.after, comparison]
  elsif options[:snapshot]
    [TrainingAudit::Snapshot.load(options[:snapshot]), nil]
  else
    warn 'WARN: no snapshot supplied; ranks and learning states will be unknown'
    [nil, nil]
  end
end
title_data = -> { TrainingAudit::TitleData.load(options[:titles] || File.join(data_dir, 'title-requirements.yaml')) }

begin
  case command
  when 'import'
    abort 'import requires --exp-all PATH' unless options[:exp_all]
    warn 'WARN: no --captured-utc given; the snapshot will have an unknown capture time' unless options[:captured_utc]
    Time.iso8601(options[:captured_utc]) if options[:captured_utc]
    snapshot = TrainingAudit::ExpAllParser.parse(File.read(options[:exp_all], encoding: 'UTF-8'),
                                                 character: options[:character], captured_utc: options[:captured_utc])
    write.call(Psych.dump(snapshot))
  when 'report', 'plan'
    abort "#{command} requires at least one --profile" if options[:profiles].empty?
    abort 'plan requires --policy PATH' if command == 'plan' && !options[:policy]
    trainers = TrainingAudit::TrainerMap.load(options[:trainers] || File.join(data_dir, 'skill-trainers.yaml'))
    tdp = TrainingAudit::TdpModel.load(options[:tdp] || File.join(data_dir, 'tdp-assumptions.yaml'))
    catalog = TrainingAudit::ScriptCatalog.load(options[:scripts] || File.join(data_dir, 'block-scripts.yaml'))
    profile = TrainingAudit::Profile.load(options[:profiles], base: options[:base])
    policy = options[:policy] && TrainingAudit::Policy.load(options[:policy])
    snapshot, comparison = load_observations.call
    if command == 'plan'
      findings = TrainingAudit::ConfigAudit.new(profile, trainers).findings + TrainingAudit::ScheduleAudit.new(profile, catalog, guild: policy.guild).findings
      findings = findings.sort_by { |f| TrainingAudit::ConfigAudit::SEVERITIES.index(f.severity) }
      plan = TrainingAudit::PlanReport.new(policy: policy, snapshot: snapshot, profile: profile, trainer_map: trainers, tdp_model: tdp,
                                           comparison: comparison, title_data: title_data.call)
      head = ['# Training plan', '', "Generated #{Time.now.utc.iso8601} from offline files only (no game connection).", '',
              "- Profile files: #{profile.paths.map { |p| File.basename(p) }.join(', ')}",
              "- Snapshot: #{snapshot ? "#{snapshot.character || TrainingAudit::UNKNOWN} captured #{snapshot.captured_utc&.iso8601 || TrainingAudit::UNKNOWN}" : 'none supplied'}"]
      config = ['## Configuration findings', ''] + (findings.empty? ? ['- No structural findings.'] : findings.map { |f| "- **#{f.severity.upcase}** #{f.message}" })
      write.call("#{([head.join("\n")] + plan.sections + [config.join("\n")]).join("\n\n")}\n")
    else
      report = TrainingAudit::Report.new(snapshot: comparison ? nil : snapshot, profile: profile, trainer_map: trainers, comparison: comparison,
                                         tdp_model: tdp, catalog: catalog, policy: policy, title_data: policy && title_data.call)
      write.call(report.to_markdown)
    end
  when 'titles'
    snapshot, = load_observations.call
    policy = options[:policy] && TrainingAudit::Policy.load(options[:policy])
    report = TrainingAudit::TitleReport.new(data: title_data.call, snapshot: snapshot, stats: policy&.stats, names: policy&.titles)
    write.call("#{report.to_markdown}\n")
  when 'blocks'
    path = options[:log]
    unless path
      config_path = options[:environment] || File.expand_path('../config/environment.local.json', __dir__)
      config = JSON.parse(File.read(config_path, encoding: 'bom|utf-8'))
      name = options[:character] || config['characterName']
      dir = config['lichDataDir']
      abort 'Set lichDataDir to the active Lich DATA_DIR and characterName in the local config, or use --log PATH.' unless
        dir.is_a?(String) && !dir.empty? && name.is_a?(String) && name.match?(/\A[A-Za-z]+\z/)
      path = File.join(dir, "zovos-train-#{name}.jsonl")
    end
    log = TrainingAudit::BlockLog.load(path)
    text = log.to_markdown
    if options[:snapshot] || options[:policy]
      abort 'blocks goal tracking requires both --snapshot and --policy' unless options[:snapshot] && options[:policy]
      text << "\n" << log.goals_markdown(snapshot: TrainingAudit::Snapshot.load(options[:snapshot]), policy: TrainingAudit::Policy.load(options[:policy]),
                                         trainers: TrainingAudit::TrainerMap.load(options[:trainers] || File.join(data_dir, 'skill-trainers.yaml')),
                                         tdp: TrainingAudit::TdpModel.load(options[:tdp] || File.join(data_dir, 'tdp-assumptions.yaml')))
    end
    write.call(text)
  when 'schedule'
    abort 'schedule requires at least one --profile' if options[:profiles].empty?
    measured = options[:log] ? TrainingAudit::BlockLog.load(options[:log]).measured_minutes : {}
    replay = TrainingAudit::ScheduleSimulation.new(TrainingAudit::Profile.load(options[:profiles], base: options[:base]),
                                                   hours: options[:hours] || 12, measured: measured, worst_case: options[:worst_case] == true)
    write.call(replay.to_markdown)
  else
    abort parser.help
  end
rescue TrainingAudit::Error, JSON::ParserError, Psych::Exception, Errno::ENOENT, ArgumentError => e
  abort "ERROR: #{e.message}"
end
