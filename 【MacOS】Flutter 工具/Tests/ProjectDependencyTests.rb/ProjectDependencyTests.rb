# frozen_string_literal: true
# Created by Jobs on 2026年10月29日，星期四。
# 临时项目与假命令验证依赖内核、工作目录和失败边界；不联网、不安装工具、不操作用户工程。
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
require 'minitest/autorun'
require 'open3'
require 'pty'
require 'shellwords'
require 'tmpdir'
require 'timeout'

require_relative '../../../Tests/SourceLayoutHelper.rb/SourceLayoutHelper'

class ProjectDependencyTests < Minitest::Test
  TOOLS = File.expand_path(ENV.fetch('JOBS_TEST_TOOLS_DIR', '../Scripts/Tools'), File.dirname(__dir__))
  ENTRY = JobsSourceLayout.file(File.join(TOOLS, '【MacOS】FetchProjectDependencies.zsh/【MacOS】FetchProjectDependencies.zsh'))
  SOURCES = %w[ProjectEnvironment.zsh ManageProjectJava.zsh DownloadProjectGradle.zsh
               SetupFlutterProject.zsh SetupFlutterRun.zsh ProjectDependencies.zsh
               【MacOS】工程依赖工具链.zsh/【MacOS】工程依赖工具链.zsh].freeze

  def setup
    @root = File.realpath(Dir.mktmpdir('jobs-project-dependencies-'))
    @project = File.join(@root, "中文 项目 ' $(touch INJECTED)")
    @bin = File.join(@root, 'bin')
    @run = File.join(@root, 'run')
    @home = File.join(@root, 'home')
    @sdk = File.join(@root, 'Flutter SDK')
    @jdk = File.join(@root, 'Java Home')
    @trace = File.join(@root, 'trace')
    @events = File.join(@root, 'events')
    FileUtils.mkdir_p([@project, @bin, @run, @home, File.join(@project, 'lib'), @jdk])
    File.write(File.join(@project, 'pubspec.yaml'), "name: fixture\ndependencies:\n  flutter:\n    sdk: flutter\n")
    File.write(File.join(@project, 'lib/main.dart'), 'void main() {}')
    @env = {
      'HOME' => @home, 'TMPDIR' => @run, 'PATH' => "#{@bin}:/usr/bin:/bin:/usr/sbin:/sbin",
      'NO_COLOR' => '1', 'TERM' => 'dumb', 'JAVA_HOME' => @jdk,
      # 固定测试源，避免 npm 包管理器的公网测速与实际安装命令混进同一条断言。
      'npm_config_registry' => 'https://offline.invalid/',
      'PD_TEST_ROOT' => @root, 'PD_TEST_PROJECT' => @project, 'PD_TEST_RUN' => @run,
      'PD_TEST_BIN' => @bin, 'PD_TEST_SDK' => @sdk, 'PD_TEST_JDK' => @jdk,
      'PD_TEST_TRACE' => @trace, 'PD_TEST_EVENTS' => @events
    }
    write_command(File.join(@sdk, 'bin/flutter'), 'flutter', <<~'ZSH')
      [[ "$1" != config ]] || { print '{}'; exit 0; }
      if [[ "${PD_TEST_JAVA_BINDING:-0}" == 1 ]]; then
        /usr/bin/printf '%s\0' "$JAVA_HOME" "$GRADLE_OPTS" > "$PD_TEST_ROOT/native-java"
      fi
      if [[ "$*" == *--help* ]]; then
        case "${PD_TEST_CONFIG_ONLY:-1}" in
          0) print -- '--other-option' ;;
          toggle) print -- '    --[no-]config-only      Update the project configuration without performing a build.' ;;
          *) print -- '--config-only' ;;
        esac
        exit 0
      fi
      [[ "${PD_TEST_FLUTTER_FAIL:-0}" == 0 ]] || exit "$PD_TEST_FLUTTER_FAIL"
      print 'Flutter fixture completed'
    ZSH
    cache_source = File.join(@sdk, 'packages/flutter_tools/lib/src/ios/xcodeproj.dart')
    FileUtils.mkdir_p(File.dirname(cache_source))
    File.write(cache_source, 'clonedSourcePackagesDirPath kSwiftPackageCacheDirectoryName')
    write_command(File.join(@bin, 'gradle'), 'gradle', <<~'ZSH')
      init=""
      while (( $# )); do
        if [[ "$1" == --init-script ]]; then init="$2"; shift 2; else shift; fi
      done
      [[ -f "$init" ]] || exit 90
      /bin/cp "$init" "$PD_TEST_ROOT/observed.init.gradle"
      [[ "${PD_TEST_GRADLE_FAIL:-0}" == 0 ]] || exit "$PD_TEST_GRADLE_FAIL"
      [[ "${PD_TEST_GRADLE_NO_MARKER:-0}" == 1 ]] || print 'JOBS_PROJECT_DEPENDENCIES_RESOLVED'
    ZSH
    %w[pod xcodebuild ohpm npm pnpm yarn].each do |name|
      write_command(File.join(@bin, name), name, <<~'ZSH')
        if [[ "$1" == --version ]]; then
          [[ "${PD_TEST_VERSION_FAIL:-0}" == 0 ]] || exit "$PD_TEST_VERSION_FAIL"
          print -- "${PD_TEST_TOOL_VERSION:-1.22.22}"
          exit 0
        fi
        [[ "${PD_TEST_PACKAGE_FAIL:-0}" == 0 ]] || exit "$PD_TEST_PACKAGE_FAIL"
        if [[ "$1" == -list ]]; then
          print -u2 -- 'xcodebuild: warning: simulated diagnostic before JSON'
          [[ -z "$PD_TEST_SCHEMES" ]] || { print -r -- "$PD_TEST_SCHEMES"; exit 0; }
          print -r -- '{"workspace":{"schemes":["Pods-Runner","Runner","RunnerTests"]},"project":{"schemes":["Dev","Runner"]}}'
        fi
      ZSH
    end
    write_command(File.join(@bin, 'fzf'), 'fzf', <<~'ZSH')
      [[ "$1" != --version ]] || { print '0.66.0 fixture'; exit 0; }
      /bin/cat >/dev/null
      exit 130
    ZSH
    %w[brew gem curl flutter fvm java node].each do |name|
      write_command(File.join(@bin, name), "forbidden-#{name}", 'exit 99')
    end
    write_command(File.join(@bin, 'node'), 'node', 'print v22.11.0')
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  def write_command(path, label, body)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, <<~SH)
      #!/bin/zsh
      /usr/bin/printf '%s\\0' #{label.shellescape} "$PWD" "$#" "$@" >> "$PD_TEST_TRACE"
      #{body}
    SH
    FileUtils.chmod(0o755, path)
  end

  def records
    return [] unless File.exist?(@trace)

    values = File.binread(@trace).force_encoding('UTF-8').split("\0")
    result = []
    until values.empty?
      tool, directory, count = values.shift(3)
      raise 'invalid command trace' unless count&.match?(/\A\d+\z/)

      result << { tool: tool, cwd: directory, args: values.shift(count.to_i) }
    end
    result
  end

  def calls(tool)
    records.select { |row| row[:tool] == tool }
  end

  def shell(body, env: {}, xcode: false)
    source = SOURCES.map { |file| "source #{JobsSourceLayout.file(File.join(TOOLS, file)).shellescape} || exit $?" }.join("\n")
    bootstrap = <<~'ZSH'
      SF_PROJECT="$PD_TEST_PROJECT" SF_FLUTTER="$PD_TEST_SDK/bin/flutter" SF_JAVA_HOME="$PD_TEST_JDK"
      PE_PROJECT="$SF_PROJECT" PE_RUN_DIR="$PD_TEST_RUN" PE_LOG_FILE="$PD_TEST_RUN/environment.log"
      DG_GRADLE="$PD_TEST_BIN/gradle" DG_JAVA_HOME="$PD_TEST_JDK"
      typeset -a SR_ARGS=(--debug) SR_POD_COMMAND=("$PD_TEST_BIN/pod")
      pe_event() { /usr/bin/printf '%s|%s\n' "$1" "$4" >> "$PD_TEST_EVENTS"; }
      pd_load_toolchain_support() { return 0; }
      pt_prepare_web_toolchain() {
        case "$2" in package-lock.json|npm-shrinkwrap.json) PT_PACKAGE_MANAGER="$PD_TEST_BIN/npm" ;; pnpm-lock.yaml) PT_PACKAGE_MANAGER="$PD_TEST_BIN/pnpm" ;; yarn.lock) PT_PACKAGE_MANAGER="$PD_TEST_BIN/yarn" ;; esac
      }
      pt_prepare_ohos_toolchain() { PT_OHPM="$PD_TEST_BIN/ohpm"; PT_HVIGOR="$SF_PROJECT/ohos/hvigorw"; }
      cd -- "$SF_PROJECT" || exit 1
    ZSH
    # 只把系统固定的 Xcode 路径映射到假命令，其余步骤运行真实有界诊断与工作目录逻辑。
    bridge = <<~'ZSH'
      functions[pd_test_real_diagnostic]="$functions[sf_run_diagnostic]"
      sf_run_diagnostic() {
        local name="$1"
        shift
        if [[ "$1" == /usr/bin/xcodebuild ]]; then
          shift
          pd_test_real_diagnostic "$name" "$PD_TEST_BIN/xcodebuild" "$@"
        else
          pd_test_real_diagnostic "$name" "$@"
        fi
      }
    ZSH
    Open3.capture3(@env.merge(env), '/bin/zsh', '-f', '-c', "#{source}\n#{bootstrap}\n#{xcode ? bridge : ''}\n#{body}")
  end

  def assert_success(result)
    out, err, status = result
    assert status.success?, "#{out}\n#{err}"
    [out, err, status]
  end

  def terminal_entry(kind, input:, extra: [])
    output = +''
    exit_status = nil
    PTY.spawn(@env, '/bin/zsh', '-f', ENTRY, '--project', @project, '--kind', kind, *extra) do |reader, writer, pid|
      writer.write(input)
      writer.flush
      begin
        Timeout.timeout(15) { loop { output << reader.readpartial(4096) } }
      rescue EOFError, Errno::EIO
        _, exit_status = Process.wait2(pid)
      ensure
        begin
          Process.kill('KILL', pid) unless exit_status
        rescue Errno::ESRCH
        end
      end
    end
    [output.force_encoding('UTF-8'), exit_status]
  end

  def platform(name)
    FileUtils.mkdir_p(File.join(@project, name))
  end

  def web_project(directory = File.join(@project, 'web'), lock: 'package-lock.json')
    FileUtils.mkdir_p(directory)
    File.write(File.join(directory, 'package.json'), '{"name":"fixture","private":true}')
    File.write(File.join(directory, lock), 'fixture-locked-content') if lock
    directory
  end

  def apple_project(platform_name = 'ios', name: 'Custom App')
    directory = File.join(@project, platform_name, "#{name}.xcodeproj")
    FileUtils.mkdir_p(directory)
    File.write(File.join(directory, 'project.pbxproj'), '// fixture')
    directory
  end

  def test_source_is_pure
    source = SOURCES.map { |file| "source #{JobsSourceLayout.file(File.join(TOOLS, file)).shellescape} || exit $?" }.join("\n")
    out, err, status = Open3.capture3(@env, '/bin/zsh', '-f', '-c', source, chdir: @project)
    assert status.success?, out + err
    assert_empty records
    assert_empty Dir.children(@run)
    refute File.exist?(File.join(@project, 'INJECTED'))
  end

  def test_android_only_reuses_current_plugin_mirror_while_region_still_matches
    platform('android')
    code = <<~'ZSH'
      SR_TARGET=android DG_MIRROR=auto DG_PLUGIN_MIRROR="${PD_TEST_MODE:-auto}"
      DG_PLUGIN_INIT="$PE_RUN_DIR/repositories.init.gradle"
      : > "$DG_PLUGIN_INIT"
      dg_resolve_region() { DG_REGION="$PD_TEST_REGION"; }
      pd_android_dependencies
    ZSH
    %w[CN JP].each { |region| assert_success shell(code, env: { 'PD_TEST_REGION' => region }) }
    assert_success shell(code, env: { 'PD_TEST_REGION' => 'JP', 'PD_TEST_MODE' => 'aliyun' })
    first, second, manual = calls('gradle')
    assert_includes first[:args], File.join(@run, 'repositories.init.gradle')
    refute_includes second[:args], File.join(@run, 'repositories.init.gradle')
    assert_equal [2, 1, 2], [first, second, manual].map { |row| row[:args].count('--init-script') }
  end

  def test_android_uses_real_resolution_task_in_android_directory_and_preserves_failure
    platform('android')
    assert_success shell('SR_TARGET=android; pd_android_dependencies')
    row = calls('gradle').fetch(0)
    assert_equal File.join(@project, 'android'), row[:cwd]
    assert_includes row[:args], 'jobsResolveAllProjectDependencies'
    refute_includes row[:args], 'help'
    assert_includes row[:args], '--no-configuration-cache'
    assert_includes row[:args], "-Dorg.gradle.java.home=#{@jdk}"
    init = File.read(File.join(@root, 'observed.init.gradle'))
    assert_includes init, 'canBeResolved'
    assert_includes init, 'buildscript.configurations'
    refute_match(/cfg\.resolve\(\)/, init)
    assert_includes init, 'artifactView'
    assert_includes init, 'componentFilter'
    assert_includes init, 'ModuleComponentIdentifier'
    assert_includes init, '[Cc]ompile|[Rr]untime'
    assert_includes init, '^test|Test'
    refute_match(/lenient\s*[:=]\s*true/, init)
    assert_match(/beforeProject.*?tasks\.register/m, init)
    assert_match(/dependsOn.*?allprojects/m, init)
    _, _, status = shell('SR_TARGET=android; pd_android_dependencies', env: { 'PD_TEST_GRADLE_FAIL' => '47' })
    assert_equal 47, status.exitstatus
    _, _, status = shell('SR_TARGET=android; pd_android_dependencies', env: { 'PD_TEST_GRADLE_NO_MARKER' => '1' })
    refute status.success?, 'Gradle空成功不能替代所有配置解析完成'
    refute File.exist?(File.join(@project, 'INJECTED'))
  end

  def test_pods_reuses_selected_command_and_install_lock_policy
    platform('ios')
    lock = File.join(@project, 'ios/Podfile.lock')
    File.write(File.join(@project, 'ios/Podfile'), "platform :ios, '15.0'")
    File.write(lock, 'PODS: locked')
    assert_success shell('SR_TARGET=ios; pd_pods_dependencies')
    row = calls('pod').fetch(0)
    assert_includes row[:args], 'install'
    assert_includes row[:args], "--project-directory=#{File.join(@project, 'ios')}"
    refute_includes row[:args], 'update'
    assert_equal 'PODS: locked', File.read(lock)
    _, _, status = shell('SR_TARGET=ios; pd_pods_dependencies', env: { 'PD_TEST_PACKAGE_FAIL' => '41' })
    assert_equal 41, status.exitstatus
  end

  def test_no_podfile_is_explicitly_inapplicable_without_installing_cocoapods
    platform('ios')
    assert_success shell('SR_TARGET=ios; SR_POD_COMMAND=(); pd_pods_dependencies')
    assert_empty records
  end

  def test_configuration_only_apple_without_podfile_omits_pods_events
    apple_project
    assert_success shell(<<~'ZSH', xcode: true)
      SR_TARGET=ios; SR_ARGS=()
      sr_prepare_xcode() { sr_event platforms.ios.xcode platforms.ios Xcode succeeded; }
      sr_prepare_cocoapods() { return 99; }
      sr_prepare_apple_platform --config-only && pd_configure_target_dependencies
    ZSH
    events = File.read(@events)
    assert_includes events, 'platforms.ios.xcode|succeeded'
    assert_includes events, 'pub.spm|succeeded'
    refute_includes events, 'platforms.ios.pods|'
    refute_includes events, 'pub.pods|'
    assert_empty calls('pod')
  end

  def test_spm_prefers_top_level_workspace_and_keeps_locked_versions
    apple_project
    workspace = File.join(@project, 'ios/Workspace name.xcworkspace')
    FileUtils.mkdir_p(File.join(workspace, 'xcshareddata/swiftpm'))
    lock = File.join(workspace, 'xcshareddata/swiftpm/Package.resolved')
    File.write(lock, '{"pins":[]}')
    FileUtils.mkdir_p(File.join(@project, 'ios/Pods/Pods.xcodeproj'))
    assert_success shell('SR_TARGET=ios; pd_spm_dependencies', xcode: true)
    row = calls('xcodebuild').find { |call| call[:args].include?('-resolvePackageDependencies') }
    actual_cache = File.join(@project, 'build/ios/SourcePackages')
    assert_equal ['-resolvePackageDependencies', '-workspace', workspace, '-clonedSourcePackagesDirPath', actual_cache, '-scheme', 'Runner', '-onlyUsePackageVersionsFromResolvedFile'], row[:args]
    assert_equal File.realpath(File.join(@project, '.jobs/dependencies/spm')), File.realpath(actual_cache)
    assert_equal '{"pins":[]}', File.read(lock)
    configuration = calls('flutter').find { |call| call[:args].include?('--config-only') }
    assert_includes configuration[:args], '--config-only'
    assert_includes configuration[:args], '--no-codesign'
  end

  def test_spm_custom_project_lock_is_honored
    project = apple_project
    lock = File.join(project, 'project.xcworkspace/xcshareddata/swiftpm/Package.resolved')
    FileUtils.mkdir_p(File.dirname(lock))
    File.write(lock, '{"pins":[]}')
    assert_success shell('SR_TARGET=ios; pd_spm_dependencies', xcode: true)
    row = calls('xcodebuild').fetch(0)
    assert_includes row[:args], '-project'
    assert_includes row[:args], project
    assert_includes row[:args], '-onlyUsePackageVersionsFromResolvedFile'
  end

  def test_spm_multiple_workspaces_cancel_before_xcode_and_preserve_failure
    apple_project
    %w[One Two].each { |name| FileUtils.mkdir_p(File.join(@project, "ios/#{name}.xcworkspace")) }
    # capture3 不提供 TTY，略过健康探针，保留真实菜单及取消码处理。
    _, _, status = shell('SR_TARGET=ios; jobs_fzf_ensure() { JOBS_FZF_BIN="$PD_TEST_BIN/fzf"; }; pd_spm_dependencies', xcode: true)
    assert_equal 130, status.exitstatus
    assert_equal 1, calls('fzf').size
    assert_empty calls('xcodebuild')
    FileUtils.remove_entry(File.join(@project, 'ios/Two.xcworkspace'))
    _, _, status = shell('SR_TARGET=ios; pd_spm_dependencies', env: { 'PD_TEST_PACKAGE_FAIL' => '49' }, xcode: true)
    assert_equal 49, status.exitstatus
  end

  def test_spm_older_flutter_uses_existing_project_without_config_only
    project = apple_project('macos')
    assert_success shell('SR_TARGET=macos; pd_spm_dependencies', env: { 'PD_TEST_CONFIG_ONLY' => '0' }, xcode: true)
    assert_equal 2, calls('flutter').length
    assert_equal ['-resolvePackageDependencies', '-project', project, '-clonedSourcePackagesDirPath', File.join(@project, 'build/macos/SourcePackages')], calls('xcodebuild').fetch(0)[:args]
  end

  def test_apple_configuration_selects_nondefault_entry_before_any_config_build
    apple_project
    File.delete(File.join(@project, 'lib/main.dart'))
    File.write(File.join(@project, 'lib/main_dev.dart'), 'void main() {}')
    assert_success shell(<<~'ZSH', xcode: true)
      SR_TARGET=ios; SR_ARGS=()
      sr_choose_configuration() { SR_ARGS=(--release --flavor dev --target lib/main_dev.dart --dart-define MODE=dev); }
      pd_spm_dependencies
    ZSH
    configuration = calls('flutter').find { |call| call[:args].include?('--config-only') }
    assert_equal %w[build ios --config-only --release --flavor dev --target lib/main_dev.dart --dart-define MODE=dev --no-codesign], configuration[:args]
    assert_equal ['-scheme', 'Dev'], calls('xcodebuild').last[:args].last(2)
    refute_includes configuration[:args], '--debug'
  end

  def test_configuration_only_apple_handles_toggle_help_workspace_and_no_launch_plan
    project = apple_project('ios', name: 'Runner')
    FileUtils.mkdir_p(File.join(project, 'xcshareddata/xcschemes'))
    File.write(File.join(project, 'xcshareddata/xcschemes/Runner.xcscheme'), '<Scheme/>')
    FileUtils.mkdir_p(File.join(@project, 'ios/Runner.xcworkspace'))
    File.write(File.join(@project, 'ios/Podfile'), "platform :ios, '15.0'")
    assert_success shell(<<~'ZSH', xcode: true, env: { 'PD_TEST_CONFIG_ONLY' => 'toggle' })
      SR_TARGET=ios; SR_ARGS=()
      sr_choose_configuration() { return 98; }
      sr_validate_arguments() { return 97; }
      pd_configure_target_dependencies && (( ! ${#SR_ARGS} ))
    ZSH
    assert_includes calls('pod').first[:args], 'install'
    assert_equal [%w[build ios --help], %w[build ios --config-only --no-codesign]],
                 calls('flutter').map { |r| r[:args] }.select { |args| args.first == 'build' }
    assert_equal 1, calls('xcodebuild').length
    assert_equal ['-scheme', 'Runner'], calls('xcodebuild').first[:args].last(2)
    refute_includes File.read(@events), 'pub.native'
  end

  def test_configuration_only_apple_rejects_ambiguous_and_missing_flavor
    apple_project('macos')
    FileUtils.mkdir_p(File.join(@project, 'macos/App.xcworkspace'))
    env = { 'PD_TEST_SCHEMES' => '{"workspace":{"schemes":["Development","Production","Pods-Runner"]}}' }
    ['()', '(--flavor missing)'].each do |args|
      out, err, status = shell("SR_TARGET=macos; SR_ARGS=#{args}; pd_configure_target_dependencies", xcode: true, env: env)
      assert_equal 3, status.exitstatus, out + err
      assert_includes out + err, 'Xcode scheme'
      refute calls('xcodebuild').any? { |row| row[:args].include?('-resolvePackageDependencies') }
    end
    assert_success shell('SR_TARGET=macos; SR_ARGS=(--flavor=production); pd_configure_target_dependencies', xcode: true, env: env)
    assert_equal ['-scheme', 'Production'], calls('xcodebuild').last[:args].last(2)
  end

  def test_configuration_only_android_and_web_never_select_or_build
    platform('android')
    web_project
    assert_success shell(<<~'ZSH')
      SR_ARGS=()
      sr_choose_configuration() { return 98; }
      sr_validate_arguments() { return 97; }
      SR_TARGET=android; pd_configure_target_dependencies || exit $?
      SR_TARGET=web; pd_configure_target_dependencies
    ZSH
    assert_equal %w[gradle npm], records.map { |row| row[:tool] }
    refute_includes File.read(@events), 'pub.native'
  end

  def test_spm_imported_cache_is_available_at_the_actual_flutter_cache_path
    apple_project
    canonical = File.join(@project, '.jobs/dependencies/spm')
    FileUtils.mkdir_p(File.join(canonical, 'checkouts/private'))
    File.write(File.join(canonical, 'checkouts/private/Package.swift'), 'private source')
    assert_success shell('SR_TARGET=ios; pd_spm_dependencies', xcode: true)
    actual = File.join(@project, 'build/ios/SourcePackages')
    assert_equal 'private source', File.read(File.join(actual, 'checkouts/private/Package.swift'))
    File.write(File.join(actual, 'workspace-state.json'), 'resolver updated')
    assert_equal 'resolver updated', File.read(File.join(canonical, 'workspace-state.json'))
  end

  def test_spm_custom_build_directory_comes_from_selected_flutter_config
    apple_project
    write_command(File.join(@sdk, 'bin/flutter'), 'flutter', <<~'ZSH')
      [[ "$1" != config ]] || { print '{"build-dir":"custom outputs"}'; exit 0; }
      [[ "$*" != *--help* ]] || { print -- '--config-only'; exit 0; }
    ZSH
    assert_success shell('SR_TARGET=ios; pd_spm_dependencies', xcode: true)
    assert File.symlink?(File.join(@project, 'custom outputs/ios/SourcePackages'))
    refute File.exist?(File.join(@project, 'build/ios/SourcePackages'))
  end

  def test_existing_spm_cache_is_merged_and_preserved_before_linking
    apple_project
    canonical = File.join(@project, '.jobs/dependencies/spm')
    actual = File.join(@project, 'build/ios/SourcePackages')
    FileUtils.mkdir_p([canonical, actual])
    File.write(File.join(canonical, 'imported'), 'cache import')
    File.write(File.join(actual, 'existing'), 'normal existing cache')
    assert_success shell('SR_TARGET=ios; pd_spm_dependencies', xcode: true)
    assert File.symlink?(actual)
    assert_equal 'normal existing cache', File.read(File.join(canonical, 'existing'))
    assert_equal 1, Dir.glob("#{actual}.before-jobs-*").length
  end

  def test_existing_spm_cache_conflict_keeps_both_originals_and_never_builds
    apple_project
    canonical = File.join(@project, '.jobs/dependencies/spm')
    actual = File.join(@project, 'build/ios/SourcePackages')
    FileUtils.mkdir_p([canonical, actual])
    File.write(File.join(canonical, 'workspace-state.json'), 'imported state')
    File.write(File.join(actual, 'workspace-state.json'), 'existing state')
    _, _, status = shell('SR_TARGET=ios; pd_spm_dependencies', xcode: true)
    assert_equal 3, status.exitstatus
    assert_equal 'imported state', File.read(File.join(canonical, 'workspace-state.json'))
    assert_equal 'existing state', File.read(File.join(actual, 'workspace-state.json'))
    refute File.symlink?(actual)
    assert_empty calls('xcodebuild')
    refute calls('flutter').any? { |call| call[:args].include?('--config-only') }
  end

  def legacy_build_settings
    File.write(File.join(@sdk, 'packages/flutter_tools/lib/src/ios/xcodeproj.dart'), '// older Flutter')
    derived = File.join(@project, 'Legacy DerivedData')
    write_command(File.join(@bin, 'xcodebuild'), 'xcodebuild', <<~ZSH)
      if [[ "$1" == -showBuildSettings ]]; then
        print -r -- #{"    OBJROOT = #{derived}/Build/Intermediates.noindex".shellescape}
      fi
    ZSH
    derived
  end

  def test_legacy_flutter_uses_xcode_reported_derived_data_cache
    apple_project
    derived = legacy_build_settings
    assert_success shell('SR_TARGET=ios; pd_spm_dependencies', xcode: true)
    assert File.symlink?(File.join(derived, 'SourcePackages'))
    row = calls('xcodebuild').find { |call| call[:args].include?('-resolvePackageDependencies') }
    assert_includes row[:args], File.join(derived, 'SourcePackages')
  end

  def test_legacy_flutter_workspace_includes_scheme_for_build_settings_and_resolution
    project = apple_project('ios', name: 'Runner')
    FileUtils.mkdir_p(File.join(project, 'xcshareddata/xcschemes'))
    File.write(File.join(project, 'xcshareddata/xcschemes/Runner.xcscheme'), '<Scheme/>')
    FileUtils.mkdir_p(File.join(@project, 'ios/Runner.xcworkspace'))
    derived = legacy_build_settings
    assert_success shell('SR_TARGET=ios; SR_ARGS=(); pd_configure_target_dependencies', xcode: true)
    assert File.symlink?(File.join(derived, 'SourcePackages'))
    assert_equal %w[-showBuildSettings -resolvePackageDependencies], calls('xcodebuild').map { |call| call[:args].first }
    calls('xcodebuild').each do |call|
      assert_includes call[:args], '-workspace'
      assert_equal ['-scheme', 'Runner'], call[:args].last(2)
    end
    row = calls('xcodebuild').find { |call| call[:args].include?('-resolvePackageDependencies') }
    assert_includes row[:args], File.join(derived, 'SourcePackages')
  end

  def test_ohpm_and_fixed_hvigor_run_in_ohos_root_with_lock_unchanged
    directory = File.join(@project, 'ohos')
    FileUtils.mkdir_p(directory)
    File.write(File.join(directory, 'oh-package.json5'), '{name:"fixture",dependencies:{"@scope/library":"1.2.3"}}')
    lock = File.join(directory, 'oh-package-lock.json5')
    File.write(lock, '{locked:"1.2.3"}')
    write_command(File.join(directory, 'hvigorw'), 'hvigor', 'exit "${PD_TEST_HVIGOR_FAIL:-0}"')
    assert_success shell('SR_TARGET=ohos; pd_ohos_dependencies')
    install = calls('ohpm').find { |row| row[:args].first == 'install' }
    assert_equal directory, install[:cwd]
    refute_includes install[:args], 'update'
    assert_equal directory, calls('hvigor').fetch(0)[:cwd]
    assert_equal ['--sync'], calls('hvigor').fetch(0)[:args]
    assert_equal '{locked:"1.2.3"}', File.read(lock)
  end

  def test_ohpm_failure_does_not_start_hvigor_and_hvigor_failure_is_preserved
    directory = File.join(@project, 'ohos')
    FileUtils.mkdir_p(directory)
    File.write(File.join(directory, 'oh-package.json5'), '{}')
    write_command(File.join(directory, 'hvigorw'), 'hvigor', 'exit "${PD_TEST_HVIGOR_FAIL:-0}"')
    _, _, status = shell('SR_TARGET=ohos; pd_ohos_dependencies', env: { 'PD_TEST_PACKAGE_FAIL' => '51' })
    assert_equal 51, status.exitstatus
    assert_empty calls('hvigor')
    _, _, status = shell('SR_TARGET=ohos; pd_ohos_dependencies', env: { 'PD_TEST_HVIGOR_FAIL' => '52' })
    assert_equal 52, status.exitstatus
  end

  def test_web_npm_uses_ci_and_each_package_directory
    directory = web_project
    web_project(@project, lock: 'npm-shrinkwrap.json')
    before = File.binread(File.join(directory, 'package-lock.json'))
    assert_success shell('SR_TARGET=web; pd_web_dependencies')
    assert_equal [directory, @project], calls('npm').map { |row| row[:cwd] }
    assert calls('npm').all? { |row| row[:args] == ['ci'] }
    assert_equal before, File.binread(File.join(directory, 'package-lock.json'))
    assert_empty calls('flutter')
  end

  def test_web_missing_or_ambiguous_lock_stops_without_guessing_install
    directory = web_project(lock: nil)
    _, _, status = shell('pd_web_dependencies')
    assert_equal 3, status.exitstatus
    assert_empty records
    File.write(File.join(directory, 'package-lock.json'), '{}')
    File.write(File.join(directory, 'yarn.lock'), 'fixture')
    _, _, status = shell('pd_web_dependencies')
    assert_equal 3, status.exitstatus
    assert_empty records
  end

  def test_web_frozen_pnpm_and_yarn_generations
    directory = web_project(lock: 'pnpm-lock.yaml')
    assert_success shell('pd_web_dependencies')
    assert_equal ['install', '--frozen-lockfile'], calls('pnpm').fetch(0)[:args]
    File.delete(File.join(directory, 'pnpm-lock.yaml'))
    File.write(File.join(directory, 'yarn.lock'), 'fixture')
    assert_success shell('pd_web_dependencies', env: { 'PD_TEST_TOOL_VERSION' => '1.22.22' })
    assert_equal ['install', '--frozen-lockfile'], calls('yarn').last[:args]
    assert_success shell('pd_web_dependencies', env: { 'PD_TEST_TOOL_VERSION' => '4.9.0' })
    assert_equal ['install', '--immutable'], calls('yarn').last[:args]
  end

  def test_web_failure_stops_before_the_next_package_directory
    web_project
    web_project(@project)
    _, _, status = shell('pd_web_dependencies', env: { 'PD_TEST_PACKAGE_FAIL' => '53' })
    assert_equal 53, status.exitstatus
    assert_equal 1, calls('npm').length
  end

  def test_no_js_manifest_adds_no_node_dependency
    platform('web')
    assert_success shell('pd_web_dependencies')
    assert_empty records
  end

  def test_native_build_uses_target_mapping_config_args_and_no_device_install
    { 'android' => 'apk', 'ios' => 'ios', 'macos' => 'macos', 'web' => 'web', 'ohos' => 'hap' }.each do |target, command|
      assert_success shell("SR_TARGET=#{target}; SR_ARGS=(--debug --flavor demo '--dart-define=VALUE=$(touch INJECTED)'); pd_native_dependencies")
      row = calls('flutter').last
      assert_equal ['build', command], row[:args].first(2)
      assert_includes row[:args], '--flavor'
      assert_includes row[:args], 'demo'
      assert_includes row[:args], '--dart-define=VALUE=$(touch INJECTED)'
      assert_equal target == 'ios', row[:args].include?('--no-codesign')
      assert_equal @project, row[:cwd]
      refute_includes row[:args], 'run'
      refute_includes row[:args], 'install'
    end
    refute File.exist?(File.join(@project, 'INJECTED'))
  end

  def test_native_configuration_cancel_invalid_target_and_build_failure
    _, _, status = shell('SR_TARGET=android; SR_ARGS=(); sr_choose_configuration() { return 130; }; pd_native_dependencies')
    assert_equal 130, status.exitstatus
    assert_empty calls('flutter')
    _, _, status = shell('SR_TARGET=ios; SR_ARGS=(--target ../outside.dart); pd_native_dependencies')
    refute status.success?
    assert_empty calls('flutter')
    _, _, status = shell('SR_TARGET=ios; pd_native_dependencies', env: { 'PD_TEST_FLUTTER_FAIL' => '54' })
    assert_equal 54, status.exitstatus
  end

  def test_native_android_build_keeps_selected_jdk_for_gradle_daemon
    assert_success shell('SF_JAVA_HOME="$PD_TEST_JDK"; SR_TARGET=android; SR_ARGS=(--debug); pd_native_dependencies',
                         env: { 'PD_TEST_JAVA_BINDING' => '1', 'JAVA_HOME' => '/unselected-jdk', 'GRADLE_OPTS' => '-Dkeep=1' })
    selected, options = File.binread(File.join(@root, 'native-java')).force_encoding('UTF-8').split("\0")
    assert_equal @jdk, selected
    assert_includes options, '-Dkeep=1'
    assert_includes options, "-Dorg.gradle.java.home=\"#{@jdk}\""
  end

  def test_native_dependency_failure_does_not_reach_native_build_or_success_event
    platform('android')
    _, _, status = shell('SR_TARGET=android; pd_run_target_dependencies', env: { 'PD_TEST_GRADLE_FAIL' => '55' })
    assert_equal 55, status.exitstatus
    assert_empty calls('flutter')
    assert_includes File.read(@events), 'pub.android|failed'
    refute_includes File.read(@events), 'pub.android|succeeded'
    refute_includes File.read(@events), 'pub.native|'
  end

  def test_native_entry_reuses_same_web_and_native_workers_in_order
    web_project
    assert_success shell('SR_TARGET=web; pd_run_target_dependencies')
    business = records.reject { |row| row[:args].include?('--version') }
    assert_equal %w[npm flutter], business.map { |row| row[:tool] }
    assert_includes File.read(@events), 'pub.web|succeeded'
    assert_includes File.read(@events), 'pub.native|succeeded'
  end

  def test_platform_selection_filters_absent_or_unsupported_targets_and_cancel
    platform('android')
    out, = assert_success shell('pd_choose_platform android android && print -r -- "$PD_PLATFORM|$SR_TARGET"')
    assert_includes out, 'android|android'
    _, _, status = shell('pd_choose_platform pods android')
    assert_equal 3, status.exitstatus
    platform('ios')
    _, _, status = shell('jobs_fzf_ensure() { JOBS_FZF_BIN="$PD_TEST_BIN/fzf"; }; pd_choose_platform native')
    assert_equal 130, status.exitstatus
    assert_equal 1, calls('fzf').size
    _, _, status = shell('pd_choose_platform native windows')
    assert_equal 3, status.exitstatus
    assert_empty calls('flutter')
  end

  def test_real_diagnostic_obeys_explicit_command_directory_and_failure
    platform('ohos')
    write_command(File.join(@bin, 'directory-probe'), 'directory-probe', 'exit 61')
    _, _, status = shell('SF_COMMAND_DIRECTORY="$SF_PROJECT/ohos" sf_run_diagnostic cwd-probe "$PD_TEST_BIN/directory-probe" "space argument"')
    assert_equal 61, status.exitstatus
    assert_equal File.join(@project, 'ohos'), calls('directory-probe').fetch(0)[:cwd]
    assert_equal ['space argument'], calls('directory-probe').fetch(0)[:args]
  end

  def test_check_all_kinds_never_calls_tools_or_writes_logs
    %w[android pods spm ohos native precache web].each do |kind|
      before = Dir.children(@run)
      out, err, status = Open3.capture3(@env, '/bin/zsh', '-f', ENTRY, '--project', @project, '--kind', kind, '--check')
      assert status.success?, "#{kind}: #{out}\n#{err}"
      assert_includes out, '只读'
      assert_empty records
      assert_equal before, Dir.children(@run)
    end
  end

  def test_independent_web_entry_runs_only_js_install_without_preparing_sdk_or_java
    web_project
    output, status = terminal_entry('web', input: "\n", extra: ['--platform', 'web'])
    assert status.success?, output
    assert calls('npm').any? { |call| call[:args] == ['--version'] }
    assert calls('npm').any? { |call| call[:args] == ['ci'] }
    assert_empty records.select { |row| row[:tool].start_with?('forbidden-') }
    assert_empty calls('flutter')
    refute File.exist?(File.join(@project, '.jobs/flutter-environment.json'))
    refute File.exist?(File.join(@project, '.fvmrc'))
  end

  def test_check_rejects_invalid_project_and_unknown_kind_before_tools
    out, err, status = Open3.capture3(@env, '/bin/zsh', '-f', ENTRY, '--project', @root, '--kind', 'android', '--check')
    refute status.success?, out + err
    out, err, status = Open3.capture3(@env, '/bin/zsh', '-f', ENTRY, '--project', @project, '--kind', 'unknown', '--check')
    assert_equal 2, status.exitstatus, out + err
    assert_empty records
    assert_empty Dir.children(@run)
  end

  def test_entry_cancel_and_noninteractive_call_never_prepare_anything
    out, err, status = Open3.capture3(@env, '/bin/zsh', '-f', ENTRY, '--project', @project, '--kind', 'android')
    assert_equal 2, status.exitstatus, out + err
    output, status = terminal_entry('android', input: "cancel\n\x04")
    assert_equal 130, status&.exitstatus, output
    assert_empty records
    assert_empty Dir.children(@run)
  end

  def test_precache_intro_explains_command_artifacts_and_boundary_before_confirmation
    output, status = terminal_entry('precache', input: "cancel\n\x04")
    assert_equal 130, status.exitstatus
    command = output.index('    flutter precache --<所选平台>')
    prompt = output.index('按回车继续，Ctrl+C 取消')
    refute_nil command
    refute_nil prompt
    assert_operator command, :<, prompt
    ['    Android 示例：', '    iOS 示例：Flutter.xcframework', '    Web 示例：',
     '    不执行 flutter pub get 或 pod install。', '    Android 预缓存可能包含 Flutter 自身的 Maven 制品。',
     '    这不等于解析工程全部 Maven / 第三方依赖。', '    不代替完整 Android SDK / NDK 或 Xcode 的安装。'].each do |point|
      assert output.lines.any? { |line| line.start_with?(point) }, "missing separate indented point: #{point}"
    end
    assert_empty records
    refute File.exist?(File.join(@run, 'environment.log'))
  end

  def test_native_intro_explains_composite_fetch_and_real_build_before_confirmation
    output, status = terminal_entry('native', input: "cancel\n\x04")
    assert_equal 130, status.exitstatus
    purpose = output.index('本项说明：准备原生库与构建依赖（组合操作）')
    assert_operator purpose, :<, output.index('按回车继续，Ctrl+C 取消')
    ['  1、包含前置准备：', '  2、包含所选目标的依赖拉取，与对应单项菜单有重叠。',
     '    Android：', '    iOS / macOS：', '    OpenHarmony：', '    Web：',
     '  3、实际执行：', '    通过真实构建触发 FFI Hooks、CMake',
     '    不安装或启动 App，不修改工程签名配置。'].each do |point|
      assert output.lines.any? { |line| line.start_with?(point) }, "missing separate indented point: #{point}"
    end
    assert_empty records
    refute File.exist?(File.join(@run, 'environment.log'))
  end
end
