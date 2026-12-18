# frozen_string_literal: true
# 假SDK/网络与临时工程验证选择、版本门禁、校验回退和流程停止，不操作真实环境。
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

require 'minitest/autorun'
require 'tmpdir'
require 'fileutils'
require 'open3'
require 'shellwords'
require 'digest'
require 'json'
require 'pty'
require 'io/console'
require 'timeout'

require_relative '../../../Tests/SourceLayoutHelper.rb/SourceLayoutHelper'

class ProjectEnvironmentSetupTests < Minitest::Test
  TOOLS = File.expand_path('../Scripts/Tools', File.dirname(__dir__))

  def setup
    @root = File.realpath(Dir.mktmpdir('flutter-environment-fixture-'))
    @project = File.join(@root, '中文 Project $(touch INJECTED)')
    @bin = File.join(@root, 'bin')
    @home = File.join(@root, 'home')
    @jdk = File.join(@root, 'Java Home')
    @sdk = File.join(@root, 'Flutter SDK')
    @run = File.join(@root, 'temp')
    @trace = File.join(@root, 'trace')
    FileUtils.mkdir_p([@project, @bin, @home, @run, File.join(@project, 'android/gradle/wrapper'), File.join(@project, 'lib')])
    File.write(File.join(@project, 'pubspec.yaml'), "name: fixture\ndependencies:\n  flutter:\n    sdk: flutter\n")
    File.write(File.join(@project, 'android/gradle/wrapper/gradle-wrapper.jar'), 'fixture wrapper jar')
    write_script(File.join(@project, 'android/gradlew'), <<~'SH')
      printf 'wrapper|%s|%s\n' "$*" "$JAVA_HOME" >> "$ET_TRACE"
      test "${ET_WRAPPER_FAIL:-0}" = 0 || exit 45
      printf 'Gradle 8.14\n'
    SH
    write_script(File.join(@jdk, 'bin/java'), "print -u2 'openjdk version \"17.0.17\"'")
    write_script(File.join(@jdk, 'bin/javac'), "print -u2 'javac 17.0.17'")
    write_script(File.join(@bin, 'chrome'), "print 'Google Chrome fixture'")
    write_script(File.join(@sdk, 'bin/cache/dart-sdk/bin/dart'), "print -u2 'Dart SDK version: 3.13.7 (stable)'")
    write_script(File.join(@sdk, 'bin/flutter'), <<~'ZSH')
      print -r -- "flutter|$*|$JAVA_HOME" >> "$ET_TRACE"
      case "$1" in
        --version)
          if [[ "${ET_BOOTSTRAP_MESSAGES:-0}" == 1 ]]; then
            if [[ ! -f "$ET_BOOTSTRAP_STATE" ]]; then
              print -u2 'Downloading Dart SDK and Flutter tools...'
              : > "$ET_BOOTSTRAP_STATE"
            fi
            if [[ "${2:-}" != --machine ]]; then
              print 'Flutter 3.47.8 · Dart 3.13.7'
              exit 0
            fi
          fi
          print '{"frameworkVersion":"3.47.8"}' ;;
        pub) [[ "${ET_PUB_FAIL:-0}" == 0 ]] || exit 42; print '{}' > .flutter-plugins-dependencies ;;
        build) [[ "${ET_BUILD_FAIL:-0}" == 0 ]] || exit 46 ;;
        precache) exit 0 ;;
        doctor) print '[✓] Flutter'; print "    • Java binary at: $JAVA_HOME/bin/java"; [[ "${ET_DOCTOR_FAIL:-0}" == 0 ]] || print '[!] Android SDK missing' ;;
        devices) print '[{"id":"fixture","name":"fixture","targetPlatform":"android-arm64"}]' ;;
        *) exit 91 ;;
      esac
    ZSH
    FileUtils.ln_s(File.join(@sdk, 'bin/flutter'), File.join(@bin, 'flutter'))
    distribution = File.join(@root, 'archive/gradle-8.14/bin/gradle')
    write_script(distribution, <<~'ZSH')
      print -r -- "gradle|$*|$JAVA_HOME|$PWD" >> "$ET_TRACE"
      [[ "${ET_GRADLE_FAIL:-0}" == 0 ]] || { print 'invalid project configuration'; exit 43; }
      [[ -f ../.flutter-plugins-dependencies ]] || { print 'flutter dependencies missing'; exit 44; }
      print 'BUILD SUCCESSFUL'
    ZSH
    @archive = File.join(@root, 'gradle.zip')
    _, err, status = Open3.capture3('/usr/bin/zip', '-qr', @archive, 'gradle-8.14', chdir: File.join(@root, 'archive'))
    raise err unless status.success?
    @sha = Digest::SHA256.file(@archive).hexdigest
    write_wrapper
    write_script(File.join(@bin, 'curl'), <<~'ZSH')
      [[ "$1" != --version ]] || { print 'curl fixture'; exit 0; }
      target="" url="${@[-1]}"
      while (( $# )); do
        if [[ "$1" == --output ]]; then target="$2"; shift 2; else shift; fi
      done
      print -r -- "curl|$url" >> "$ET_TRACE"
      if [[ "$url" == *cdn-cgi/trace ]]; then print -r -- "loc=${ET_REGION:-US}"; exit 0; fi
      [[ "${ET_CANCEL:-0}" != 1 ]] || exit 130
      if [[ "${ET_MIRROR_FAIL:-0}" == 1 && "$url" == *mirrors.cloud.tencent.com* ]]; then exit 28; fi
      if [[ "${ET_PRIMARY_SLOW:-0}" == 1 && "$url" == *services.gradle.org* ]]; then exit 28; fi
      if [[ "${ET_PRIMARY_FAIL:-0}" == 1 && "$url" == *services.gradle.org* ]]; then print -u2 'curl: (22) The requested URL returned error: 404'; exit 22; fi
      if [[ "$url" == *.sha256 ]]; then print -rn -- "$ET_SHA" > "$target";
      elif [[ "${ET_BAD_ZIP:-0}" == 1 ]]; then print bad > "$target";
      else /bin/cp "$ET_ARCHIVE" "$target"; fi
    ZSH
    write_script(File.join(@bin, 'fzf'), <<~'ZSH')
      [[ "$1" != --version ]] || { print '0.66 fixture'; exit 0; }
      rows="$(cat)"
      [[ "$1" != --filter=* ]] || { print -r -- "$rows"; exit 0; }
      index=1
      [[ ! -f "$ET_SELECT_STATE" ]] || index="$(cat "$ET_SELECT_STATE")"
      choices=("${(@s:,:)ET_CHOICES}")
      chosen="${choices[index]}"
      print -r -- "fzf|$index|$chosen|$rows" >> "$ET_TRACE"
      print $((index + 1)) > "$ET_SELECT_STATE"
      [[ "$chosen" != cancel ]] || exit 130
      [[ "$chosen" != left ]] || { print ''; print left; print ''; exit 0; }
      while IFS= read -r row; do
        value="${row#*$'\t'}"
        [[ "${value%%$'\t'*}" == "$chosen" ]] || continue
        print ''; print ''; print -r -- "$row"; exit 0
      done <<< "$rows"
      exit 2
    ZSH
    @env = { 'JOBS_DOWNLOAD_REGION' => nil, 'DG_MIRROR' => nil, 'SF_MIRROR' => nil, 'HOME' => @home, 'TMPDIR' => @run, 'PATH' => "#{@bin}:/usr/bin:/bin:/usr/sbin:/sbin", 'JAVA_HOME' => @jdk,
             'NO_COLOR' => '1', 'TERM' => 'dumb', 'GRADLE_OPTS' => nil, 'CHROME_EXECUTABLE' => File.join(@bin, 'chrome'), 'ET_TRACE' => @trace, 'ET_ARCHIVE' => @archive,
             'ET_SHA' => @sha, 'ET_SELECT_STATE' => File.join(@root, 'selection'), 'ET_CHOICES' => 'system,system,official,path,current' }
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  def write_script(path, body)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, "#!/bin/zsh\n#{body}\n")
    FileUtils.chmod(0o755, path)
  end

  def write_wrapper(version: '8.14', checksum: @sha, url: nil)
    @wrapper = File.join(@project, 'android/gradle/wrapper/gradle-wrapper.properties')
    File.write(@wrapper, "distributionUrl=#{url || "https\\://services.gradle.org/distributions/gradle-#{version}-bin.zip"}\n#{checksum ? "distributionSha256Sum=#{checksum}\n" : ''}")
  end

  def shell(code, env: {})
    prefix = %w[ProjectEnvironment.zsh ManageProjectJava.zsh DownloadProjectGradle.zsh SetupFlutterProject.zsh WrapperDistributionCache.zsh].map { |f| "source #{JobsSourceLayout.file(File.join(TOOLS, f)).shellescape}" }.join("\n")
    Open3.capture3(@env.merge(env), '/bin/zsh', '-c', "#{prefix}\n#{code}", chdir: @project)
  end

  def interactive(env: {}, input: "\n\n", sdk_only: true)
    output = +''
    status = nil
    arguments = ['/bin/zsh', JobsSourceLayout.file(File.join(TOOLS, '【MacOS】SetupFlutterProject.zsh/【MacOS】SetupFlutterProject.zsh')), '--project', @project]
    arguments << '--sdk-only' if sdk_only
    PTY.spawn(@env.merge(env), *arguments) do |reader, writer, pid|
      writer.write(input)
      writer.flush
      begin
        loop { output << reader.readpartial(4096) }
      rescue EOFError, Errno::EIO
      end
      _, status = Process.wait2(pid)
    end
    [output.force_encoding('UTF-8'), status]
  end

  def trace
    File.exist?(@trace) ? File.read(@trace) : ''
  end

  def selected_plan(targets)
    shell(<<~'SH', env: { 'JOBS_SETUP_TARGETS' => targets, 'ET_RUN' => @run })
      SF_PROJECT="$PWD"
      sf_initialize() { PE_RUN_DIR="$ET_RUN"; }
      pe_event() { print -r -- "event $1 $4"; }
      sf_run_platform() {
        print -r -- "prepare $SF_PLANNED_TARGET"
        [[ "$SF_PLANNED_TARGET" != ios ]] || return 17
        [[ "$SF_PLANNED_TARGET" != macos ]] || return 130
        return 0
      }
      sf_run_requested
    SH
  end

  def test_gui_plan_validates_before_work_and_runs_only_selected_targets
    FileUtils.mkdir_p(File.join(@project, 'ios'))
    out, _, status = selected_plan('android,illegal')
    assert_equal 2, status.exitstatus
    refute_includes out, 'prepare '
    out, _, status = selected_plan('ios,ohos')
    assert_equal 17, status.exitstatus
    assert_equal ['prepare ios', 'prepare ohos'], out.lines.grep(/^prepare/).map(&:strip)
    assert_includes out, 'event targets.ios failed'
    assert_includes out, 'event targets.ohos succeeded'
  end

  def test_apple_only_intro_and_check_exclude_android
    script = JobsSourceLayout.file(File.join(TOOLS, 'SetupFlutterProject.zsh'))
    FileUtils.mkdir_p(File.join(@project, 'ios'))
    File.symlink(@wrapper, File.join(@project, 'android/local.properties'))
    out, err, status = Open3.capture3(@env.merge('JOBS_SETUP_TARGETS' => 'ios'), '/bin/zsh', script, '--project', @project, '--check')
    assert status.success?, out + err
    %w[iOS Xcode CocoaPods Swift\ Package pub\ get].each { |item| assert_includes out, item }
    refute_match(/Android|Java|jEnv|Gradle|Maven|鸿蒙|Web/i, out)
    assert_empty trace
    assert_empty Dir.children(@run)
  end

  # 在真实 PTY 上模拟窗口逐条答复，允许请求到来后才添加平台。
  def live_setup(initial, replies, expected: 0)
    events = File.join(@run, 'events.jsonl')
    env = { 'JOBS_FLUTTER_SETUP_EVENTS' => events, 'JOBS_SETUP_TARGETS' => initial, 'JOBS_SETUP_LIVE' => '1',
            'ET_CHOICES' => 'system,path', 'JOBS_GRADLE_TASK_TIMEOUT' => 'invalid' }
    responder = Thread.new do
      replies.each_with_index do |target, index|
        sequence = index + 1
        Timeout.timeout(30) do
          until File.exist?(events) && File.read(events).include?(%("setup.next.#{sequence}"))
            sleep 0.02
          end
        end
        File.write("#{events}.tmp", "#{target}\n")
        File.rename("#{events}.tmp", File.join(@run, "next-#{sequence}"))
      end
    end
    output, status = interactive(sdk_only: false, env: env, input: "\n")
    assert_equal expected, status.exitstatus, "#{output}\n#{trace}"
    responder.value
    assert_empty Dir.glob(File.join(@run, 'next-*'))
    [output, File.readlines(events).map { |line| JSON.parse(line) }]
  ensure
    responder&.kill
  end

  def test_live_empty_selection_prepares_only_flutter
    File.symlink(@wrapper, File.join(@project, 'android/local.properties'))
    output, events = live_setup('', %w[common done])
    assert_includes output, '公共 Dart/Flutter SDK'
    refute_match(/Java|Gradle|Android|Maven|Xcode|鸿蒙/i, output)
    assert_includes events.map { |event| event['id'] }, 'flutter.configuration'
    refute events.any? { |event| event['id'].match?(/\A(java|gradle|platforms|pub)\b/) }
    assert_includes trace, 'flutter|--version'
    refute_match(/flutter\|(?:doctor|devices|pub|precache|build)|gradle\||wrapper\||jEnv|Maven/, trace)
    assert File.exist?(File.join(@project, '.jobs/flutter-environment.json'))
  end

  def test_windows_preflight_does_not_claim_a_windows_host
    FileUtils.mkdir_p(File.join(@project, 'windows'))
    File.write(File.join(@project, 'windows/CMakeLists.txt'), 'project(test)')
    output, events = live_setup('windows', %w[common windows done], expected: 65)
    assert_includes output, 'Visual Studio'
    assert_includes trace, 'flutter|pub get'
    refute_match(/gradle\||wrapper\||flutter\|(?:build|run|precache)/, trace)
    assert events.any? { |e| e['id'] == 'targets.windows' && e['state'] == 'attention' }
    assert events.any? { |e| e['id'] == 'toolchain' && e['state'] == 'attention' }
  end

  def test_live_added_web_reuses_flutter_and_skips_deselected_android
    FileUtils.mkdir_p(File.join(@project, 'web'))
    File.write(@wrapper, 'broken wrapper')
    File.symlink(@wrapper, File.join(@project, 'android/local.properties'))
    output, events = live_setup('android', %w[common web done])
    assert_includes output, 'Web ·'
    assert_equal %w[targets.common targets.web], events.select { |row| row['state'] == 'running' && row['id'].start_with?('targets.') }.map { |row| row['id'] }
    assert_equal 1, trace.lines.grep(/^flutter\|--version --machine/).length
    assert_includes trace, 'flutter|precache --web'
    assert_includes trace, 'flutter|pub get'
    refute_match(/gradle\||wrapper\||jEnv|Maven/, trace)
    refute events.any? { |event| event['id'].match?(/\A(java|gradle)\b/) }
  end

  def test_live_platforms_follow_shared_sdk
    FileUtils.mkdir_p(File.join(@project, 'ios'))
    env = { 'JOBS_SETUP_LIVE' => '1', 'JOBS_SETUP_TARGETS' => 'ios', 'ET_SDK' => @sdk,
            'JOBS_FLUTTER_SETUP_EVENTS' => File.join(@run, 'events'), 'ET_RUN' => @run }
    out, err, status = shell(<<~'SH', env: env)
      SF_PROJECT="$PWD"
      sf_initialize() { PE_RUN_DIR="$ET_RUN"; }
      pe_event() {
        print -r -- "$1 $4"
        [[ "$1" == setup.next.* ]] || return 0
        local -a answers=(common ios android done)
        local index="${1##*.}"
        print -r -- "${answers[index]}" > "$ET_RUN/next-$index"
      }
      pe_select() { print -r -- "select $1"; PE_SELECTION=system; }
      sf_prepare_flutter() { SF_FLUTTER="$ET_SDK/bin/flutter" SF_FLUTTER_VERSION=3.50.3 SF_DART_VERSION=3.14.3; }
      sf_probe_flutter() { return 92; }
      sf_choose_java() { :; }
      sf_apply_java() { SF_JAVA_HOME="$JAVA_HOME"; }
      sf_resolve_selected_java() { :; }
      sf_prepare_platform() { [[ "$SF_FLUTTER_ROOT" == "$ET_SDK" && "$SF_DART_VERSION" == 3.14.3 ]]; }
      sf_fetch_dependencies() { print "pub-get $SR_TARGET"; }
      pd_configure_target_dependencies() { :; }
      dg_read_wrapper() { DG_VERSION=8.14; }
      pj_check_gradle_criteria() { :; }
      dg_download_distribution() { :; }
      dg_extract_distribution() { :; }
      dg_warm_plugins() { :; }
      sf_run_requested
    SH
    assert status.success?, out + err
    before_android, android = out.split('targets.android running')
    refute_match(/Java|jEnv|Gradle|Android|Maven/i, before_android)
    assert_includes before_android, 'pub-get ios'
    assert_includes before_android, 'targets.ios succeeded'
    assert_includes android, 'select Java'
    assert_includes android, 'select 下载线路'
    assert_includes android, 'java.configuration succeeded'
    assert_includes android, 'gradle.wrapper succeeded'
    assert_includes android, 'pub-get android'
    assert_equal 1, out.lines.grep(/^flutter succeeded/).size
    assert_includes File.read(File.join(@project, 'android/local.properties')), "flutter.sdk=#{@sdk.gsub(' ', '\\ ')}"
    assert_equal @jdk, JSON.parse(File.read(File.join(@project, '.jobs/flutter-environment.json')))['JavaHome']
  end

  def test_live_queue_rejects_repeat_and_stops_on_common_failure
    { 'common,common' => 2, 'android' => 2, 'ohos,common,done' => 0, 'common,android,done' => 0,
      'common,../other' => 2, 'failure' => 37 }.each do |replies, expected|
      folder = Dir.mktmpdir('live-', @run)
      env = { 'JOBS_SETUP_TARGETS' => '', 'JOBS_SETUP_LIVE' => '1', 'JOBS_FLUTTER_SETUP_EVENTS' => File.join(folder, 'events'),
              'ET_RUN' => folder, 'ET_REPLIES' => replies }
      output, error, status = shell(<<~'ZSH', env: env)
        SF_PROJECT="$PWD"
        sf_initialize() { PE_RUN_DIR="$ET_RUN"; }
        pe_event() {
          [[ "$1" == setup.next.* ]] || return 0
          local -a answers=("${(@s:,:)ET_REPLIES}")
          local index="${1##*.}"
          [[ "$ET_REPLIES" != failure ]] || answers=(common)
          [[ -n "${answers[index]}" ]] || return 97
          print -r -- "${answers[index]}" > "$ET_RUN/next-$index"
        }
        sf_run_platform() {
          print "prepare $SF_PLANNED_TARGET"
          [[ "$ET_REPLIES" != failure ]] || return 37
          [[ "$SF_PLANNED_TARGET" != android || "$SF_LOCAL_STAMP" == absent ]] || return 98
        }
        sf_run_requested
      ZSH
      assert_equal expected, status.exitstatus, "#{replies}: #{output}#{error}"
      assert_operator output.lines.grep(/^prepare common/).size, :<=, 1
    end
  end

  def test_harmony_only_reports_verified_sdk_mismatch_as_attention
    [65, 66].each do |code|
      folder = File.join(@run, "status-#{code}")
      Dir.mkdir(folder)
      output, error, status = shell(<<~'SH', env: { 'ET_RUN' => folder, 'ET_CODE' => code.to_s, 'JOBS_SETUP_TARGETS' => 'ohos' })
        SF_PROJECT="$PWD"
        sf_initialize() { PE_RUN_DIR="$ET_RUN"; }
        pe_event() { print -r -- "$1 $4 ${5:-}"; }
        sr_note_failure() { :; }
        sf_prepare_harmony() {
          [[ -f "$JOBS_HARMONY_CONSTRAINT_REPORT" && ! -s "$JOBS_HARMONY_CONSTRAINT_REPORT" ]] || return 9
          print -r -- 'Flutter 3.44.9 / Dart 3.12.2; environment.flutter >=3.50.0 / environment.sdk >=3.14.0' > "$JOBS_HARMONY_CONSTRAINT_REPORT"
          return "$ET_CODE"
        }
        sf_run_requested
      SH
      assert_equal code, status.exitstatus, "#{output}#{error}"
      if code == 65
        assert_match(/flutter attention .*3\.44\.9.*3\.14\.0/, output)
        assert_match(/targets\.ohos attention .*3\.44\.9.*3\.14\.0/, output)
        assert_equal 0o600, File.stat(File.join(folder, 'ohos/harmony-constraints.txt')).mode & 0o777
      else
        assert_includes output, 'targets.ohos failed'
        refute_includes output, 'attention'
        refute File.exist?(File.join(folder, 'ohos/harmony-constraints.txt'))
      end
    end
  end

  def test_harmony_only_uses_its_own_sdk_and_prepares_tools_before_plugin_gate
    output, error, status = shell(<<~'SH')
      SF_PROJECT="$PWD"
      SF_PLANNED_TARGET=ohos
      sf_prepare_native_environment() { print 'unexpected native SDK selection'; return 99; }
      sf_prepare_harmony() { print harmony-sdk; SF_FLUTTER_ROOT="$PWD"; }
      pe_event() { :; }
      sf_step() { shift 3; "$@"; }
      sf_prepare_platform() { print harmony-tools; }
      sf_fetch_dependencies() { print pub-get; }
      pd_step() { shift 2; "$@"; }
      pd_ohos_dependencies() { print ohpm-hvigor; }
      sf_verify_harmony_plugins() { print business-plugins; return 7; }
      sf_run_platform
    SH
    assert_equal 7, status.exitstatus, "#{output}#{error}"
    assert_equal %w[harmony-sdk harmony-tools pub-get ohpm-hvigor business-plugins], output.lines.map(&:strip)
  end

  def test_gui_plan_cancel_stops_remaining_targets
    FileUtils.mkdir_p(File.join(@project, 'macos'))
    out, _, status = selected_plan('macos,android')
    assert_equal 130, status.exitstatus
    refute_includes out, 'prepare android'
  end

  def test_source_is_pure_and_redacts_urls
    out, err, status = shell('pe_log "https://name:password@example.com/a?secret=1"')
    assert status.success?, err
    assert_includes out, 'https://[REDACTED]@example.com/a?[REDACTED]'
    refute File.exist?(@trace)
    assert_empty Dir.children(@run)
  end

  def test_wrapper_fixed_version_and_java_matrix
    out, err, status = shell("DG_PROJECT=#{@project.shellescape}; dg_read_wrapper || exit $?; print -- \"$DG_VERSION|$DG_TYPE\"; DG_JAVA_MAJOR=17; dg_check_java_compatibility")
    assert status.success?, "#{out}#{err}"
    assert_includes out, '8.14|bin'
    _, _, status = shell('DG_VERSION=8.4; DG_JAVA_MAJOR=21; dg_check_java_compatibility')
    refute status.success?
    _, _, status = shell('DG_VERSION=9.0; DG_JAVA_MAJOR=11; dg_check_java_compatibility')
    refute status.success?
    _, _, status = shell('DG_VERSION=9.8; DG_JAVA_MAJOR=27; dg_check_java_compatibility')
    assert status.success?
  end

  def test_invalid_dynamic_duplicate_and_insecure_wrapper
    ['https://services.gradle.org/distributions/gradle-latest-bin.zip', 'http://services.gradle.org/distributions/gradle-8.14-bin.zip', 'https://user:pass@example.com/gradle-8.14-bin.zip'].each do |url|
      write_wrapper(url: url)
      _, _, status = shell("DG_PROJECT=#{@project.shellescape}; dg_read_wrapper")
      refute status.success?, url
    end
    write_wrapper
    File.open(@wrapper, 'a') { |f| f.puts 'distributionUrl=https://services.gradle.org/distributions/gradle-8.14-bin.zip' }
    _, _, status = shell("DG_PROJECT=#{@project.shellescape}; dg_read_wrapper")
    refute status.success?
    assert_empty trace
  end

  def test_gradle_criteria_conflict_stops_before_network
    File.write(File.join(@project, 'android/gradle/gradle-daemon-jvm.properties'), 'toolchainVersion=21')
    out, _, status = shell("DG_PROJECT=#{@project.shellescape}; dg_resolve_java")
    refute status.success?
    assert_includes out, 'JVM criteria'
    assert_empty trace
  end

  def test_verified_official_fallback_and_cache_reuse
    out, err, status = shell("DG_MIRROR=official; DG_PROJECT=#{@project.shellescape}; DG_JAVA_HOME=#{@jdk.shellescape}; dg_read_wrapper && pe_initialize_runtime && dg_download_distribution && dg_extract_distribution && dg_download_distribution", env: { 'ET_PRIMARY_FAIL' => '1' })
    assert status.success?, "#{out}#{err}"
    assert_includes trace, 'downloads.gradle.org'
    assert_equal %w[services.gradle.org downloads.gradle.org],
                 trace.scan(%r{^curl\|https://([^/]+)}).flatten
    assert_includes out, '复用已校验分发包'
    refute_includes trace, 'gradle|'
  end

  def test_gradle_plugin_retry_rotates_only_public_sources_and_reuses_cache
    write_script(File.join(@bin, 'probe-gradle'), <<~'ZSH')
      print -r -- "gradle|$*" >> "$ET_TRACE"
      (( $(/usr/bin/grep -c '^gradle|' "$ET_TRACE") <= 3 )) || exit 0
      print "Could not GET 'https://dl.google.com/dl/android/maven2/com/android/tools/build/aaptcompiler/9.3.1/aaptcompiler-9.3.1.pom'."
      print 'Remote host terminated the handshake'
      print 'Deprecated Gradle features were used in this build, making it incompatible with Gradle 10.'
      exit 1
    ZSH
    code = <<~'ZSH'
      DG_PROJECT="$PWD" DG_MIRROR=auto DG_JAVA_HOME="$JAVA_HOME" DG_GRADLE=probe-gradle
      dg_read_wrapper && pe_initialize_runtime && dg_warm_plugins || exit $?
      [[ -z "$DG_PLUGIN_INIT" ]]
    ZSH
    out, err, status = shell(code, env: { 'ET_REGION' => 'CN', 'JOBS_SDK_RETRY_DELAY' => '0' })
    assert status.success?, out + err
    attempts = trace.lines.grep(/^gradle\|/)
    assert_equal [true, false, true, false], attempts.map { |line| line.include?('--init-script') }
    assert attempts.all? { |line| line.end_with?(" help\n") }
    assert_equal 2, trace.scan('cdn-cgi/trace').length
    refute_includes trace, 'flutter|'
  end

  def test_gradle_plugin_mirror_respects_region_and_manual_choices
    code = <<~'ZSH'
      DG_PROJECT="$PWD" DG_MIRROR="$ET_MODE"
      dg_run_help_once() {
        if [[ -n "$DG_PLUGIN_INIT" ]]; then
          /usr/bin/grep -q 'dependencyResolutionManagement.repositories' "$DG_PLUGIN_INIT" || return 1
          print 'route=mirror'
        else
          print 'route=project'
        fi
      }
      dg_read_wrapper && pe_initialize_runtime && dg_warm_plugins || exit $?
      [[ -z "$DG_PLUGIN_INIT" && -z "$DG_PLUGIN_MIRROR" || "$DG_PLUGIN_MIRROR" == "$ET_MODE" ]]
    ZSH
    [%w[auto CN mirror], %w[auto JP project], %w[auto XX project],
     %w[official CN project], %w[aliyun JP mirror]].each do |mode, region, route|
      out, err, status = shell(code, env: { 'ET_REGION' => region, 'ET_MODE' => mode })
      assert status.success?, out + err
      assert_includes out, "route=#{route}"
    end
    assert_equal 3, trace.scan('cdn-cgi/trace').length
  end

  def test_gradle_plugin_retry_stops_on_cancellation_private_or_permanent_errors
    code = <<~'ZSH'
      DG_PROJECT="$PWD" DG_MIRROR=official JOBS_SDK_RETRY_DELAY=0
      dg_run_help_once() {
        (( attempt == 1 )) || return 0
        print -r -- "$ET_ERROR" > "$PE_RUN_DIR/gradle-current.log"
        return "$ET_CODE"
      }
      dg_read_wrapper && pe_initialize_runtime && dg_warm_plugins
    ZSH
    request = "Could not GET 'https://repo.maven.apache.org/maven2/org/jetbrains/kotlin/plugin.pom'."
    transient = "#{request}\nRemote host terminated the handshake"
    private_request = "Could not GET 'https://private.example/maven2/plugin.pom'."
    [[130, transient], [143, transient], [43, 'invalid project configuration'],
     [43, "#{private_request}\nConnection reset"], [43, "#{transient}\n#{private_request}"],
     [43, "#{transient}\nPKIX path building failed"], [43, "#{transient}\nReceived status code 403"],
     [43, "#{transient}\nReceived status code 404"]].each do |result, error|
      out, err, status = shell(code, env: { 'ET_ERROR' => error, 'ET_CODE' => result.to_s })
      assert_equal result, status.exitstatus, out + err
    end
  end

  def test_gradle_mainland_rotates_before_retry_without_replaying_plugins
    code = "DG_PROJECT=#{@project.shellescape}; dg_read_wrapper && pe_initialize_runtime && dg_download_distribution && dg_download_distribution"
    out, err, status = shell(code, env: { 'ET_REGION' => 'CN', 'ET_MIRROR_FAIL' => '1' })
    assert status.success?, out + err
    assert_equal %w[www.cloudflare.com mirrors.cloud.tencent.com services.gradle.org],
                 trace.scan(%r{^curl\|https://([^/]+)}).flatten
    assert_includes out, '复用已校验分发包'
    refute_includes trace, 'gradle|'
  end

  def test_gradle_overseas_slow_primary_switches_to_official_downloads
    code = "DG_PROJECT=#{@project.shellescape}; dg_read_wrapper && pe_initialize_runtime && dg_download_distribution"
    out, err, status = shell(code, env: { 'ET_REGION' => 'JP', 'ET_PRIMARY_SLOW' => '1' })
    assert status.success?, out + err
    assert_equal %w[www.cloudflare.com services.gradle.org downloads.gradle.org],
                 trace.scan(%r{^curl\|https://([^/]+)}).flatten
    assert_includes out, 'SHA256通过'
  end

  def test_gradle_unknown_region_never_probes_mainland_mirror_after_failure
    code = "DG_PROJECT=#{@project.shellescape}; dg_read_wrapper && pe_initialize_runtime && dg_download_distribution"
    out, err, status = shell(code, env: { 'ET_REGION' => 'XX', 'ET_PRIMARY_FAIL' => '1' })
    assert status.success?, out + err
    assert_equal %w[www.cloudflare.com services.gradle.org downloads.gradle.org],
                 trace.scan(%r{^curl\|https://([^/]+)}).flatten
  end

  def test_gradle_private_url_never_probes_public_fallback
    write_wrapper(url: 'https://private.invalid/dist/gradle-8.14-bin.zip')
    code = "DG_PROJECT=#{@project.shellescape}; dg_read_wrapper && pe_initialize_runtime && dg_download_distribution"
    out, err, status = shell(code)
    assert status.success?, out + err
    assert_equal ['private.invalid'], trace.scan(%r{^curl\|https://([^/]+)}).flatten
  end

  def test_explicit_gradle_mirror_uses_only_official_checksum_fallback
    write_wrapper(checksum: nil)
    code = "DG_MIRROR=aliyun; DG_PROJECT=#{@project.shellescape}; dg_read_wrapper && pe_initialize_runtime && dg_download_distribution"
    out, err, status = shell(code, env: { 'ET_PRIMARY_FAIL' => '1' })
    assert status.success?, out + err
    assert_equal %w[services.gradle.org downloads.gradle.org mirrors.cloud.tencent.com],
                 trace.scan(%r{^curl\|https://([^/]+)}).flatten
    refute_match(%r{mirrors\.cloud\.tencent\.com/.+\.sha256}, trace)
  end

  def test_gradle_cancelled_transfer_does_not_rotate
    code = "DG_PROJECT=#{@project.shellescape}; dg_read_wrapper && pe_initialize_runtime && dg_download_distribution"
    _, _, status = shell(code, env: { 'ET_REGION' => 'US', 'ET_CANCEL' => '1' })
    assert_equal 130, status.exitstatus
    assert_equal %w[www.cloudflare.com services.gradle.org], trace.scan(%r{^curl\|https://([^/]+)}).flatten
  end

  def test_bad_checksum_never_executes_archive
    # 本例只验证摘要拒绝门禁；持续获取 / 中断由 SDK 重试专测覆盖。
    out, err, status = shell("jobs_sdk_retry() { shift 2; \"$@\"; }; DG_PROJECT=#{@project.shellescape}; dg_read_wrapper && pe_initialize_runtime && dg_download_distribution", env: { 'ET_BAD_ZIP' => '1' })
    refute status.success?, "#{out}#{err}"
    assert_match(/SHA256不匹配|摘要不符/, out)
    refute_includes trace, 'gradle|'
  end

  def test_official_checksum_required_when_wrapper_has_none
    write_wrapper(checksum: nil)
    out, err, status = shell("DG_PROJECT=#{@project.shellescape}; dg_read_wrapper && pe_initialize_runtime && dg_download_distribution")
    assert status.success?, "#{out}#{err}"
    assert_includes trace, '.zip.sha256'
  end

  def test_cross_platform_environment_is_not_silently_applied
    FileUtils.mkdir_p(File.join(@project, '.jobs'))
    File.write(File.join(@project, '.jobs/flutter-environment.json'), JSON.generate(Platform: 'Windows', FlutterPath: 'C:\\Flutter', JavaHome: 'C:\\Java'))
    out, _, status = shell("PE_PROJECT=#{@project.shellescape}; pe_read_environment")
    refute status.success?
    assert_includes out, 'Windows'
  end

  def test_environment_configuration_java_wins_over_old_jenv
    FileUtils.mkdir_p(File.join(@project, '.jobs'))
    File.write(File.join(@project, '.java-version'), 'broken-alias')
    File.write(File.join(@project, '.jobs/flutter-environment.json'), JSON.generate(Platform: 'MacOS', FlutterPath: File.join(@sdk, 'bin/flutter'), JavaHome: @jdk))
    out, err, status = shell("DG_PROJECT=#{@project.shellescape}; PE_PROJECT=\"$DG_PROJECT\"; DG_VERSION=8.14; dg_resolve_java; print -- \"$DG_JAVA_HOME\"")
    assert status.success?, "#{out}#{err}"
    assert_includes out, @jdk
  end

  # 只运行选项编排，用真实 fzf 和模拟终端核对实际焦点与退页。
  def gui_menu(code, keys)
    fzf = %w[/opt/homebrew/bin/fzf /usr/local/bin/fzf].find { |p| File.executable?(p) }
    skip '需要已有 fzf，本测试不安装' unless fzf
    events = File.join(@run, 'menu-events')
    env = @env.merge('JOBS_SETUP_TARGETS' => 'android', 'JOBS_FLUTTER_SETUP_EVENTS' => events,
                     'JOBS_FZF_BIN' => fzf, 'TERM' => 'xterm-256color', 'FZF_DEFAULT_OPTS' => '--select-1')
    fixture = <<~ZSH
      source #{JobsSourceLayout.file(File.join(TOOLS, 'ProjectEnvironment.zsh')).shellescape}
      source #{JobsSourceLayout.file(File.join(TOOLS, 'SetupFlutterProject.zsh')).shellescape}
      jobs_fzf_ensure() { jobs_fzf_probe "$JOBS_FZF_BIN"; }
      SF_NEEDS_JAVA=1
      #{code}
    ZSH
    output = +''.b
    status = nil
    PTY.spawn(env, '/bin/zsh', '-f', '-c', fixture) do |reader, writer, pid|
      reader.winsize = [28, 140]
      Timeout.timeout(15) do
        keys.each do |marker, key|
          offset = output.size
          output << reader.readpartial(4096).b until output.index(marker.b, offset)
          writer.write(key)
          writer.flush
        end
        begin
          loop { output << reader.readpartial(4096).b }
        rescue EOFError, Errno::EIO
        end
        _, status = Process.wait2(pid)
      end
    end
    [output.force_encoding('UTF-8'), status, File.readlines(events).map { |line| JSON.parse(line)['state'] }]
  end

  def test_gui_fzf_first_business_item_and_reopen_root
    code = <<~'ZSH'
      print 'BEFORE_MENU'
      sf_choose_modes || exit $?
      print "PICK=$SF_FLUTTER_MODE,$SF_JAVA_MODE,$SF_MIRROR"
    ZSH
    output, status, states = gui_menu(code, [
      ['FVM项目SDK', "\r"], ['jEnv项目JDK', "\r"], ['仅项目', "\e[D"],
      ['jEnv项目JDK', "\e[A\r"], ['FVM项目SDK', "zzzzz\e[D"],
      ['重新进入 fzf', "\e[D\r"], ['FVM项目SDK', "\r"], ['jEnv项目JDK', "\r"], ['仅项目', "\r"]
    ])
    assert_equal 0, status.exitstatus, output
    assert_equal 1, output.scan('BEFORE_MENU').size
    assert_includes output, 'PICK=fvm,jenv,auto'
    assert_equal %w[waiting running] * 7, states
    refute File.exist?(File.join(@project, '.jobs'))
  end

  def test_gui_fzf_return_operation_and_explicit_cancel
    [["\e", false], ["\x03", false], ["\e", true], ["\x03", true]].each do |key, at_prompt|
      keys = at_prompt ? [['FVM项目SDK', "\e[A\r"], ['重新进入 fzf', key]] : [['FVM项目SDK', key]]
      output, status, = gui_menu('sf_choose_modes', keys)
      assert_equal 130, status.exitstatus || 128 + status.termsig, output
      assert_equal at_prompt, output.include?('重新进入 fzf')
    end
  end

  def test_gui_fzf_nested_tools_and_confirmation_wait_for_enter
    code = <<~'ZSH'
      # 模拟独立子工具覆盖通用选择器，配置窗口仍走同一套导航。
      jobs_fzf_menu() { return 97 }
      jobs_fzf_pick() { return 98 }
      pe_await_input jobs_fzf_menu '渠道' root 'stable' 'beta' || exit $?
      print "CHANNEL=$JOBS_FZF_SELECTED"
      pe_await_input jobs_fzf_pick '确认切换' confirm-child '安装指定版本' || exit $?
      print "ACTION=$JOBS_FZF_SELECTED"
    ZSH
    output, status, states = gui_menu(code, [
      ['stable', "\e[D"], ['重新进入 fzf', "\r"], ['stable', "\r"], ['安装指定版本', "\r"]
    ])
    assert_equal 0, status.exitstatus, output
    assert_includes output, 'CHANNEL=stable'
    assert_includes output, 'ACTION=安装指定版本'
    assert_equal %w[waiting running] * 2, states
  end

  def test_gui_fzf_late_step_does_not_replay_finished_work
    code = <<~'ZSH'
      print 'FLUTTER_DONE'
      pe_select JDK $'current\tJava 21\nmanual\tJava 17' || exit $?
      print "JAVA=$PE_SELECTION"
    ZSH
    output, status, states = gui_menu(code, [
      ['Java 21', "\e[A\r"], ['重新进入 fzf', "\r"], ['Java 21', "\e[B\r"]
    ])
    assert_equal 0, status.exitstatus, output
    assert_includes output, 'JAVA=manual'
    assert_equal 1, output.scan('FLUTTER_DONE').size
    assert_equal %w[waiting running], states
  end

  def test_mode_back_navigation_and_cancel_do_not_write_project
    events = File.join(@run, 'input.jsonl')
    output, status = interactive(env: { 'ET_CHOICES' => 'system,left,fvm,cancel', 'JOBS_FLUTTER_SETUP_EVENTS' => events }, input: "\n")
    assert_equal 130, status.exitstatus, output
    transitions = File.readlines(events).map { |line| JSON.parse(line) }.select { |e| e['id'] == 'setup.input' }
    assert_equal %w[waiting running] * 5, transitions.map { |e| e['state'] }, '自述确认与四次菜单应各自交还计时'
    refute File.exist?(File.join(@project, '.jobs'))
    refute File.exist?(File.join(@project, '.fvmrc'))
    refute_includes trace, 'curl|'
  end

  def test_complete_system_mode_flow_preserves_existing_bindings_and_orders_stages
    File.write(File.join(@project, '.fvmrc'), '{"flutter":"old"}')
    File.write(File.join(@project, '.java-version'), '17')
    File.write(File.join(@project, 'android/local.properties'), "sdk.dir=/keep/android\nflutter.sdk=/old/sdk\n")
    output, status = interactive
    assert status.success?, output
    config = JSON.parse(File.read(File.join(@project, '.jobs/flutter-environment.json')))
    assert_equal 'system', config['FlutterMode']
    assert_equal 'system', config['JavaMode']
    assert_equal @jdk, config['JavaHome']
    assert_equal '{"flutter":"old"}', File.read(File.join(@project, '.fvmrc'))
    assert_equal '17', File.read(File.join(@project, '.java-version'))
    properties = File.read(File.join(@project, 'android/local.properties'))
    assert_includes properties, 'sdk.dir=/keep/android'
    assert_includes properties, 'flutter.sdk='
    assert trace.index('curl|') < trace.index('flutter|pub get')
    assert trace.index('flutter|pub get') < trace.index('gradle|')
    assert_includes trace, "-Dorg.gradle.java.home=#{@jdk}"
    assert_includes output, 'SDK 检查通过'
    refute_includes trace, 'flutter|devices'
    refute File.exist?(File.join(@project, 'INJECTED'))
  end

  def test_pub_failure_stops_plugin_prewarm
    output, status = interactive(env: { 'ET_PUB_FAIL' => '1' })
    assert_equal 42, status.exitstatus, output
    assert_includes trace, 'flutter|pub get'
    refute_includes trace, 'gradle|'
  end

  def test_non_network_gradle_error_is_not_retried_or_marked_ready
    output, status = interactive(env: { 'ET_GRADLE_FAIL' => '1' })
    assert_equal 43, status.exitstatus, output
    assert_equal 1, trace.lines.count { |line| line.start_with?('gradle|') }
    refute_includes trace, 'flutter|doctor'
  end

  def test_doctor_missing_toolchain_has_distinct_incomplete_status
    output, status = interactive(env: { 'ET_DOCTOR_FAIL' => '1' })
    assert_equal 3, status.exitstatus, "#{output}\n#{trace}"
    assert_includes output, '收尾检查未完全通过'
    assert File.exist?(File.join(@project, '.jobs/flutter-environment.json'))
  end

  def test_check_mode_is_read_only
    out, err, status = Open3.capture3(@env, '/bin/zsh', JobsSourceLayout.file(File.join(TOOLS, '【MacOS】SetupFlutterProject.zsh/【MacOS】SetupFlutterProject.zsh')), '--project', @project, '--check')
    assert status.success?, "#{out}#{err}"
    assert_includes out, '只读盘点'
    assert_empty Dir.children(@run)
    assert_empty trace
  end

  def test_system_java_ignores_broken_jenv_declarations
    File.write(File.join(@project, '.java-version'), "not a version\n")
    File.write(File.join(@project, '.jenv-version'), 'legacy')
    output, status = interactive
    assert status.success?, output
    assert_equal "not a version\n", File.read(File.join(@project, '.java-version'))
    assert_equal 'legacy', File.read(File.join(@project, '.jenv-version'))
  end

  def test_cross_platform_environment_can_be_reconfigured_with_backup
    FileUtils.mkdir_p(File.join(@project, '.jobs'))
    previous = JSON.generate(Platform: 'Windows', FlutterPath: 'C:\\Flutter', JavaHome: 'C:\\Java')
    File.write(File.join(@project, '.jobs/flutter-environment.json'), previous)
    output, status = interactive
    assert status.success?, output
    current = JSON.parse(File.read(File.join(@project, '.jobs/flutter-environment.json')))
    assert_equal 'MacOS', current['Platform']
    backup = Dir.glob(File.join(@run, 'JobsFlutterEnvironment.*/before/flutter-environment.json')).first
    assert_equal previous, File.read(backup)
  end

  def test_configuration_stops_after_dependencies_and_keeps_real_failures
    %w[android ios macos ohos].each do |target|
      [0, 64].each do |code|
        output, error, status = shell(<<~'SH', env: { 'ET_PLATFORM' => target, 'ET_RESULT' => code.to_s })
          SF_PROJECT="$PWD"
          SF_PLANNED_TARGET="$ET_PLATFORM"
          PE_RUN_DIR="$TMPDIR"
          sf_plan_target() { SR_TARGET="$SF_PLANNED_TARGET"; SF_NEEDS_GRADLE=0; }
          sf_prepare_native_environment() { :; }
          sf_prepare_harmony() { :; }
          sf_prepare_platform() { :; }
          sf_fetch_dependencies() { print pub-get; }
          pd_step() { shift 2; "$@"; }
          pd_ohos_dependencies() { print ohpm; }
          sf_verify_harmony_plugins() { print configured-ohos; return "$ET_RESULT"; }
          pd_configure_target_dependencies() { print "configured-$SR_TARGET"; return "$ET_RESULT"; }
          pe_log() { :; }
          pe_event() { [[ "$1" != pub ]] || print "pub $4"; }
          sr_note_failure() { :; }
          for forbidden in pd_require_configuration pd_native_dependencies pd_run_target_dependencies \
                           sr_choose_device sr_choose_configuration sr_offer_run sf_report_readiness; do
            functions[$forbidden]='print unexpected-launch; return 91'
          done
          sf_run_platform
        SH
        assert_equal code, status.exitstatus, "#{target}: #{output}#{error}"
        expected = ['pub running', 'pub-get']
        expected << 'ohpm' if target == 'ohos'
        expected << "configured-#{target}" << (code.zero? ? 'pub succeeded' : 'pub failed')
        assert_equal expected, output.lines.map(&:strip)
      end
    end
  end

  def test_full_web_flow_skips_broken_android_and_never_claims_actual_run
    FileUtils.mkdir_p(File.join(@project, 'web'))
    File.write(File.join(@project, 'lib/main.dart'), 'void main() {}')
    File.write(@wrapper, 'broken wrapper data')
    File.write(File.join(@project, 'android/gradle/gradle-daemon-jvm.properties'), 'toolchainVersion=21')
    output, status = interactive(sdk_only: false, env: { 'ET_CHOICES' => 'web,system,official,path' })
    assert status.success?, "#{output}\n#{trace}"
    assert_includes trace, 'flutter|precache --web'
    assert_includes trace, 'flutter|pub get'
    assert_includes output, '项目配置完成'
    refute_match(/flutter\|(?:build|run|install|devices|emulators)\b/, trace)
    refute_includes output, '选择设备/启动配置'
    refute_includes trace, 'curl|'
    refute_includes trace, 'gradle|'
    refute_includes output, '实际启动验证通过'
    config = JSON.parse(File.read(File.join(@project, '.jobs/flutter-environment.json')))
    assert_equal 'none', config['JavaMode']
    assert_equal '', config['JavaHome']
    refute_includes trace, '|current|'
  end

  def test_missing_android_in_sdk_only_is_not_fatal
    FileUtils.remove_entry(File.join(@project, 'android'))
    output, status = interactive(env: { 'ET_CHOICES' => 'system,official,path' })
    assert status.success?, output
    assert_includes trace, 'flutter|pub get'
    refute_includes trace, 'curl|'
    refute File.exist?(File.join(@project, 'android'))
  end

  def test_no_java_environment_record_can_be_reused_without_installing_java
    FileUtils.mkdir_p(File.join(@project, '.jobs'))
    File.write(File.join(@project, '.jobs/flutter-environment.json'), JSON.generate(
      Platform: 'MacOS', FlutterPath: File.join(@sdk, 'bin/flutter'), JavaMode: 'none', JavaHome: ''
    ))
    out, err, status = shell("PE_PROJECT=#{@project.shellescape}; pe_read_environment && print -- \"$PE_CONFIG_FLUTTER|$PE_CONFIG_JAVA\"")
    assert status.success?, out + err
    assert_includes out, File.join(@sdk, 'bin/flutter')
    assert_empty trace
  end

  def test_fvm_manager_cancel_stops_even_when_old_sdk_is_healthy
    stub = File.join(@root, 'tools-stub')
    FileUtils.mkdir_p(stub)
    write_script(File.join(stub, 'ManageFlutterVersion.zsh'), "[[ \"${JOBS_FLUTTER_VERSION_CHAINED:-0}\" == 1 ]] && exit 130\nexit 0")
    FileUtils.mkdir_p(File.join(@project, '.fvm'))
    FileUtils.ln_s(@sdk, File.join(@project, '.fvm/flutter_sdk'))
    output, err, status = shell("SF_PROJECT=#{@project.shellescape}; SF_FLUTTER_MODE=fvm; PE_TOOLS_DIR=#{stub.shellescape}; pe_select() { PE_SELECTION=configure; }; sf_prepare_flutter")
    assert_equal 130, status.exitstatus, "#{output}#{err}"
    refute_includes trace, 'flutter|'
  end

  def test_fzf_left_with_no_match_still_returns_previous_level
    fake = File.join(@bin, 'fzf-left')
    write_script(fake, "cat >/dev/null\nprint ''\nprint left\nprint ''\nexit 1")
    # capture3 使用管道。只替换交互环境探测，让模拟的空匹配左键进入真实菜单解析。
    _, _, status = shell("jobs_fzf_ensure() { JOBS_FZF_BIN=#{fake.shellescape}; }; pe_select choice $'one\\tOne'")
    assert_equal 10, status.exitstatus
  end

  def test_ignoring_term_task_is_killed_after_timeout_grace
    fake = File.join(@bin, 'hang')
    write_script(fake, "trap '' TERM\nwhile true; do /bin/sleep 10; done")
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    output, err, status = shell("PE_RUN_DIR=#{@run.shellescape}; PE_LOG_FILE=#{File.join(@run, 'timeout.log').shellescape}; SF_PROJECT=#{@project.shellescape}; SF_COMMAND_TIMEOUT=1 sf_run_diagnostic hang #{fake.shellescape}")
    assert_equal 124, status.exitstatus, "#{output}#{err}"
    assert_operator Process.clock_gettime(Process::CLOCK_MONOTONIC) - started, :<, 8
    assert_includes output, '超过1秒'
  end

  def test_event_version_is_optional_and_retained_at_stage_completion
    events = File.join(@run, 'versions.jsonl')
    output, err, status = shell("pe_event flutter '' Flutter running '' 'Flutter 3.47.8 · Dart 3.13.7'; pe_event flutter '' Flutter succeeded 'done'; pe_event java '' Java pending", env: {'JOBS_FLUTTER_SETUP_EVENTS'=>events})
    assert status.success?, "#{output}#{err}"
    rows = File.readlines(events).map { |line| JSON.parse(line) }
    assert_equal 'Flutter 3.47.8 · Dart 3.13.7', rows[0]['version']
    assert_equal rows[0]['version'], rows[1]['version']
    assert_equal '', rows[2]['version']
  end

  def test_successful_sdk_flow_emits_actual_detected_versions
    events = File.join(@run, 'versions.jsonl')
    File.write(File.join(@project, 'android/settings.gradle.kts'), "// id(\"com.android.application\") version \"99.1.2\"\nplugins { id(\"com.android.application\") version \"8.7.3\" apply false }\n")
    output, status = interactive(env: {'JOBS_FLUTTER_SETUP_EVENTS'=>events})
    assert status.success?, output
    versions = File.readlines(events).map { |line| JSON.parse(line) }.select { |event| event['state']=='succeeded' }.map { |event| [event['id'],event['version']] }.to_h
    assert_equal 'Flutter 3.47.8 · Dart 3.13.7', versions['flutter']
    assert_equal 'Java 17.0.17', versions['java']
    assert_equal 'Gradle 8.14', versions['gradle.wrapper']
    assert_equal 'Gradle 8.14 · AGP 8.7.3', versions['gradle.plugins']
    refute_includes versions['gradle.plugins'], '99.1.2'
  end

  def test_sdk_bootstrap_progress_stays_separate_from_machine_version_and_events
    events = File.join(@run, 'bootstrap-events.jsonl')
    output, err, status = shell(
      "PE_RUN_DIR=#{@run.shellescape}; PE_LOG_FILE=#{File.join(@run, 'bootstrap-audit.log').shellescape}; SF_PROJECT=#{@project.shellescape}; sf_probe_flutter #{File.join(@sdk, 'bin/flutter').shellescape}",
      env: { 'ET_BOOTSTRAP_MESSAGES' => '1', 'ET_BOOTSTRAP_STATE' => File.join(@run, 'bootstrap-completed'),
             'JOBS_FLUTTER_SETUP_EVENTS' => events }
    )
    assert status.success?, output + err
    assert_includes output, 'Downloading Dart SDK and Flutter tools...'
    assert_includes File.read(File.join(@run, 'flutter-bootstrap.log')), 'Downloading Dart SDK and Flutter tools...'
    machine = File.read(File.join(@run, 'flutter-version.log'))
    assert_equal({ 'frameworkVersion' => '3.47.8' }, JSON.parse(machine))
    refute_includes machine, 'Downloading'
    version_calls = trace.lines.select { |line| line.start_with?('flutter|--version') }
    assert_equal 2, version_calls.length
    assert version_calls[0].start_with?('flutter|--version|'), '先用非机器调用完成首次组件下载'
    assert version_calls[1].start_with?('flutter|--version --machine|'), '下载完成后单独读取净JSON'
    sdk_event = File.readlines(events).map { |line| JSON.parse(line) }.find { |event| event['id'] == 'flutter.sdk' }
    assert_equal 'succeeded', sdk_event.fetch('state')
    assert_equal 'Flutter 3.47.8 · Dart 3.13.7', sdk_event.fetch('version')
  end

  def test_fvm_visible_version_comes_from_actual_manager_output
    write_script(File.join(@bin, 'fvm'), "print 'FVM version: 4.0.0'")
    events = File.join(@run, 'fvm-version.jsonl')
    output, err, status = shell("PE_RUN_DIR=#{@run.shellescape}; PE_LOG_FILE=#{File.join(@run, 'audit.log').shellescape}; sf_report_fvm_version", env: {'JOBS_FLUTTER_SETUP_EVENTS'=>events})
    assert status.success?, "#{output}#{err}"
    row = JSON.parse(File.readlines(events).last)
    assert_equal 'flutter.fvm', row['id']
    assert_equal 'FVM 4.0.0', row['version']
  end

  def test_tool_version_parser_ignores_other_component_warning_versions
    file = File.join(@run, 'versions-output.log')
    File.write(file, "Ignoring ffi-1.17.0 because extensions are not built\n1.16.2\n")
    output, err, status = shell("pe_semantic_version #{file.shellescape} pods")
    assert status.success?, err
    assert_equal '1.16.2', output
    File.write(file, "Dart SDK version: 3.12.0\nFVM version: 4.0.0\n")
    output, err, status = shell("pe_semantic_version #{file.shellescape} fvm")
    assert status.success?, err
    assert_equal '4.0.0', output
  end
end
