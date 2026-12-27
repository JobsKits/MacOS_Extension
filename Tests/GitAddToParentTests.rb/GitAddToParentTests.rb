# frozen_string_literal: true
# 使用隔离的真实仓库与伪终端验证目录边界、交互和暂存内容，不访问远端。

require 'minitest/autorun'
require 'fileutils'
require 'open3'
require 'pty'
require 'timeout'
require 'tmpdir'

class GitAddToParentTests < Minitest::Test
  SCRIPT = File.expand_path('../../【MacOS】加入父仓库/Scripts/【MacOS】AddToParent.zsh/【MacOS】AddToParent.zsh', __dir__)
  ADDRESS = 'https://example.invalid/team/real-name.git'
  ADD = ['直接回车加入', "\n"].freeze
  CREATE = ['默认否', "y\n"].freeze

  def setup
    @root = File.realpath(Dir.mktmpdir('jobs-parent'))
    @parent = File.join(@root, '父 仓')
    @child = File.join(@parent, "中文 ' [a]*")
    @env = {
      'HOME' => @root, 'TMPDIR' => @root, 'PATH' => '/usr/bin:/bin',
      'TERM' => 'xterm-256color', 'TERM_PROGRAM' => 'Apple_Terminal', 'LANG' => 'en_US.UTF-8',
      'GIT_CONFIG_NOSYSTEM' => '1', 'GIT_TERMINAL_PROMPT' => '0', 'GIT_ALLOW_PROTOCOL' => 'file'
    }
    @script = File.join(@root, '移动后的 脚本.zsh')
    FileUtils.cp(SCRIPT, @script)
    repository(@child)
    git(@child, 'remote', 'add', 'origin', ADDRESS)
  end

  def teardown
    FileUtils.remove_entry_secure(@root)
  end

  def git(dir, *args)
    out, err, status = Open3.capture3(@env, 'git', '-C', dir, *args, unsetenv_others: true)
    raise "#{args.inspect} #{err}" unless status.success?
    out.chomp
  end

  def repository(dir, commit: true)
    FileUtils.mkdir_p(dir)
    git(dir, 'init', '-q')
    return unless commit
    git(dir, '-c', 'user.name=fixture', '-c', 'user.email=test@example.invalid',
        'commit', '-qm', 'initial', '--allow-empty')
  end

  def invoke(*steps, expected: 0, env: {})
    text = +''
    cursor = 0
    result = nil
    PTY.spawn(@env.merge(env), '/bin/zsh', '-f', @script, @child, chdir: '/', unsetenv_others: true) do |reader, writer, pid|
      writer.sync = true
      begin
        Timeout.timeout(10) do
          loop do
            text << reader.readpartial(4096).force_encoding('UTF-8')
            next if steps.empty? || !text.valid_encoding?
            prompt, answer = steps.first
            offset = text.index(prompt, cursor)
            next unless offset
            cursor = offset + prompt.size
            steps.shift
            writer.write(answer.respond_to?(:call) ? answer.call : answer)
          end
        end
      rescue EOFError, Errno::EIO
        result = Process.wait2(pid).last
      rescue Timeout::Error
        Process.kill('KILL', pid) rescue nil
        Process.wait(pid) rescue nil
        flunk text
      end
    end
    assert_empty steps, text
    assert_equal expected, result.exitstatus, text
    text
  end

  def registration(parent, relative, url)
    assert_equal relative, git(parent, 'config', '-f', '.gitmodules', '--get', "submodule.#{relative}.path")
    assert_equal url, git(parent, 'config', '-f', '.gitmodules', '--get', "submodule.#{relative}.url")
    assert_equal parent, git(@child, 'rev-parse', '--show-superproject-working-tree')
    oid = git(@child, 'rev-parse', 'HEAD')
    assert_equal "160000 #{oid} 0\t#{relative}\0", git(parent, '--literal-pathspecs', 'ls-files', '-sz', '--', relative)
    assert_equal File.read("#{parent}/.gitmodules").chomp, git(parent, 'show', ':.gitmodules')
    refute File.exist?("#{parent}/.git/index.lock")
    refute File.exist?("#{parent}/.gitmodules.lock")
  end

  def test_nearest_parent_preserves_staging_and_child
    repository(@root)
    outer = File.join(@root, 'outer')
    repository(outer)
    File.rename(@parent, File.join(outer, '中间目录'))
    relative = "中间目录/#{File.basename(@child)}"
    @child = File.join(outer, relative)
    git(outer, 'remote', 'add', 'origin', 'https://example.invalid/team/top.git')
    File.write("#{outer}/other", 'staged')
    git(outer, 'add', 'other')
    File.write("#{outer}/other", 'edited')
    File.write("#{@child}/local", 'mine')
    git(@child, 'add', 'local')
    before = git(@child, 'status', '--porcelain')
    out = invoke(['直接回车加入', " \n"], ADD, env: { 'GIT_INDEX_FILE' => "#{@root}/.git/index", 'GIT_DIR' => "#{@root}/.git" })
    assert_includes out, "\e[1;32m🪆 加入父仓库\e[0m"
    assert_includes out, "\e[1;31m直接回车加入"
    assert_equal 'staged', git(outer, 'show', ':other')
    assert_equal 'edited', File.read("#{outer}/other")
    assert_equal before, git(@child, 'status', '--porcelain')
    assert_equal ADDRESS, git(@child, 'remote', 'get-url', 'origin')
    assert_empty git(@root, 'ls-files')
    assert File.file?("#{@child}/.git")
    registration(outer, relative, '../real-name.git')
    saved = File.binread("#{outer}/.git/index")
    assert_includes invoke, '已加入该父仓库'
    assert_equal saved, File.binread("#{outer}/.git/index")
  end

  def test_no_parent_default_and_eof
    ["\n", "n\n", " \n", "\x04"].each do |answer|
      invoke(['默认否', answer], expected: 130)
      refute File.exist?("#{@parent}/.git")
      refute File.exist?("#{@parent}/.gitmodules")
    end
  end

  def test_create_immediate_parent
    File.write("#{@parent}/sibling", 'keep me')
    out = invoke(CREATE, env: { 'NO_COLOR' => '' })
    refute_includes out, "\e"
    registration(@parent, File.basename(@child), ADDRESS)
    assert_equal 2, git(@parent, 'ls-files', '-z').count("\0")
    refute File.exist?("#{@root}/.git")
    refute File.exist?("#{@parent}/.git/refs/heads/main")
  end

  def test_missing_or_unsafe_url
    git(@child, 'remote', 'set-url', 'origin', 'https://name:secret@example.invalid/p.git')
    out = invoke(CREATE, ['克隆地址', "\n"], expected: 130)
    refute_includes out, 'secret'
    refute File.exist?("#{@parent}/.git")
    git(@child, 'remote', 'remove', 'origin')
    invoke(CREATE, ['克隆地址', "git@host.invalid:group/name.git\n"])
    registration(@parent, File.basename(@child), 'git@host.invalid:group/name.git')
    assert_empty git(@child, 'remote')
  end

  def test_ignored_target
    File.write("#{@parent}/.gitignore", "中文*\n")
    invoke(CREATE, expected: 1)
    refute File.exist?("#{@parent}/.git")
    repository(@parent)
    invoke(expected: 1)
    refute File.exist?("#{@parent}/.gitmodules")
  end

  def test_invalid_markers_and_ordinary_directory
    repository(@root)
    File.write("#{@parent}/.git", "gitdir: missing\n")
    invoke(expected: 1)
    @child = File.join(@child, 'ordinary')
    FileUtils.mkdir_p(@child)
    invoke(expected: 1)
    assert_empty git(@root, 'ls-files')
  end

  def test_no_head_or_substituted_folder
    invoke(expected: 1, env: { 'JOBS_GIT_PUSH_EXPECTED_ID' => '1:2' })
    invoke(expected: 1, env: { 'JOBS_GIT_PUSH_REPOSITORY_ID' => '1:2/3:4' })
    @child = File.join(@parent, 'new')
    repository(@child, commit: false)
    invoke(CREATE, expected: 1)
    refute File.exist?("#{@parent}/.git")
  end

  def test_existing_index_and_locks
    repository(@parent)
    File.write("#{@parent}/.git/index.lock", 'existing')
    invoke(expected: 1)
    assert_equal 'existing', File.read("#{@parent}/.git/index.lock")
    File.unlink("#{@parent}/.git/index.lock")
    File.write("#{@parent}/.gitmodules", '[submodule "old"]' + "\n\tpath = old\n\turl = ../old.git\n")
    git(@parent, 'add', '.gitmodules')
    File.open("#{@parent}/.gitmodules", 'a') { |file| file.puts '# pending' }
    index = File.binread("#{@parent}/.git/index")
    invoke(expected: 1)
    assert_equal index, File.binread("#{@parent}/.git/index")
    assert_includes File.read("#{@parent}/.gitmodules"), '# pending'
  end

  def test_changed_during_confirmation
    repository(@parent)
    invoke(['直接回车加入', lambda {
      git(@child, 'remote', 'set-url', 'origin', 'https://example.invalid/group/new.git')
      "\n"
    }], expected: 1)
    assert_empty git(@parent, 'ls-files')
    refute File.exist?("#{@parent}/.gitmodules")
  end

  def test_two_children_without_parent_commit
    repository(@parent, commit: false)
    invoke(ADD)
    first = File.basename(@child)
    pointer = git(@parent, '--literal-pathspecs', 'ls-files', '-sz', '--', first)
    @child = File.join(@parent, 'second')
    repository(@child)
    git(@child, 'remote', 'add', 'mirror', 'ssh://git@host.invalid:2222/team/kit.git')
    invoke(ADD)
    registration(@parent, 'second', 'ssh://git@host.invalid:2222/team/kit.git')
    assert_equal pointer, git(@parent, '--literal-pathspecs', 'ls-files', '-sz', '--', first)
    assert_equal ADDRESS, git(@parent, 'config', '-f', '.gitmodules', '--get', "submodule.#{first}.url")
    assert_empty git(@parent, 'branch', '--list')
  end

  def test_local_tracking_does_not_resolve_relative_to_disk
    repository(@parent)
    git(@parent, 'remote', 'add', 'origin', 'https://example.invalid/team/parent.git')
    branch = git(@parent, 'symbolic-ref', '--short', 'HEAD')
    git(@parent, 'config', "branch.#{branch}.remote", '.')
    invoke(ADD)
    registration(@parent, File.basename(@child), ADDRESS)
    assert_equal ADDRESS, git(@parent, 'config', '--local', "submodule.#{File.basename(@child)}.url")
  end

  def test_tracked_files_and_staged_deletion
    repository(@parent)
    relative = File.basename(@child)
    blob = git(@parent, 'hash-object', '-w', '/dev/null')
    git(@parent, 'update-index', '--add', '--cacheinfo', "100644,#{blob},#{relative}/tracked")
    git(@parent, '-c', 'user.name=fixture', '-c', 'user.email=test@example.invalid', 'commit', '-qm', 'tracked')
    invoke(expected: 1)
    git(@parent, 'update-index', '--force-remove', '--', "#{relative}/tracked")
    snapshot = File.binread("#{@parent}/.git/index")
    invoke(expected: 1)
    assert_equal snapshot, File.binread("#{@parent}/.git/index")
    refute File.exist?("#{@parent}/.gitmodules")
  end

  def test_existing_gitfile_and_self_reference
    repository(@parent)
    original = File.join(@root, 'main')
    repository(original)
    git(original, 'remote', 'add', 'origin', ADDRESS)
    @child = File.join(@parent, 'linked')
    git(original, 'worktree', 'add', '-q', '--detach', @child)
    pointer = File.read("#{@child}/.git")
    invoke(ADD)
    registration(@parent, 'linked', ADDRESS)
    assert_equal pointer, File.read("#{@child}/.git")
    @child = File.join(original, 'self')
    git(original, 'worktree', 'add', '-q', '--detach', @child)
    invoke(expected: 1)
    assert_empty git(original, 'ls-files')
  end

  def test_metadata_collision_and_manifest_symlink
    repository(@parent)
    destination = File.join(@parent, '.git', 'modules', File.basename(@child))
    FileUtils.mkdir_p(destination)
    invoke(expected: 1)
    assert File.directory?("#{@child}/.git")
    Dir.rmdir(destination)
    sentinel = File.join(@root, 'sentinel')
    File.write(sentinel, 'unchanged')
    File.symlink(sentinel, "#{@parent}/.gitmodules")
    invoke(expected: 1)
    assert_equal 'unchanged', File.read(sentinel)
    assert_empty git(@parent, 'ls-files')
  end

  def test_failure_before_publication_releases_own_locks
    repository(@parent)
    File.write("#{@parent}/.gitattributes", ".gitmodules filter=fail\n")
    git(@parent, 'config', 'filter.fail.clean', 'false')
    git(@parent, 'config', 'filter.fail.required', 'true')
    invoke(ADD, expected: 1)
    assert_empty git(@parent, 'ls-files')
    %w[.gitmodules .gitmodules.lock .git/index.lock].each do |name|
      refute File.exist?(File.join(@parent, name))
    end
    assert File.directory?("#{@child}/.git")
  end
end
