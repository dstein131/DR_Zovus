# frozen_string_literal: true

require 'minitest/autorun'
require 'tmpdir'
require_relative '../../tools/lib/deploy'

# Offline: the "Lich folder" is a temporary directory.
class DeployTest < Minitest::Test
  def setup
    @root = Dir.mktmpdir('zovos-deploy-test')
    @repo = File.join(@root, 'repo')
    @lich = File.join(@root, 'lich')
    write(@repo, 'profiles/Zovos-t2.yaml', "new: profile\n")
    write(@repo, 'profiles/policy/Zovos-training.yaml', "never: deployed\n")
    write(@repo, 'scripts/custom/zovos-train.lic', "respond 'new'\n")
    write(@lich, 'scripts/profiles/Zovos-t2.yaml', "old: profile\n")
    write(@lich, 'scripts/profiles/base.yaml', "upstream: true\n")
    @ticks = 0
    @manifest = { 'profiles/Zovos-t2.yaml' => 'scripts/profiles/Zovos-t2.yaml',
                  'scripts/custom/zovos-train.lic' => 'scripts/custom/zovos-train.lic' }
    @deploy = Deploy.new(repo: @repo, lich_root: @lich, state_dir: File.join(@root, 'state'),
                         manifest: @manifest,
                         now: -> { Time.utc(2026, 12, 3, 12, 0, @ticks += 1) })
  end

  def teardown = FileUtils.remove_entry(@root)

  def write(base, relative, text)
    path = File.join(base, relative)
    FileUtils.mkdir_p(File.dirname(path))
    File.binwrite(path, text)
  end

  def installed(relative) = File.binread(File.join(@lich, relative))
  def statuses = @deploy.items.to_h { |item| [item.relative, item.status] }

  def test_managed_custom_scripts_have_distinct_lich_lookup_names
    names = Deploy::MANIFEST.values.grep(%r{\Ascripts/custom/}).group_by do |path|
      File.basename(path, File.extname(path)).downcase
    end
    assert_empty names.values.select { |paths| paths.size > 1 },
                 'Lich resolves .rb and .lic files with the same basename as the same command'
  end

  def test_apply_retires_owned_shadow_script_and_rollback_restores_it
    shadow = 'scripts/custom/zovos-loot.rb'
    helper = 'scripts/custom/zovos-loot-support.rb'
    write(@repo, shadow, "old helper\n")
    write(@repo, helper, "new helper\n")
    old = Deploy.new(repo: @repo, lich_root: @lich, state_dir: File.join(@root, 'state'), manifest: { shadow => shadow })
    old.apply
    fixed = Deploy.new(repo: @repo, lich_root: @lich, state_dir: File.join(@root, 'state'), manifest: { helper => helper })

    assert_equal 'retire', fixed.items.find { |item| item.relative == shadow }.status
    result = fixed.apply
    assert_equal [[helper], [shadow]], result.values_at(:written, :removed)
    refute File.exist?(File.join(@lich, shadow))
    assert_equal "new helper\n", installed(helper)
    fixed.rollback
    assert_equal "old helper\n", installed(shadow)
    refute File.exist?(File.join(@lich, helper))
  end

  def test_retirement_never_removes_an_unowned_or_edited_shadow
    shadow = 'scripts/custom/zovos-loot.rb'
    write(@repo, shadow, "old helper\n")
    old = Deploy.new(repo: @repo, lich_root: @lich, state_dir: File.join(@root, 'state'), manifest: { shadow => shadow })
    write(@lich, shadow, "local helper\n")
    assert_match(/not removing retired file.*unowned/, assert_raises(Deploy::Error) { @deploy.apply(force: true) }.message)
    old.apply(force: true)
    write(@lich, shadow, "edited helper\n")
    assert_match(/not removing retired file.*drift/, assert_raises(Deploy::Error) { @deploy.apply(force: true) }.message)
    assert_equal "edited helper\n", installed(shadow)
  end

  def test_lists_only_zovos_profiles_and_scripts_and_refuses_files_it_did_not_install
    assert_equal({ 'scripts/profiles/Zovos-t2.yaml' => 'unowned', 'scripts/custom/zovos-train.lic' => 'new' }, statuses)
    error = assert_raises(Deploy::Error) { @deploy.apply }
    assert_match(/Zovos-t2.yaml \(unowned\).*--force/, error.message)
    assert_equal "old: profile\n", installed('scripts/profiles/Zovos-t2.yaml'), 'nothing is written when any file conflicts'
    refute File.exist?(File.join(@lich, 'scripts/custom/zovos-train.lic'))
  end

  def test_apply_backs_up_copies_byte_for_byte_and_rollback_undoes_it
    result = @deploy.apply(force: true)
    assert_equal %w[scripts/profiles/Zovos-t2.yaml scripts/custom/zovos-train.lic], result[:written]
    assert_equal "new: profile\n", installed('scripts/profiles/Zovos-t2.yaml')
    assert_equal %w[same same], statuses.values
    assert_equal "upstream: true\n", installed('scripts/profiles/base.yaml')
    assert_empty Dir.glob(File.join(@lich, '**', '*.zovos-deploy'))
    assert_equal({ written: [], backup: nil }, @deploy.apply, 'a second apply has nothing to do')

    undone = @deploy.rollback
    assert_equal [['scripts/profiles/Zovos-t2.yaml'], ['scripts/custom/zovos-train.lic'], result[:backup]], undone.values_at(:restored, :removed, :backup)
    assert_equal "old: profile\n", installed('scripts/profiles/Zovos-t2.yaml')
    refute File.exist?(File.join(@lich, 'scripts/custom/zovos-train.lic'))
  end

  def test_updates_its_own_files_freely_but_not_ones_edited_in_the_runtime
    @deploy.apply(force: true)
    write(@repo, 'profiles/Zovos-t2.yaml', "newer: profile\n")
    assert_equal 'update', statuses['scripts/profiles/Zovos-t2.yaml']
    assert_equal ['scripts/profiles/Zovos-t2.yaml'], @deploy.apply[:written]

    write(@lich, 'scripts/profiles/Zovos-t2.yaml', "edited: in game\n")
    assert_equal 'drift', statuses['scripts/profiles/Zovos-t2.yaml']
    assert_raises(Deploy::Error) { @deploy.apply }
    backup = @deploy.apply(force: true)[:backup]
    assert_equal "edited: in game\n", File.binread(File.join(@root, 'state', 'backups', backup, 'scripts/profiles/Zovos-t2.yaml'))
  end

  def test_rejects_a_missing_lich_folder_and_an_unknown_backup
    assert_raises(Deploy::Error) { Deploy.new(repo: @repo, lich_root: File.join(@root, 'nowhere'), state_dir: @root) }
    assert_raises(Deploy::Error) { @deploy.rollback }
    assert_raises(Deploy::Error) { @deploy.rollback('../outside') }
  end

  def test_rollback_preflights_every_file_and_preserves_a_live_edit
    id = @deploy.apply(force: true)[:backup]
    write(@lich, 'scripts/custom/zovos-train.lic', "respond 'live edit'\n")
    assert_match(/changed since deployment/, assert_raises(Deploy::Error) { @deploy.rollback(id) }.message)
    assert_equal "new: profile\n", installed('scripts/profiles/Zovos-t2.yaml')
    assert_equal "respond 'live edit'\n", installed('scripts/custom/zovos-train.lic')
  end

  def test_rollback_restores_previous_ownership_and_can_only_undo_latest
    first = @deploy.apply(force: true)[:backup]
    write(@repo, 'profiles/Zovos-t2.yaml', "newer: profile\n")
    second = @deploy.apply[:backup]
    assert_raises(Deploy::Error) { @deploy.rollback(first) }
    assert_equal second, @deploy.rollback[:backup]
    assert_equal first, @deploy.last_backup
    assert_equal 'update', statuses['scripts/profiles/Zovos-t2.yaml']
    assert_equal first, @deploy.rollback[:backup]
    assert_nil @deploy.last_backup
  end
end
