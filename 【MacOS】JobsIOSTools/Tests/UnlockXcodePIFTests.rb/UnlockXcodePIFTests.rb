# frozen_string_literal: true
# 验证真实终端输入和进程筛选。信号、等待与进程表使用隔离替身。
require 'fileutils'
require 'minitest/autorun'
require 'open3'
require 'pty'
require 'timeout'
require 'tmpdir'

class UnlockXcodePIFTests < Minitest::Test
  SCRIPT = File.expand_path('../../Scripts/Tools/【MacOS】UnlockXcodePIF.zsh/【MacOS】UnlockXcodePIF.zsh', __dir__)
  PROMPT = '直接按回车确认；输入任意字符后回车取消。'

  def setup
    @temp = File.realpath(Dir.mktmpdir('JobsPIF-'))
    @project = File.join(@temp, '中文 工程')
    FileUtils.mkdir_p(File.join(@project, 'Test.xcodeproj'))
    @xcode = File.join(@temp, 'Xcode 版本.app')
    @developer = File.join(@xcode, 'Contents/Developer')
    @gui = File.join(@xcode, 'Contents/MacOS/Xcode')
    @modern = File.join(@xcode, 'Contents/SharedFrameworks/SwiftBuild.framework/PlugIns/SWBBuildService.bundle/Contents/MacOS/SWBBuildService')
    @legacy = File.join(@xcode, 'Contents/SharedFrameworks/XCBuild.framework/XPCServices/XCBBuildService.xpc/Contents/MacOS/XCBBuildService')
    [@gui, @modern, @legacy].each do |executable|
      FileUtils.mkdir_p(File.dirname(executable))
      File.write(executable, "fixture\n")
      File.chmod(0o700, executable)
    end
    FileUtils.mkdir_p(@developer)
    File.write(File.join(@xcode, 'Contents/Info.plist'), <<~PLIST)
      <?xml version="1.0" encoding="UTF-8"?>
      <plist version="1.0"><dict><key>CFBundleIdentifier</key><string>com.apple.dt.Xcode</string></dict></plist>
    PLIST
    @driver = File.join(@temp, 'fixture.zsh')
    script = File.read(SCRIPT)
    raise 'Missing script entry point' unless script.sub!(/^main "\$@"\s*\z/, '')

    File.write(@driver, script + "\n" + <<~'ZSH')
      pif_process_snapshot() {
        local count=0
        [[ ! -f "$TMPDIR/count" ]] || count="$(<"$TMPDIR/count")"
        (( count += 1 ))
        print -r -- "$count" > "$TMPDIR/count"
        if [[ -f "$TMPDIR/snapshot-$count" ]]; then
          /bin/cat -- "$TMPDIR/snapshot-$count"
        else
          /bin/cat -- "$TMPDIR/snapshot-last"
        fi
      }
      pif_terminate() {
        print -r -- "$1" >> "$TMPDIR/signals"
        if [[ -f "$TMPDIR/deny" ]]; then
          print -u2 -r -- 'fixture: operation denied'
          return 1
        fi
      }
      pif_wait_tick() { return 0; }
      main "$@"
    ZSH
    @env = { 'DEVELOPER_DIR' => @developer, 'TMPDIR' => @temp, 'TERM' => 'xterm-256color', 'NO_COLOR' => '' }
  end

  def teardown
    FileUtils.remove_entry_secure(@temp) if @temp
  end

  def row(pid, parent, image, uid: Process.euid, time: '11:00:12', state: 'S')
    "  #{pid} #{parent} #{uid} #{uid} Thu Dec 3 #{time} 2026 #{state} #{image}"
  end

  def unrelated
    [row(8, 1, '/bin/zsh'), row(901, 1, '/usr/bin/xcodebuild'), row(902, 901, @modern),
     row(903, 900, @modern, uid: Process.euid + 1), row(904, 900, '/tmp/fake/SWBBuildService')]
  end

  def gui_with_service(service: @modern, pid: 950, **options)
    [row(900, 1, @gui), row(pid, 900, service, **options)]
  end

  def snapshot(name, rows)
    File.write(File.join(@temp, "snapshot-#{name}"), rows.join("\n") + "\n")
  end

  def signals
    signal_file = File.join(@temp, 'signals')
    File.exist?(signal_file) ? File.readlines(signal_file, chomp: true) : []
  end

  def run_noninteractive
    out, err, status = Open3.capture3(@env, '/bin/zsh', '-f', @driver, @project, stdin_data: "\n")
    [out + err, status.exitstatus]
  end

  def run_interactive(answer)
    transcript = ''.b
    exit_status = nil
    PTY.spawn(@env, '/bin/zsh', '-f', @driver, @project) do |reader, writer, pid|
      begin
        Timeout.timeout(8) do
          loop do
            transcript << reader.readpartial(4096)
            if answer && transcript.include?(PROMPT.b)
              writer.write(answer)
              writer.flush
              answer = nil
            end
          end
        end
      rescue EOFError, Errno::EIO
        # 已退出。
      rescue Timeout::Error
        Process.kill('TERM', pid)
        flunk "没有结束：#{transcript}"
      ensure
        _, process_status = Process.wait2(pid)
        exit_status = process_status.exitstatus || 128 + process_status.termsig
      end
    end
    [transcript.force_encoding(Encoding::UTF_8), exit_status]
  end

  def test_exact_gui_service_only_and_old_process_exit_after_replacement
    snapshot(1, unrelated + gui_with_service)
    snapshot(2, unrelated + gui_with_service)
    snapshot('last', unrelated + gui_with_service(pid: 951))
    out, status = run_interactive("\n")
    assert_equal 0, status, out
    assert_equal ['950'], signals
    assert_includes out, 'GUI Xcode PID：900'
    assert_includes out, '构建服务 PID：950'
    assert_includes out, '原构建服务已退出'
    log = Dir.glob(File.join(@temp, 'JobsXcodePIF.*')).fetch(0)
    assert_equal 0o600, File.stat(log).mode & 0o777
    assert_includes File.read(log), '向 PID 950 发送 SIGTERM'
  end

  def test_legacy_service_uses_exact_bundle_path
    snapshot(1, unrelated + gui_with_service(service: @legacy))
    snapshot(2, unrelated + gui_with_service(service: @legacy))
    snapshot('last', unrelated)
    @env['DEVELOPER_DIR'] = @xcode
    out, status = run_interactive("\n")
    assert_equal 0, status, out
    assert_equal ['950'], signals
    assert_includes out, 'XCBBuildService'
  end

  def test_no_cli_foreign_or_same_name_non_bundle_candidate_can_receive_a_signal
    snapshot('last', unrelated + [row(900, 1, @gui)])
    out, status = run_interactive(nil)
    assert_equal 1, status, out
    assert_includes out, '未找到该 Xcode 的 GUI 构建服务'
    refute_includes out, PROMPT
    assert_empty signals
  end

  def test_ambiguity_or_existing_child_blocks_before_prompt
    [[row(951, 900, @legacy)], [row(951, 950, '/usr/bin/clang')]].each do |extra|
      snapshot('last', unrelated + gui_with_service + extra)
      out, status = run_interactive(nil)
      assert_equal 1, status, out
      assert_match(/多个可匹配|仍有子进程/, out)
      refute_includes out, PROMPT
      assert_empty signals
    end
  end

  def test_unconfirmed_or_noninteractive_runs_never_send_a_signal
    snapshot('last', unrelated + gui_with_service)
    ["YES\n", "任意字符\n", " \n", "\t\n", "\\\n", "\u0004"].each do |answer|
      out, status = run_interactive(answer)
      assert_equal 130, status, out
      assert_includes out, '已取消，未发送信号'
    end
    out, status = run_interactive("\u0003")
    assert_equal 130, status, out
    assert_includes out, PROMPT
    out, status = run_noninteractive
    assert_equal 130, status, out
    assert_empty signals
    assert_empty Dir.glob(File.join(@temp, 'JobsXcodePIF.*'))
  end

  def test_changes_to_service_pid_start_parent_or_children_after_prompt_block_the_signal
    initial = unrelated + gui_with_service
    [unrelated + gui_with_service(pid: 951),
     unrelated + gui_with_service(time: '11:00:13'),
     unrelated + gui_with_service.drop(1) + [row(900, 1, @gui, time: '11:00:13')],
     unrelated + [row(899, 1, @gui), row(950, 899, @modern)],
     initial + [row(951, 950, '/usr/bin/clang')]].each do |changed|
      FileUtils.rm_f(File.join(@temp, 'count'))
      snapshot(1, initial)
      snapshot(2, changed)
      out, status = run_interactive("\n")
      assert_equal 1, status, out
      assert_includes out, '确认后候选、父进程或子任务已变化'
      assert_empty signals
    end
  end

  def test_sigterm_failure_and_timeout_do_not_escalate
    snapshot('last', unrelated + gui_with_service)
    deny = File.join(@temp, 'deny')
    File.write(deny, '')
    out, status = run_interactive("\n")
    assert_equal 1, status, out
    assert_includes out, 'fixture: operation denied'
    assert_equal ['950'], signals
    File.delete(deny)
    out, status = run_interactive("\n")
    assert_equal 1, status, out
    assert_includes out, '原进程仍在运行'
    assert_equal %w[950 950], signals
  end
end
