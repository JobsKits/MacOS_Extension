# frozen_string_literal: true
# Created by Jobs on 2026年10月28日，星期三。
# 假Homebrew及隔离TTY覆盖依赖链，不联网、不安装、不改用户启动文件。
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
require 'digest'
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
require 'tmpdir'
require 'digest'

require_relative '../../../Tests/SourceLayoutHelper.rb/SourceLayoutHelper'

class SetupHomebrewTests < Minitest::Test
  SOURCE = File.expand_path('../Scripts/Tools/【MacOS】SetupHomebrew.zsh/【MacOS】SetupHomebrew.zsh', File.dirname(__dir__))

  def setup
    @root = File.realpath(Dir.mktmpdir('jobs-setup-brew-'))
    @prefix = File.join(@root, 'brew')
    FileUtils.mkdir_p(File.join(@prefix, 'bin'))
    @brew = File.join(@prefix, 'bin/brew')
    File.write(@brew, <<~'SH')
      #!/bin/zsh
      [[ "$HB_TEST_BAD" != 1 ]] || exit 42
      case "$1" in --prefix) print -r -- "$HB_TEST_PREFIX" ;; --version) print Homebrew-fixture ;; config) print fixture ;; *) exit 41 ;; esac
    SH
    FileUtils.chmod(0o755, @brew)
    @env = { 'HB_TEST_SOURCE' => SOURCE, 'HB_TEST_PREFIX' => @prefix, 'HB_TEST_BREW' => @brew,
             'HB_TEST_TRACE' => File.join(@root, 'trace'), 'HB_TEST_BAD' => nil,
             'HOME' => @root, 'JOBS_HOMEBREW_BIN' => @brew, 'PATH' => '/usr/bin:/bin' }
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  def prefix
    <<~'SH'
      source "$HB_TEST_SOURCE"
      jobs_brew_region() { print -r -- "${HB_TEST_REGION:-US}"; }
      jobs_brew_object() { return 0; }
      jobs_brew_sample() {
        case "$1" in
          https://mirrors.tuna.*) print 85000 ;;
          https://mirrors.ustc.*) print 70000 ;;
          *) print 99000 ;;
        esac
      }
      PE_RUN_DIR="$HOME"
      pe_log() { print -r -- "$*"; }
      pe_event() { print -r -- "$*" >> "$HB_TEST_TRACE"; }
    SH
  end

  def run_tty(body)
    text = +''
    result = nil
    PTY.spawn(@env, '/bin/zsh', '-c', prefix + body + '; code=$?; print "RESULT:$code"; exit "$code"') do |reader, _writer, pid|
      begin
        reader.each_line { |line| text << line }
      rescue Errno::EIO
        nil
      ensure
        Process.wait(pid)
        result = $CHILD_STATUS || $?
      end
    end
    [text, result]
  end

  def test_healthy_chain_reuses_brew_and_only_changes_current_path
    out, err, result = Open3.capture3(@env, '/bin/zsh', '-c', prefix + 'pe_prepare_homebrew && print -r -- "BREW:$PJ_BREW|$PJ_BREW_PREFIX"')
    assert result.success?, out + err
    assert_includes out, "BREW:#{@brew}|#{@prefix}"
    assert_includes File.read(@env['HB_TEST_TRACE']), 'succeeded'
    refute File.exist?(File.join(@root, '.zprofile'))
  end

  def test_missing_leaf_installs_once_then_verifies
    out, result = run_tty(<<~'SH')
      hb_setup_find() { return 1; }
      hb_setup_prerequisites() { return 0; }
      hb_setup_choose_mode() { HB_SETUP_MODE=user; }
      hb_setup_install_user() { print install >> "$HB_TEST_TRACE"; HB_SETUP_BREW="$HB_TEST_BREW"; }
      pe_prepare_homebrew
    SH
    assert result.success?, out
    assert_equal 1, File.read(@env['HB_TEST_TRACE']).lines.count { |line| line.strip == 'install' }
    assert_includes out, 'RESULT:0'
  end

  def test_missing_clt_stops_all_lower_layers
    out, result = run_tty(<<~'SH')
      hb_setup_find() { return 1; }
      hb_setup_prerequisites() { return 3; }
      hb_setup_choose_mode() { print unexpected-choice >> "$HB_TEST_TRACE"; }
      hb_setup_install_user() { print unexpected-install >> "$HB_TEST_TRACE"; }
      pe_prepare_homebrew
    SH
    assert_equal 3, result.exitstatus, out
    refute_includes File.read(@env['HB_TEST_TRACE']), 'unexpected'
  end

  def test_install_failure_does_not_switch_routes_or_activate
    out, result = run_tty(<<~'SH')
      hb_setup_find() { return 1; }
      hb_setup_prerequisites() { return 0; }
      hb_setup_choose_mode() { HB_SETUP_MODE=system; }
      hb_setup_install_system() { return 41; }
      hb_setup_install_user() { print unexpected-fallback >> "$HB_TEST_TRACE"; }
      hb_setup_activate() { print unexpected-activate >> "$HB_TEST_TRACE"; }
      pe_prepare_homebrew
    SH
    assert_equal 41, result.exitstatus, out
    refute_includes File.read(@env['HB_TEST_TRACE']), 'unexpected'
  end

  def test_post_install_failed_health_check_is_not_success
    out, result = run_tty(<<~'SH')
      hb_setup_find() { return 1; }
      hb_setup_prerequisites() { return 0; }
      hb_setup_choose_mode() { HB_SETUP_MODE=user; }
      hb_setup_install_user() { HB_SETUP_BREW="$HB_TEST_BREW"; export HB_TEST_BAD=1; }
      pe_prepare_homebrew
    SH
    refute result.success?, out
    refute_includes File.read(@env['HB_TEST_TRACE']), 'succeeded'
  end


  def test_fetch_fallback_preserves_private_routes_and_installs_once
    File.write(@brew, <<~'SH')
      #!/bin/zsh
      [[ "$1" != --prefix ]] || { print -r -- "$HB_TEST_PREFIX"; exit 0; }
      print -r -- "${HOMEBREW_API_DOMAIN-unset}|${HOMEBREW_BOTTLE_DOMAIN-unset}|$*" >> "$HB_TEST_TRACE"
      [[ "$1" == fetch ]] || exit 0
      [[ -n "$HB_TEST_STOP" ]] && { print -u2 'download failed'; exit "$HB_TEST_STOP"; }
      [[ "$HB_TEST_CORRUPT" == 1 ]] && { print -u2 'SHA256 checksum mismatch'; exit 1; }
      [[ "$HOMEBREW_API_DOMAIN" == *ustc* ]] || { print -u2 'Error: Failed to download resource'; exit 1; }
    SH
    command = prefix + 'unset JOBS_DOWNLOAD_REGION; hb_package_install "$HB_TEST_BREW" "$HB_TEST_KIND" "$HB_TEST_PACKAGE"'
    run = lambda do |extra, kind = '--formula', pkg = 'cocoapods'|
      FileUtils.rm_f(@env['HB_TEST_TRACE'])
      env = @env.merge('HOMEBREW_API_DOMAIN' => nil, 'HOMEBREW_BOTTLE_DOMAIN' => nil,
                       'HB_TEST_KIND' => kind, 'HB_TEST_PACKAGE' => pkg).merge(extra)
      _, _, status = Open3.capture3(env, '/bin/zsh', '-c', command)
      [status.exitstatus, File.readlines(@env['HB_TEST_TRACE'], chomp: true)]
    end
    %w[US HK unknown].each do |region|
      code, calls = run.call({'HB_TEST_REGION' => region})
      assert_equal 1, code
      assert_equal ['unset|unset|fetch --deps --formula cocoapods'], calls
    end
    code, calls = run.call({'HB_TEST_REGION' => 'CN'})
    assert_equal 0, code
    assert_match(%r{\Aunset\|unset\|fetch --deps --formula cocoapods}, calls.first)
    assert_includes calls[1], 'tuna.tsinghua.edu.cn/homebrew-bottles/api'
    assert_includes calls[2], 'ustc.edu.cn/homebrew-bottles/api'
    assert_equal 1, calls.grep(/install --formula/).size
    code, calls = run.call({'HB_TEST_STOP' => '130'})
    assert_equal 130, code
    assert_equal 1, calls.size
    code, calls = run.call({'HB_TEST_CORRUPT' => '1'})
    assert_equal 1, code
    assert_equal 1, calls.size
    code, calls = run.call({'HOMEBREW_API_DOMAIN' => ''}, '--cask', 'google-chrome')
    assert_equal 1, code
    assert_equal ['|unset|fetch --cask google-chrome'], calls
    code, calls = run.call({}, '--formula', 'private/tap/tool')
    assert_equal 1, code
    assert_equal 1, calls.size
    [ [@root, '.homebrew', {}],
      [File.join(@root, 'brew-xdg'), 'homebrew', { 'HOMEBREW_XDG_CONFIG_HOME' => File.join(@root, 'brew-xdg') }],
      [File.join(@root, 'xdg'), 'homebrew', { 'XDG_CONFIG_HOME' => File.join(@root, 'xdg') }] ].each do |base, folder, env|
      file = File.join(base, folder, 'brew.env')
      FileUtils.mkdir_p(File.dirname(file))
      File.write(file, "HOMEBREW_BOTTLE_DOMAIN=\n")
      code, calls = run.call(env)
      assert_equal 1, code
      assert_equal 1, calls.size
      File.unlink(file)
    end
    config = File.join(@prefix, 'etc/homebrew/brew.env')
    FileUtils.mkdir_p(File.dirname(config))
    File.write(config, "HOMEBREW_API_DOMAIN=https://example.invalid/api\n")
    code, calls = run.call({})
    assert_equal 1, code
    assert_equal 1, calls.size
  end

  def test_system_flutter_cask_uses_the_matching_archive_and_preserves_explicit_routes
    adapter_name = '【MacOS】FlutterSDK命令适配.sh'
    module_name = '【MacOS】FlutterSDK网络选路.zsh'
    adapter = File.join(@root, adapter_name, adapter_name)
    worker = File.join(@root, module_name, module_name)
    FileUtils.mkdir_p([File.dirname(adapter), File.dirname(worker)])
    FileUtils.cp(File.join(File.dirname(File.dirname(SOURCE)), adapter_name, adapter_name), adapter)
    File.write(worker, <<~'SH')
      jfs_route_note() { print -r -- "$2" >&2; }
      jfs_route_region() { JFS_REGION="${JOBS_DOWNLOAD_REGION:-unknown}"; }
      jfs_fvm_timed() { "$@"; }
      jfs_route_stop_tree() { kill "$1" 2>/dev/null || true; }
      jobs_flutter_sdk_retry() {
        shift 4
        export JOBS_FLUTTER_ROUTE_OBJECT_PATH="$TEST_OBJECT"
        export JOBS_FLUTTER_ROUTE_EXPECTED_SHA256="${TEST_RELEASE_SHA:-$TEST_SHA}"
        export FLUTTER_STORAGE_BASE_URL=https://mirror.sjtu.edu.cn
        "$@"
      }
      if [[ "$ZSH_EVAL_CONTEXT" == toplevel ]]; then
        print -r -- "native route: $1" >> "$HB_TEST_TRACE"
      fi
    SH
    File.write(@brew, <<~'SH')
      #!/bin/zsh
      case "$1" in
        --prefix) print -r -- "$HB_TEST_PREFIX" ;;
        info)
          print -r -- "metadata ${HOMEBREW_API_DOMAIN-unset}" >> "$HB_TEST_TRACE"
          [[ -z "$TEST_CANCEL" ]] || exit 130
          [[ "$TEST_OFFLINE" != 1 || -n "$HOMEBREW_API_DOMAIN" ]] || { print -u2 'connection timed out'; exit 1; }
          printf '{"casks":[{"token":"flutter","tap":"homebrew/cask","version":"3.50.3","url":"https://storage.googleapis.com/%s","sha256":"%s"}]}\n' "$TEST_OBJECT" "$TEST_SHA" ;;
        --cache)
          if (( $#==1 )); then print "$HOME/cache"; else print "$HOME/cache/downloads/key--${TEST_OBJECT:t}"; fi ;;
        install)
          print -r -- "install ${HOMEBREW_API_DOMAIN-unset}" >> "$HB_TEST_TRACE"
          [[ -f "$HOME/cache/downloads/key--${TEST_OBJECT:t}" ]] ;;
        *) exit 42 ;;
      esac
    SH
    curl = File.join(@root, 'curl')
    File.write(curl, <<~'SH')
      #!/bin/zsh
      print -r -- "fetch ${@[-1]}" >> "$HB_TEST_TRACE"
      while (( $# )); do
        if [[ "$1" == --output ]]; then cp "$HOME/payload" "$2" || exit 1; fi
        shift
      done
    SH
    FileUtils.chmod(0o755, curl)
    File.binwrite(File.join(@root, 'payload'), 'cask-fixture')
    target_arch = `/usr/sbin/sysctl -n hw.optional.arm64 2>/dev/null`.strip == '1' ? 'arm64_' : ''
    env = @env.merge('TEST_SHA' => Digest::SHA256.hexdigest('cask-fixture'),
                     'TEST_OBJECT' => "flutter_infra_release/releases/stable/macos/flutter_macos_#{target_arch}3.50.3-stable.zip",
                     'JOBS_FLUTTER_ROUTE_CURL' => curl, 'JOBS_FLUTTER_ROUTE_LOG' => File.join(@root, 'sdk.log'))
    run = lambda do |changes|
      File.write(@env['HB_TEST_TRACE'], '')
      _, error, status = Open3.capture3(env.merge(changes), '/bin/sh', adapter, '--brew-cask', @brew, 'install', unsetenv_others: true)
      [status.exitstatus, File.readlines(@env['HB_TEST_TRACE'], chomp: true), error]
    end
    %w[US unknown].each do |region|
      code, calls, = run.call('TEST_OFFLINE' => '1', 'JOBS_DOWNLOAD_REGION' => region, 'JOBS_SDK_BREW_ROUTE_OPERATION' => '--once')
      refute_equal 0, code
      assert_equal ['metadata unset'], calls
    end
    code, calls, err = run.call('TEST_OFFLINE' => '1', 'JOBS_DOWNLOAD_REGION' => 'CN')
    assert_equal 0, code, err
    assert_equal ['metadata https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles/api',
                  "fetch https://mirror.sjtu.edu.cn/#{env['TEST_OBJECT']}",
                  'install https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles/api'], calls
    code, calls, err = run.call({})
    assert_equal 0, code, err
    assert_equal ['metadata unset', 'install unset'], calls
    archive = Dir.glob(File.join(@root, 'cache/downloads/key--*')).fetch(0)
    File.unlink(archive)
    code, calls, err = run.call('TEST_RELEASE_SHA' => '0' * 64)
    assert_equal 2, code, err
    assert_equal ['metadata unset'], calls
    refute File.exist?(archive)
    code, calls, err = run.call('HOMEBREW_API_DOMAIN' => '')
    assert_equal 0, code, err
    assert_equal ['metadata ', 'native route: --run'], calls
    ['', 'xdg'].each do |scope|
      base = scope.empty? ? File.join(@root, '.homebrew') : File.join(@root, scope, 'homebrew')
      FileUtils.mkdir_p(base)
      config = File.join(base, 'brew.env')
      File.write(config, "HOMEBREW_CURLRC=\n")
      code, calls, err = run.call('HOMEBREW_XDG_CONFIG_HOME' => scope.empty? ? nil : File.dirname(base))
      assert_equal 0, code, err
      assert_equal ['metadata unset', 'native route: --run'], calls
      File.unlink(config)
    end
    code, calls, err = run.call('TEST_CANCEL' => '1')
    assert_equal 130, code, err
    assert_equal ['metadata unset'], calls
  end

  def test_system_installer_uses_verified_git_transfer_once_and_keeps_official_origin
    repo = File.join(@root, 'upstream')
    stage = File.join(@root, 'system-setup')
    FileUtils.mkdir_p(stage)
    _, err, status = Open3.capture3('git', 'init', '-q', '-b', 'main', repo)
    assert status.success?, err
    File.write(File.join(repo, 'README'), "fixture\n")
    assert system('git', '-C', repo, 'add', 'README')
    assert system('git', '-C', repo, '-c', 'user.name=Test', '-c', 'user.email=test@invalid', 'commit', '-qm', 'fixture')
    installer = File.join(stage, 'install.sh')
    File.write(installer, <<~'SH')
      #!/bin/bash
      set -eu
      git clone -q https://github.com/Homebrew/brew "$HB_TEST_PREFIX/consumer"
      git -C "$HB_TEST_PREFIX/consumer" config --get remote.origin.url
    SH
    fixture = <<~'SH'
      PE_RUN_DIR="$1"
      pe_run_logged() { "$@"; }
      hb_network_git() {
        local -a args=()
        local arg
        for arg in "$@"; do
          case "$arg" in
            https://github.com/Homebrew/brew)
              if [[ "$HB_TEST_FAIL" == 1 && " $* " == *" fetch "* ]]; then return 56; fi
              arg="$HB_TEST_UPSTREAM" ;;
            https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/brew.git|https://mirrors.ustc.edu.cn/brew.git) arg="$HB_TEST_UPSTREAM" ;;
          esac
          args+=("$arg")
        done
        /usr/bin/git "${args[@]}"
      }
      hb_setup_run_installer "$1/install.sh" "$HB_TEST_PREFIX"
    SH
    env = @env.merge('HB_TEST_UPSTREAM' => repo, 'GIT_CONFIG_GLOBAL' => File::NULL, 'GIT_CONFIG_NOSYSTEM' => '1',
                     'GIT_CONFIG_COUNT' => nil, 'GIT_CONFIG_PARAMETERS' => nil, 'GIT_ALLOW_PROTOCOL' => 'file')
    env['JOBS_DOWNLOAD_REGION'] = 'US'
    failed = File.join(@root, 'failed-setup')
    FileUtils.mkdir_p(failed)
    out, err, status = Open3.capture3(env.merge('HB_TEST_FAIL' => '1'), '/bin/zsh', '-c', prefix + fixture, 'fixture', failed)
    refute status.success?
    refute_includes out + err, 'mirrors.'
    env['JOBS_DOWNLOAD_REGION'] = 'CN'
    out, err, status = Open3.capture3(env, '/bin/zsh', '-c', prefix + fixture, 'fixture', stage)
    assert status.success?, out + err
    assert_includes out, 'mirrors.tuna.tsinghua.edu.cn'
    assert_includes out, 'https://github.com/Homebrew/brew'
    origin = IO.popen(['git', '-C', File.join(@prefix, 'consumer'), 'config', '--get', 'remote.origin.url'], &:read).strip
    assert_equal 'https://github.com/Homebrew/brew', origin
    assert_equal 1, Dir.glob(File.join(stage, 'homebrew-git.*')).size
    refute File.exist?(File.join(@root, '.gitconfig'))
  end

  def test_source_only_does_not_execute_or_write
    _, err, result = Open3.capture3(@env, '/bin/zsh', '-c', 'source "$HB_TEST_SOURCE"')
    assert result.success?, err
    refute File.exist?(@env['HB_TEST_TRACE'])
    refute File.exist?(File.join(@root, '.zprofile'))
  end
end
