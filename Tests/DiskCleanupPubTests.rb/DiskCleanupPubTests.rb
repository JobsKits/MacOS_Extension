# frozen_string_literal: true
# 验证开发清理的候选、选择与确认。删除入口替换为路径记录器。

require 'fileutils'
require 'minitest/autorun'
require 'open3'
require 'tmpdir'

class DiskCleanupPubTests < Minitest::Test
  FINDER = File.expand_path('../../【MacOS】磁盘空间总览（附：磁盘清理）/Scripts/【MacOS】清理磁盘空间.command/【MacOS】清理磁盘空间.command', __dir__)
  SCRIPTS = { FINDER => '' }
  SCRIPTS[File.expand_path(ENV.fetch('JOBS_TEST_CLEAN'))] = 's' if ENV.key?('JOBS_TEST_CLEAN')
  PUBLIC = %w[hosted/pub.dev hosted-hashes/pub.dev hosted/pub.dartlang.org].freeze

  # 只从测试夹具读取输入。保留生产的分组、目录快照和最终确认逻辑。
  STUBS = <<~'ZSH'
    jobs_xcode_interactive() { return 0; }
    jobs_clean_prepare_line_prompt() { REPLY="$1"; }
    jobs_developer_open_paths() { print -r -- "$TEST_OPEN"; }
    jobs_xcode_execute_index() { print -r -- "TARGET=${xpaths[$1]}"; }
  ZSH

  # 在 Git 忽略且未跟踪的 .dart_tool 上验证保护，不依赖 Git 意外挡住删除。
  def setup
    @home = File.realpath(Dir.mktmpdir('jobs-clean-pub'))
    @project = File.join(@home, 'Projects/测试 工程')
    @pub = File.join(@home, '.pub-cache')
    @env = { 'HOME' => @home, 'TMPDIR' => @home, 'PATH' => "#{@home}:/usr/bin:/bin",
             'LANG' => 'en_US.UTF-8', 'GIT_CONFIG_NOSYSTEM' => '1' }
    %w[build .dart_tool].each { |path| FileUtils.mkdir_p(File.join(@project, path)) }
    File.write(File.join(@project, '.dart_tool/package_config.json'), '{}')
    File.write(File.join(@project, '.gitignore'), "build/\n.dart_tool/\n")
    File.write(File.join(@project, 'pubspec.yaml'), "name: fixture\nflutter:\n")
    File.write(File.join(@project, '.metadata'), '')
    system(@env, '/usr/bin/git', '-C', @project, 'init', '-q', unsetenv_others: true) or raise '临时仓库创建失败'
    (PUBLIC + %w[hosted/private.invalid hosted-hashes/private.invalid git]).each do |path|
      FileUtils.mkdir_p(File.join(@pub, path))
    end
    picker = File.join(@home, 'fzf')
    File.write(picker, <<~'SH')
      #!/bin/sh
      [ "$1" != --version ] || exit 0
      [ "$TEST_CANCEL" != 1 ] || exit 130
      head -n 1
    SH
    File.chmod(0o700, picker)
  end

  # 每例只回收本次临时目录。
  def teardown
    FileUtils.remove_entry_secure(@home)
  end

  # 跳过终端样式初始化和主入口，独立子进程不继承本机缓存路径。
  def probe(script, input, command: 'jobs_clean_developer_stage', env: {}, status: 0)
    source = File.read(script)
    review = source[/^jobs_clean_read_selection_review\(\) \(.*?^\)$/m]
    stage = source[/^jobs_xcode_interactive\(\).*?(?=^# END JOBS_DEVELOPER_CLEANUP_PHASE)/m]
    raise "未找到清理函数边界 #{script}" unless review && stage

    fixture = File.join(@home, 'probe.zsh')
    File.write(fixture, [review, stage, STUBS, command].join("\n"))
    output, result = Open3.capture2e(@env.merge(env), '/bin/zsh', '-f', fixture,
                                     stdin_data: input, chdir: '/', unsetenv_others: true)
    assert_equal status, result.exitstatus, "#{script}\n#{output}"
    output
  end

  # 检查普通扫描的真实候选，以及全选后最终提交给删除入口的精确范围。
  def test_regular_inventory_and_select_all
    SCRIPTS.each do |script, key|
      output = probe(script, '', command: 'jobs_developer_inventory')
      assert_includes output, "#{@project}/build"
      refute_match(/\.dart_tool|\.pub-cache/, output)
      assert_equal ["#{@project}/build"], probe(script, "#{key}\n\n").scan(/^TARGET=(.*)$/).flatten
      assert_empty probe(script, "\n\n").scan(/^TARGET=/) unless key.empty?
    end
  end

  # 只有明确的深度模式可选公共目录，私有源、工程和普通构建均保留。
  def test_pub_mode_is_exclusive
    SCRIPTS.each_key do |script|
      targets = probe(script, "PUB\n\n").scan(/^TARGET=(.*)$/).flatten
      assert_equal PUBLIC.map { |path| File.join(@pub, path) }.sort, targets.sort
    end
  end

  # 链接只指向夹具内的私有源。模拟占用后，剩下唯一符合条件的是公共哈希。
  def test_deep_clean_retains_symlinks_and_open_packages
    legacy = File.join(@pub, 'hosted/pub.dartlang.org')
    Dir.rmdir(legacy)
    File.symlink('private.invalid', legacy)
    SCRIPTS.each_key do |script|
      env = { 'TEST_OPEN' => File.join(@pub, 'hosted/pub.dev') }
      output = probe(script, "PUB\n\n", env: env, status: 1)
      assert_equal ["#{@pub}/hosted-hashes/pub.dev"], output.scan(/^TARGET=(.*)$/).flatten
    end
  end

  # 拼写偏差、确认页放弃、输入结束及选择器取消不能进入删除。
  def test_opt_in_and_review_cancellation
    SCRIPTS.each_key do |script|
      ["pub\n\n", "PUB \n\n", "PUB\nx\n"].each do |input|
        refute_match(/^TARGET=/, probe(script, input))
      end
      ['', "PUB\n", "PUB\n\x03"].each do |input|
        refute_match(/^TARGET=/, probe(script, input, status: 130))
      end
      refute_match(/^TARGET=/, probe(script, "PUB\n\n", env: { 'TEST_CANCEL' => '1' }, status: 130))
    end
  end

  # 保护上层构建目录，避免间接删除嵌套的配置或重定向的共享包。
  def test_protected_descendants
    nested = File.join(@project, 'build/example/.dart_tool')
    FileUtils.mkdir_p(nested)
    SCRIPTS.each do |script, key|
      refute_match(/^TARGET=/, probe(script, "#{key}\n\n"))
    end
    Dir.rmdir(nested)
    custom = File.join(@project, 'build/自定义 Pub')
    FileUtils.mkdir_p(File.join(custom, 'hosted/pub.dev'))
    SCRIPTS.each do |script, key|
      env = { 'PUB_CACHE' => custom }
      refute_match(/^TARGET=/, probe(script, "#{key}\n\n", env: env))
      assert_equal ["#{custom}/hosted/pub.dev"], probe(script, "PUB\n\n", env: env).scan(/^TARGET=(.*)$/).flatten
    end
  end
end
