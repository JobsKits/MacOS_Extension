# frozen_string_literal: true
# CodeGraph 右键命令隔离回归：只运行提取出的真实脚本，所有安装和建图工具均为临时假命令。

# JOBS_TERMINAL_STYLE_GUARD_V1_BEGIN
if $PROGRAM_NAME == __FILE__
  # 直接运行时由 fork 父进程保护配色；子进程继续原文件，不重放 Ruby 参数和预载模块。
  def jobs_terminal_style_bootstrap_v1
    return unless $PROGRAM_NAME == __FILE__
    plain = lambda do
      ENV.update('PLAIN_OUTPUT' => '1', 'NO_COLOR' => '1', 'FORCE_COLOR' => '0',
                 'CLICOLOR' => '0', 'ANSI_COLORS_DISABLED' => '1', 'npm_config_color' => 'false')
    end
    notify = lambda do |message|
      encoding = $stderr.external_encoding || Encoding::UTF_8
      $stderr.write((message + "\n").encode(encoding, invalid: :replace, undef: :replace))
    end
    return unless $stdin.tty? && $stdout.tty?
    return if ENV.key?('NO_COLOR') || ENV['PLAIN_OUTPUT'] == '1' ||
              ENV['IS_SOURCETREE_RUNTIME'] == '1' ||
              ENV.keys.any? { |key| key.match?(/\A(?:SOURCETREE|SOURCE_TREE)/i) }
    return if ['', 'dumb'].include?(ENV.fetch('TERM', ''))
    if File::ALT_SEPARATOR == '\\' || !Process.respond_to?(:fork) ||
       Thread.list.length > 1 || ENV['TMUX'] || ENV['STY']
      plain.call
      return
    end
    tty_name = IO.popen(['tty'], err: File::NULL, &:read).strip
    groups = IO.popen(['ps', '-o', 'pgid=', '-o', 'tpgid=', '-p', Process.pid.to_s], err: File::NULL, &:read).split
    unless tty_name.match?(%r{\A/dev/[A-Za-z0-9_./-]+\z}) && groups.length == 2 &&
           groups.all? { |group| group.match?(/\A\d+\z/) } && groups[0].to_i > 0 && groups[0] == groups[1]
      plain.call
      return
    end
    owner = ENV['JOBS_TERMINAL_STYLE_OWNER']
    if ENV['JOBS_TERMINAL_STYLE_TTY'] == tty_name && owner && owner.match?(/\A\d+\z/)
      begin
        Process.kill(0, owner.to_i)
        return
      rescue Errno::ESRCH, Errno::EPERM
      end
    end
    require 'io/console'
    require 'tmpdir'
    if Thread.list.length > 1
      plain.call
      return
    end
    tty = File.open('/dev/tty', 'r+')
    tty.binmode
    tty.sync = true
    keys = ['10', '11', '12'] + (0..15).map { |index| "4;#{index}" }
    palette = %w[000000 ff5f56 5fd787 ffd75f 5fafff d787ff 5fd7ff eeeeee
                 9e9e9e ff8787 87ffaf ffff87 87bfff ffafff afffff ffffff]
    targets = { '10' => 'ffffff', '11' => '000000', '12' => 'ffffff' }
    palette.each_with_index { |color, index| targets["4;#{index}"] = color }
    query = lambda do |key|
      tty.write("\e]#{key};?\a")
      bytes = ''.b
      deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 0.3
      loop do
        remaining = deadline - Process.clock_gettime(Process::CLOCK_MONOTONIC)
        return nil if remaining <= 0 || !IO.select([tty], nil, nil, remaining)
        piece = tty.read_nonblock(256, exception: false)
        next if piece == :wait_readable
        return nil unless piece && !piece.empty?
        bytes << piece
        return nil if bytes.bytesize > 256 || !bytes.start_with?("\e".b)
        break if bytes.end_with?("\a".b) || bytes.end_with?("\e\\".b)
      end
      match = bytes.match(/\A\e\]#{Regexp.escape(key)};rgb:([0-9a-fA-F]{1,4})\/([0-9a-fA-F]{1,4})\/([0-9a-fA-F]{1,4})(?:\a|\e\\)\z/n)
      return nil unless match
      components = match.captures.map { |hex| (hex.to_i(16) * 65535.0 / (16**hex.length - 1)).round }
      { raw: bytes, rgb: components }
    rescue IOError, SystemCallError
      nil
    end
    snapshot = lambda do
      values = {}
      tty.raw(min: 0, time: 0, intr: true) do
        keys.each do |key|
          value = query.call(key)
          return nil unless value
          values[key] = value
        end
      end
      values
    rescue IOError, SystemCallError, ArgumentError
      nil
    end
    original = snapshot.call
    unless original
      notify.call('终端不支持完整配色保存，或启动时收到其它输入；保留原配色并使用纯文本。')
      tty.close
      plain.call
      return
    end
    directory = Dir.mktmpdir('jobs-terminal-style-')
    recovery = File.join(directory, 'restore.sh')
    original_bytes = keys.map { |key| original.fetch(key).fetch(:raw) }.join
    recovery_source = "#!/bin/sh\n" \
      "[ -t 0 ] && [ \"$(tty)\" = '#{tty_name}' ] || { printf '请在原终端运行恢复入口。\\n' >&2; exit 1; }\n" \
      "printf '本操作会覆盖此终端当前配色。确认恢复脚本启动前的配色，请输入 YES：' >&2\n" \
      "IFS= read -r jobs_restore_choice\n[ \"$jobs_restore_choice\" = YES ] || exit 1\n" \
      "printf '%s\\033[0m' '#{original_bytes}' > /dev/tty\n"
    File.open(recovery, File::WRONLY | File::CREAT | File::EXCL, 0o600) do |file|
      file.binmode
      file.write(recovery_source.b)
    end
    notify.call("本次终端临时使用黑底白字；强退后恢复入口：sh \"#{recovery}\"")
    changed = false
    applied = nil
    # 比较仍生效的本轮颜色，只恢复未被用户另行修改的项。
    cleanup = lambda do
      current = applied && snapshot.call
      unless current
        notify.call("终端配色未能安全自动恢复；确认覆盖当前配色后可运行：sh \"#{recovery}\"")
        return false
      end
      conflicts = []
      restore_bytes = ''.b
      keys.each do |key|
        if current.fetch(key).fetch(:rgb) == applied.fetch(key).fetch(:rgb)
          restore_bytes << original.fetch(key).fetch(:raw)
        else
          conflicts << key
        end
      end
      tty.write(restore_bytes + "\e[0m".b)
      if conflicts.empty?
        File.unlink(recovery)
        Dir.rmdir(directory)
        true
      else
        notify.call("检测到运行期间的配色变更，已保留这些项：#{conflicts.join(' ')}")
        notify.call("确认要覆盖后续改色时才使用恢复入口：sh \"#{recovery}\"")
        false
      end
    rescue IOError, SystemCallError
      notify.call("终端配色未能安全自动恢复；确认覆盖当前配色后可运行：sh \"#{recovery}\"")
      false
    end
    child_pid = nil
    guardian = false
    interrupted = nil
    previous_signals = {}
    %w[INT TERM HUP].each do |name|
      previous_signals[name] = Signal.trap(name) do
        interrupted = name
        if child_pid && name != 'INT'
          begin
            Process.kill(name, child_pid)
          rescue Errno::ESRCH
          end
        end
      end
    end
    begin
      changed = true
      tty.write(targets.map { |key, color| "\e]#{key};##{color}\a" }.join + "\e[0m")
      applied = snapshot.call
      unless applied
        notify.call('无法核实本次临时配色，已停止启动业务。')
        raise SystemExit, 1
      end
      desired = targets.all? do |key, hex|
        rgb = hex.scan(/../).map { |component| component.to_i(16) * 257 }
        applied.fetch(key).fetch(:rgb).zip(rgb).all? { |actual, expected| (actual - expected).abs <= 255 }
      end
      unless desired
        notify.call('终端未接受本次配色，恢复后使用纯文本。')
        restored = cleanup.call
        changed = false
        raise SystemExit, 1 unless restored
        plain.call
        return
      end
      if interrupted
        raise SystemExit, 128 + Signal.list.fetch(interrupted)
      end
      if Thread.list.length > 1
        restored = cleanup.call
        changed = false
        raise SystemExit, 1 unless restored
        plain.call
        return
      end
      $stdout.flush
      $stderr.flush
      begin
        child_pid = Process.fork
      rescue NotImplementedError, SystemCallError
        restored = cleanup.call
        changed = false
        raise SystemExit, 1 unless restored
        plain.call
        return
      end
      unless child_pid
        changed = false
        ENV['JOBS_TERMINAL_STYLE_TTY'] = tty_name
        ENV['JOBS_TERMINAL_STYLE_OWNER'] = Process.ppid.to_s
        raise SystemExit, 128 + Signal.list.fetch(interrupted) if interrupted
        return
      end
      guardian = true
      result = nil
      loop do
        begin
          _, result = Process.wait2(child_pid)
          break
        rescue Interrupt, Errno::EINTR
        end
      end
      status_code = result.exitstatus || 128 + result.termsig
      %w[INT TERM HUP].each { |name| Signal.trap(name, 'IGNORE') }
      restored = cleanup.call
      changed = false
      status_code = 1 if !restored && status_code.zero?
      tty.close
      Process.exit!(status_code)
    ensure
      if changed
        %w[INT TERM HUP].each { |name| Signal.trap(name, 'IGNORE') }
        cleanup.call
      end
      previous_signals.each { |name, handler| Signal.trap(name, handler) } unless guardian
      tty.close unless tty.closed?
    end
  rescue IOError, SystemCallError, LoadError => error
    if guardian
      notify.call("终端保护监督进程异常：#{error.message}")
      Process.exit!(1)
    end
    raise SystemExit, 1 if changed
    notify.call("终端保护不可用，使用纯文本：#{error.message}")
    plain.call
  end
  jobs_terminal_style_bootstrap_v1

