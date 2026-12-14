# frozen_string_literal: true
# Jobs：真实 WKWebView + PTY + fzf，全部业务均为临时脚本，不安装或下载 SDK。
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
require 'json'

require_relative '../../../Tests/SourceLayoutHelper.rb/SourceLayoutHelper'

class SetupWindowTests < Minitest::Test
  ROOT = File.expand_path('..', File.dirname(__dir__))
  def test_real_embedded_terminal_fzf_input_resize_events_and_complete_private_log
    source = File.read(JobsSourceLayout.file(File.join(ROOT, 'Scripts/Tools/SetupProjectWindow.swift'))).split('if CommandLine.arguments.count == 5').first
    fzf = ['/opt/homebrew/bin/fzf', '/usr/local/bin/fzf'].find { |path| File.executable?(path) }
    refute_nil fzf, 'native fzf is required for the embedded terminal interaction test'
    Dir.mktmpdir('jobs-setup-window-test-') do |directory|
      directory = File.realpath(directory)
      tools = File.join(directory, 'Tools')
      FileUtils.mkdir_p(tools)
      FileUtils.mkdir_p(File.join(directory, 'android'))
      FileUtils.cp_r(JobsSourceLayout.file(File.join(ROOT, 'Scripts/Tools/SetupGUIAssets')), tools)
      JobsSourceLayout.copy(JobsSourceLayout.file(File.join(ROOT, 'Scripts/Tools/SetupVersion.json')), tools)
      File.write(File.join(tools, 'SetupFlutterProject.zsh'), <<~ZSH)
        #!/bin/zsh
        [[ -t 0 && -t 1 && "$JOBS_SETUP_TARGETS" == "android,ohos" ]] || exit 91
        print -r -- '{"id":"targets.android","title":"Android","state":"running"}' >> "$JOBS_FLUTTER_SETUP_EVENTS"
        print -r -- '{"id":"targets.android","title":"Android","state":"failed"}' >> "$JOBS_FLUTTER_SETUP_EVENTS"
        print -r -- '{"id":"targets.ohos","title":"HarmonyOS","state":"running"}' >> "$JOBS_FLUTTER_SETUP_EVENTS"
        print -r -- '{"id":"flutter","title":"Flutter SDK","state":"running","message":"请选择","version":"Flutter 3.47.8 · Dart 3.13.7"}' >> "$JOBS_FLUTTER_SETUP_EVENTS"
        print -r -- '{"id":"platforms.android.sdk","parent":"platforms.android","title":"Android SDK","state":"attention","message":"fixture","version":"API 36 · Build-tools 36.0.0"}' >> "$JOBS_FLUTTER_SETUP_EVENTS"
        print -r -- '{"id":"setup.input","title":"","state":"waiting"}' >> "$JOBS_FLUTTER_SETUP_EVENTS"
        print -r -- FZF_READY
        selected="$(print -l first second | #{fzf} --height=8 --layout=reverse --no-sort --prompt='SDK > ')" || exit 92
        print -r -- '{"id":"setup.input","title":"","state":"running"}' >> "$JOBS_FLUTTER_SETUP_EVENTS"
        /bin/sleep 1.1
        print -r -- "SELECTION:$selected"
        print -r -- INPUT_READY
        IFS= read -r answer || exit 93
        print -r -- "LITERAL:$answer"
        stty size
        print -r -- '{"id":"flutter","title":"Flutter SDK","state":"succeeded"}' >> "$JOBS_FLUTTER_SETUP_EVENTS"
        print -r -- '{"id":"targets.ohos","title":"HarmonyOS","state":"succeeded"}' >> "$JOBS_FLUTTER_SETUP_EVENTS"
        print -r -- 'RAW_COMPLETE_最后一行'
      ZSH
      harness = <<~'SWIFT'
        extension SetupProjectWindow {
            func waitForTerminal() {
                let deadline = Date().addingTimeInterval(10)
                while !terminalReady && Date() < deadline {
                    _ = RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.05))
                }
                precondition(terminalReady && child == 0)
            }

            func verifyTerminalCopy() {
                guard let terminal = web as? SetupTerminalView,
                      window.makeFirstResponder(terminal) else {
                    fatalError("Cannot focus terminal")
                }
                let pasteboard = NSPasteboard.withUniqueName()
                let previous = terminal.selectionPasteboard
                terminal.selectionPasteboard = pasteboard
                defer {
                    terminal.selectionPasteboard = previous
                    pasteboard.releaseGlobally()
                }
                func command(
                    _ key: String,
                    _ code: UInt16
                ) {
                    let event = NSEvent.keyEvent(with: .keyDown,
                                                location: .zero,
                                                modifierFlags: .command,
                                                timestamp: ProcessInfo.processInfo.systemUptime,
                                                windowNumber: window.windowNumber,
                                                context: nil,
                                                characters: key,
                                                charactersIgnoringModifiers: key,
                                                isARepeat: false,
                                                keyCode: code)!
                    precondition(window.performKeyEquivalent(with: event))
                }
                func wait(_ condition: () -> Bool) {
                    let deadline = Date().addingTimeInterval(4)
                    while !condition(), Date() < deadline {
                        RunLoop.current.run(until: Date().addingTimeInterval(0.02))
                    }
                    precondition(condition(), "Terminal copy timed out")
                }
                var ready = false
                terminal.callAsyncJavaScript("await new Promise(done => term.write('COPY_中文\\r\\nNEXT', done));",
                                            arguments: [:],
                                            in: nil,
                                            in: .page) { result in
                    if case .failure(let error) = result {
                        fatalError("xterm fixture failed: \(error)")
                    }
                    ready = true
                }
                wait { ready }
                pasteboard.clearContents()
                pasteboard.setString("keep", forType: .string)
                let count = pasteboard.changeCount
                command("c", 8)
                var selected = false
                terminal.evaluateJavaScript("term.select(0, 0, 9)") { _, _ in
                    selected = true
                }
                wait { selected }
                precondition(pasteboard.changeCount == count, "Empty selection replaced clipboard")
                command("c", 8)
                wait { pasteboard.string(forType: .string) == "COPY_中文" }
                command("a", 0)
                command("c", 8)
                wait { pasteboard.string(forType: .string)?.hasPrefix("COPY_中文\nNEXT") == true }
                terminal.evaluateJavaScript("term.reset()")
                print("PASS: terminal Command+C, Command+A and empty selection on a private pasteboard")
            }

            func verifyStationAlignment() {
                let clip = milestoneScroll.contentView
                let track = clip.convert(phaseRoute.bounds, from: phaseRoute)
                guard track.height >= 19, track.minY >= clip.bounds.minY - 1, track.maxY <= clip.bounds.maxY + 1 else {
                    fatalError("Stage track clipped: \(track) in \(clip.bounds), flipped: \(clip.isFlipped)")
                }
                for index in route.stops.indices {
                    let center = NSPoint(x: route.stationCenterX(at: index), y: route.stationCenterY)
                    let title = route.stationTitleRect(at: index)
                    guard abs(title.midX - center.x) <= 1,
                          route.convert(title, to: nil).minY > route.convert(center, to: nil).y else {
                        fatalError("Platform name must be centered above its station")
                    }
                }
                for (index, phase) in phases.enumerated() {
                    let id = phase.0
                    let center = phaseRoute.stationCenterX(at: index)
                    guard let column = columns[id],
                          abs(phaseRoute.convert(column.bounds, from: column).midX - center) <= 1 else {
                        fatalError("Column center differs from station \(id) at width \(window.frame.width)")
                    }
                    let children = id == "platforms" ? ["platforms.ohos", "platforms.ohos.hdc"] : []
                    for nodeID in [id] + children {
                        let centerInWindow = phaseRoute.convert(NSPoint(x: center, y: phaseRoute.stationCenterY), to: nil)
                        let isStage = nodeID == id
                        guard let status = statusLabels[nodeID], status.maximumNumberOfLines == 1,
                              let row = status.superview as? NSStackView, row.arrangedSubviews.filter({ !$0.isHidden }).count == 1,
                              row.frame.height <= 26 else { fatalError("Substep must use a single visible line at \(nodeID)") }
                        let fields = isStage ? [phaseTitles[nodeID], status] : [status]
                        for (fieldIndex, field) in fields.enumerated() {
                            guard let field, !field.isHidden, field.alignment == .center,
                                  field.stringValue == field.stringValue.trimmingCharacters(in: .whitespaces),
                                  abs(phaseRoute.convert(field.bounds, from: field).midX - center) <= 1 else {
                                fatalError("Label is off-axis at \(nodeID), window width \(window.frame.width)")
                            }
                            let boundsInWindow = field.convert(field.bounds, to: nil)
                            if isStage && fieldIndex == 0 {
                                guard boundsInWindow.minY > centerInWindow.y else { fatalError("Stage title underneath route: \(nodeID)") }
                            } else {
                                guard boundsInWindow.maxY < centerInWindow.y else { fatalError("Stage details above route: \(nodeID)") }
                            }
                        }
                    }
                }
            }


            func verifyPlatformFlow() {
                let view = SetupRoute(frame: NSRect(x: 0, y: 0, width: 900, height: 70))
                view.stops = [("Android", "succeeded"), ("iOS", "succeeded"), ("Web", "running")]
                view.pulseTime = 0.7
                precondition(view.platformFlow == nil)
                view.showsPlatformFlow = true
                guard let early = view.platformFlow else { fatalError("Missing platform flow") }
                view.pulseTime = 1.4
                guard let later = view.platformFlow, later.segments == 0..<2,
                      early.band.midX < later.band.midX,
                      later.band.midY == view.stationCenterY else { fatalError("Expected a rightward wave") }
                view.stops[0].state = "failed"
                precondition(view.platformFlow?.segments == 1..<2)
                view.stops[1].state = "attention"
                precondition(view.platformFlow == nil)
                view.stops[1].state = "succeeded"
                view.pulseTime = nil
                precondition(view.platformFlow == nil)
                view.pulseTime = 1.4
                for state in ["succeeded", "failed", "attention", "pending"] {
                    view.stops[2].state = state
                    precondition(view.platformFlow == nil)
                }
                view.stops = [("Android", "running")]
                precondition(view.platformFlow == nil)
                print("PASS: directional platform flow stops at the active station")
            }

            func verifyRunningIndicators() {
                let time: TimeInterval = 0.25
                let rings = SetupPulse.rings(at: time, innerRadius: 3, outerRadius: 12)
                let later = SetupPulse.rings(at: time + 0.04, innerRadius: 3, outerRadius: 12)
                guard rings.count == 3, later.count == 3, rings[0].radius != later[0].radius else {
                    fatalError("Pulse rings do not expand over time")
                }
                for (inner, outer) in zip(rings, rings.dropFirst()) {
                    guard inner.radius < outer.radius, inner.width > outer.width, inner.alpha > outer.alpha else {
                        fatalError("Outer rings must expand, thin, and fade")
                    }
                }
                let probe = "flutter.pulse-test"
                reduceMotionEnabled = { false }
                update(SetupEvent(id: probe, parent: "flutter", title: "SDK", state: "running", message: nil))
                let deadline = Date().addingTimeInterval(1.5)
                let label = statusLabels[probe] as? SetupPulseStatus
                while Date() < deadline && (label?.pulseTime == nil || route.pulseTime == nil || phaseRoute.pulseTime == nil) {
                    _ = RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.05))
                }
                guard label?.pulseTime != nil, route.pulseTime != nil, phaseRoute.pulseTime != nil else {
                    fatalError("Active platform, stage, and substep indicators must animate")
                }
                reduceMotionEnabled = { true }
                refreshRunningAnimation()
                guard animationTimer == nil, route.pulseTime == nil, phaseRoute.pulseTime == nil, label?.pulseTime == nil else {
                    fatalError("Reduce Motion must stop all pulse indicators")
                }
                reduceMotionEnabled = { false }
                update(SetupEvent(id: probe, parent: "flutter", title: "SDK", state: "succeeded", message: nil))
                guard label?.pulseTime == nil else { fatalError("A completed substep still pulses") }
            }

            func verifyAttentionGuidance() {
                let probe = "platforms.android.test-issue"
                let message = "The installed SDK cannot locate its compiler."
                update(SetupEvent(id: probe, parent: "platforms.android", title: "Android SDK", state: "attention", message: message))
                window.contentView!.layoutSubtreeIfNeeded()
                guard let button = attentionButtons[probe], !button.isHidden, button.isEnabled,
                      guidance(for: probe).detail.contains(message), summary.stringValue.count < message.count, summary.toolTip == message else { fatalError("Missing contextual guidance for attention") }
                button.scrollToVisible(button.bounds)
                button.performClick(nil)
                let deadline = Date().addingTimeInterval(1.5)
                while Date() < deadline && (guidancePopover as NSPopover?)?.isShown != true {
                    _ = RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.05))
                }
                guard let pop = guidancePopover as NSPopover?, pop.isShown else { fatalError("Clicking attention did not show its popover") }
                pop.close()
                let closeDeadline = Date().addingTimeInterval(1.5)
                while Date() < closeDeadline && pop.isShown {
                    _ = RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.05))
                }
                guard !pop.isShown else { fatalError("Closing the guidance failed") }
                update(SetupEvent(id: probe, parent: "platforms.android", title: "Android SDK", state: "succeeded", message: nil))
                guard attentionButtons[probe]?.isHidden != false else { fatalError("Resolved substep shows obsolete guidance") }
            }

            func verifyEmbeddedTerminal() throws {
                applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
                waitForTerminal()
                verifyTerminalCopy()
                guard targetButtons["android"]?.state == .off, targetButtons["web"]?.isEnabled == false, targetButtons["ohos"]?.isEnabled == true, targetButtons["ohos"]?.state == .off else { fatalError("Initial project platforms") }
                targetButtons["android"]?.state = .off
                selectionChanged()
                startSelection()
                guard !start.isEnabled, child == 0 else { fatalError("Empty selection launched a task") }
                let originalWeb = web
                preferences.defaults.set("light", forKey: "theme")
                applyPreferences()
                guard preferences.theme == "light", themes.selectedItem?.representedObject as? String == "light" else { fatalError("Inherit the existing Finder theme") }
                themes.selectItem(at: 3)
                preferenceChanged(themes)
                guard SetupPreferences(defaults: preferences.defaults).theme == "liquidGlass",
                      preferences.defaults.string(forKey: "theme") == "light", window.appearance == nil else { fatalError("Glass theme preference must stay local and follow system appearance") }
                refreshGlassAppearance(reduceTransparency: false)
                window.contentView!.layoutSubtreeIfNeeded()
                let plate = glassBackdrop.convert(glassBackdrop.panel.bounds, from: glassBackdrop.panel)
                let terminalFrame = glassBackdrop.convert(web.bounds, from: web)
                guard !window.isOpaque, !glassBackdrop.isHidden, !milestoneScroll.drawsBackground,
                      plate.height > 80, plate.width > 740, !plate.intersects(terminalFrame), web === originalWeb else { fatalError("Dashboard glass bounds or terminal isolation") }
                #if compiler(>=6.2)
                if #available(macOS 26.0, *) {
                    guard glassBackdrop.panel is NSGlassEffectView else { fatalError("Native Liquid Glass unavailable") }
                }
                #endif
                refreshGlassAppearance(reduceTransparency: true)
                guard glassBackdrop.isHidden, window.isOpaque, milestoneScroll.drawsBackground else { fatalError("Reduce transparency must use an opaque surface") }
                themes.selectItem(at: 2)
                preferenceChanged(themes)
                guard window.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua else { fatalError("Dark appearance") }
                languages.selectItem(at: 4)
                preferenceChanged(languages)
                guard start.title == "Start setup", child == 0, statusLabels["pub"]?.stringValue.contains("Waiting") == true else { fatalError("Live English labels") }
                languages.selectItem(at: 1)
                preferenceChanged(languages)
                targetButtons["android"]?.state = .on
                targetButtons["ohos"]?.state = .on
                selectionChanged()
                window.contentView!.layoutSubtreeIfNeeded()
                guard heading.stringValue == "Flutter 项目配置", window.title == heading.stringValue,
                      projectLabel.stringValue == projectName, projectLabel.frame.minX > heading.frame.maxX,
                      targetButtons["macos"]?.title.hasPrefix("MacOS") == true,
                      toggle.image != nil, start.frame.width >= 120, start.frame.height == start.frame.width,
                      start.convert(start.bounds, to: nil).midX > window.frame.width * 0.75,
                      split.subviews[0].frame.height <= 80, web.frame.height > split.bounds.height * 0.75 else { fatalError("Title/project must be separate and initial milestones must stay compact") }
                update(SetupEvent(id: "flutter.download", parent: "flutter", title: "下载 SDK", state: "running", message: nil))
                window.contentView!.layoutSubtreeIfNeeded()
                var counts = Set<Int>()
                var cycledToZero = false
                let animationDeadline = Date().addingTimeInterval(2.5)
                let originalStatusFrame = statusLabels["flutter.download"]!.frame
                while Date() < animationDeadline {
                    let count = (statusLabels["flutter.download"] as! SetupPulseStatus).dots
                    guard statusLabels["flutter"]?.stringValue.hasSuffix(".") == false else {
                        fatalError("The animated suffix must not change the centered timer string")
                    }
                    if counts.contains(5), count == 0 { cycledToZero = true }
                    counts.insert(count)
                    _ = RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.04))
                }
                guard counts == Set(0...5), cycledToZero,
                      statusLabels["flutter.download"]!.frame.size == originalStatusFrame.size,
                      phaseTitles["flutter"]?.stringValue == "Flutter SDK",
                      split.subviews[0].frame.height < 200 else { fatalError("Running dots must cycle 0...5 without title/layout jitter or large blank area: counts=\(counts), reset=\(cycledToZero), status=\(statusLabels["flutter.download"]!.frame) / \(originalStatusFrame), title=\(phaseTitles["flutter"]!.stringValue), height=\(split.subviews[0].frame.height)") }
                update(SetupEvent(id: "flutter.download", parent: "flutter", title: "下载 SDK", state: "failed", message: nil))
                guard statusLabels["flutter.download"]?.stringValue.hasSuffix("失败") == true else { fatalError("Stopped nodes must immediately clear animated dots") }
                print("PASS: separate titles, compact content height, stable 0...5 looping dots and stopped-node cleanup")
                start.performClick(nil)
                guard targetOrder == ["android","ohos"], picker.isHidden, child > 0,
                      start.isEnabled, !start.isHidden, start.running,
                      start.title == preferences.text("取消任务") else { fatalError("User-selected targets or power control lost") }
                var sentChoice = false
                var sentLiteral = false
                var choiceReadyAt: Date?
                var pausedTime: TimeInterval = 0
                var originalRows = 0
                var draggedRows = 0
                var draggedColumns = 0
                let deadline = Date().addingTimeInterval(25)
                while Date() < deadline && !finished {
                    _ = RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.05))
                    let text = String(decoding: (try? Data(contentsOf: session.appendingPathComponent("terminal.raw.log"))) ?? Data(), as: UTF8.self)
                    if text.contains("FZF_READY"), choiceReadyAt == nil {
                        readEvents()
                        guard programTime.waiting, animationTimer == nil, dotCount == 0,
                              statusLabels["flutter"]!.stringValue.contains("等待中") else {
                            fatalError("The actual fzf prompt should pause the platform and stage")
                        }
                        pausedTime = programTime.now
                        verifyAttentionGuidance()
                        let selectionID = "flutter.harmony.compatibility"
                        update(SetupEvent(id: selectionID, parent: "flutter", title: "选择兼容 SDK", state: "attention", message: "SDK 版本不兼容"))
                        let prompt = guidance(for: selectionID)
                        guard summary.stringValue.contains("在下方终端按回车查询"),
                              prompt.advice.contains("安装后自动复检"), prompt.followUp == nil else {
                            fatalError("An active recovery prompt must explain how to select and retry in this terminal")
                        }
                        update(SetupEvent(id: selectionID, parent: "flutter", title: "选择安装版本", state: "attention", message: "fzf"))
                        guard summary.stringValue.contains("Esc 取消"), !summary.stringValue.contains("按回车查询") else {
                            fatalError("An open picker must explain that Enter installs the highlighted version")
                        }
                        let emptyDetail = "Flutter 3.44.9+ohos-1.0.0 · Dart 3.12.2"
                        update(SetupEvent(id: selectionID, parent: "flutter", title: "无匹配时的操作", state: "attention", message: emptyDetail))
                        let recommendation = preferences.text("在终端按回车安装并复检鸿蒙支持的最高 Flutter 正式版，也可重新查询。")
                        let guide = guidance(for: "flutter")
                        guard summary.stringValue == recommendation, guide.advice == recommendation,
                              guide.followUp == nil, guide.detail == emptyDetail else {
                            fatalError("The recommendation must show installation, recheck and refresh with the available versions")
                        }
                        languages.selectItem(at: 4)
                        preferenceChanged(languages)
                        guard summary.stringValue == "In the terminal, press Enter to install and verify the latest stable Flutter SDK for HarmonyOS, or search again.",
                              guidance(for: selectionID).advice == summary.stringValue else {
                            fatalError("The current recommendation must follow the selected language")
                        }
                        languages.selectItem(at: 1)
                        preferenceChanged(languages)
                        update(SetupEvent(id: selectionID, parent: "flutter", title: "安装推荐 SDK", state: "running", message: emptyDetail))
                        guard attentionButtons[selectionID]?.isHidden == true,
                              summary.stringValue == preferences.text("安装推荐 SDK") + " · " + preferences.text("等待中") else {
                            fatalError("Installing the recommendation must dismiss the selection prompt")
                        }
                        update(SetupEvent(id: selectionID, parent: "flutter", title: "暂无兼容正式版", state: "attention", message: emptyDetail))
                        let ended = guidance(for: selectionID)
                        guard ended.followUp == nil, ended.advice.contains("发布兼容正式版后"), ended.detail == emptyDetail else {
                            fatalError("A completed empty result must keep its evidence and dismiss the input prompt")
                        }
                        update(SetupEvent(id: selectionID, parent: "flutter", title: "选择兼容 SDK", state: "running", message: nil))
                        guard attentionButtons[selectionID]?.isHidden == true,
                              !summary.stringValue.contains("按回车") else { fatalError("Installation must dismiss the input prompt") }
                        update(SetupEvent(id: selectionID, parent: "flutter", title: "选择兼容 SDK", state: "succeeded", message: nil))
                        guard route.stops.last?.name == "HarmonyOS", route.stops.last?.state == "running",
                              targetStates["android"] == "failed" else { fatalError("Failed target obscured the active platform") }
                        choiceReadyAt = Date()
                    }
                    if let ready = choiceReadyAt, Date().timeIntervalSince(ready) > 1.3, !sentChoice {
                        guard programTime.now == pausedTime,
                              route.times.last == targetClocks["ohos"]?.elapsed(at: pausedTime),
                              statusLabels["flutter"]!.stringValue.contains("等待中") else {
                            fatalError("Time advanced while a choice was pending")
                        }
                        sentChoice = true
                        // Directly use an encoded JSON value to preserve raw key bytes through JS.
                        let data = try JSONSerialization.data(withJSONObject: ["type": "input", "data": "\u{1b}[B\r"])
                        let json = String(decoding: data, as: UTF8.self)
                        web.evaluateJavaScript("window.webkit.messageHandlers.pty.postMessage(\(json))", completionHandler: nil)
                    }
                    if text.contains("INPUT_READY"), !sentLiteral {
                        readEvents()
                        guard !programTime.waiting, programTime.now >= pausedTime + 0.7,
                              statusLabels["flutter"]!.stringValue.contains("进行中") else {
                            fatalError("Program time did not resume after the fzf selection")
                        }
                        verifyRunningIndicators()
                        sentLiteral = true
                        var before = winsize()
                        _ = ioctl(master, TIOCGWINSZ, &before)
                        originalRows = Int(before.ws_row)
                        let divider = split.subviews[0].frame.height
                        split.setPosition(divider + 80, ofDividerAt: 0)
                        split.didDragDivider?()
                        let resizeDeadline = Date().addingTimeInterval(3)
                        while Date() < resizeDeadline {
                            _ = RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.05))
                            var after = winsize()
                            _ = ioctl(master, TIOCGWINSZ, &after)
                            draggedRows = Int(after.ws_row)
                            draggedColumns = Int(after.ws_col)
                            if draggedRows > 0 && draggedRows != originalRows { break }
                        }
                        guard !split.isVertical, split.dividerThickness >= 14, draggedRows > 0, draggedRows < originalRows else { fatalError("Dragging the actual vertical split did not resize xterm and PTY rows: before=\(originalRows) after=\(draggedRows) split=\(split.frame) web=\(web.frame) divider=\(divider) -> \(split.subviews[0].frame.height)") }
                        let data = try JSONSerialization.data(withJSONObject: ["type": "input", "data": "literal '$ touch NEVER\r"])
                        let json = String(decoding: data, as: UTF8.self)
                        web.evaluateJavaScript("window.webkit.messageHandlers.pty.postMessage(\(json))", completionHandler: nil)
                    }
                }
                for _ in 0..<5 { _ = RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.05)) }
                let log = session.appendingPathComponent("terminal.raw.log")
                let text = String(decoding: try Data(contentsOf: log), as: UTF8.self)
                guard finished, text.contains("SELECTION:second"), text.contains("LITERAL:literal '$ touch NEVER"), text.contains("RAW_COMPLETE_最后一行"), text.contains("\(draggedRows) \(draggedColumns)") else { fatalError("PTY/fzf/input/resize failure:\n\(text)") }
                guard states["flutter"] == "succeeded", states["platforms.android.sdk"] == "attention", attentionButtons["platforms.android.sdk"]?.title.contains("待处理") == true,
                      animationTimer == nil, phaseRoute.pulseTime == nil, route.pulseTime == nil, dotCount == 0, statusLabels.values.allSatisfy({ !$0.stringValue.hasSuffix(".") }) else { fatalError("Milestone state events were lost or animation survived completion") }
                guard targetStates == ["android": "failed","ohos": "succeeded"], targetClocks.values.allSatisfy({ $0.end != nil }) else { fatalError("Progress must follow actual platform outcomes") }
                guard phaseRoute.stops.count == phases.count, route.stops.count == 2, route.times.allSatisfy({ $0 != "—" }),
                      phaseClocks["flutter"]?.end != nil,
                      phaseRoute.stops.first?.state == "succeeded" else { fatalError("Actual stage and platform routes or durations missing") }
                print("PASS: platform and stage routes, measured independent durations")
                print("PASS: real NSSplitView divider drag changes xterm and PTY rows from \(originalRows) to \(draggedRows)")
                guard window.title == heading.stringValue, !start.isEnabled, !start.running,
                      logs.toolTip?.contains("v1.2.1") == true, logs.toolTip?.contains("2026.12.13.1") == true,
                      statusLabels["flutter"]?.stringValue.contains("3.47.8") == true,
                      statusLabels["flutter"]?.toolTip?.contains("Dart 3.13.7") == true,
                      attentionButtons["platforms.android.sdk"]?.title.contains("36.0.0") == true else {
                    fatalError("Compact status and attention controls must retain actual SDK/component versions")
                }
                print("PASS: tool build, SDK/Dart and Android component versions in single-line controls")
                for (id, name) in phases {
                    update(SetupEvent(id: id, parent: nil, title: name, state: "succeeded", message: nil, version: "1.0"))
                }
                update(SetupEvent(id: "platforms.ohos", parent: "platforms", title: "DevEco / CLT", state: "succeeded", message: nil, version: "26"))
                update(SetupEvent(id: "platforms.ohos.hdc", parent: "platforms.ohos", title: "OpenHarmony 设备连接工具", state: "succeeded", message: nil, version: "3.2.0"))
                let normalSize = window.contentView!.bounds.size
                for width in [800.0, 1440.0] {
                    window.setContentSize(NSSize(width: width, height: 700))
                    window.contentView!.layoutSubtreeIfNeeded()
                    verifyStationAlignment()
                    guard phaseTitles.values.allSatisfy({ !$0.stringValue.contains("进行中") }),
                          columns.values.allSatisfy({ $0.frame.width >= 145 }),
                          web.frame.height >= 180 else { fatalError("Narrow/wide window must preserve phase titles, scrolling and terminal space") }
                }
                split.setPosition(300, ofDividerAt: 0)
                split.didDragDivider?()
                window.setContentSize(NSSize(width: 800, height: 538))
                window.contentView!.layoutSubtreeIfNeeded()
                guard manuallySizedMilestones, web.frame.height >= 180 else { fatalError("Manual divider height must preserve the terminal minimum when shrinking the window") }
                let manualHeight = split.subviews[0].frame.height
                update(SetupEvent(id: "pub", parent: nil, title: "依赖与插件", state: "pending", message: nil))
                guard abs(split.subviews[0].frame.height - manualHeight) < 1 else { fatalError("State updates must preserve the manually chosen divider height") }
                window.setContentSize(normalSize)
                window.contentView!.layoutSubtreeIfNeeded()
                route.stops = [(name: "HarmonyOS", state: "attention")]
                route.times = ["00:00:11"]
                let title = route.stationTitleRect(at: 0)
                guard route.isSinglePlatform, abs(title.midY - route.stationCenterY) <= 1,
                      (12...20).contains(route.stationCenterX(at: 0) - title.maxX) else {
                    fatalError("The single platform title and dot must share a horizontal row")
                }
                let requirement = "候选鸿蒙 SDK 不满足当前工程约束（Dart、Flutter）。Dart 3.12.2，工程 environment.sdk 要求 >=3.14.0 <4.0.0；Flutter 3.44.9+ohos-1.0.0，工程 environment.flutter 要求 >=3.50.0。"
                update(SetupEvent(id: "flutter", parent: nil, title: "Flutter SDK", state: "attention", message: requirement))
                update(SetupEvent(id: "targets.ohos", parent: nil, title: "HarmonyOS", state: "attention", message: requirement))
                finalCode = 65
                let help = guidance(for: "flutter")
                guard attentionButtons["flutter"]?.isHidden == false, finishMessage().contains("SDK 版本不兼容"),
                      help.detail == "× Dart 3.12.2 · 要求 >=3.14.0 <4.0.0\n× Flutter 3.44.9+ohos-1.0.0 · 要求 >=3.50.0",
                      help.advice.contains("筛选兼容的鸿蒙正式版"), displayedEvents["flutter"]?.message == requirement,
                      sdkRequirements("SDK report\n" + requirement) == "SDK report\n" + requirement else {
                    fatalError("SDK guidance must retain both exact versions, project ranges and the raw diagnostic")
                }
                guard let button = attentionButtons["flutter"], let cell = button.cell, button.title.hasPrefix("待处理") else {
                    fatalError("Missing warning control")
                }
                window.contentView!.layoutSubtreeIfNeeded()
                let icon = cell.imageRect(forBounds: button.bounds)
                let caption = cell.titleRect(forBounds: button.bounds)
                let gap = caption.minX - icon.maxX
                guard !icon.isEmpty, !caption.isEmpty, (-1...6).contains(gap) else {
                    fatalError("Warning icon and caption are separated: \(icon) \(caption)")
                }
                button.scrollToVisible(button.bounds)
                button.performClick(nil)
                guard let pop = guidancePopover, pop.isShown, let panel = pop.contentViewController?.view else {
                    fatalError("Missing SDK guidance popover")
                }
                panel.layoutSubtreeIfNeeded()
                guard let scroll = panel.subviews.compactMap({ $0 as? NSScrollView }).first,
                      let body = scroll.documentView as? NSTextView, let layout = body.layoutManager,
                      let container = body.textContainer else { fatalError("Missing guidance text view") }
                layout.ensureLayout(for: container)
                let frame = panel.convert(scroll.bounds, from: scroll)
                let paragraph = (body.string as NSString).range(of: preferences.text("下一步") + "\n" + help.advice)
                guard paragraph.location != NSNotFound else { fatalError("Missing next steps") }
                let glyphs = layout.glyphRange(forCharacterRange: paragraph, actualCharacterRange: nil)
                let rect = layout.boundingRect(forGlyphRange: glyphs, in: container)
                guard frame.minX - panel.bounds.minX >= 19, panel.bounds.maxX - frame.maxX >= 19,
                      body.visibleRect.insetBy(dx: -1, dy: -1).contains(rect) else {
                    fatalError("Popover needs real margins and initially visible next steps: \(panel.bounds), \(frame), \(body.visibleRect), \(rect)")
                }
                pop.close()
                let resultID = "flutter.harmony.compatibility"
                update(SetupEvent(id: resultID, parent: "flutter", title: "暂无兼容正式版", state: "attention", message: requirement))
                guard finishMessage() == "HarmonyOS · 暂无兼容正式版",
                      guidance(for: "flutter").followUp == nil else {
                    fatalError("The finished platform must show the confirmed catalog result without a live input prompt")
                }
                let receipt = "鸿蒙 SDK 已就绪\nFlutter 3.44.9+ohos-1.0.0 · Dart 3.12.2\n项目要求 Flutter >=3.50.0"
                update(SetupEvent(id: resultID, parent: "flutter", title: "鸿蒙 SDK 已就绪", state: "attention", message: receipt))
                update(SetupEvent(id: "targets.ohos", parent: nil, title: "HarmonyOS", state: "attention", message: receipt))
                finalCode = 0
                let prepared = guidance(for: "flutter")
                guard finishMessage() == "鸿蒙 SDK 已就绪 · 工程待适配，已跳过鸿蒙构建",
                      attentionButtons[resultID]?.title == preferences.text("待处理") + " " + preferences.text("项目兼容性"),
                      prepared.followUp == nil, prepared.detail == receipt,
                      prepared.advice == preferences.text("适配仓库发布兼容正式版后，可重新配置 HarmonyOS。") else {
                    fatalError("Distinguish SDK readiness from project compatibility and retain the receipt")
                }
                languages.selectItem(at: 4)
                preferenceChanged(languages)
                guard summary.stringValue == "HarmonyOS SDK ready · Project needs a compatible SDK. HarmonyOS build skipped",
                      guidance(for: resultID).detail == receipt else {
                    fatalError("Changing language must preserve the SDK result and its version evidence")
                }
                finalCode = 1
                guard finishMessage().contains(preferences.text("退出码")) else {
                    fatalError("An isolated SDK installation must never hide another target's failure")
                }
                let attrs = try FileManager.default.attributesOfItem(atPath: log.path)
                guard (attrs[.posixPermissions] as? NSNumber)?.intValue == 0o600 else { fatalError("Raw log must be private") }
                guard text.contains("\u{1b}[") else { fatalError("Raw log must retain ANSI output") }
                print("PASS: real WKWebView + PTY, fzf, raw literal keys, resize, nested milestone events, private complete ANSI log")
                window.delegate = nil
                window.close()
                reader?.cancel()
                if master >= 0 { Darwin.close(master); master = -1 }
                try rawLog.close()
                try FileManager.default.removeItem(at: session)
            }
        }
        extension SetupProjectWindow {
            func verifyCancellationFallback() throws {
                try "#!/bin/zsh\ntrap '' INT\nprint -r -- IGNORING_INTERRUPT_READY\n/bin/sleep 60\n".write(to: tools.appendingPathComponent("SetupFlutterProject.zsh"), atomically: true, encoding: .utf8)
                applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
                waitForTerminal()
                targetButtons["android"]?.state = .on
                selectionChanged()
                startSelection()
                var cancelled = false
                let deadline = Date().addingTimeInterval(14)
                while Date() < deadline && !finished {
                    _ = RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.05))
                    let text = String(decoding: (try? Data(contentsOf: session.appendingPathComponent("terminal.raw.log"))) ?? Data(), as: UTF8.self)
                    if text.contains("IGNORING_INTERRUPT_READY"), !cancelled {
                        cancelled = true
                        start.performClick(nil)
                        precondition(cancellationRequested && !start.isEnabled)
                    }
                }
                guard cancelled, finished, kill(child, 0) != 0 else { fatalError("Cancellation did not stop and reap the owned PTY child") }
                print("PASS: Ctrl+C ignored branch bounded TERM stops only the owned PTY process group")
                window.delegate = nil
                window.close()
                reader?.cancel()
                if master >= 0 { Darwin.close(master); master = -1 }
                try rawLog.close()
                try FileManager.default.removeItem(at: session)
            }
        }
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let suite = "com.jobs.tests.flutter-window." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defaults.set("zh-Hans", forKey: "language")
        defer { defaults.removePersistentDomain(forName: suite) }
        let test = try SetupProjectWindow(project: CommandLine.arguments[1], tools: URL(fileURLWithPath: CommandLine.arguments[2]), defaults: defaults)
        test.verifyPlatformFlow()
        try test.verifyEmbeddedTerminal()
        let cancelTest = try SetupProjectWindow(project: CommandLine.arguments[1], tools: URL(fileURLWithPath: CommandLine.arguments[2]), defaults: defaults)
        try cancelTest.verifyCancellationFallback()
      SWIFT
      # Only the encoded key path is used; avoid a redundant synthetic key sequence.
      main = File.join(directory, 'main.swift')
      File.write(main, source + harness)
      binary = File.join(directory, 'window-tests')
      out, err, status = Open3.capture3('/usr/bin/xcrun', 'swiftc', main, '-o', binary)
      assert status.success?, out + err
      out, err, status = Open3.capture3(binary, directory, tools)
      assert status.success?, out + err
      assert_includes out, 'PASS: directional platform flow'
      assert_includes out, 'PASS: terminal Command+C, Command+A and empty selection'
      assert_includes out, 'PASS: real WKWebView + PTY'
      assert_includes out, 'PASS: Ctrl+C ignored branch'
      assert_includes out, 'PASS: tool build, SDK/Dart'
      assert_includes out, 'PASS: platform and stage routes'
      assert_includes out, 'PASS: real NSSplitView'
      assert_includes out, 'PASS: separate titles, compact content height'
      refute File.exist?(File.join(directory, 'NEVER'))
    end
  end
end
