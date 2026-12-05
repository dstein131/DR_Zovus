# frozen_string_literal: true

require 'digest'
require 'fileutils'
require 'json'
require 'securerandom'
require 'tempfile'
require 'time'

class Deploy
  class Error < StandardError; end

  MANIFEST = {
    'profiles/Zovos-ashu.yaml' => 'scripts/profiles/Zovos-ashu.yaml',
    'profiles/Zovos-def.yaml' => 'scripts/profiles/Zovos-def.yaml',
    'profiles/Zovos-guild.yaml' => 'scripts/profiles/Zovos-guild.yaml',
    'profiles/Zovos-magic.yaml' => 'scripts/profiles/Zovos-magic.yaml',
    'profiles/Zovos-plant.yaml' => 'scripts/profiles/Zovos-plant.yaml',
    'profiles/Zovos-setup.yaml' => 'scripts/profiles/Zovos-setup.yaml',
    'profiles/Zovos-sig.yaml' => 'scripts/profiles/Zovos-sig.yaml',
    'profiles/Zovos-t2.yaml' => 'scripts/profiles/Zovos-t2.yaml',
    'scripts/custom/combat-trainer-plugin-zovos-rage.rb' => 'scripts/custom/combat-trainer-plugin-zovos-rage.rb',
    'scripts/custom/zovos-block-record.rb' => 'scripts/custom/zovos-block-record.rb',
    'scripts/custom/zovos-empath-support.rb' => 'scripts/custom/zovos-empath-support.rb',
    'scripts/custom/zovos-loot-box.rb' => 'scripts/custom/zovos-loot-box.rb',
    'scripts/custom/zovos-loot-support.rb' => 'scripts/custom/zovos-loot-support.rb',
    **%w[ashu empathy guardian loot plant recover status stay stop titles train].to_h do |name|
      path = "scripts/custom/zovos-#{name}.lic"
      [path, path]
    end
  }.freeze
  RETIRED = ['scripts/custom/zovos-loot.rb'].freeze
  Item = Struct.new(:source, :target, :relative, :status, :source_hash, :target_hash, keyword_init: true)

  def initialize(repo:, lich_root:, state_dir:, manifest: MANIFEST, retired: RETIRED, now: -> { Time.now.utc })
    @repo = File.realpath(repo)
    @lich_root = File.realpath(lich_root)
    @state_dir = File.expand_path(state_dir)
    @manifest = manifest
    @retired = retired - manifest.values
    @now = now
    raise Error, "Lich scripts folder not found: #{@lich_root}" unless File.directory?(target_path('scripts'))
  rescue Errno::ENOENT => e
    raise Error, e.message
  end

  # same | new | update (last deployed hash matches) | retire | unowned | drift
  def items
    deployed = state.fetch('files')
    current = @manifest.map do |source_name, relative|
      source = File.join(@repo, source_name)
      target = target_path(relative)
      source_hash = hash_file(source)
      raise Error, "Missing source: #{source_name}" unless source_hash

      target_hash = hash_file(target)
      status = if target_hash.nil? then 'new'
               elsif target_hash == source_hash then 'same'
               elsif !deployed.key?(relative) then 'unowned'
               elsif target_hash == deployed[relative] then 'update'
               else 'drift'
               end
      Item.new(source: source, target: target, relative: relative, status: status, source_hash: source_hash, target_hash: target_hash)
    end
    current + @retired.filter_map do |relative|
      target = target_path(relative)
      target_hash = hash_file(target)
      next unless target_hash

      status = if !deployed.key?(relative) then 'unowned'
               elsif deployed[relative] == target_hash then 'retire'
               else 'drift'
               end
      Item.new(target: target, relative: relative, status: status, target_hash: target_hash)
    end
  end

  def apply(force: false)
    with_lock do
      previous = state
      inspected = items
      pending = inspected.reject { |item| item.status == 'same' }
      conflicts = pending.select { |item| %w[unowned drift].include?(item.status) }
      if (conflict = conflicts.find { |item| item.source.nil? })
        raise Error, "not removing retired file #{conflict.relative} (#{conflict.status}); inspect and move it aside manually"
      end
      unless conflicts.empty? || force
        names = conflicts.map { |item| "#{item.relative} (#{item.status})" }
        raise Error, "not overwriting #{names.join(', ')}; compare them, then rerun with --force (a backup is taken first)"
      end

      files = inspected.select(&:source).to_h { |item| [item.relative, item.source_hash] }
      if pending.empty?
        write_state(previous.merge('files' => files)) if previous['files'] != files
        next({ written: [], backup: nil })
      end

      id = save_backup(pending, previous)
      # Keep the backup discoverable if an interrupted apply only writes some files.
      write_state(previous.merge('last_backup' => id))
      pending.each do |item|
        target = target_path(item.relative)
        unless hash_file(target) == item.target_hash
          raise Error, "#{item.relative} changed after preview; stopped. Backup: #{id}"
        end

        if item.source
          install(item.source, target, item.source_hash)
        else
          File.delete(target)
          raise Error, "Retired file still exists: #{item.relative}" if hash_file(target)
        end
      end
      write_state(previous.merge('files' => files, 'last_backup' => id))
      written, removed = pending.partition(&:source)
      result = { written: written.map(&:relative), backup: id }
      result[:removed] = removed.map(&:relative) unless removed.empty?
      result
    end
  end

  def rollback(id = nil)
    with_lock do
      latest = last_backup
      raise Error, 'no backup to roll back to' unless latest

      id ||= latest
      raise Error, 'only the latest applied backup can be rolled back' unless id == latest
      raise Error, 'invalid backup ID' unless id.match?(/\Adeploy-[\w-]+\z/)

      folder = File.join(@state_dir, 'backups', id)
      backup = JSON.parse(File.read(File.join(folder, 'backup.json')))
      previous = backup.fetch('previous')
      entries = backup.fetch('entries')
      unless previous['lich_root'] == @lich_root && entries.is_a?(Hash) && (entries.keys - (@manifest.values + @retired)).empty?
        raise Error, "Backup #{id} does not match this installation and manifest"
      end

      entries.each do |relative, entry|
        before, after = entry.values_at('before', 'after')
        saved = File.join(folder, relative)
        raise Error, "backup #{id} is damaged: #{relative}" if before && hash_file(saved) != before
        unless [before, after].include?(hash_file(target_path(relative)))
          raise Error, "#{relative} changed since deployment; refusing to roll it back"
        end
      end

      restored = []
      removed = []
      entries.each do |relative, entry|
        target = target_path(relative)
        before = entry.fetch('before')
        next if hash_file(target) == before
        raise Error, "#{relative} changed during rollback" unless hash_file(target) == entry.fetch('after')

        if before
          install(File.join(folder, relative), target, before)
          restored << relative
        else
          File.delete(target)
          removed << relative
        end
      end
      write_state(previous)
      { restored: restored, removed: removed, backup: id }
    end
  end

  def last_backup = state['last_backup']

  private

  def hash_file(path)
    return nil unless File.exist?(path)

    raise Error, "Not a regular file: #{path}" unless File.file?(path)

    Digest::SHA256.file(path).hexdigest
  end

  def target_path(relative)
    relative.split('/').reduce(@lich_root) do |parent, part|
      path = File.join(parent, part)
      if File.symlink?(path) || (File.exist?(path) && File.realpath(path) != path)
        raise Error, "Refusing redirected runtime path: #{path}"
      end
      path
    end
  end

  def with_lock
    FileUtils.mkdir_p(@state_dir)
    File.open(File.join(@state_dir, 'lock'), File::RDWR | File::CREAT) do |lock|
      raise Error, 'Another deployment operation is running' unless lock.flock(File::LOCK_EX | File::LOCK_NB)

      yield
    end
  end

  def state_path = File.join(@state_dir, 'state.json')

  def state
    return { 'lich_root' => @lich_root, 'files' => {}, 'last_backup' => nil } unless File.exist?(state_path)

    data = JSON.parse(File.read(state_path))
    unless data.is_a?(Hash) && data['lich_root'] == @lich_root && data['files'].is_a?(Hash)
      raise Error, 'Deployment state does not match this Lich installation'
    end

    data
  rescue JSON::ParserError
    raise Error, "#{state_path} is not valid JSON"
  end

  def write_state(data)
    atomic_write(state_path, "#{JSON.pretty_generate(data)}\n")
  end

  def atomic_write(path, contents)
    FileUtils.mkdir_p(File.dirname(path))
    Tempfile.create('.zovos-', File.dirname(path), binmode: true) do |file|
      file.write(contents)
      file.close
      File.rename(file.path, path)
    end
  end

  def install(source, target, expected)
    contents = File.binread(source)
    raise Error, "Source changed after preview: #{source}" unless Digest::SHA256.hexdigest(contents) == expected

    atomic_write(target, contents)
    raise Error, "Installed file does not match source: #{target}" unless hash_file(target) == expected
  end

  def save_backup(pending, previous)
    id = "deploy-#{@now.call.strftime('%Y%m%dT%H%M%SZ')}-#{SecureRandom.hex(4)}"
    folder = File.join(@state_dir, 'backups', id)
    entries = pending.to_h do |item|
      if item.target_hash
        install(item.target, File.join(folder, item.relative), item.target_hash)
      end
      [item.relative, { 'before' => item.target_hash, 'after' => item.source_hash }]
    end
    atomic_write(File.join(folder, 'backup.json'), "#{JSON.pretty_generate('entries' => entries, 'previous' => previous)}\n")
    id
  end
end
