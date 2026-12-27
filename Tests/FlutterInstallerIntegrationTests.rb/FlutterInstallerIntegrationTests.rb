# frozen_string_literal: true
# 在隔离 Shell 内核对真实选择器、安装映射与确认交互，不执行构建或注册。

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
require 'open3'
require 'pty'
require 'timeout'
require 'tmpdir'
require_relative '../IsolatedInstallerDefinitions'

require_relative '../SourceLayoutHelper.rb/SourceLayoutHelper'

class FlutterInstallerIntegrationTests < Minitest::Test
  include IsolatedInstallerDefinitions
  ROOT = File.expand_path('..', File.dirname(__dir__))
  INSTALLER = JobsSourceLayout.file(File.join(ROOT, 'Scripts/【MacOS】ManageFinderExtensions.zsh/【MacOS】ManageFinderExtensions.zsh'))
  UNINSTALLER = JobsSourceLayout.file(File.join(ROOT, 'Scripts/【MacOS】ManageFinderExtensions.zsh/【MacOS】ManageFinderExtensions.zsh'))

  # 用发布目录布局走完登录 Shell、菜单分发和首屏。只发送 EOF，不启动 SDK。
  def test_flutter_run_finder_terminal_colors
    legacy = { 'NO_COLOR' => '1', 'FORCE_COLOR' => '0', 'CLICOLOR' => '0',
               'ANSI_COLORS_DISABLED' => '1', 'npm_config_color' => 'false' }
    Dir.mktmpdir('JobsFlutterTools-') do |dir|
      tools = File.join(dir, 'Tools')
      project = File.join(dir, 'Flutter 示例')
      Dir.mkdir(tools)
      Dir.mkdir(project)
      Dir.mkdir(File.join(project, 'lib'))
      File.write(File.join(project, 'pubspec.yaml'), "name: demo\ndependencies:\n  flutter:\n    sdk: flutter\n")
      File.write(File.join(project, '.fvmrc'), '{}')
      %w[DispatchFlutterTools.zsh RunFlutterProject.zsh FlutterRunner.jxa].each do |name|
        source = JobsSourceLayout.file(File.join(ROOT, '【MacOS】Flutter 工具/Scripts/Tools', name))
        FileUtils.cp(source, File.join(tools, name))
      end
      launcher = File.join(dir, 'launch.zsh')
      File.write(launcher, <<~'ZSH')
        JOBS_CONTEXT_MENU_TITLE='从终端运行 Flutter 项目' /bin/zsh "${0:A:h}/Tools/DispatchFlutterTools.zsh" run "$1"
      ZSH
      [{}, legacy, { 'NO_COLOR' => '' }, { 'NO_COLOR' => '1' }, legacy.merge('PLAIN_OUTPUT' => '1'),
       legacy.merge('IS_SOURCETREE_RUNTIME' => '1'), legacy.merge('TERM' => 'dumb')].each do |mode|
        env = { 'HOME' => dir, 'ZDOTDIR' => dir, 'PATH' => '/usr/bin:/bin:/usr/sbin:/sbin',
                'LANG' => 'en_US.UTF-8', 'TERM_PROGRAM' => 'Apple_Terminal', 'TERM' => 'xterm-256color' }
        output = ''.b
        prompt = '按回车继续，Ctrl+C 取消：'.b
        PTY.spawn(env.merge(mode), '/bin/zsh', '-l', launcher, project, unsetenv_others: true) do |reader, writer, pid|
          begin
            Timeout.timeout(8) do
              output << reader.readpartial(4096).b until output.include?(prompt)
              writer.write("\x04")
              loop { output << reader.readpartial(4096).b }
            end
          rescue EOFError, Errno::EIO
            assert_equal 130, Process.wait2(pid).last.exitstatus, output
          rescue Timeout::Error
            Process.kill('TERM', -pid) rescue nil
            Process.wait(pid) rescue nil
            flunk "未等到确认或取消 #{mode.inspect} #{output.inspect}"
          end
        end
        assert_includes output, prompt
        refute_includes output, "\e]"
        if mode.empty? || mode == legacy
          assert_includes output, "\e[1;32m从终端运行 Flutter 项目\e[0m".b
          assert_includes output, "\e[0;32m".b
          assert_includes output, "\e[1;31m#{prompt}\e[0m".b
        else
          refute_includes output, "\e["
        end
      end
      refute File.exist?(File.join(dir, 'Library/Application Support/JobsFlutterRunner/sessions'))
    end
  end

  # 以 SDK 入口的首次调用记录锁文件状态，确保取消或文件变化不会启动准备。
  def test_flutter_pub_get_root_lock_before_sdk
    Dir.mktmpdir('JobsPubLock-') do |tmp|
      dir = File.realpath(tmp)
      project = File.join(dir, 'Flutter 工程 [A]')
      tools = File.join(dir, 'Tools')
      FileUtils.mkdir_p([tools, "#{project}/lib", "#{project}/example"])
      %w[DispatchFlutterTools.zsh InspectFlutterProject.zsh].each do |name|
        FileUtils.cp(JobsSourceLayout.file(File.join(ROOT, '【MacOS】Flutter 工具/Scripts/Tools', name)), File.join(tools, name))
      end
      File.write("#{project}/pubspec.yaml", "dependencies: {flutter: {sdk: flutter}}\n")
      lock = "#{project}/pubspec.lock"
      child = "#{project}/example/pubspec.lock"
      File.write(child, 'child')
      trace = "#{dir}/started"
      File.write("#{tools}/ManageFlutterVersion.zsh", <<~'ZSH')
        if [[ -f "$2/pubspec.lock" ]]; then print kept; else print absent; fi > "$TRACE"
        exit 9
      ZSH
      env = { 'HOME' => dir, 'TMPDIR' => dir + '/', 'PATH' => '/usr/bin:/bin:/usr/sbin:/sbin',
              'LANG' => 'en_US.UTF-8', 'TERM' => 'xterm-256color', 'TRACE' => trace,
              'TERM_PROGRAM' => 'Apple_Terminal', 'JOBS_CONTEXT_MENU_TITLE' => '📥 拉取 Flutter Pub 依赖' }
      prompt = '是否直接删除根目录 pubspec.lock？'.b
      { keep: "\n", space: " \n", text: "删\n", missing: "x\n", eof: "\x04", cancel: "\x03",
        added: "x\n", changed: "x\n", link: nil, directory: nil }.each do |mode, answer|
        File.unlink(trace) if File.exist?(trace)
        File.unlink(lock) if File.file?(lock) || File.symlink?(lock)
        case mode
        when :link then File.symlink(child, lock)
        when :directory then Dir.mkdir(lock)
        when :missing, :added then nil
        else File.write(lock, 'root')
        end
        output = ''.b
        PTY.spawn(env, '/bin/zsh', '-f', "#{tools}/DispatchFlutterTools.zsh", 'pub-get', project,
                  unsetenv_others: true) do |reader, writer, pid|
          begin
            Timeout.timeout(8) do
              writer.write("\n")
              if answer
                output << reader.readpartial(4096).b until output.include?(prompt)
                refute File.exist?(trace), output
                assert_includes output, "\e[34;4m#{lock}\e[0m".b
                File.write(lock, 'concurrent') if [:added, :changed].include?(mode)
                writer.write(answer)
              end
              loop { output << reader.readpartial(4096).b }
            end
          rescue EOFError, Errno::EIO
            status = Process.wait2(pid).last
            refute status.success?, output
          rescue Timeout::Error
            Process.kill('TERM', -pid) rescue nil
            Process.wait(pid) rescue nil
            flunk "锁文件确认超时 #{mode} #{output.inspect}"
          end
        end
        assert_equal 'child', File.read(child)
        if [:keep, :space, :text, :missing].include?(mode)
          assert File.file?(trace), output
          assert_equal(mode == :keep ? 'kept' : 'absent', File.read(trace).strip, output)
        else
          refute File.exist?(trace), output
          assert_equal 'concurrent', File.read(lock) if [:added, :changed].include?(mode)
          assert_equal 'root', File.read(lock) if [:eof, :cancel].include?(mode)
          assert File.symlink?(lock) if mode == :link
          assert File.directory?(lock) if mode == :directory
        end
      end
    end
  end

  # 用同一对替身命令验证发布包分发、终端着色和纯文本日志，不访问用户 SDK。
  def test_flutter_pub_get_terminal_colors
    Dir.mktmpdir('JobsFlutterTools-') do |tmp|
      dir = File.realpath(tmp)
      project = File.join(dir, 'Flutter 工程 100%')
      bin = File.join(dir, 'sdk/bin')
      tools = File.join(dir, 'Tools')
      FileUtils.mkdir_p([tools, "#{project}/lib", "#{project}/.jobs", "#{bin}/internal", "#{bin}/cache/dart-sdk/bin"])
      %w[DispatchFlutterTools.zsh InspectFlutterProject.zsh].each do |name|
        source = JobsSourceLayout.file(File.join(ROOT, '【MacOS】Flutter 工具/Scripts/Tools', name))
        FileUtils.cp(source, File.join(tools, name))
      end
      File.write("#{project}/pubspec.yaml", "dependencies: {flutter: {sdk: flutter}}\n")
      File.write("#{project}/.jobs/flutter-environment.json", %({"Platform":"MacOS","FlutterPath":"#{bin}/flutter"}))
      %w[internal/engine.version cache/engine-dart-sdk.stamp].each { |file| File.write("#{bin}/#{file}", 'a' * 40) }
      File.write("#{bin}/flutter", <<~'ZSH')
        #!/bin/zsh
        case "$*" in
          '--version --machine')
            print 'Preparing tools...'
            print -r -- "$VERSION_JSON"
            exit "$SDK_RESULT" ;;
          'pub upgrade --no-example') exit 0 ;;
          'pub get'|'pub get --no-example')
            printf '\033[31mResolving dependencies...\033[0m\n'
            print 'Downloading packages...'
            print '  example 1.0.0'
            if [[ "$PUB_RESULT" == 0 ]]; then
              print 'Got dependencies!'
            else
              print -u2 'Failed to update packages.'
            fi
            exit "$PUB_RESULT" ;;
          *) exit 126 ;;
        esac
      ZSH
      dart = "#{bin}/cache/dart-sdk/bin/dart"
      File.write(dart, <<~'ZSH')
        #!/bin/zsh
        print -u2 'Dart SDK version: fixture (stable) on "macos_arm64"'
        exit "$DART_RESULT"
      ZSH
      dart_line = 'Dart SDK version: fixture (stable) on "macos_arm64"'
      FileUtils.chmod(0o700, ["#{bin}/flutter", dart])
      json = '{"frameworkVersion":"1.2.3","repositoryUrl":"https://example.org/sdk.git","flutterRoot":"/sdk"}'
      env = { 'HOME' => dir, 'TMPDIR' => dir + '/', 'PATH' => '/usr/bin:/bin:/usr/sbin:/sbin',
              'LANG' => 'en_US.UTF-8', 'TERM_PROGRAM' => 'Apple_Terminal', 'TERM' => 'xterm-256color',
              'JOBS_FLUTTER_ROUTE_CURL' => '/usr/bin/false', 'FLUTTER_STORAGE_BASE_URL' => '',
              'JOBS_CONTEXT_MENU_TITLE' => '📥 拉取 Flutter Pub 依赖', 'JOBS_FLUTTER_ROUTE_ONCE' => '1',
              'VERSION_JSON' => json, 'SDK_RESULT' => '0', 'DART_RESULT' => '0', 'PUB_RESULT' => '0' }
      legacy = { 'NO_COLOR' => '1', 'FORCE_COLOR' => '0', 'CLICOLOR' => '0',
                 'ANSI_COLORS_DISABLED' => '1', 'npm_config_color' => 'false' }
      [{}, legacy, { 'NO_COLOR' => '' }, { 'NO_COLOR' => '1' }, { 'PLAIN_OUTPUT' => '1' }, { 'TERM' => 'dumb' },
       { 'PUB_RESULT' => '42' }, { 'SDK_RESULT' => '7' }, { 'DART_RESULT' => '23' },
       { 'VERSION_JSON' => '{"broken":' }].each do |mode|
        output = +''
        PTY.spawn(env.merge(mode), '/bin/zsh', '-f', "#{tools}/DispatchFlutterTools.zsh", 'pub-get', project,
                  unsetenv_others: true) do |reader, writer, pid|
          begin
            Timeout.timeout(15) do
              writer.write("\n\n")
              loop { output << reader.readpartial(4096) }
            end
          rescue EOFError, Errno::EIO
            expected = mode['PUB_RESULT'] || mode['SDK_RESULT'] || mode['DART_RESULT'] || (mode.key?('VERSION_JSON') ? 1 : 0)
            assert_equal expected.to_i, Process.wait2(pid).last.exitstatus, output
          rescue Timeout::Error
            Process.kill('TERM', -pid) rescue nil
            Process.wait(pid) rescue nil
            flunk "Pub 检查超时 #{mode.inspect} #{output.inspect}"
          end
        end
        output.force_encoding('UTF-8')
        log = File.read("#{dir}/InspectFlutterProject.log")
        refute_includes log, "\e"
        assert_includes log, mode.fetch('VERSION_JSON', json)
        if mode.key?('SDK_RESULT') || mode.key?('VERSION_JSON')
          assert_includes output, "\e[1;31m✖ 脚本执行失败"
          refute_includes output, '✔ 完成：检查项目 Flutter SDK'
          refute_includes output, '开始：flutter pub get'
          refute_includes output, "\e[32m{"
        elsif mode.key?('DART_RESULT')
          assert_includes output, "\e[1;31m#{dart_line}\e[0m"
          assert_includes output, "\e[1;31m✖ 检查项目 Dart runtime 失败"
          refute_includes output, '✔ 完成：检查项目 Dart runtime'
          refute_includes output, '开始：flutter pub get'
        elsif mode.key?('PUB_RESULT')
          refute_includes output, '✔ 完成：flutter pub get'
          refute_includes output, '✔ 全工程依赖'
          assert_includes output, "\e[1;31m42\e[0m"
          assert_includes output, "\e[1;31mFailed to update packages.\e[0m"
          ['flutter pub get 失败', '全工程依赖：成功 0，失败 1', '失败目录：.', '脚本执行失败'].each do |message|
            assert_includes output, "\e[1;31m✖ #{message}"
          end
        elsif mode.empty? || mode == legacy
          assert_includes output, "ℹ 工程目录：\e[1;34m#{project}\e[0m"
          assert_includes output, "ℹ Flutter 命令：\e[1;34m#{bin}/flutter\e[0m"
          assert_includes output, "\e[1;32m✓ 本地SDK"
          assert_includes output, "\e[32;4mhttps://example.org/sdk.git\e[0m"
          assert_equal 5, output.lines.count { |line| line.start_with?("\e[32m") && line.chomp.end_with?("\e[0m") }
          assert_includes output, "\e[1;32m#{dart_line}\e[0m"
          assert_includes log, dart_line
          assert_includes output, "\e[1;33m▶ Flutter / Dart首次补齐"
          assert_includes output, "\e[1;33mℹ [1/1] .\e[0m"
          ['检查项目 Flutter SDK', '检查项目 Dart runtime', 'flutter pub upgrade', 'flutter pub get'].each do |step|
            assert_includes output, "\e[1;33mℹ 开始：#{step}\e[0m"
            assert_includes output, "\e[1;32m✔ 完成：#{step}\e[0m"
          end
          assert_includes output, "\e[1;32m✔ 脚本执行结束。"
          assert_includes output, "\e[1;32m✔ 全工程依赖：成功 1，失败 0"
          assert_includes output, "\e[1;33mResolving dependencies...\e[0m\r\n\e[1;33mDownloading packages...\e[0m\r\n  example 1.0.0\r\n"
          assert_includes output, "\e[1;32mGot dependencies!\e[0m"
        else
          refute_includes output, "\e["
          assert_includes output, json
          assert_includes output, dart_line
          assert_includes output, "\nResolving dependencies...\r\nDownloading packages...\r\n"
        end
      end
    end
  end

  def test_every_registered_project_has_one_public_management_entry
    mapped_projects = run_definitions(INSTALLER, <<~'ZSH').lines.map(&:strip)
      for key in "${FEATURE_KEYS[@]}"; do
        print -r -- "${FEATURE_PROJECT_DIR[$key]}"
      done
    ZSH
    assert_operator mapped_projects.length, :>, 0
    assert_equal mapped_projects.uniq, mapped_projects
    mapped_projects.each do |project|
      folder = File.join(ROOT, JobsSourceLayout.package_directory(project))
      manager = { 'JobsFrontendTools' => 'ManageFrontendTools', 'JobsLanguageTools' => 'ManageLanguageTools' }.fetch(project, 'ManageExtension')
      entries = Dir.glob(File.join(folder, 'Scripts', "【MacOS】#{manager}.zsh", "【MacOS】#{manager}.zsh"))
      assert_equal 1, entries.length, project
      source = File.read(entries.first)
      if project == 'JobsFrontendTools'
        assert_includes source, 'install_frontend()'
        assert_includes source, 'uninstall_frontend()'
      elsif project == 'JobsLanguageTools'
        assert_includes source, 'install_language()'
        assert_includes source, 'uninstall_language()'
      elsif source.include?('install_extension()')
        assert_includes source, 'install_extension()'
        assert_includes source, 'uninstall_extension()'
      else
        assert_includes source, 'run_install_operation()'
        assert_includes source, 'run_uninstall_operation()'
      end
      assert_empty Dir.glob(JobsSourceLayout.file(File.join(ROOT, JobsSourceLayout.package_directory(project), '【MacOS】安装*Finder扩展.command')))
      assert_empty Dir.glob(JobsSourceLayout.file(File.join(ROOT, JobsSourceLayout.package_directory(project), '【MacOS】卸载*Finder扩展.command')))
    end
  end

  def test_selector_all_and_checkbox_identifiers_stay_in_the_same_order
    selector = File.read(JobsSourceLayout.file(File.join(ROOT, '管理面板/SelectFinderExtensionFeatures.swift')))
    catalog = selector[/^struct FeatureOption \{.*?(?=^struct FeatureGroup \{)/m]
    refute_nil catalog
    lists = Dir.mktmpdir do |cache|
      code = catalog + <<~'SWIFT'
        for entries in [FeatureOption.all, FeatureOption.independent, FeatureOption.flutter] {
            print(entries.map { $0.identifier }.joined(separator: ","))
        }
      SWIFT
      output, error, status = Open3.capture3('/usr/bin/xcrun', 'swift', '-module-cache-path', cache, '-', stdin_data: code)
      assert status.success?, error
      output.lines.map { |line| line.strip.split(',') }
    end
    identifiers, independent, flutter = lists
    all = identifiers
    assert_equal identifiers.uniq, identifiers
    assert_equal 63, flutter.count
    refute_includes identifiers, 'flutter-tools'
    assert_includes independent, 'run-authorize'
    assert_includes independent, 'ios-simulator-create'
    output = run_definitions(INSTALLER, <<~'ZSH', all.join(','))
      parse_feature_selection "$1" || exit 1
      print -r -- "${(j:,:)SELECTABLE_FUNCTION_IDS}"
      print -r -- "${(j:,:)SELECTED_FUNCTION_IDS}"
      print -r -- "${(j:,:)SELECTED_KEYS}"
    ZSH
    lines = output.lines.map(&:strip)
    assert_equal all.join(','), lines[0]
    assert_equal all.join(','), lines[1]
    grouped = %w[android_studio_opener vscode_opener xcode_opener git-sourcetree git-pull git-add git-add-commit git-add-commit-push git-push git-add-to-parent git-rollback git_remote git_remote_copier git-proxy-configure]
    desktop = %w[ios-simulator-create android-simulator-create harmony-simulator-create android-simulator-repair harmony-simulator-repair hidden-files-toggle]
    projects = independent.map do |key|
      grouped.include?(key) ? 'project-tools' : (desktop.include?(key) ? 'desktop-tools' : key)
    end.uniq
    assert_equal projects + ['terminal_opener', 'ios-tools', 'flutter-tools', 'frontend-tools', 'language-tools'], lines[2].split(',')
  end

  def test_private_dependency_export_and_import_remain_independent_leaf_routes
    expected = {
      'flutter-export-private-dependencies' => ['export-private-dependencies', '🔐 提取Flutter项目工程私库依赖'],
      'flutter-import-private-dependencies' => ['import-private-dependencies', '📥 导入Flutter项目工程私库依赖']
    }
    expected.each do |identifier, (action, title)|
      output = run_definitions(INSTALLER, <<~'ZSH', identifier)
        parse_feature_selection "$1" || exit 1
        print -r -- "${(j:,:)SELECTED_KEYS}"
        print -r -- "$FLUTTER_TOOLS_ENABLED_FEATURES"
        print -r -- "${SELECTABLE_FUNCTION_TITLE[$1]}"
      ZSH
      assert_equal ['flutter-tools', action, title], output.lines.map(&:strip)
    end
    output = run_definitions(INSTALLER, <<~'ZSH')
      parse_feature_selection 'flutter-export-private-dependencies,flutter-import-private-dependencies' || exit 1
      print -r -- "$FLUTTER_TOOLS_ENABLED_FEATURES"
    ZSH
    assert_equal ['export-private-dependencies,import-private-dependencies'], output.lines.map(&:strip)
  end

  def test_retired_sourcetree_is_not_selectable_but_legacy_uninstall_mapping_remains
    output = run_definitions(INSTALLER, <<~'ZSH')
      print -r -- "${SELECTABLE_FUNCTION_IDS[(Ie)git-sourcetree]}"
      print -r -- "${SELECTABLE_FUNCTION_PROJECT_KEY[git-sourcetree]}"
      print -r -- "${SELECTABLE_FUNCTION_TITLE[git-sourcetree]}"
    ZSH
    assert_equal ['0', 'project-tools', '用 Sourcetree 打开'], output.lines.map(&:strip)
    legacy = File.read(JobsSourceLayout.file(File.join(ROOT, '【MacOS】IDE 项目工具 ／ Git操作/Scripts/【MacOS】ManageProjectTools.zsh/【MacOS】ManageProjectTools.zsh')))
    assert_includes legacy, '旧配置仅支持卸载'
  end

  def test_flutter_leaf_selection_replaces_previous_actions_and_builds_one_package
    Dir.mktmpdir('jobs-flutter-features-') do |directory|
      output = run_definitions(INSTALLER, <<~'ZSH', directory)
        FLUTTER_FEATURE_CONFIG_DIR="$1/配置 带空格"
        FLUTTER_FEATURE_CONFIG_PATH="$FLUTTER_FEATURE_CONFIG_DIR/flutter-tools-features.conf"
        /bin/mkdir -p "$FLUTTER_FEATURE_CONFIG_DIR"
        print -nr -- 'run,sdk-manage,package-ios' > "$FLUTTER_FEATURE_CONFIG_PATH"
        log() { :; }
        parse_feature_selection 'flutter-package-android,flutter-repair-package-imports,flutter-package-android' || exit 1
        persist_flutter_feature_selection flutter-tools || exit 1
        print -r -- "${(j:,:)SELECTED_KEYS}"
        print -r -- "$FLUTTER_TOOLS_ENABLED_FEATURES"
        print -r -- "$(<"$FLUTTER_FEATURE_CONFIG_PATH")"
        parse_feature_selection 'flutter-tools' || exit 1
        print -r -- "${#${(s:,:)FLUTTER_TOOLS_ENABLED_FEATURES}}"
        parse_feature_selection 'flutter-package,flutter-doctor,flutter_pub_get,flutter_version_manager,flutter_sdk_version,flutter-dependency-extract' || exit 1
        print -r -- "$FLUTTER_TOOLS_ENABLED_FEATURES"
      ZSH
      assert_equal ['flutter-tools', 'package-android,repair-package-imports', 'package-android,repair-package-imports', '63',
                    'package-ios,package-android,package-ohos,native-doctor,harmony-doctor,android-doctor,ios-doctor,web-doctor,macos-doctor,windows-doctor,linux-doctor,pub-get,sdk-manage,sdk-version,extract'], output.lines.map(&:strip)
    end
  end

  def test_each_management_resource_registers_independent_platform_doctors
    platforms = %w[Android iOS Web macOS Windows Linux]
    selectors = [File.join(ROOT, '管理面板/SelectFinderExtensionFeatures.swift')] +
                Dir.glob(File.join(ROOT, '*/Scripts/{ManagementPanel.swift,*联合App管理.zsh/Resources/PanelSource.txt}'))
    workers = [INSTALLER] + Dir.glob(File.join(ROOT, '*/Scripts/*联合App管理.zsh/Resources/RootWorker.txt'))
    selectors.each do |panel|
      rows = File.read(panel).scan(/FeatureOption\(identifier: "flutter-(\w+)-doctor", title: "([^"]+ Flutter 环境体检)"/)
      assert_equal platforms.map { |platform| [platform.downcase, "#{platform} Flutter 环境体检"] },
                   rows.reject { |entry| entry.first == 'harmony' }, panel
    end
    workers.each do |worker|
      source = File.read(worker)
      platforms.each do |platform|
        id = "#{platform.downcase}-doctor"
        assert_includes source, %(SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-#{id}]="#{id}"), worker
      end
    end
  end

  def test_only_legacy_native_doctor_selection_inherits_platforms
    Dir.mktmpdir do |directory|
      output = run_definitions(INSTALLER, <<~'ZSH', directory)
        FLUTTER_FEATURE_CONFIG_PATH="$1/flutter-tools-features.conf"
        print -nr -- 'native-doctor,pub-get' > "$FLUTTER_FEATURE_CONFIG_PATH"
        print -r -- "$(read_group_configuration flutter-tools)"
        write_group_configuration "$FLUTTER_FEATURE_CONFIG_PATH" 'native-doctor' || exit 1
        print -r -- "$(read_group_configuration flutter-tools)"
        /usr/bin/xattr -d com.jobs.flutter.platform-doctors "$FLUTTER_FEATURE_CONFIG_PATH" || exit 1
        print -nr -- 'pub-get' > "$FLUTTER_FEATURE_CONFIG_PATH"
        print -r -- "$(read_group_configuration flutter-tools)"
        print -nr -- 'native-doctor,web-doctor' > "$FLUTTER_FEATURE_CONFIG_PATH"
        print -r -- "$(read_group_configuration flutter-tools)"
      ZSH
      assert_equal ['native-doctor,pub-get,android-doctor,ios-doctor,web-doctor,macos-doctor,windows-doctor,linux-doctor',
                    'native-doctor', 'pub-get', 'native-doctor,web-doctor'], output.lines.map(&:strip)
    end
  end

  def test_flutter_selection_is_independent_and_terminal_actions_are_deduplicated
    output = run_definitions(INSTALLER, <<~'ZSH')
      parse_feature_selection "flutter_version_manager,flutter_pub_get,terminal_open,flutter_version_manager" || exit 1
      print -r -- "${(j:,:)SELECTED_KEYS}"
      print -r -- "$TERMINAL_OPENER_ENABLED_FEATURES"
      print -r -- "${FEATURE_SCHEME[flutter_version_manager]}"
      print -r -- "${FEATURE_EXTENSION_ID[flutter_version_manager]}"
    ZSH
    assert_equal ['flutter-tools,terminal_opener', 'open',
                  'JobsFlutterVersionMgr', 'com.jobs.JobsFlutterVersionMgr.FinderSyncExtension'], output.lines.map(&:strip)
  end

  def test_bundled_management_panels_and_independent_scope_include_all_flutter_leaves
    selector = File.read(JobsSourceLayout.file(File.join(ROOT, '管理面板/SelectFinderExtensionFeatures.swift')))
    expected_rows = selector[/static let flutter:.*?\n    \]/m].scan(/FeatureOption\(identifier: "([^"]+)", title(?:WithIcon)?: "([^"]+)"/)
    expected = expected_rows.map(&:first)
    Dir.glob(JobsSourceLayout.file(File.join(ROOT, '*/Scripts/ManagementPanel.swift'))).each do |panel|
      source = File.read(panel)
      actual = source[/static let flutter:.*?\n    \]/m].scan(/FeatureOption\(identifier: "([^"]+)", title(?:WithIcon)?: "([^"]+)"/)
      assert_equal expected_rows, actual, panel
    end
    manager = File.read(JobsSourceLayout.file(File.join(ROOT, '【MacOS】Flutter 工具/Scripts/【MacOS】ManageExtension.zsh/【MacOS】ManageExtension.zsh')))
    scope = manager[/^MANAGER_UI_SCOPE="([^"]+)"/, 1].split(',')
    assert_equal expected.sort, scope.sort
  end

  def test_regrouped_labels_preserve_leaf_identifiers_and_match_installer_catalog
    expected = {
      'flutter-native-dependencies' => '准备原生库与构建依赖（组合操作）',
      'flutter-flutter-precache' => '下载Flutter平台资源',
      'flutter-sdk-version' => '查看当前Flutter项目工程的SDK版本',
      'flutter-sdk-manage' => '安装/切换Flutter SDK',
      'flutter-ohos-sdk-manage' => '安装/切换Flutter@OpenHarmony SDK',
      'flutter-java-manage' => '安装/切换Java SDK',
      'flutter-gradle-download' => '下载Gradled分发与构建插件'
    }
    output = run_definitions(INSTALLER, <<~'ZSH', expected.keys.join(','))
      for identifier in "${(@s:,:)1}"; do
        parse_feature_selection "$identifier" || exit 1
        print -r -- "${SELECTABLE_FUNCTION_TITLE[$identifier]}"
        print -r -- "$FLUTTER_TOOLS_ENABLED_FEATURES"
      done
    ZSH
    assert_equal expected.flat_map { |identifier, label| [label, identifier.delete_prefix('flutter-')] }, output.lines.map(&:strip)
    selector = File.read(JobsSourceLayout.file(File.join(ROOT, '管理面板/SelectFinderExtensionFeatures.swift')))
    rows = selector[/static let flutter:.*?\n    \]/m].scan(/FeatureOption\(identifier: "([^"]+)", title(?:WithIcon)?: "([^"]+)"/).to_h
    expected.each { |identifier, label| assert_equal label, rows.fetch(identifier), identifier }
  end

  def test_setup_and_gradle_actions_are_individually_selectable_in_the_shared_package
    output = run_definitions(INSTALLER, <<~'ZSH')
      for selection in flutter-project-setup flutter-gradle-download; do
        parse_feature_selection "$selection" || exit 1
        print -r -- "${(j:,:)SELECTED_KEYS}"
        print -r -- "$FLUTTER_TOOLS_ENABLED_FEATURES"
        print -r -- "${SELECTABLE_FUNCTION_TITLE[$selection]}"
      done
      parse_feature_selection 'flutter-project-setup,flutter-gradle-download' || exit 1
      print -r -- "${(j:,:)SELECTED_KEYS}"
      print -r -- "$FLUTTER_TOOLS_ENABLED_FEATURES"
    ZSH
    assert_equal ['flutter-tools', 'project-setup', '一键配置 Flutter 项目',
                  'flutter-tools', 'gradle-download', '下载Gradled分发与构建插件',
                  'flutter-tools', 'project-setup,gradle-download'], output.lines.map(&:strip)
  end

def test_dependency_categories_are_individual_leaves_in_the_same_package
  actions = %w[android-dependencies pods-dependencies spm-dependencies ohos-dependencies native-dependencies flutter-precache web-dependencies]
  output = run_definitions(INSTALLER, <<~'ZSH')
    for action in android-dependencies pods-dependencies spm-dependencies ohos-dependencies native-dependencies flutter-precache web-dependencies; do
      parse_feature_selection "flutter-$action" || exit 1
      print -r -- "${(j:,:)SELECTED_KEYS}"
      print -r -- "$FLUTTER_TOOLS_ENABLED_FEATURES"
    done
  ZSH
  assert_equal actions.flat_map { |action| ['flutter-tools', action] }, output.lines.map(&:strip)
end

def test_native_archive_pairs_are_individually_selectable
  actions = %w[gradle pods spm ohos native precache web].flat_map { |kind| ["export-#{kind}-dependencies", "import-#{kind}-dependencies"] }
  output = run_definitions(INSTALLER, <<~'ZSH', actions.join(','))
    for action in "${(@s:,:)1}"; do
      parse_feature_selection "flutter-$action" || exit 1
      print -r -- "${(j:,:)SELECTED_KEYS}"
      print -r -- "$FLUTTER_TOOLS_ENABLED_FEATURES"
    done
  ZSH
  assert_equal actions.flat_map { |action| ['flutter-tools', action] }, output.lines.map(&:strip)
end

  def test_dependency_import_maps_to_the_same_package_and_retains_extraction
    output = run_definitions(INSTALLER, <<~'ZSH')
      parse_feature_selection 'flutter-extract,flutter-import-dependencies,flutter-import-dependencies' || exit 1
      print -r -- "${(j:,:)SELECTED_KEYS}"
      print -r -- "$FLUTTER_TOOLS_ENABLED_FEATURES"
      print -r -- "${SELECTABLE_FUNCTION_TITLE[flutter-import-dependencies]}"
      print -r -- "$TERMINAL_OPENER_ENABLED_FEATURES"
    ZSH
    assert_equal ['flutter-tools', 'extract,import-dependencies', '导入 Flutter Pub 依赖', ''], output.lines.map(&:strip)
  end

  def test_build_clean_selection_maps_to_terminal_without_enabling_other_actions
    output = run_definitions(INSTALLER, <<~'ZSH')
      parse_feature_selection "clean_build_artifacts,clean_build_artifacts" || exit 1
      print -r -- "${(j:,:)SELECTED_KEYS}"
      print -r -- "$TERMINAL_OPENER_ENABLED_FEATURES"
    ZSH
    assert_equal ['terminal_opener', 'clean-build-artifacts'], output.lines.map(&:strip)
  end

  def test_unknown_selection_stops_and_flutter_uninstall_has_the_same_identity
    output = run_definitions(INSTALLER, <<~'ZSH')
      log() { print -r -- "$1"; }
      if parse_feature_selection "unexpected_flutter_feature"; then
        exit 1
      fi
      print -r -- 'unknown-rejected'
    ZSH
    assert_includes output, 'unknown-rejected'
    output = run_definitions(UNINSTALLER, <<~'ZSH')
      [[ " ${(j: :)SELECTABLE_FUNCTION_IDS} " == *" flutter-sdk-manage "* ]] || exit 1
      print -r -- "${FEATURE_APP_NAME[flutter_version_manager]}"
      print -r -- "${FEATURE_EXTENSION_ID[flutter_version_manager]}"
      parse_feature_selection flutter-sdk-manage || exit 1
      print -r -- "${(j:,:)SELECTED_KEYS}"
    ZSH
    assert_equal ['JobsFlutterVersionMgr', 'com.jobs.JobsFlutterVersionMgr.FinderSyncExtension',
                  'flutter-tools'], output.lines.map(&:strip)
  end

  def test_flutter_packaging_mapping_selects_one_independent_project
    output = run_definitions(INSTALLER, <<~'ZSH')
      parse_feature_selection "flutter-package,flutter-package" || exit 1
      print -r -- "${(j:,:)SELECTED_KEYS}"
      print -r -- "${FEATURE_EXTENSION_ID[flutter-package]}"
      print -r -- "${FEATURE_EXTENSION_NAME[flutter-package]}"
    ZSH
    assert_equal ['flutter-tools', 'com.jobs.JobsFlutterPackager.findersync',
                  'JobsFlutterPackagerFinderSync.appex'], output.lines.map(&:strip)
    output = run_definitions(UNINSTALLER, <<~'ZSH')
      parse_feature_selection 'flutter-package' || exit 1
      print -r -- "${(j:,:)SELECTED_KEYS}"
      print -r -- "${FEATURE_EXTENSION_ID[flutter-package]}"
    ZSH
    assert_equal ['flutter-tools', 'com.jobs.JobsFlutterPackager.findersync'], output.lines.map(&:strip)
  end

  def test_doctor_and_codegen_are_independent_in_install_and_uninstall
    %w[flutter-doctor flutter-codegen].each do |key|
      app = key == 'flutter-doctor' ? 'JobsFlutterDoctor' : 'JobsFlutterCodegen'
      output = run_definitions(INSTALLER, <<~'ZSH', key)
        parse_feature_selection "$1,$1" || exit 1
        print -r -- "${(j:,:)SELECTED_KEYS}"
        print -r -- "${FEATURE_APP_NAME[$1]}"
        print -r -- "${FEATURE_EXTENSION_ID[$1]}"
      ZSH
      assert_equal ['flutter-tools', app, "com.jobs.#{app}.FinderSyncExtension"], output.lines.map(&:strip)
      output = run_definitions(UNINSTALLER, <<~'ZSH', key)
        parse_feature_selection "$1" || exit 1
        print -r -- "${(j:,:)SELECTED_KEYS}"
        print -r -- "${FEATURE_APP_NAME[$1]}"
        print -r -- "${FEATURE_EXTENSION_ID[$1]}"
      ZSH
      assert_equal ['flutter-tools', app, "com.jobs.#{app}.FinderSyncExtension"], output.lines.map(&:strip)
    end
  end

  def test_missing_flutter_project_stops_with_complete_repository_guidance
    assert_missing_project_stops('flutter_version_manager', 'JobsFlutterVersionMgr')
  end

  def test_complete_repository_projects_pass_without_other_actions
    Dir.mktmpdir('jobs-flutter-ready-projects-') do |workspace|
      output = run_definitions(INSTALLER, <<~'ZSH', workspace)
        WORKSPACE_DIR="$1"
        for key in "${FEATURE_KEYS[@]}"; do
          /bin/mkdir -p "$(project_file_for_key "$key")"
          print -r -- '// fixture' > "$(project_file_for_key "$key")/project.pbxproj"
        done
        ensure_feature_projects_exist || exit 1
        print -r -- 'projects-ready'
      ZSH
      assert_equal "projects-ready\n", output
    end
  end

  def test_empty_project_package_stops_with_its_missing_configuration_path
    Dir.mktmpdir('jobs-flutter-empty-project-') do |workspace|
      output = run_definitions(INSTALLER, <<~'ZSH', workspace)
        WORKSPACE_DIR="$1"
        for key in "${FEATURE_KEYS[@]}"; do
          /bin/mkdir -p "$(project_file_for_key "$key")"
          [[ "$key" == flutter-tools ]] && continue
          print -r -- '// fixture' > "$(project_file_for_key "$key")/project.pbxproj"
        done
        log() { print -r -- "$1"; }
        if ensure_feature_projects_exist; then
          print -r -- 'unexpected-ready'
          exit 1
        fi
        print -r -- 'installation-stopped'
      ZSH
      assert_includes output, 'JobsFlutterTools.xcodeproj/project.pbxproj'
      assert_includes output, 'installation-stopped'
      refute_includes output, 'JobsGitPuller.xcodeproj'
    end
  end

  def test_all_missing_project_paths_are_reported
    Dir.mktmpdir('jobs-all-missing-projects-') do |workspace|
      output = run_definitions(INSTALLER, <<~'ZSH', workspace)
        WORKSPACE_DIR="$1"
        log() { print -r -- "$1"; }
        if ensure_feature_projects_exist; then
          exit 1
        fi
      ZSH
      expected_count = File.read(INSTALLER)[/^FEATURE_KEYS=\(([^)]+)\)/, 1].split.length
      assert_equal expected_count, output.lines.count { |line| line.start_with?('- ') && line.include?('.xcodeproj/project.pbxproj') }
      assert_includes output, '重新取得包含全部工程源码的完整 MacOS@Extension 仓库'
    end
  end

  def test_git_pull_selection_and_uninstall_identity_are_independent
    output = run_definitions(INSTALLER, <<~'ZSH')
      parse_feature_selection "git-pull,terminal_open,git-pull" || exit 1
      print -r -- "${(j:,:)SELECTED_KEYS}"
      print -r -- "$TERMINAL_OPENER_ENABLED_FEATURES"
      print -r -- "${FEATURE_SCHEME[git-pull]}"
      print -r -- "${FEATURE_EXTENSION_ID[git-pull]}"
    ZSH
    assert_equal ['project-tools,terminal_opener', 'open', 'JobsGitPuller',
                  'com.jobs.JobsGitPuller.FinderSyncExtension'], output.lines.map(&:strip)
    output = run_definitions(UNINSTALLER, <<~'ZSH')
      print -r -- "${FEATURE_APP_NAME[git-pull]}"
      print -r -- "${FEATURE_EXTENSION_ID[git-pull]}"
      parse_feature_selection 'git-pull'
      print -r -- "${(j:,:)SELECTED_KEYS}"
    ZSH
    assert_equal ['JobsGitPuller', 'com.jobs.JobsGitPuller.FinderSyncExtension', 'project-tools'], output.lines.map(&:strip)
  end

  def test_missing_git_pull_project_stops_with_complete_repository_guidance
    assert_missing_project_stops('project-tools', 'JobsProjectTools')
  end

  def test_extraction_selection_and_uninstall_use_the_independent_project
    output = run_definitions(INSTALLER, <<~'ZSH')
      parse_feature_selection 'flutter-dependency-extract,flutter_pub_get,flutter-dependency-extract' || exit 1
      print -r -- "${(j:,:)SELECTED_KEYS}"
      print -r -- "${FEATURE_SCHEME[flutter-dependency-extract]}"
      print -r -- "${FEATURE_EXTENSION_NAME[flutter-dependency-extract]}"
      print -r -- "${FEATURE_EXTENSION_ID[flutter-dependency-extract]}"
    ZSH
    assert_equal ['flutter-tools', 'JobsFlutterDependencyExtractor',
                  'JobsFlutterDependencyFinderSync.appex', 'com.jobs.JobsFlutterDependencyExtractor.FinderSync'], output.lines.map(&:strip)
    output = run_definitions(UNINSTALLER, <<~'ZSH')
      print -r -- "${FEATURE_APP_NAME[flutter-dependency-extract]}"
      print -r -- "${FEATURE_EXTENSION_ID[flutter-dependency-extract]}"
    ZSH
    assert_equal ['JobsFlutterDependencyExtractor', 'com.jobs.JobsFlutterDependencyExtractor.FinderSync'], output.lines.map(&:strip)
  end

  def test_missing_extraction_project_stops_with_complete_repository_guidance
    assert_missing_project_stops('flutter-dependency-extract', 'JobsFlutterDependencyExtractor')
  end

def test_flutter_run_is_independent_and_uninstall_has_matching_identity
  output = run_definitions(INSTALLER, <<~'ZSH')
    parse_feature_selection 'flutter-run,flutter_pub_get,flutter-run' || exit 1
    print -r -- "${(j:,:)SELECTED_KEYS}"
    print -r -- "${FEATURE_SCHEME[flutter-run]}"
    print -r -- "${FEATURE_EXTENSION_NAME[flutter-run]}"
    print -r -- "${FEATURE_EXTENSION_ID[flutter-run]}"
  ZSH
  assert_equal ['flutter-tools', 'JobsFlutterRunner',
                'JobsFlutterRunFinderSync.appex', 'com.jobs.JobsFlutterRunner.FinderSyncExtension'], output.lines.map(&:strip)
  output = run_definitions(UNINSTALLER, <<~'ZSH')
    print -r -- "${FEATURE_APP_NAME[flutter-run]}"
    print -r -- "${FEATURE_EXTENSION_ID[flutter-run]}"
    parse_feature_selection 'flutter-run'
    print -r -- "${(j:,:)SELECTED_KEYS}"
  ZSH
  assert_equal ['JobsFlutterRunner', 'com.jobs.JobsFlutterRunner.FinderSyncExtension', 'flutter-tools'], output.lines.map(&:strip)
end

def test_missing_flutter_run_project_stops_with_complete_repository_guidance
  assert_missing_project_stops('flutter-run', 'JobsFlutterRunner')
end

  def test_simulator_selection_uses_aggregate_and_retains_legacy_cleanup_identity
    output = run_definitions(INSTALLER, <<~'ZSH')
      parse_feature_selection 'ios-simulator-create,ios-simulator-create' || exit 1
      print -r -- "${(j:,:)SELECTED_KEYS}"
      print -r -- "${FEATURE_TITLE[ios-simulator-create]}"
      print -r -- "${FEATURE_SCHEME[ios-simulator-create]}"
      print -r -- "${FEATURE_APP_NAME[ios-simulator-create]}"
      print -r -- "${FEATURE_EXTENSION_NAME[ios-simulator-create]}"
      app_bundle_id_for_key ios-simulator-create
      print -r -- "${FEATURE_EXTENSION_ID[ios-simulator-create]}"
      print -r -- "terminal:${TERMINAL_OPENER_ENABLED_FEATURES}"
      app_bundle_id_for_key flutter_version_manager
      app_bundle_id_for_key flutter-run
    ZSH
    assert_equal ['desktop-tools', '新建 iOS 模拟器', 'JobsIOSSimulatorCreator',
                  'JobsIOSSimulatorCreator', 'JobsIOSSimulatorFinderSync.appex',
                  'com.jobs.iossimulatorcreator', 'com.jobs.iossimulatorcreator.findersync',
                  'terminal:', 'com.jobs.JobsFlutterVersionMgr', 'com.jobs.JobsFlutterRunner'], output.lines.map(&:strip)
  end

  def test_simulator_uninstall_selection_uses_the_matching_process_and_paths
    output = run_definitions(UNINSTALLER, <<~'ZSH', ROOT)
      WORKSPACE_DIR="$1"
      [[ " ${(j: :)SELECTABLE_FUNCTION_IDS} " == *" ios-simulator-create "* ]] || exit 1
      parse_feature_selection 'ios-simulator-create'
      print -r -- "${(j:,:)SELECTED_KEYS}"
      print -r -- "${FEATURE_APP_NAME[ios-simulator-create]}"
      print -r -- "${FEATURE_EXTENSION_NAME[ios-simulator-create]}"
      print -r -- "${FEATURE_EXTENSION_ID[ios-simulator-create]}"
      derived_data_dir_for_key ios-simulator-create
    ZSH
    assert_equal ['desktop-tools', 'JobsIOSSimulatorCreator', 'JobsIOSSimulatorFinderSync.appex',
                  'com.jobs.iossimulatorcreator.findersync',
                   JobsSourceLayout.file(File.join(ROOT, 'work/JobsIOSSimulatorCreatorDerivedData'))], output.lines.map(&:strip)
  end

  def test_simulator_fallback_host_launch_requires_explicit_initialization
    output = run_definitions(INSTALLER, <<~'ZSH', replacements: { '/usr/bin/open' => 'jobs_record_open' })
      jobs_record_open() {
        print -r -- "${(j:|:)@}"
      }
      open_host_for_extension_registration ios-simulator-create '/fixture/中文 space/JobsIOSSimulatorCreator.app'
      open_host_for_extension_registration flutter_version_manager '/fixture/JobsFlutterVersionMgr.app'
    ZSH
    assert_equal ['-gj|/fixture/中文 space/JobsIOSSimulatorCreator.app|--args|--initialize-finder-extension',
                  '-gj|/fixture/JobsFlutterVersionMgr.app'], output.lines.map(&:strip)
  end

  def test_git_proxy_selection_uses_project_tools_and_retains_legacy_identity_for_cleanup
    selector = File.read(JobsSourceLayout.file(File.join(ROOT, '管理面板/SelectFinderExtensionFeatures.swift')))
    independent = selector[/static let independent:.*?\n    \]/m].scan(/FeatureOption\(identifier: "([^"]+)"/).flatten
    assert_equal 1, independent.count('git-proxy-configure')
    output = run_definitions(INSTALLER, <<~'ZSH')
      parse_feature_selection 'git-proxy-configure,terminal_open,git-proxy-configure' || exit 1
      print -r -- "${(j:,:)SELECTED_KEYS}"
      print -r -- "${FEATURE_TITLE[git-proxy-configure]}"
      print -r -- "${FEATURE_PROJECT_DIR[git-proxy-configure]}"
      print -r -- "${FEATURE_SCHEME[git-proxy-configure]}"
      print -r -- "${FEATURE_APP_NAME[git-proxy-configure]}"
      print -r -- "${FEATURE_EXTENSION_NAME[git-proxy-configure]}"
      app_bundle_id_for_key git-proxy-configure
      print -r -- "${FEATURE_EXTENSION_ID[git-proxy-configure]}"
      print -r -- "terminal:${TERMINAL_OPENER_ENABLED_FEATURES}"
    ZSH
    assert_equal ['project-tools,terminal_opener', '配置 Git 动态代理', 'JobsGitProxyConfigurator',
                  'JobsGitProxyConfigurator', 'JobsGitProxyConfigurator', 'JobsGitProxyFinderSync.appex',
                  'com.jobs.gitproxyconfigurator', 'com.jobs.gitproxyconfigurator.findersync',
                  'terminal:open'], output.lines.map(&:strip)
  end

  def test_git_proxy_uninstall_mapping_preserves_the_independent_identity
    output = run_definitions(UNINSTALLER, <<~'ZSH', ROOT)
      WORKSPACE_DIR="$1"
      parse_feature_selection 'git-proxy-configure' || exit 1
      print -r -- "${(j:,:)SELECTED_KEYS}"
      print -r -- "${FEATURE_PROJECT_DIR[git-proxy-configure]}"
      print -r -- "${FEATURE_APP_NAME[git-proxy-configure]}"
      print -r -- "${FEATURE_EXTENSION_NAME[git-proxy-configure]}"
      print -r -- "${FEATURE_EXTENSION_ID[git-proxy-configure]}"
      derived_data_dir_for_key git-proxy-configure
    ZSH
    assert_equal ['project-tools', 'JobsGitProxyConfigurator', 'JobsGitProxyConfigurator',
                  'JobsGitProxyFinderSync.appex', 'com.jobs.gitproxyconfigurator.findersync',

                  JobsSourceLayout.file(File.join(ROOT, 'work/JobsGitProxyConfiguratorDerivedData'))], output.lines.map(&:strip)
  end

  def test_git_proxy_registration_launch_only_initializes_the_extension
    output = run_definitions(INSTALLER, <<~'ZSH', replacements: { '/usr/bin/open' => 'jobs_record_open' })
      jobs_record_open() {
        print -r -- "${(j:|:)@}"
      }
      open_host_for_extension_registration git-proxy-configure '/fixture/中文 space/JobsGitProxyConfigurator.app'
    ZSH
    assert_equal ['-gj|/fixture/中文 space/JobsGitProxyConfigurator.app|--args|--initialize-finder-extension'], output.lines.map(&:strip)
  end

  def test_missing_git_menu_project_stops_before_any_registration
    assert_missing_project_stops('project-tools', 'JobsProjectTools')
  end

  def test_registration_cleanup_finds_explicit_and_legacy_host_identifiers
    Dir.mktmpdir('jobs-finder-registration-records-') do |directory|
      lsregister = File.join(directory, 'lsregister')
      File.write(lsregister, <<~'ZSH')
        #!/bin/zsh
        /bin/cat <<'RECORDS'
        --------------------------------------------------------------------------------
        path: /fixture/new simulator.app
        identifier: com.jobs.iossimulatorcreator
        --------------------------------------------------------------------------------
        path: /fixture/legacy flutter.app
        identifier: com.jobs.JobsFlutterVersionMgr
        --------------------------------------------------------------------------------
        path: /fixture/unrelated.app
        identifier: com.jobs.unrelated
        RECORDS
      ZSH
      File.chmod(0o700, lsregister)
      replacements = { '/usr/bin/pluginkit' => 'jobs_no_registration', '/usr/bin/find' => 'jobs_no_registration' }
      output = run_definitions(INSTALLER, <<~'ZSH', lsregister, replacements: replacements)
        JOBS_TEST_LSREGISTER="$1"
        lsregister_path() {
          print -r -- "$JOBS_TEST_LSREGISTER"
        }
        jobs_no_registration() {
          return 0
        }
        collect_registered_paths_for_feature ios-simulator-create
        print -r -- "${REGISTERED_PATHS[1]}"
        collect_registered_paths_for_feature flutter_version_manager
        print -r -- "${REGISTERED_PATHS[1]}"
      ZSH
      assert_equal ['/fixture/new simulator.app', '/fixture/legacy flutter.app'], output.lines.map(&:strip)
    end
  end

  def test_missing_simulator_project_stops_with_complete_repository_guidance
    assert_missing_project_stops('desktop-tools', 'JobsDesktopTools')
  end

  def test_run_authorization_selection_uses_one_independent_project
    output = run_definitions(INSTALLER, <<~'ZSH', ROOT)
      WORKSPACE_DIR="$1"
      parse_feature_selection 'run-authorize,terminal_open,run-authorize' || exit 1
      print -r -- "${(j:,:)SELECTED_KEYS}"
      print -r -- "${FEATURE_TITLE[run-authorize]}"
      print -r -- "${FEATURE_SCHEME[run-authorize]}"
      print -r -- "${FEATURE_APP_NAME[run-authorize]}"
      app_bundle_id_for_key run-authorize
      print -r -- "${FEATURE_EXTENSION_NAME[run-authorize]}"
      print -r -- "${FEATURE_EXTENSION_ID[run-authorize]}"
      project_file_for_key run-authorize
      print -r -- "$TERMINAL_OPENER_ENABLED_FEATURES"
    ZSH
    assert_equal ['run-authorize,terminal_opener', '授予执行权限（chmod +x）', 'JobsRunAuthorizer', 'JobsRunAuthorizer',
                  'com.jobs.JobsRunAuthorizer', 'JobsRunAuthorizerFinderSync.appex',
                  'com.jobs.JobsRunAuthorizer.FinderSyncExtension',
                  JobsSourceLayout.file(File.join(ROOT, '【MacOS】授予执行权限（chmod +x）/JobsRunAuthorizer.xcodeproj')), 'open'], output.lines.map(&:strip)
  end

  def test_run_authorization_uninstall_uses_the_matching_process_and_paths
    output = run_definitions(UNINSTALLER, <<~'ZSH', ROOT)
      WORKSPACE_DIR="$1"
      [[ " ${(j: :)FEATURE_KEYS} " == *" run-authorize "* ]] || exit 1
      parse_feature_selection 'run-authorize'
      print -r -- "${(j:,:)SELECTED_KEYS}"
      print -r -- "${FEATURE_APP_NAME[run-authorize]}"
      print -r -- "${FEATURE_EXTENSION_NAME[run-authorize]}"
      print -r -- "${FEATURE_EXTENSION_ID[run-authorize]}"
      derived_data_dir_for_key run-authorize
    ZSH
    assert_equal ['run-authorize', 'JobsRunAuthorizer', 'JobsRunAuthorizerFinderSync.appex',
                  'com.jobs.JobsRunAuthorizer.FinderSyncExtension',
                   JobsSourceLayout.file(File.join(ROOT, 'work/JobsRunAuthorizerDerivedData'))], output.lines.map(&:strip)
  end

  def test_run_authorization_registration_only_initializes_the_host
    output = run_definitions(INSTALLER, <<~'ZSH', replacements: { '/usr/bin/open' => 'jobs_record_open' })
      jobs_record_open() {
        print -r -- "${(j:|:)@}"
      }
      open_host_for_extension_registration run-authorize '/fixture/中文 space/JobsRunAuthorizer.app'
    ZSH
    assert_equal ['-gj|/fixture/中文 space/JobsRunAuthorizer.app|--args|--initialize-finder-extension'], output.lines.map(&:strip)
  end

  def test_missing_run_authorization_project_stops_with_complete_repository_guidance
    assert_missing_project_stops('run-authorize', 'JobsRunAuthorizer')
  end

  def test_registration_activation_requires_the_exact_current_extension_path
    replacements = { '/usr/bin/pluginkit' => 'jobs_fake_pluginkit', '/bin/sleep' => 'jobs_no_wait',
                     'for attempt in {1..90}' => 'for attempt in {1..2}' }
    output = run_definitions(INSTALLER, <<~'ZSH', replacements: replacements)
      jobs_fake_pluginkit() {
        if [[ "$1" == -m ]]; then
          print -r -- "$JOBS_TEST_PLUGIN_RECORDS"
        fi
        return 0
      }
      jobs_no_wait() {
        return 0
      }
      gray_echo() {
        return 0
      }
      LOG_FILE=/dev/null
      extension_id='com.jobs.iossimulatorcreator.findersync'
      extension_path='/fixture/新 path/JobsIOSSimulatorFinderSync.appex'
      old_record="+ ${extension_id}(1.0) /fixture/old/JobsIOSSimulatorFinderSync.appex"
      JOBS_TEST_PLUGIN_RECORDS="$old_record"
      if wait_until_extension_enabled "$extension_id" "$extension_path"; then
        exit 1
      fi
      print -r -- 'old-enabled-new-missing:rejected'
      JOBS_TEST_PLUGIN_RECORDS="${old_record}"$'\n'"- ${extension_id}(1.0) ${extension_path}"
      if wait_until_extension_enabled "$extension_id" "$extension_path"; then
        exit 1
      fi
      print -r -- 'old-enabled-new-disabled:rejected'
      JOBS_TEST_PLUGIN_RECORDS="+ ${extension_id}(1.0) ${extension_path}.backup"
      if wait_until_extension_enabled "$extension_id" "$extension_path"; then
        exit 1
      fi
      print -r -- 'similar-path:rejected'
      JOBS_TEST_PLUGIN_RECORDS="${old_record}"$'\n'"+ ${extension_id}(1.0) ${extension_path}"
      wait_until_extension_enabled "$extension_id" "$extension_path" || exit 1
      print -r -- 'new-enabled:accepted'
    ZSH
    assert_equal ['old-enabled-new-missing:rejected', 'old-enabled-new-disabled:rejected',
                  'similar-path:rejected', 'new-enabled:accepted'], output.lines.map(&:strip)
  end

  def test_flutter_selection_is_saved_only_after_build_and_registration_succeed
    %w[build register success].each do |failure_phase|
      Dir.mktmpdir('jobs-flutter-install-atomicity-') do |directory|
        config_path = File.join(directory, 'flutter-tools-features.conf')
        snapshot_path = File.join(directory, 'before.conf')
        trace_path = File.join(directory, 'phases')
        previous_bytes = "run,pub-get\n".b
        File.binwrite(config_path, previous_bytes)
        File.binwrite(snapshot_path, previous_bytes)
        output = run_definitions(INSTALLER, <<~'ZSH', directory, failure_phase)
          FLUTTER_FEATURE_CONFIG_DIR="$1"
          FLUTTER_FEATURE_CONFIG_PATH="$1/flutter-tools-features.conf"
          parse_feature_selection flutter-package-android || exit 1
          JOBS_TEST_FAIL_PHASE="$2"
          JOBS_TEST_CONFIG_BEFORE="$1/before.conf"
          JOBS_TEST_PHASES="$1/phases"
          LOG_FILE=/dev/null
          highlight_echo() { :; }
          success_echo() { :; }
          build_feature() {
            print -r -- build >> "$JOBS_TEST_PHASES"
            [[ "$JOBS_TEST_FAIL_PHASE" != build ]]
          }
          register_and_enable_feature() {
            print -r -- register >> "$JOBS_TEST_PHASES"
            /usr/bin/cmp -s "$FLUTTER_FEATURE_CONFIG_PATH" "$JOBS_TEST_CONFIG_BEFORE" || return 9
            [[ "$JOBS_TEST_FAIL_PHASE" != register ]]
          }
          if install_feature flutter-tools; then
            print -r -- installed
          else
            print -r -- failed
          fi
        ZSH
        expected_phases = failure_phase == 'build' ? ['build'] : %w[build register]
        assert_equal expected_phases, File.readlines(trace_path, chomp: true), failure_phase
        if failure_phase == 'success'
          assert_equal "installed\n", output
          assert_equal 'run,pub-get,package-android', File.binread(config_path), 'successful install preserves siblings and adds the selected action'
        else
          assert_equal "failed\n", output
          assert_equal previous_bytes, File.binread(config_path), "#{failure_phase} failure must preserve the old selection bytes"
        end
        assert_empty Dir.children(directory).select { |name| name.start_with?('.flutter-features.') }
      end
    end
  end

  private

  def assert_missing_project_stops(missing_key, project_name)
    if missing_key.start_with?('flutter')
      missing_key, project_name = 'flutter-tools', 'JobsFlutterTools'
    end
    Dir.mktmpdir('jobs-missing-repository-project-') do |workspace|
      output = run_definitions(INSTALLER, <<~'ZSH', workspace, missing_key)
        WORKSPACE_DIR="$1"
        for key in "${FEATURE_KEYS[@]}"; do
          [[ "$key" == "$2" ]] && continue
          /bin/mkdir -p "$(project_file_for_key "$key")"
          print -r -- '// fixture' > "$(project_file_for_key "$key")/project.pbxproj"
        done
        log() { print -r -- "$1"; }
        if ensure_feature_projects_exist; then
          print -r -- 'unexpected-ready'
          exit 1
        fi
        print -r -- 'installation-stopped'
      ZSH
      assert_includes output, "#{project_name}.xcodeproj/project.pbxproj"
      expected_count = File.read(INSTALLER)[/^FEATURE_KEYS=\(([^)]+)\)/, 1].split.length
      assert_includes output, "#{expected_count} 个工程均随当前仓库统一管理"
      assert_includes output, '重新取得包含全部工程源码的完整 MacOS@Extension 仓库'
      assert_includes output, 'installation-stopped'
      refute_includes output, '子模块'
    end
  end

  def run_definitions(path, checks, *arguments, replacements: {})
    source = isolated_installer_source(path, replacements: replacements)

    Dir.mktmpdir('jobs-flutter-install-mapping-') do |directory|
      fixture = File.join(directory, 'mapping.zsh')
      File.write(fixture, source + "\nLOG_FILE=\"${0:h}/mapping.log\"\n" + checks)
      output, result = Open3.capture2e(isolated_installer_environment(directory), '/bin/zsh', '-f', fixture, *arguments)
      assert result.success?, output
      output
    end
  end
end
