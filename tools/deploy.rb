# frozen_string_literal: true

# Installs the repository's Zovos profiles and scripts into the local Lich
# folder. Reads lichRoot from config/environment.local.json (or --lich-root).
#
#   ruby tools/deploy.rb status              compare the repository with the install
#   ruby tools/deploy.rb apply [--force]     back up, copy, verify
#   ruby tools/deploy.rb rollback [ID]       undo the latest apply (ID must match)
#
# Backups and the record of what was deployed live under .local/deploy, which
# Git ignores.

require 'optparse'
require_relative 'lib/deploy'

repo = File.expand_path('..', __dir__)
options = {}
parser = OptionParser.new do |o|
  o.banner = 'Usage: ruby tools/deploy.rb (status|apply|rollback [ID]) [--lich-root PATH] [--force]'
  o.on('--lich-root PATH', 'Lich folder (default: lichRoot in config/environment.local.json)') { |v| options[:lich_root] = v }
  o.on('--force', 'Also replace files this tool did not install or that changed since') { options[:force] = true }
end
begin
  command, id, *extra = parser.parse!(ARGV)
  abort parser.help unless %w[status apply rollback].include?(command) && extra.empty? &&
                           (!id || command == 'rollback') && (!options[:force] || command == 'apply')

  root = options[:lich_root]
  local = File.join(repo, 'config', 'environment.local.json')
  root ||= JSON.parse(File.read(local))['lichRoot'] if File.exist?(local)
  abort 'No Lich folder: set lichRoot in config/environment.local.json or pass --lich-root.' if root.to_s.empty?
  deploy = Deploy.new(repo: repo, lich_root: root, state_dir: File.join(repo, '.local', 'deploy'))

  case command
  when 'status'
    items = deploy.items
    items.each { |item| puts format('%-8s %s', item.status, item.relative) }
    pending = items.count { |item| item.status != 'same' }
    puts pending.zero? ? "All #{items.size} files match the repository." : "#{pending} of #{items.size} files differ from the repository."
    puts "Latest backup: #{deploy.last_backup}" if deploy.last_backup
  when 'apply'
    result = deploy.apply(force: options[:force] == true)
    removed = result.fetch(:removed, [])
    if result[:written].empty? && removed.empty?
      puts 'Nothing to do: the install already matches the repository.'
    else
      result[:written].each { |relative| puts "installed #{relative}" }
      removed.each { |relative| puts "retired   #{relative}" }
      puts "Verified #{result[:written].size} files by SHA-256. Backup: #{result[:backup]} (undo with: ruby tools/deploy.rb rollback)"
    end
  when 'rollback'
    result = deploy.rollback(id)
    result[:restored].each { |relative| puts "restored #{relative}" }
    result[:removed].each { |relative| puts "removed  #{relative}" }
    puts "Rolled back to #{result[:backup]}."
  else
    abort parser.help
  end
rescue Deploy::Error, JSON::ParserError, KeyError, OptionParser::ParseError, SystemCallError => e
  abort "ERROR: #{e.message}"
end
