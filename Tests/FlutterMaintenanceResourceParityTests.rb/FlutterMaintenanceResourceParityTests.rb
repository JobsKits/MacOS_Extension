# frozen_string_literal: true
# 比较 SourceTree 共用业务主体，并用隔离工程检查 Flutter 维护分发与锁文件顺序。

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
require 'io/console'
require 'pty'
require 'timeout'
require 'tmpdir'

require_relative '../SourceLayoutHelper.rb/SourceLayoutHelper'

class FlutterMaintenanceResourceParityTests < Minitest::Test
  ROOT = File.expand_path('..', File.dirname(__dir__))
  SOURCE_REPO = File.expand_path('../../JobsCommand@SourceTree', ROOT)
  SOURCES = {
    '【MacOS】Flutter 项目体检/Scripts/InspectFlutterProject.zsh' => '【MacOS@SourceTree】🐦Flutter项目体检.command/【MacOS@SourceTree】🐦Flutter项目体检.command',
    '【MacOS】Flutter 自动化生产代码/Scripts/GenerateFlutterCode.zsh' => '【MacOS@SourceTree】🐦Flutter自动化生产代码.command/【MacOS@SourceTree】🐦Flutter自动化生产代码.command'
  }.freeze
  AGGREGATED = {
    '【MacOS】Flutter 项目体检/Scripts/InspectFlutterProject.zsh' => '【MacOS】Flutter 工具/Scripts/Tools/InspectFlutterProject.zsh',
    '【MacOS】Flutter 自动化生产代码/Scripts/GenerateFlutterCode.zsh' => '【MacOS】Flutter 工具/Scripts/Tools/GenerateFlutterCode.zsh'
  }.freeze
  FILTER_PATTERN = /^strip_ansi_text\(\) \{\n.*?^\}\n/m
  SDK_RETRY_PATTERN = /^# JOBS_SDK_RETRY_BEGIN\n(.*?)^# JOBS_SDK_RETRY_END\n\n/m

  def ansi_filter(source)
    matches = source.scan(FILTER_PATTERN)
    assert_equal 1, matches.length, '仅允许精确定位唯一 ANSI 过滤函数'
    matches.first
  end

  def test_independent_and_aggregated_stream_filters_are_identical
    AGGREGATED.each do |independent, aggregated|
      assert_equal ansi_filter(File.binread(JobsSourceLayout.file(File.join(ROOT, independent)))),
                   ansi_filter(File.binread(JobsSourceLayout.file(File.join(ROOT, aggregated))))
    end
  end

  def test_packaged_resources_are_self_contained_copies_of_the_standard_source
    skip '独立工程不要求同级存在 SourceTree 标准源' unless File.directory?(SOURCE_REPO)
    SOURCES.each do |resource, source|
      source_path = File.join(SOURCE_REPO, 'SourceTree@MacOS', source)
      assert File.file?(source_path), source_path
      upstream = File.binread(source_path)
      packaged = File.binread(JobsSourceLayout.file(File.join(ROOT, resource)))
      # SDK前置仅属右键宿主适配；实际重试/取消由SdkAcquisitionRetryTests覆盖，主体仍严格比较。
      helper = File.binread(JobsSourceLayout.file(File.join(ROOT, '【MacOS】Flutter 工具/Scripts/Tools/【MacOS】SDK获取重试.zsh/【MacOS】SDK获取重试.zsh')))
      expected_helper = helper[helper.index('# 只处理本轮子树'.b)..-1]
      blocks = packaged.scan(SDK_RETRY_PATTERN)
      assert_equal 1, blocks.length, resource
      assert_equal expected_helper, blocks.first.first, resource
      source_filter = ansi_filter(upstream)
      packaged_filter = ansi_filter(packaged)
      packaged = packaged.sub(SDK_RETRY_PATTERN, '')
      packaged = packaged.sub(/^  jobs_sdk_retry 'Flutter \/ Dart.*? run_flutter_step .*?--version \|\| return \$\?\n/, '')
      assert_equal upstream.sub(source_filter, '<local-streaming-ansi-filter>'),
                   packaged.sub(packaged_filter, '<local-streaming-ansi-filter>'), resource
    end
  end

  # 仅用已安装的 Dart 解释器。Flutter 的 bin/dart 外壳可能触发 SDK 下载。
  def maintenance_dart
    path = ENV['DART_BIN'] || Open3.capture2('/usr/bin/which', 'dart').first.strip
    skip '请设置 DART_BIN 指向已安装的 Dart 可执行文件' unless File.executable?(path)
    binary = File.realpath(path)
    bin = File.dirname(binary)
    binary = File.join(bin, 'cache/dart-sdk/bin/dart') if File.file?(File.join(bin, 'flutter'))
    skip '当前 Flutter 缺少同源 Dart，测试不下载 SDK' unless File.executable?(binary)
    binary
  end

  # 发布链走真实分发器和 Dart 逻辑，所有缓存、命令和锁文件都限定在临时工程。
  def test_maintenance_direct_actions
    dart = maintenance_dart
    package = File.join(ROOT, '【MacOS】Flutter 工具')
    tools = File.join(package, 'Scripts/Tools')
    dispatch = JobsSourceLayout.file(File.join(tools, 'DispatchFlutterTools.zsh'))
    swift = File.read(File.join(package, 'JobsFlutterToolsShared/FlutterToolsRequest/FlutterToolsRequest.swift'))
    actions = %w[global clean ios android ohos web macos windows linux clean-get get upgrade repair pub gradle sdk]
    ids = actions.map { |name| "maint-#{name}" }.sort
    assert_equal ids, swift.scan(/case \w+ = "(maint-[a-z-]+)"/).flatten.sort
    assert_equal ids, File.read(dispatch).scan(/\bmaint-[a-z-]+/).uniq.sort

    Dir.mktmpdir('JobsMaintenance-') do |tmp|
      home = File.realpath(tmp)
      project = File.join(home, '工程 [A]')
      bin = File.join(project, '.fvm/flutter_sdk/bin')
      lock = File.join(project, 'pubspec.lock')
      trace = File.join(home, 'commands')
      fzf = File.join(home, 'fzf')
      env = { 'HOME' => home, 'TMPDIR' => home, 'PATH' => '/usr/bin:/bin', 'NO_COLOR' => '1',
              'TERM' => 'xterm-256color', 'LANG' => 'en_US.UTF-8',
              'PUB_CACHE' => "#{home}/pub", 'GRADLE_USER_HOME' => "#{home}/gradle",
              'JOBS_FZF_BIN' => fzf, 'FZF_DEFAULT_OPTS' => '--select-1', 'TRACE' => trace }
      FileUtils.mkdir_p(["#{project}/lib", "#{bin}/cache/dart-sdk/bin", env['PUB_CACHE']])
      File.write("#{project}/pubspec.yaml", "dependencies: {flutter: {sdk: flutter}}\n")
      File.write("#{project}/.fvmrc", '{"flutter":"fixture"}')
      File.symlink(dart, "#{bin}/cache/dart-sdk/bin/dart")
      File.write("#{bin}/flutter", <<~'SH')
        #!/bin/sh
        state=absent
        if [ -f pubspec.lock ]; then state=kept; fi
        printf '%s %s\n' "$state" "$*" >> "$TRACE"
      SH
      File.write(fzf, <<~'SH')
        #!/bin/sh
        [ -z "$FZF_DEFAULT_OPTS" ] || exit 10
        case "$*" in
          --version) echo 0.76.0 ;;
          *--filter=*) tail -1 | awk '{print; print}' ;;
          *--expect=*,space*) printf '\nspace\n'; cat ;;
          *) exit 11 ;;
        esac
      SH
      FileUtils.chmod(0o700, [fzf, "#{bin}/flutter"])
      File.write(lock, 'original')
      ids.each do |id|
        output, status = Open3.capture2e(env, dart, "#{tools}/FlutterProjectTools.dart", id, project,
                                        '--dry-run', unsetenv_others: true)
        assert status.success? && output.include?('计划：'), "#{id} #{output}"
      end
      refute File.exist?(trace)
      assert_equal 'original', File.read(lock)
      {
        'global' => [" \n", ['absent pub cache clean --force']],
        'get' => ["\n", ['kept pub get']],
        'repair' => ['', ['kept pub cache repair']],
        'clean' => ['', ['kept clean']],
        'clean-get' => ['', ['kept clean', 'kept pub get']],
        'upgrade' => ['', ['kept pub upgrade --major-versions']]
      }.each do |name, (answer, expected)|
        File.write(lock, 'original')
        File.write(trace, '')
        output = ''.b
        PTY.spawn(env, '/bin/zsh', '-f', dispatch, "maint-#{name}", project, unsetenv_others: true) do |reader, writer, pid|
          begin
            Timeout.timeout(10) do
              reader.winsize = [30, 120]
              writer.write("\n" + answer)
              loop { output << reader.readpartial(4096).b }
            end
          rescue EOFError, Errno::EIO
            assert Process.wait2(pid).last.success?, output
          rescue Timeout::Error
            Process.kill('TERM', -pid) rescue nil
            Process.wait(pid) rescue nil
            flunk "maint-#{name} 超时 #{output}"
          end
        end
        assert_equal expected, File.readlines(trace, chomp: true), output
      end
    end
  end

  def test_codegen_selects_project_with_multiple_font_families
    assert_project_with_fonts('【MacOS】Flutter 自动化生产代码/Scripts/GenerateFlutterCode.zsh',
                              '计划：dart run build_runner build')
  end

  def test_doctor_selects_project_with_multiple_font_families
    assert_project_with_fonts('【MacOS】Flutter 项目体检/Scripts/InspectFlutterProject.zsh',
                              '计划：flutter doctor -v')
  end

  def assert_project_with_fonts(resource, plan)
    scripts = [resource, AGGREGATED.fetch(resource)].map { |name| JobsSourceLayout.file(File.join(ROOT, name)) }
    scripts << File.join(SOURCE_REPO, 'SourceTree@MacOS', SOURCES.fetch(resource)) if File.directory?(SOURCE_REPO)
    Dir.mktmpdir do |directory|
      project = File.join(File.realpath(directory), 'Flutter 工程')
      bin = File.join(project, '.fvm/flutter_sdk/bin')
      FileUtils.mkdir_p(bin)
      %w[flutter dart].each do |tool|
        executable = File.join(bin, tool)
        File.write(executable, "#!/bin/sh\nexit 91\n")
        File.chmod(0o700, executable)
      end
      spec = File.join(project, 'pubspec.yaml')
      File.write(spec, <<~YAML)
        dependencies: {flutter: {sdk: flutter}}
        dev_dependencies: {build_runner: any}
        flutter:
          fonts:
            - family: First
              fonts:
                - asset: first.ttf
            - family: Second
              fonts:
                - asset: second.ttf
      YAML
      %w[JobsByPubs/local .codex/staged/pkg].each do |child|
        child = File.join(project, child)
        FileUtils.mkdir_p(child)
        File.write(File.join(child, 'pubspec.yaml'), "dependencies: {flutter: {sdk: flutter}}\n")
      end
      scripts.each do |script|
        output, status = Open3.capture2e('/bin/zsh', '-f', script, '--check', project)
        assert status.success?, "#{script}\n#{output}"
        assert_includes output.lines.map(&:chomp), "ℹ 工程目录：#{project}"
        assert_includes output, plan
      end
    end
  end
end