end
# JOBS_TERMINAL_STYLE_GUARD_V1_END

require 'fileutils'
require 'json'
require 'minitest/autorun'
require 'open3'
require 'pty'
require 'timeout'
require 'tmpdir'

class CodeGraphDependencyCommandTests < Minitest::Test
  def setup
    @root = File.realpath(Dir.mktmpdir('jobs-codegraph-test-'))
    @project = File.join(@root, "工程 空格 ' $(touch SHOULD_NOT_EXIST)")
    @bin = File.join(@root, 'bin')
    @logs = File.join(@root, 'logs')
    @templates = File.join(@root, 'templates')
    @brew_prefix = File.join(@root, 'existing-brew')
    @user_brew = File.join(@root, 'user-brew')
    @system_brew = File.join(@root, 'system-brew')
    @trace = File.join(@root, 'trace')
    FileUtils.mkdir_p([@project, @bin, @logs, @templates, @brew_prefix, File.join(@root, 'clt')])
    File.write(File.join(@root, '.zprofile'), "# keep zprofile\n")
    File.write(File.join(@root, '.bash_profile'), "# keep bash profile\n")
    %w[awk cat chmod cmp cp grep head ls mkdir mktemp mv rm rmdir sed].each do |name|
      system_path = ["/bin/#{name}", "/usr/bin/#{name}"].find { |path| File.executable?(path) }
      File.symlink(system_path, File.join(@bin, name)) if system_path
    end
    @environment = {
      'PATH' => @bin, 'HOME' => @root, 'TMPDIR' => @logs, 'NO_COLOR' => '1', 'SHELL' => '/bin/zsh',
      'LANG' => 'zh_CN.UTF-8', 'LC_CTYPE' => 'UTF-8',
      'JOBS_HOMEBREW_BIN' => File.join(@bin, 'brew'), 'JOBS_HOMEBREW_INSTALL_PREFIX' => @user_brew,
      'CODEGRAPH_TEST_ROOT' => @root, 'CODEGRAPH_TEST_TRACE' => @trace,
      'CODEGRAPH_TEST_PROJECT' => @project, 'CODEGRAPH_TEST_PROJECT_JSON' => JSON.generate(@project),
      'CODEGRAPH_TEST_INDEX_JSON' => JSON.generate(File.join(@project, '.codegraph')),
      'CODEGRAPH_TEST_INITIAL_CLI' => File.join(@bin, 'codegraph'),
      'CODEGRAPH_TEST_BREW_PREFIX' => @brew_prefix,
      'CODEGRAPH_TEST_SYSTEM_PREFIX' => @system_brew,
      'CODEGRAPH_TEST_BIN' => @bin, 'CODEGRAPH_TEST_TEMPLATES' => @templates
    }
    write_mock('codegraph', codegraph_mock)
    write_mock('brew', brew_mock)
    write_mock('node', node_mock)
    write_mock('npm', npm_mock)
    write_mock('curl', curl_mock)
    write_mock('git', git_mock)
    write_mock('xcode-select', <<~'SH')
      if [ "$1" = -p ]; then
        [ "${CODEGRAPH_TEST_CLT_EXIT:-0}" = 0 ] || exit "$CODEGRAPH_TEST_CLT_EXIT"
        printf '%s/clt\n' "$CODEGRAPH_TEST_ROOT"
      else
        exit "${CODEGRAPH_TEST_CLT_INSTALL_EXIT:-0}"
      fi
    SH
    write_mock('xcrun', 'printf "%s/clang\n" "$CODEGRAPH_TEST_BIN"')
    write_mock('clang', 'exit "${CODEGRAPH_TEST_CLANG_EXIT:-0}"')
    source = File.read(File.expand_path('../JobsTerminalFinderSync/TerminalOpener.swift', File.dirname(__dir__)))
    embedded = %w[codeGraphDependencyCommand codeGraphHomebrewCommand].map do |name|
      match = source.match(/func #{name}\(\) -> String \{\n        #"""\n(.*?)\n        """#/m)
      raise "没有找到真实 #{name} 脚本" unless match

      match[1].lines.map { |line| line.delete_prefix('        ') }.join
    end.join("\n") + "\nmain \"$@\"\n"
    # 只隔离固定系统安装候选，避免缺失测试发现本机真实的 Homebrew 或 CodeGraph。
    embedded = embedded.gsub('/opt/homebrew', @system_brew).gsub('/usr/local', @system_brew)
    # 绝对路径 curl 也必须经过假下载器，防止夹具触及公网或真实安装器。
    embedded = embedded.gsub('/usr/bin/curl', 'curl')
    @script = File.join(@root, 'codegraph-command.zsh')
    File.write(@script, embedded)
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  def test_real_embedded_script_has_valid_zsh_syntax
    output, exit_status = Open3.capture2e('/bin/zsh', '-n', @script)
    assert exit_status.success?, output
  end

  def test_actual_node_probe_accepts_new_majors_when_javascript_is_available
    host_node = ENV.fetch('PATH', '').split(File::PATH_SEPARATOR).map { |entry| File.join(entry, 'node') }
                   .find { |candidate| File.executable?(candidate) && !File.directory?(candidate) }
    skip '主机没有 Node；安装链仍使用隔离假命令验证' unless host_node

    expression = File.read(@script)[/"\$[[:alnum:]_]+" -e '([^']+)'/, 1]
    refute_nil expression, '脚本应执行真实 JavaScript 体检'
    runner = <<~'JS'
      const vm = require('node:vm');
      const expression = JSON.parse(process.argv[1]);
      for (const major of [24, 26, 28, 30]) {
        vm.runInNewContext(expression, {
          process: {versions: {node: `${major}.0.0`}, exit(code) {throw new Error(`Node ${major} exited ${code}`);}},
          require
        });
      }
    JS
    output, exit_status = Open3.capture2e(host_node, '-e', runner, JSON.generate(expression))
    assert exit_status.success?, output
  end

  def test_healthy_cli_creates_only_the_selected_map_without_tool_updates
    output, exit_status = run_command(input: "\n")
    assert_equal 0, exit_status, output
    assert_includes trace, "codegraph|init --yes #{@project}"
    assert_includes trace, "codegraph|status --json #{@project}"
    assert File.file?(File.join(@project, '.codegraph/mock-index'))
    assert_includes trace, 'brew|doctor'
    assert_includes trace, 'node|-e '
    assert_includes trace, 'npm|config get prefix'
    assert_includes trace, 'curl|--version'
    assert_includes trace, 'git|--version'
    refute_match(/brew\|(?:install|reinstall|update|upgrade)|npm\|(?:install|update|uninstall)|curl\|[^\n]*https:/, trace)
    refute_match(/codegraph\|(?:upgrade|install|watch|serve)/, trace)
    assert_includes trace, 'map-env|watch=0;download=1;telemetry=0;track=1;dir=.codegraph'
    refute File.exist?(File.join(@project, 'SHOULD_NOT_EXIST'))
    assert_includes output, '代码地图更新完成'
    assert_includes File.read(log_files.fetch(0)), 'mock codegraph init'
    refute_match(/\e\[/, output)
    assert_profiles_preserved
  end

  def test_existing_cli_uses_active_brew_node_after_broken_default_even_without_npm
    create_graph_database(@project)
    active_node = install_mock_brew_node('node', npm: false)
    install_mock_brew_node('node@24')
    File.delete(File.join(@bin, 'npm'))
    @environment['CODEGRAPH_TEST_NODE_EXIT'] = '134'
    @environment['CODEGRAPH_TEST_REQUIRED_NODE'] = active_node

    output, exit_status = run_command(input: "\nCANCEL\n")
    assert_equal 0, exit_status, output
    assert_includes File.read(log_files.fetch(0)), 'v28.0.0'
    assert_includes trace, "cli-node|#{File.join(@bin, 'node')} --version"
    assert_includes trace, "cli-node|#{active_node} sync #{@project}"
    assert_includes trace, "cli-node|#{active_node} status --json #{@project}"
    refute_includes output, '未发现健康 CodeGraph'
    refute_match(/brew\|(?:install|reinstall|update|upgrade)|npm\|(?:ping|install)/, trace)
    assert_profiles_preserved
  end

  def test_existing_cli_tries_discovered_versioned_node_if_active_node_cannot_run_it
    active_node = install_mock_brew_node('node')
    versioned_node = install_mock_brew_node('node@28', npm: false)
    @environment['CODEGRAPH_TEST_REQUIRED_NODE'] = versioned_node

    output, exit_status = run_command(input: "\nCANCEL\n")
    assert_equal 0, exit_status, output
    assert_includes trace, 'brew|list --formula'
    assert_includes trace, "cli-node|#{active_node} --version"
    assert_includes trace, "cli-node|#{versioned_node} init --yes #{@project}"
    refute_includes output, '未发现健康 CodeGraph'
    refute_match(/brew\|(?:install|reinstall|update|upgrade)|npm\|(?:ping|install)/, trace)
  end

  def test_existing_cli_is_reused_after_confirmed_node_repair
    active_node = File.join(@brew_prefix, 'opt/node/bin/node')
    @environment['CODEGRAPH_TEST_REQUIRED_NODE'] = active_node
    @environment['CODEGRAPH_TEST_NODE_EXIT'] = '134'
    File.write(File.join(@brew_prefix, 'node-registered'), 'registered')

    output, exit_status = run_command
    assert_equal 0, exit_status, output
    assert_equal 1, trace.scan("brew|reinstall node\n").length
    assert_includes trace, "cli-node|#{active_node} init --yes #{@project}"
    refute_match(/npm\|(?:ping|install)/, trace)
    assert_profiles_preserved
  end

  def test_status_json_is_formatted_for_terminal_and_raw_in_plain_log
    output, exit_status = run_command(input: "\n")
    assert_equal 0, exit_status, output
    assert_equal 1, output.scan('代码地图状态（格式化显示）').length
    assert_includes output, '"pendingChanges" => {'
    assert_includes output, '"index" => {'
    refute_includes output, '{"initialized":true,"projectPath":'

    log = File.read(log_files.fetch(0))
    source_line = 'CodeGraph 上游仓库：https://github.com/colbymchenry/codegraph'
    assert_includes output, source_line
    assert_includes log, source_line
    assert_includes log, 'CodeGraph 状态原始 JSON'
    assert_includes log, '{"initialized":true,"projectPath":'
    refute_match(/\e\[/, log)
  end

  def test_health_results_use_green_amber_and_red_in_color_capable_terminal_without_coloring_log
    @environment.delete('NO_COLOR')
    @environment['TERM'] = 'xterm-256color'
    @environment['CODEGRAPH_TEST_BREW_CONFIG_EXIT'] = '42'
    @environment['CODEGRAPH_TEST_BREW_DOCTOR_EXIT'] = '44'

    output, exit_status = run_command(input: "\n")
    assert_equal 0, exit_status, output
    assert_match(/\e\[1;32m.*更新代码地图（\.codegraph）\e\[0m/, output)
    assert_match(/\e\[0;32m目标目录：/, output)
    assert_match(/\e\[1;32m✔ 体检：CodeGraph/, output)
    assert_match(/\e\[1;33m⚠ 体检：Homebrew doctor 报告维护诊断/, output)
    assert_match(/\e\[1;31m✖ 体检：Homebrew 配置 不可用/, output)
    assert_match(/\e\[1;32m✔ 代码地图更新完成/, output)
    assert_match(%r{CodeGraph 上游仓库：\e\[32;4mhttps://github\.com/colbymchenry/codegraph\e\[0m}, output)
    refute_match(/\e\[/, File.read(log_files.fetch(0)))
  end

  def test_healthy_standalone_cli_reports_missing_installation_upstream_without_installing_it
    remove_brew
    remove_node_npm
    %w[curl git xcode-select xcrun clang].each { |name| File.delete(File.join(@bin, name)) }
    output, exit_status = run_command(input: "\n")
    assert_equal 0, exit_status, output
    assert_includes output, '工具链健康体检'
    assert_includes output, 'Homebrew 缺失或版本/前缀检查失败'
    assert_includes output, '未找到能实际执行的 Node.js / npm 组合'
    assert_includes output, 'Command Line Tools 缺失或不可用'
    assert_includes output, 'curl 缺失'
    assert_includes output, 'Git 缺失'
    assert_includes output, '代码地图更新完成'
    refute_match(/(?:brew|node|npm|curl|git)\|/, trace)
    assert_profiles_preserved
  end

  def test_healthy_cli_still_reports_broken_node_npm_brew_and_download_tools
    @environment['CODEGRAPH_TEST_NODE_EXIT'] = '41'
    @environment['CODEGRAPH_TEST_BREW_CONFIG_EXIT'] = '42'
    @environment['CODEGRAPH_TEST_CURL_EXIT'] = '43'
    output, exit_status = run_command(input: "\n")
    assert_equal 0, exit_status, output
    assert_includes output, 'Homebrew 配置 不可用'
    assert_includes output, '退出码 42'
    assert_includes output, 'curl 不可用'
    assert_includes output, '退出码 43'
    assert_includes output, '未找到能实际执行的 Node.js / npm 组合'
    refute_match(/brew\|(?:install|reinstall|update|upgrade)|npm\|install/, trace)
    assert_operator output.index('工具链健康体检'), :<, output.index('mock codegraph init')
    assert_profiles_preserved
  end

  def test_healthy_cli_runs_brew_doctor_and_reports_its_warning_without_upgrading
    @environment['CODEGRAPH_TEST_BREW_DOCTOR_EXIT'] = '44'
    output, exit_status = run_command(input: "\n")
    assert_equal 0, exit_status, output
    assert_includes output, 'Homebrew doctor 报告维护诊断'
    assert_includes output, '退出码 44'
    refute_includes output, 'Homebrew doctor 不可用'
    refute_includes output, '需要该层时必须先修复'
    refute_match(/brew\|(?:install|reinstall|update|upgrade)/, trace)
    assert_profiles_preserved
  end

  def test_existing_map_is_checked_then_synced_without_reinitializing_or_deleting
    create_graph_database(@project)
    sentinel = File.join(@project, '.codegraph/keep-me')
    File.write(sentinel, 'existing index')
    output, exit_status = run_command(input: "\n")
    assert_equal 0, exit_status, output
    assert_equal 2, trace.scan('codegraph|status --json').length
    assert_includes trace, "codegraph|sync #{@project}"
    refute_includes trace, 'codegraph|init --yes'
    assert_equal 'existing index', File.read(sentinel)
    assert_operator trace.index('codegraph|status --json'), :<, trace.index("codegraph|sync #{@project}")
    assert_operator trace.index("codegraph|sync #{@project}"), :<, trace.rindex('codegraph|status --json')
    assert_equal 1, output.scan('代码地图状态（格式化显示）').length
    assert_operator output.index('mock codegraph sync'), :<, output.index('代码地图状态（格式化显示）')
    refute_includes output, '更新前项目身份校验原始 JSON'
    log = File.read(log_files.fetch(0))
    assert_equal 1, log.scan('更新前项目身份校验原始 JSON').length
    assert_equal 1, log.scan('CodeGraph 状态原始 JSON').length
  end

  def test_old_engine_and_incomplete_indexes_are_rebuilt_before_final_status
    %w[stale-engine partial-index].each do |mode|
      create_graph_database(@project)
      sentinel = File.join(@project, '.codegraph/config.json')
      File.write(sentinel, '{}')
      @environment['CODEGRAPH_TEST_STATUS_MODE'] = mode
      output, exit_status = run_command(input: "\n")
      assert_equal 0, exit_status, output
      assert_includes trace, "codegraph|index #{@project}"
      refute_includes trace, "codegraph|sync #{@project}"
      assert_equal '{}', File.read(sentinel)
      assert_equal 1, output.scan('代码地图状态（格式化显示）').length
      FileUtils.remove_entry(File.join(@project, '.codegraph'))
      FileUtils.rm_f(@trace)
    end
  end

  def test_active_rebuild_is_not_interrupted
    create_graph_database(@project)
    @environment['CODEGRAPH_TEST_STATUS_MODE'] = 'active-rebuild'
    output, exit_status = run_command(input: "\n")
    assert_equal 1, exit_status, output
    assert_includes output, '目标地图正在重建'
    refute_includes trace, "codegraph|index #{@project}"
    refute_includes trace, "codegraph|sync #{@project}"
  end

  def test_nonempty_confirmation_waits_for_empty_enter_before_probing
    output, exit_status = run_command(input: "text\n \n\u0004")
    assert_equal 1, exit_status, output
    assert_equal 3, output.scan('按回车继续').size
    assert_empty trace
    assert_empty log_files
    refute File.exist?(File.join(@project, '.codegraph'))

    output, exit_status = run_command(input: "text\n \n\n")
    assert_equal 0, exit_status, output
    assert_equal 3, output.scan('按回车继续').size
    assert_includes trace, "codegraph|init --yes #{@project}"
  end

  def test_noninteractive_input_stops_before_logs_or_tool_execution
    output, exit_status = Open3.capture2e(@environment, '/bin/zsh', '-f', @script, @project,
                                         stdin_data: "\n\n", unsetenv_others: true)
    refute exit_status.success?
    assert_includes output, '没有可交互输入'
    assert_empty trace
    assert_empty log_files
    refute File.exist?(File.join(@project, '.codegraph'))
  end

  def test_waiting_for_the_first_confirmation_does_not_write_or_probe_tools
    output, exit_status = run_command(input: "\u0003", before_input: lambda {
      assert_empty trace
      assert_empty log_files
      refute File.exist?(File.join(@project, '.codegraph'))
    })
    assert_equal 130, exit_status, output
    assert_includes output, '按回车继续'
    assert_empty trace
    assert_empty log_files
  end

  def test_cancelling_missing_cli_installation_does_not_run_installation_tools_or_build_map
    remove_cli
    output, exit_status = run_command(input: "\nCANCEL\n")
    assert_equal 0, exit_status, output
    assert_includes output, '已取消安装'
    refute_match(/brew\|(?:config|doctor|install|reinstall|update|upgrade)|npm\||curl\||codegraph\|/, trace)
    refute File.exist?(File.join(@root, '.local'))
    refute File.exist?(File.join(@project, '.codegraph'))
    assert_profiles_preserved
  end

  def test_missing_cli_uses_official_npm_package_and_user_prefix_after_confirmation
    remove_cli
    output, exit_status = run_command
    assert_equal 0, exit_status, output
    expected_prefix = File.join(@root, '.local/share/jobs-codegraph')
    assert_includes trace, "npm|install --global --prefix #{expected_prefix} --registry https://registry.npmjs.org/"
    assert_includes trace, '@colbymchenry/codegraph@latest'
    assert_includes trace, "map-bin|#{expected_prefix}/bin/codegraph"
    assert_includes trace, 'brew|doctor'
    assert_includes trace, 'npm|ping --registry https://registry.npmjs.org/'
    assert_equal 1, trace.scan('https://registry.npmjs.org/@colbymchenry%2fcodegraph/latest').length
    refute_includes trace, 'registry.npmmirror.com'
    refute_match(/brew\|(?:upgrade|update|install node|reinstall node)\b/, trace)
    refute_match(/npm\|(?:config set|uninstall|update)/, trace)
    assert_operator output.index('来源｜CodeGraph'), :<, output.index('mock npm install')
    assert_profiles_preserved
  end

  def test_mainland_uses_npm_mirror_without_testing_official_registry
    remove_cli
    @environment['CODEGRAPH_TEST_REGION'] = 'CN'
    output, exit_status = run_command
    assert_equal 0, exit_status, output
    assert_equal 1, trace.scan('https://registry.npmmirror.com/@colbymchenry%2fcodegraph/latest').length
    refute_includes trace, 'registry.npmjs.org'
    assert_includes trace, 'npm|ping --registry https://registry.npmmirror.com/'
    assert_match(%r{npm\|install [^\n]+ --registry https://registry\.npmmirror\.com/ }, trace)
  end

  %w[US XX].each do |region|
    define_method("test_slow_official_registry_keeps_official_source_#{region}") do
      remove_cli
      @environment['CODEGRAPH_TEST_REGION'] = region
      @environment['CODEGRAPH_TEST_NPM_RATE'] = '512'
      output, exit_status = run_command
      assert_equal 0, exit_status, output
      assert_includes trace, 'registry.npmjs.org/@colbymchenry%2fcodegraph/latest'
      refute_includes trace, 'registry.npmmirror.com'
      assert_includes trace, 'npm|ping --registry https://registry.npmjs.org/'
      assert_equal 1, trace.scan('npm|install --global').length
      assert_match(%r{npm\|install [^\n]+ --registry https://registry\.npmjs\.org/ }, trace)
    end
  end

  def test_explicit_registry_skips_probes_and_registry_overrides
    remove_cli
    @environment['npm_config_registry'] = 'https://registry.example.invalid/'
    output, exit_status = run_command
    assert_equal 0, exit_status, output
    refute_match(/curl\|[^\n]*https:|--registry /, trace)
    assert_equal 1, trace.scan('npm|ping ').length
    assert_equal 1, trace.scan('npm|install --global').length
  end

  def test_broken_cli_and_broken_help_are_replaced_once_in_the_user_prefix
    @environment['CODEGRAPH_TEST_INITIAL_VERSION_EXIT'] = '19'
    output, exit_status = run_command
    assert_equal 0, exit_status, output
    assert_equal 1, trace.scan('npm|install --global').length
    assert_includes output, 'mock codegraph init'
    refute_includes trace, 'codegraph|upgrade'
    File.delete(@trace)
    FileUtils.remove_entry(File.join(@root, '.local'))
    FileUtils.remove_entry(File.join(@project, '.codegraph'))
    @environment.delete('CODEGRAPH_TEST_INITIAL_VERSION_EXIT')
    @environment['CODEGRAPH_TEST_INITIAL_HELP_EXIT'] = '20'
    output, exit_status = run_command
    assert_equal 0, exit_status, output
    assert_equal 1, trace.scan('npm|install --global').length
  end

  def test_missing_node_npm_are_installed_by_brew_and_rechecked_before_cli_installation
    remove_cli
    remove_node_npm
    output, exit_status = run_command
    assert_equal 0, exit_status, output
    assert_includes trace, "brew|install node\n"
    assert_operator trace.index("brew|install node\n"), :<, trace.index('npm|install --global')
    assert_includes trace, 'node|-e '
    assert_profiles_preserved
  end

  def test_registered_broken_node_npm_are_reinstalled_once
    remove_cli
    remove_node_npm
    File.write(File.join(@brew_prefix, 'node-registered'), 'registered')
    @environment['CODEGRAPH_TEST_NPM_VERSION_EXIT'] = '21'
    @environment['CODEGRAPH_TEST_REPAIR_RESETS_NPM'] = '1'
    output, exit_status = run_command
    assert_equal 0, exit_status, output
    assert_equal 1, trace.scan("brew|reinstall node\n").length
    refute_includes trace, "brew|install node\n"
  end

  def test_missing_brew_can_choose_system_location_without_touching_profiles
    remove_cli
    remove_brew
    @environment['CODEGRAPH_TEST_BREW_PREFIX'] = @system_brew
    output, exit_status = run_command(input: "\n\nYES\n")
    assert_equal 0, exit_status, output
    assert_includes trace, 'installer|system'
    assert_includes trace, 'https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh'
    assert File.file?(File.join(@system_brew, 'bin/brew'))
    refute File.exist?(@user_brew)
    assert_profiles_preserved
  end

  def test_missing_brew_can_choose_user_location_without_sudo_or_profile_changes
    remove_cli
    remove_brew
    @environment['CODEGRAPH_TEST_BREW_PREFIX'] = @user_brew
    output, exit_status = run_command(input: "\n\n\n")
    assert_equal 0, exit_status, output
    assert_includes trace, 'https://api.github.com/repos/Homebrew/brew/releases/latest'
    assert_includes trace, 'https://github.com/Homebrew/brew.git'
    assert File.file?(File.join(@user_brew, 'bin/brew'))
    refute File.exist?(@system_brew)
    refute_includes trace, 'installer|system'
    assert_profiles_preserved
  end

  def test_missing_or_broken_curl_stops_before_brew_or_npm_installation
    remove_cli
    @environment['CODEGRAPH_TEST_CURL_EXIT'] = '22'
    output, exit_status = run_command
    assert_equal 1, exit_status
    assert_includes output, 'curl 不可用'
    refute_match(/brew\|(?:config|doctor|install|reinstall)|npm\|/, trace)
    File.delete(File.join(@bin, 'curl'))
    _, exit_status = run_command
    assert_equal 1, exit_status
  end

  def test_unavailable_clt_requests_system_installation_then_stops_downstream
    remove_cli
    @environment['CODEGRAPH_TEST_CLT_EXIT'] = '23'
    output, exit_status = run_command
    assert_equal 1, exit_status
    assert_includes output, 'Command Line Tools 尚未就绪'
    assert_includes trace, 'xcode-select|--install'
    refute_match(/brew\|(?:config|doctor|install|reinstall)|npm\|/, trace)
    refute File.exist?(File.join(@project, '.codegraph'))
  end

  def test_missing_xcrun_and_broken_clang_do_not_reach_brew_installation
    remove_cli
    @environment['CODEGRAPH_TEST_CLANG_EXIT'] = '24'
    _, exit_status = run_command
    assert_equal 1, exit_status
    refute_match(/brew\|(?:config|doctor|install|reinstall)|npm\|/, trace)
    File.delete(File.join(@bin, 'xcrun'))
    output, exit_status = run_command
    assert_equal 1, exit_status
    assert_includes output, '缺少 xcode-select/xcrun'
  end

  def test_broken_brew_configuration_stops_before_node_or_cli_installation
    remove_cli
    @environment['CODEGRAPH_TEST_BREW_CONFIG_EXIT'] = '25'
    output, exit_status = run_command
    assert_equal 1, exit_status
    assert_includes output, 'Homebrew 当前进程环境激活失败'
    refute_match(/npm\||brew\|(?:install|reinstall)/, trace)
  end

  def test_brew_doctor_warning_does_not_reinstall_a_healthy_package_manager
    remove_cli
    @environment['CODEGRAPH_TEST_BREW_DOCTOR_EXIT'] = '25'
    output, exit_status = run_command
    assert_equal 0, exit_status, output
    assert_includes output, 'Homebrew doctor'
    refute_match(/brew\|(?:install|reinstall|update|upgrade)/, trace)
    assert_profiles_preserved
  end

  def test_invalid_installer_is_never_retried_or_executed
    remove_cli
    remove_brew
    @environment['CODEGRAPH_TEST_INVALID_INSTALLER'] = '1'
    output, exit_status = run_command(input: "\n\nYES\n")
    assert_equal 1, exit_status, output
    assert_includes output, '安装器内容校验失败'
    assert_equal 1, trace.scan('https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh').length
    refute_includes trace, 'installer|system'
    refute_includes trace, 'npm|'
    assert_profiles_preserved
  end

  def test_failed_brew_installation_stops_without_switching_locations
    remove_cli
    remove_brew
    @environment['CODEGRAPH_TEST_INSTALLER_EXIT'] = '26'
    output, exit_status = run_command(input: "\n\nYES\n")
    assert_equal 1, exit_status
    assert_includes output, '系统目录 Homebrew 安装失败'
    assert_equal 1, trace.scan('installer|system').length
    refute_includes trace, 'https://api.github.com/repos/Homebrew/brew/releases/latest'
    refute_includes trace, 'npm|'
    assert_profiles_preserved
  end

  def test_brew_installation_success_without_healthy_result_stops
    remove_cli
    remove_brew
    @environment['CODEGRAPH_TEST_INSTALLER_SKIP_BREW'] = '1'
    output, exit_status = run_command(input: "\n\nYES\n")
    assert_equal 1, exit_status
    assert_includes output, '未找到健康 Homebrew'
    refute_includes trace, 'npm|'
  end

  def test_failed_node_installation_does_not_install_cli_or_retry
    remove_cli
    remove_node_npm
    @environment['CODEGRAPH_TEST_NODE_INSTALL_EXIT'] = '27'
    output, exit_status = run_command
    assert_equal 1, exit_status
    assert_includes output, 'Homebrew Node.js 安装或修复失败'
    assert_equal 1, trace.scan("brew|install node\n").length
    refute_includes trace, 'npm|install --global'
  end

  def test_node_installation_success_with_broken_result_stops_after_one_attempt
    remove_cli
    remove_node_npm
    @environment['CODEGRAPH_TEST_NODE_AFTER_INSTALL_EXIT'] = '28'
    output, exit_status = run_command
    assert_equal 1, exit_status
    assert_includes output, 'Node/npm 安装后复检失败'
    assert_equal 1, trace.scan("brew|install node\n").length
    refute_includes trace, 'npm|install --global'
  end

  def test_registry_failure_does_not_install_cli_or_build_map
    remove_cli
    @environment['CODEGRAPH_TEST_NPM_PING_EXIT'] = '29'
    output, exit_status = run_command
    assert_equal 1, exit_status
    assert_includes output, 'npm Registry 不可用，未开始安装 CodeGraph'
    assert_equal 1, trace.scan('npm|ping ').length
    refute_includes trace, 'npm|install --global'
    refute File.exist?(File.join(@project, '.codegraph'))
  end

  def test_failed_cli_installation_does_not_build_map_or_retry
    remove_cli
    @environment['CODEGRAPH_TEST_NPM_INSTALL_EXIT'] = '30'
    output, exit_status = run_command
    assert_equal 1, exit_status
    assert_includes output, 'CodeGraph 官方 npm 包安装失败'
    assert_equal 1, trace.scan('npm|install --global').length
    refute File.exist?(File.join(@project, '.codegraph'))
  end

  def test_cli_installation_success_with_broken_result_stops_before_map
    remove_cli
    @environment['CODEGRAPH_TEST_INSTALLED_VERSION_EXIT'] = '31'
    output, exit_status = run_command
    assert_equal 1, exit_status
    assert_includes output, 'CodeGraph 安装后版本或 CLI 接口复检失败'
    assert_equal 1, trace.scan('npm|install --global').length
    refute File.exist?(File.join(@project, '.codegraph'))
  end

  def test_map_command_and_status_failures_preserve_the_external_exit_code
    @environment['CODEGRAPH_TEST_MAP_EXIT'] = '41'
    output, exit_status = run_command(input: "\n")
    assert_equal 41, exit_status
    assert_includes output, '代码地图命令执行失败'
    refute_includes output, '✔ 代码地图更新完成'
    @environment.delete('CODEGRAPH_TEST_MAP_EXIT')
    @environment['CODEGRAPH_TEST_STATUS_EXIT'] = '42'
    output, exit_status = run_command(input: "\n")
    assert_equal 42, exit_status
    assert_includes output, 'CodeGraph 状态读取失败'
  end

  def test_existing_map_belonging_to_another_project_is_not_synced
    create_graph_database(@project)
    @environment['CODEGRAPH_TEST_STATUS_MODE'] = 'other-project'
    output, exit_status = run_command(input: "\n")
    assert_equal 1, exit_status
    assert_includes output, '地图项目身份或输出位置不匹配'
    refute_includes output, '代码地图状态（格式化显示）'
    refute_includes trace, "codegraph|sync #{@project}"
    refute_includes trace, 'codegraph|init --yes'
  end

  def test_invalid_or_incomplete_status_is_not_reported_as_success
    %w[invalid incomplete missing-time other-index pending pending-modified pending-removed refs-pending missing-count missing-added missing-modified missing-removed optional-pending partial-with-parse-errors still-stale].each do |mode|
      @environment['CODEGRAPH_TEST_STATUS_MODE'] = mode
      output, exit_status = run_command(input: "\n")
      assert_equal 1, exit_status, "#{mode}: #{output}"
      refute_includes output, '代码地图状态（格式化显示）'
      refute_includes output, '✔ 代码地图更新完成'
      FileUtils.remove_entry(File.join(@project, '.codegraph')) if File.directory?(File.join(@project, '.codegraph'))
    end
  end

  def test_completed_index_reports_individual_parse_warnings
    @environment['CODEGRAPH_TEST_STATUS_MODE'] = 'optional-parse-errors'
    output, exit_status = run_command(input: "\n")
    assert_equal 0, exit_status, output
    assert_includes output, '1 个文件无法解析'
    assert_includes output, 'codegraph files --json'
    assert_equal 1, output.scan('代码地图状态（格式化显示）').length
  end

  def test_published_1_6_2_status_and_optional_new_fields_are_both_supported
    %w[published-1.6.2 with-optional].each do |mode|
      @environment['CODEGRAPH_TEST_STATUS_MODE'] = mode
      output, exit_status = run_command(input: "\n")
      assert_equal 0, exit_status, "#{mode}: #{output}"
      assert_includes output, '✔ 代码地图更新完成'
      FileUtils.remove_entry(File.join(@project, '.codegraph'))
    end
  end

  def test_map_directory_without_database_is_initialized_without_deleting_other_content
    FileUtils.mkdir_p(File.join(@project, '.codegraph'))
    sentinel = File.join(@project, '.codegraph/config.json')
    File.write(sentinel, 'keep configuration')
    output, exit_status = run_command(input: "\n")
    assert_equal 0, exit_status, output
    assert_includes trace, "codegraph|init --yes #{@project}"
    refute_includes trace, "codegraph|sync #{@project}"
    assert_equal 'keep configuration', File.read(sentinel)
  end

  def test_symlink_or_regular_file_map_is_rejected_without_running_cli
    other = File.join(@root, 'other-project')
    FileUtils.mkdir_p(other)
    map = File.join(@project, '.codegraph')
    File.symlink(other, map)
    output, exit_status = run_command(input: "\n")
    assert_equal 1, exit_status
    assert_includes output, '符号链接'
    assert_empty trace
    assert_empty Dir.children(other)
    File.delete(map)
    File.write(map, 'keep file')
    _, exit_status = run_command(input: "\n")
    assert_equal 1, exit_status
    assert_equal 'keep file', File.read(map)
    assert_empty trace
  end

  def test_database_or_sidecar_symlinks_cannot_redirect_writes_to_another_project
    FileUtils.mkdir_p(File.join(@project, '.codegraph'))
    other_database = File.join(@root, 'another-project.db')
    File.write(other_database, 'untouched database')
    %w[codegraph.db codegraph.db-wal codegraph.db-shm codegraph.db-journal].each do |name|
      link = File.join(@project, '.codegraph', name)
      File.symlink(other_database, link)
      output, exit_status = run_command(input: "\n")
      assert_equal 1, exit_status, output
      assert_includes output, '符号链接'
      assert_empty trace
      assert_equal 'untouched database', File.read(other_database)
      File.delete(link)
    end
  end

  def test_invalid_or_incomplete_database_stops_before_status_can_fall_back_to_parent
    create_graph_database(@root)
    parent_database = File.join(@root, '.codegraph/codegraph.db')
    parent_contents = File.binread(parent_database)
    FileUtils.mkdir_p(File.join(@project, '.codegraph'))
    database = File.join(@project, '.codegraph/codegraph.db')
    [:empty, :corrupt, :missing_nodes].each do |kind|
      File.delete(database) if File.exist?(database)
      case kind
      when :empty then File.write(database, '')
      when :corrupt then File.write(database, 'not a SQLite database')
      when :missing_nodes then create_graph_database(@project, schema: 'CREATE TABLE another_table (id TEXT);')
      end
      target_contents = File.binread(database)
      output, exit_status = run_command(input: "\n")
      assert_equal 1, exit_status, "#{kind}: #{output}"
      refute_includes trace, 'codegraph|status --json'
      refute_includes trace, "codegraph|sync #{@project}"
      refute_includes trace, "codegraph|init --yes #{@project}"
      assert_equal target_contents, File.binread(database)
      assert_equal parent_contents, File.binread(parent_database)
    end
  end

  def test_checkpointed_wal_database_without_sidecars_uses_immutable_schema_check
    database = create_checkpointed_wal_graph_database(@project)
    assert_equal [2, 2], File.binread(database).byteslice(18, 2).bytes
    %W[#{database}-wal #{database}-shm #{database}-journal].each do |sidecar|
      refute File.exist?(sidecar)
    end

    output, exit_status = run_command(input: "\n")
    assert_equal 0, exit_status, output
    assert_includes output, '已用 immutable 静态只读校验'
    assert_includes trace, "codegraph|status --json #{@project}"
    assert_includes trace, "codegraph|sync #{@project}"
  end

  def test_wal_database_with_sidecar_stops_before_immutable_schema_check
    database = create_checkpointed_wal_graph_database(@project)
    FileUtils.mkdir_p("#{database}-wal")

    output, exit_status = run_command(input: "\n")
    assert_equal 1, exit_status, output
    assert_includes output, '存在 WAL/journal sidecar'
    refute_includes trace, 'codegraph|status --json'
    refute_includes trace, "codegraph|sync #{@project}"
  end

  def test_successful_map_command_without_local_schema_does_not_read_status_or_claim_success
    @environment['CODEGRAPH_TEST_SKIP_DATABASE'] = '1'
    output, exit_status = run_command(input: "\n")
    assert_equal 1, exit_status, output
    refute_includes trace, 'codegraph|status --json'
    refute_includes output, '✔ 代码地图更新完成'
  end

  def test_sqlite_health_and_schema_checks_do_not_load_user_sqliterc
    poison_marker = File.join(@root, 'sqliterc-was-read')
    File.write(File.join(@root, '.sqliterc'), ".shell /usr/bin/touch #{poison_marker}\n")
    create_graph_database(@project)
    output, exit_status = run_command(input: "\n")
    assert_equal 0, exit_status, output
    refute File.exist?(poison_marker)
  end

  private

  def trace
    File.file?(@trace) ? File.read(@trace) : ''
  end

  def log_files
    Dir[File.join(@logs, 'JobsTerminalOpener-CodeGraph.*')]
  end

  def assert_profiles_preserved
    assert_equal "# keep zprofile\n", File.read(File.join(@root, '.zprofile'))
    assert_equal "# keep bash profile\n", File.read(File.join(@root, '.bash_profile'))
  end

  def remove_cli
    File.delete(File.join(@bin, 'codegraph'))
  end

  def remove_brew
    File.delete(File.join(@bin, 'brew'))
    @environment.delete('JOBS_HOMEBREW_BIN')
  end

  def remove_node_npm
    %w[node npm].each { |name| File.delete(File.join(@bin, name)) }
  end

  def install_mock_brew_node(formula, npm: true)
    directory = File.join(@brew_prefix, 'opt', formula, 'bin')
    FileUtils.mkdir_p(directory)
    FileUtils.cp(File.join(@templates, 'node'), directory, preserve: true)
    FileUtils.cp(File.join(@templates, 'npm'), directory, preserve: true) if npm
    File.join(directory, 'node')
  end

  def create_graph_database(project, schema: 'CREATE TABLE nodes (id TEXT PRIMARY KEY);')
    directory = File.join(project, '.codegraph')
    FileUtils.mkdir_p(directory)
    output, status = Open3.capture2e('/usr/bin/sqlite3', '-batch', '-init', '/dev/null',
                                     File.join(directory, 'codegraph.db'), schema)
    raise "SQLite 夹具创建失败：#{output}" unless status.success?
  end

  def create_checkpointed_wal_graph_database(project)
    directory = File.join(project, '.codegraph')
    database = File.join(directory, 'codegraph.db')
    FileUtils.mkdir_p(directory)
    output, status = Open3.capture2e(
      '/usr/bin/sqlite3',
      '-batch',
      '-init',
      '/dev/null',
      database,
      'PRAGMA journal_mode=WAL; CREATE TABLE nodes (id TEXT PRIMARY KEY); PRAGMA wal_checkpoint(TRUNCATE);'
    )
    raise "WAL SQLite 夹具创建失败：#{output}" unless status.success?

    FileUtils.rm_f(["#{database}-wal", "#{database}-shm", "#{database}-journal"])
    database
  end

  def write_mock(name, body)
    script = "#!/bin/sh\nprintf '#{name}|%s\\n' \"$*\" >> \"$CODEGRAPH_TEST_TRACE\"\n#{body}\n"
    [File.join(@bin, name), File.join(@templates, name)].each do |path|
      File.delete(path) if File.symlink?(path)
      File.write(path, script)
      File.chmod(0o700, path)
    end
  end

  def run_command(input: "\n\n", before_input: nil)
    output = +''
    exit_status = nil
    # 后台启动测试时，父 Shell 可将 SIGINT 设为忽略。只在 Ctrl+C 场景恢复实际终端的信号处理。
    previous_int = Signal.trap('INT', 'DEFAULT') if input == "\u0003"
    Timeout.timeout(30) do
      PTY.spawn(@environment, '/bin/zsh', '-f', @script, @project, unsetenv_others: true) do |reader, writer, process_id|
        if before_input
          output << reader.readpartial(4096) until output.b.include?('👉 按回车继续'.b)
          before_input.call
        end
        writer.write(input)
        begin
          loop { output << reader.readpartial(4096) }
        rescue EOFError, Errno::EIO
          _, status = Process.wait2(process_id)
          exit_status = status.exitstatus || 128 + status.termsig
        end
      end
    end
    [output.force_encoding(Encoding::UTF_8), exit_status]
  ensure
    Signal.trap('INT', previous_int) if previous_int
  end

  def codegraph_mock
    <<~'SH'
      if [ -n "${CODEGRAPH_TEST_REQUIRED_NODE:-}" ]; then
        selected_node="$(command -v node)"
        printf 'cli-node|%s %s\n' "$selected_node" "$*" >> "$CODEGRAPH_TEST_TRACE"
        [ -n "$selected_node" ] && "$selected_node" --version >/dev/null || exit 134
        [ "$selected_node" = "$CODEGRAPH_TEST_REQUIRED_NODE" ] || exit 1
      fi
      if [ "$1" = --version ]; then
        if [ "$0" = "$CODEGRAPH_TEST_INITIAL_CLI" ]; then
          [ "${CODEGRAPH_TEST_INITIAL_VERSION_EXIT:-0}" = 0 ] || exit "$CODEGRAPH_TEST_INITIAL_VERSION_EXIT"
        else
          [ "${CODEGRAPH_TEST_INSTALLED_VERSION_EXIT:-0}" = 0 ] || exit "$CODEGRAPH_TEST_INSTALLED_VERSION_EXIT"
        fi
        printf '1.6.2\n'
        exit 0
      fi
      if [ "${2:-}" = --help ]; then
        [ "$0" != "$CODEGRAPH_TEST_INITIAL_CLI" ] || exit "${CODEGRAPH_TEST_INITIAL_HELP_EXIT:-0}"
        exit 0
      fi
      printf 'map-bin|%s\n' "$0" >> "$CODEGRAPH_TEST_TRACE"
      printf 'map-env|watch=%s;download=%s;telemetry=%s;track=%s;dir=%s\n' "$CODEGRAPH_NO_WATCH" "$CODEGRAPH_NO_DOWNLOAD" "$CODEGRAPH_TELEMETRY" "$DO_NOT_TRACK" "$CODEGRAPH_DIR" >> "$CODEGRAPH_TEST_TRACE"
      command="$1"
      shift
      target=''
      for argument in "$@"; do
        case "$argument" in --*) ;; *) target="$argument" ;; esac
      done
      [ "$target" = "$CODEGRAPH_TEST_PROJECT" ] || exit 95
      case "$command" in
        init|sync|index)
          [ "${CODEGRAPH_TEST_MAP_EXIT:-0}" = 0 ] || exit "$CODEGRAPH_TEST_MAP_EXIT"
          /bin/mkdir -p "$target/.codegraph"
          if [ "${CODEGRAPH_TEST_SKIP_DATABASE:-0}" != 1 ]; then
            /usr/bin/sqlite3 -batch -init /dev/null "$target/.codegraph/codegraph.db" 'CREATE TABLE IF NOT EXISTS nodes (id TEXT PRIMARY KEY);' || exit 105
          fi
          printf 'mock index\n' > "$target/.codegraph/mock-index"
          printf 'mock codegraph %s\n' "$command"
          ;;
        status)
          [ "${CODEGRAPH_TEST_STATUS_EXIT:-0}" = 0 ] || exit "$CODEGRAPH_TEST_STATUS_EXIT"
          project="$CODEGRAPH_TEST_PROJECT_JSON"
          index="$CODEGRAPH_TEST_INDEX_JSON"
          state=complete
          time='"lastIndexed":"2026-10-18T12:00:00.000Z",'
          count=0
          counts='"pendingRefs":0,'
          pending='"added":0,"modified":0,"removed":0'
          rebuild=false
          case "${CODEGRAPH_TEST_STATUS_MODE:-}" in
            invalid) printf 'invalid JSON\n'; exit 0 ;;
            incomplete) state=building ;;
            missing-time) time='' ;;
            other-project) project='"/another/project"' ;;
            other-index) index='"/another/.codegraph"' ;;
            pending) count=1 ;;
            pending-modified) pending='"added":0,"modified":1,"removed":0' ;;
            pending-removed) pending='"added":0,"modified":0,"removed":1' ;;
            refs-pending) counts='"pendingRefs":1,' ;;
            missing-count) counts='' ;;
            missing-added) pending='"modified":0,"removed":0' ;;
            missing-modified) pending='"added":0,"removed":0' ;;
            missing-removed) pending='"added":0,"modified":0' ;;
            with-optional) counts='"pendingRefs":0,"filesNeedingReindex":0,"filesWithParseErrors":0,' ;;
            optional-pending) counts='"pendingRefs":0,"filesNeedingReindex":1,"filesWithParseErrors":0,' ;;
            optional-parse-errors) counts='"pendingRefs":0,"filesNeedingReindex":0,"filesWithParseErrors":1,' ;;
            partial-with-parse-errors)
              state=partial
              counts='"pendingRefs":0,"filesNeedingReindex":0,"filesWithParseErrors":1,'
              ;;
            stale-engine)
              if [ ! -f "$target/.codegraph/mock-index" ]; then
                counts='"pendingRefs":0,"reindexRecommended":true,'
              fi
              ;;
            still-stale) counts='"pendingRefs":0,"reindexRecommended":true,' ;;
            partial-index)
              if [ ! -f "$target/.codegraph/mock-index" ]; then state=partial; fi
              ;;
            active-rebuild) rebuild=true ;;
          esac
          if [ "$count" != 0 ]; then pending='"added":1,"modified":0,"removed":0'; fi
          printf '{"initialized":true,"projectPath":%s,"indexPath":%s,%s"rebuildInProgress":%s,"pendingChanges":{%s},"index":{%s"state":"%s"}}\n' "$project" "$index" "$time" "$rebuild" "$pending" "$counts" "$state"
          ;;
        *) exit 96 ;;
      esac
    SH
  end

  def node_mock
    <<~'SH'
      if [ -f "$CODEGRAPH_TEST_ROOT/node-repaired" ]; then
        [ "${CODEGRAPH_TEST_NODE_AFTER_INSTALL_EXIT:-0}" = 0 ] || exit "$CODEGRAPH_TEST_NODE_AFTER_INSTALL_EXIT"
      elif [ "$0" = "$CODEGRAPH_TEST_BIN/node" ]; then
        [ "${CODEGRAPH_TEST_NODE_EXIT:-0}" = 0 ] || exit "$CODEGRAPH_TEST_NODE_EXIT"
      fi
      if [ "$1" = --version ]; then
        case "$0" in
          */node@*/bin/node)
            formula_path="${0%/bin/node}"
            printf 'v%s.0.0\n' "${formula_path##*@}"
            ;;
          *) printf 'v28.0.0\n' ;;
        esac
      fi
    SH
  end

  def npm_mock
    <<~'SH'
      case "$1" in
        --version)
          [ ! -f "$CODEGRAPH_TEST_ROOT/node-repaired" ] || [ "${CODEGRAPH_TEST_REPAIR_RESETS_NPM:-0}" != 1 ] || exit 0
          exit "${CODEGRAPH_TEST_NPM_VERSION_EXIT:-0}"
          ;;
        config|root) printf '%s/npm-prefix\n' "$CODEGRAPH_TEST_ROOT" ;;
        ping) exit "${CODEGRAPH_TEST_NPM_PING_EXIT:-0}" ;;
        install)
          [ "${CODEGRAPH_TEST_NPM_INSTALL_EXIT:-0}" = 0 ] || exit "$CODEGRAPH_TEST_NPM_INSTALL_EXIT"
          prefix=''
          while [ "$#" -gt 0 ]; do
            if [ "$1" = --prefix ]; then shift; prefix="$1"; fi
            shift
          done
          [ "$prefix" = "$CODEGRAPH_TEST_ROOT/.local/share/jobs-codegraph" ] || exit 97
          /bin/mkdir -p "$prefix/bin"
          /bin/cp "$CODEGRAPH_TEST_TEMPLATES/codegraph" "$prefix/bin/codegraph"
          printf 'mock npm install\n'
          ;;
        *) exit 98 ;;
      esac
    SH
  end

  def brew_mock
    <<~'SH'
      prefix="$CODEGRAPH_TEST_BREW_PREFIX"
      case "$1" in
        --version) printf 'Homebrew 4.6.0\n'; exit "${CODEGRAPH_TEST_BREW_VERSION_EXIT:-0}" ;;
        --prefix)
          if [ "$#" = 1 ]; then
            printf '%s\n' "$prefix"
          elif [ -d "$prefix/opt/$2" ]; then
            printf '%s/opt/%s\n' "$prefix" "$2"
          else
            exit 1
          fi
          ;;
        config) exit "${CODEGRAPH_TEST_BREW_CONFIG_EXIT:-0}" ;;
        doctor) exit "${CODEGRAPH_TEST_BREW_DOCTOR_EXIT:-0}" ;;
        shellenv) printf 'export PATH="%s/bin:$PATH"\n' "$prefix" ;;
        list)
          if [ "$#" -gt 2 ]; then
            [ -f "$prefix/node-registered" ] || exit 1
          else
            for formula_path in "$prefix"/opt/node*; do
              [ -d "$formula_path" ] || continue
              printf '%s\n' "${formula_path##*/}"
            done
          fi
          ;;
        install|reinstall)
          [ "$2" = node ] || exit 99
          [ "${CODEGRAPH_TEST_NODE_INSTALL_EXIT:-0}" = 0 ] || exit "$CODEGRAPH_TEST_NODE_INSTALL_EXIT"
          /bin/mkdir -p "$prefix/opt/node/bin"
          /bin/cp "$CODEGRAPH_TEST_TEMPLATES/node" "$prefix/opt/node/bin/node"
          /bin/cp "$CODEGRAPH_TEST_TEMPLATES/npm" "$prefix/opt/node/bin/npm"
          printf 'repaired\n' > "$CODEGRAPH_TEST_ROOT/node-repaired"
          ;;
        *) exit 100 ;;
      esac
    SH
  end

  def curl_mock
    <<~'SH'
      if [ "$1" = --version ]; then exit "${CODEGRAPH_TEST_CURL_EXIT:-0}"; fi
      case "$*" in
        *'https://www.cloudflare.com/cdn-cgi/trace')
          printf 'loc=%s\n' "${CODEGRAPH_TEST_REGION:-US}"
          exit 0 ;;
        *'https://registry.npmjs.org/@colbymchenry%2fcodegraph/latest')
          printf '{"name":"@colbymchenry/codegraph"}\n200 24000 %s 0.1\n' "${CODEGRAPH_TEST_NPM_RATE:-100000}"
          exit 0 ;;
        *'https://registry.npmmirror.com/@colbymchenry%2fcodegraph/latest')
          printf '{"name":"@colbymchenry/codegraph"}\n200 24000 180000 0.1\n'
          exit 0 ;;
      esac
      destination=''
      for argument in "$@"; do
        if [ "$previous" = -o ]; then destination="$argument"; fi
        previous="$argument"
      done
      case "$destination" in "$CODEGRAPH_TEST_ROOT"/*) ;; *) exit 101 ;; esac
      case "$*" in
        *api.github.com*) printf '{"tag_name":"4.6.0"}\n' > "$destination" ;;
        *raw.githubusercontent.com*)
          if [ "${CODEGRAPH_TEST_INVALID_INSTALLER:-0}" = 1 ]; then
            printf 'echo "installer|system" >> "$CODEGRAPH_TEST_TRACE"\n' > "$destination"
            exit 0
          fi
          /bin/cat > "$destination" <<'INSTALLER'
      #!/bin/bash
      printf 'installer|system\n' >> "$CODEGRAPH_TEST_TRACE"
      [ "${CODEGRAPH_TEST_INSTALLER_EXIT:-0}" = 0 ] || exit "$CODEGRAPH_TEST_INSTALLER_EXIT"
      [ "${CODEGRAPH_TEST_INSTALLER_SKIP_BREW:-0}" != 1 ] || exit 0
      case "$CODEGRAPH_TEST_SYSTEM_PREFIX" in "$CODEGRAPH_TEST_ROOT"/*) ;; *) exit 102 ;; esac
      /bin/mkdir -p "$CODEGRAPH_TEST_SYSTEM_PREFIX/bin"
      /bin/cp "$CODEGRAPH_TEST_TEMPLATES/brew" "$CODEGRAPH_TEST_SYSTEM_PREFIX/bin/brew"
      INSTALLER
          ;;
        *) exit 103 ;;
      esac
    SH
  end

  def git_mock
    <<~'SH'
      if [ "$1" = --version ]; then exit "${CODEGRAPH_TEST_GIT_EXIT:-0}"; fi
      case "$*" in
        *clone*)
          for argument in "$@"; do destination="$argument"; done
          case "$destination" in "$CODEGRAPH_TEST_ROOT"/*) ;; *) exit 104 ;; esac
          /bin/mkdir -p "$destination/bin"
          /bin/cp "$CODEGRAPH_TEST_TEMPLATES/brew" "$destination/bin/brew"
          ;;
        *) exit 0 ;;
      esac
    SH
  end
end
