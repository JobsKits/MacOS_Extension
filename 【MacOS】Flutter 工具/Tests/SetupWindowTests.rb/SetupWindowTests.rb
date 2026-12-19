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
      FileUtils.mkdir_p(File.join(directory, 'ios'))
      %w[android ios macos web ohos windows].each do |platform|
        FileUtils.mkdir_p(File.join(directory, 'full-project', platform))
      end
      FileUtils.cp_r(JobsSourceLayout.file(File.join(ROOT, 'Scripts/Tools/SetupGUIAssets')), tools)
      JobsSourceLayout.copy(JobsSourceLayout.file(File.join(ROOT, 'Scripts/Tools/SetupVersion.json')), tools)
      File.write(File.join(tools, 'SetupFlutterProject.zsh'), <<~ZSH)
        #!/bin/zsh
        [[ -t 0 && -t 1 && "$JOBS_SETUP_TARGETS" == "android,ohos" ]] || exit 91
        print -r -- '{"id":"targets.common","title":"Common","state":"running"}' >> "$JOBS_FLUTTER_SETUP_EVENTS"
        print -r -- '{"id":"flutter","title":"Flutter SDK","state":"succeeded"}' >> "$JOBS_FLUTTER_SETUP_EVENTS"
        print -r -- '{"id":"targets.common","title":"Common","state":"succeeded"}' >> "$JOBS_FLUTTER_SETUP_EVENTS"
        print -r -- '{"id":"targets.android","title":"Android","state":"running"}' >> "$JOBS_FLUTTER_SETUP_EVENTS"
        print -r -- '{"id":"platforms.android.sdk","parent":"platforms.android","title":"Android SDK","state":"attention","message":"fixture","version":"API 36 · Build-tools 36.0.0"}' >> "$JOBS_FLUTTER_SETUP_EVENTS"
        print -r -- '{"id":"targets.android","title":"Android","state":"failed"}' >> "$JOBS_FLUTTER_SETUP_EVENTS"
        print -r -- '{"id":"targets.ohos","title":"HarmonyOS","state":"running"}' >> "$JOBS_FLUTTER_SETUP_EVENTS"
        print -r -- '{"id":"flutter","title":"Flutter SDK","state":"running","message":"请选择","version":"Flutter 3.47.8 · Dart 3.13.7"}' >> "$JOBS_FLUTTER_SETUP_EVENTS"
        print -r -- '{"id":"setup.input","title":"","state":"waiting"}' >> "$JOBS_FLUTTER_SETUP_EVENTS"
        print -r -- FZF_READY
        selected="$(print -l first second | #{fzf} --height=8 --layout=reverse --no-sort --prompt='SDK > ')" || { print -r -- "FZF_FAILED:$?"; exit 92; }
        print -r -- '{"id":"setup.input","title":"","state":"running"}' >> "$JOBS_FLUTTER_SETUP_EVENTS"
        /bin/sleep 1.1
        print -r -- "SELECTION:$selected"
        value="$(print -r -- CAPTURE_READY >&2; /bin/sleep 0.7; print accepted)" || exit 94
        [[ "$value" == accepted ]] || exit 95
        print -r -- INPUT_READY
        IFS= read -r answer || exit 93
        print -r -- "LITERAL:$answer"
        stty size
        print -r -- '{"id":"flutter","title":"Flutter SDK","state":"succeeded"}' >> "$JOBS_FLUTTER_SETUP_EVENTS"
        print -r -- '{"id":"targets.ohos","title":"HarmonyOS","state":"succeeded"}' >> "$JOBS_FLUTTER_SETUP_EVENTS"
        print -r -- 'RAW_COMPLETE_最后一行'
      ZSH
      File.write(File.join(tools, 'JobsFrontendTools.sh'), <<~'ZSH')
        #!/bin/zsh
        [[ "$1" == rn && "$2" == setup && -d "$3/ios" && "$JOBS_SETUP_TARGETS" == ios ]] || exit 99
        emit() {
          print -r -- "{\"id\":\"$1\",\"title\":\"$1\",\"state\":\"$2\"}" >> "$JOBS_FLUTTER_SETUP_EVENTS"
        }
        d="${JOBS_FLUTTER_SETUP_EVENTS:h}"
        emit targets.common running
        emit node succeeded
        emit manager running
        emit setup.input waiting
        for i in {1..200}; do [[ -e "$d/go" ]] && break; sleep 0.03; done
        emit setup.input running
        emit manager succeeded
        emit packages succeeded
        emit targets.common succeeded
        emit targets.ios running
        emit xcode succeeded
        emit pods running
        emit pods.dependencies succeeded
        emit pods succeeded
        emit targets.ios succeeded
      ZSH
      harness = <<~'SWIFT'
        extension SetupRoute {
            func checkDash(to index: Int, pending: Bool) {
                var count = 0
                var phase: CGFloat = 0
                var dash = [CGFloat](repeating: 0, count: 2)
                connector(to: index).getLineDash(&dash, count: &count, phase: &phase)
                precondition(pending ? count == 2 && dash == [6, 4] : count == 0)
            }
        }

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
                func wait(line: Int = #line, _ condition: () -> Bool) {
                    let deadline = Date().addingTimeInterval(4)
                    while !condition(), Date() < deadline {
                        RunLoop.current.run(until: Date().addingTimeInterval(0.02))
                    }
                    precondition(condition(), "Terminal fixture timed out on line \(line)")
                }
                var ready = false
                terminal.callAsyncJavaScript("await new Promise(done => term.write('COPY_中文\\r\\nNEXT', done)); if (document.querySelector('.xterm-screen').getBoundingClientRect().bottom > innerHeight - 7) throw new Error('Last row clipped');",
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
                let styleCheck = #"""
                const link='https://example.test/'+ 'x'.repeat(term.cols);
                const lines=['Build time: 12:00 UTC','Daemon JVM: 21','OS: macOS','{',
                    '  "frameworkVersion": "3.50.3",','  "repositoryUrl": "' + link + '"','}',
                    '代理 \x1b[32msocks5h://127.0.0.1:1080\x1b[0m。'];
                term.reset();
                await new Promise(done=>term.write(lines.join('\r\n'),done));
                const rows=()=>Array.from(document.querySelectorAll('.xterm-rows .setup-url'));
                const expected=link+'socks5h://127.0.0.1:1080';
                term.resize(term.cols-1,term.rows);
                await new Promise(done=>setTimeout(done,100));
                window.fitPTY();
                await new Promise(done=>setTimeout(done,100));
                const blocks=Array.from(document.querySelectorAll('.xterm-rows > .setup-version'));
                const text=blocks.map(x=>x.textContent).join('');
                if(!text.includes('Build time:') || !text.includes('Daemon JVM:') || !text.includes('OS:') ||
                   !text.includes('frameworkVersion') || !text.includes(link) || !text.endsWith('}'))
                    throw Error('Gradle or Flutter block mismatch: '+text);
                if(rows().map(x=>x.textContent).join('')!==expected)throw Error('Wrapped URL mismatch');
                for(const dark of [true,false,true]){
                    window.useDarkTerminal(dark);
                    const rgb=x=>getComputedStyle(x).color.match(/\d+/g).map(Number);
                    const [r,g,b]=rgb(blocks[0]);
                    if(g<=r||g<=b || !rows().every(x=>rgb(x)[2]>rgb(x)[1] &&
                        getComputedStyle(x).textDecorationLine.includes('underline')))throw Error('Terminal palette');
                }
                term.selectAll();
                if(!term.getSelection().includes(link))throw Error('Copy lost URL');
                term.reset();
                """#
                ready = false
                terminal.callAsyncJavaScript(styleCheck,
                                             arguments: [:],
                                             in: nil,
                                             in: .page) { result in
                    if case .failure(let error) = result {
                        fatalError("Terminal color fixture failed: \(error)")
                    }
                    ready = true
                }
                wait { ready }
                print("PASS: green Gradle and Dart/Flutter versions, wrapped underlined blue links, copy and theme changes")
                print("PASS: terminal Command+C, Command+A and empty selection on a private pasteboard")
            }

            private var visiblePlatformRows: [SetupPlatformRow] {
                routeList.arrangedSubviews.compactMap { $0 as? SetupPlatformRow }
            }

            private func verifyGrid() {
                let rows = visiblePlatformRows
                let longest = rows.max { $0.keys.count < $1.keys.count }!
                for row in rows {
                    precondition(row.name.font!.pointSize > phaseTitles[row.keys[0]]!.font!.pointSize)
                    precondition(row.name.intrinsicContentSize.width <= row.name.frame.width)
                    precondition(row.name.frame.maxY < row.elapsed.frame.minY)
                    precondition(abs(row.name.frame.minX - row.elapsed.frame.minX) < 1)
                    for (i, key) in row.keys.enumerated() {
                        let dot = row.route.frame.minX + row.route.stationCenterX(at: i)
                        let reference = longest.route.frame.minX + longest.route.stationCenterX(at: i)
                        let label = phaseTitles[key]!
                        if i == 0 {
                            precondition(dot <= 203 && dot > row.name.frame.maxX)
                            let titleWidth = min(label.bounds.width, label.intrinsicContentSize.width)
                            precondition(dot - titleWidth / 2 >= row.name.frame.maxX - 2)
                        }
                        precondition(abs(dot - reference) <= 1, "Misaligned \(key): \(dot) vs \(reference)")
                        precondition(abs(row.convert(label.bounds, from: label).midX - reference) <= 1)
                    }
                }
            }

            func verifyStationAlignment() {
                let rows = visiblePlatformRows
                verifyGrid()
                precondition(!rows.isEmpty && rows.flatMap { $0.keys } == phases.map { $0.0 })
                precondition(routeList.bounds.width <= milestoneScroll.contentView.bounds.width + 1)
                for (a,b) in zip(rows, rows.dropFirst()) {
                    precondition(a.frame.maxY <= b.frame.minY)
                }
                for row in rows {
                    let phaseRoute = row.route
                    precondition(phaseRoute.stops.count == row.keys.count)
                    precondition(phaseRoute.frame.height >= 19 && row.bounds.contains(phaseRoute.frame))
                    precondition(row.keys.map { phaseTitles[$0]! } == row.headings.arrangedSubviews)
                    precondition(row.keys.map { columns[$0]!.enclosingScrollView! } == phaseRoute.stationColumns)
                    verifyStations(row)
                }
            }

            private func verifyStations(_ platform: SetupPlatformRow) {
                let phaseRoute = platform.route
                for (index, id) in platform.keys.enumerated() {
                    let center = phaseRoute.stationCenterX(at: index)
                    guard let column = columns[id],
                          abs(phaseRoute.convert(column.bounds, from: column).midX - center) <= 1 else {
                        fatalError("Column center differs from station \(id) at width \(window.frame.width)")
                    }
                    let children = id == "ohos/platforms" ? ["ohos/platforms.ohos", "ohos/platforms.ohos.hdc"] : []
                    for nodeID in [id] + children {
                        let centerInWindow = phaseRoute.convert(NSPoint(x: center, y: phaseRoute.stationCenterY), to: nil)
                        let isStage = nodeID == id
                        guard let status = statusLabels[nodeID], status.maximumNumberOfLines == 1,
                              let row = status.superview as? NSStackView, row.arrangedSubviews.filter({ !$0.isHidden }).count == 1,
                              row.frame.height <= 26 else { fatalError("Substep must use a single visible line at \(nodeID)") }
                        let fields = isStage ? [phaseTitles[nodeID], status] : [status]
                        for (fieldIndex, field) in fields.enumerated() {
                            let isTitle = isStage && fieldIndex == 0
                            guard let field, !field.isHidden, field.alignment == .center,
                                  field.stringValue == field.stringValue.trimmingCharacters(in: .whitespaces),
                                  abs(phaseRoute.convert(field.bounds, from: field).midX - center) <= 1 else {
                                fatalError("Label is off-axis at \(nodeID), window width \(window.frame.width)")
                            }
                            let boundsInWindow = field.convert(field.bounds, to: nil)
                            if isTitle {
                                guard boundsInWindow.minY > centerInWindow.y else { fatalError("Stage title underneath route: \(nodeID)") }
                            } else {
                                let drawing = field.cell!.drawingRect(forBounds: field.bounds)
                                let x = field.convert(drawing, to: nil).midX
                                guard abs(x - centerInWindow.x) <= 1, boundsInWindow.maxY < centerInWindow.y else { fatalError("Stage details mismatch: \(nodeID), x=\(x), frame=\(boundsInWindow), center=\(centerInWindow)") }
                            }
                        }
                    }
                }
            }



            func verifyIndependentScrolling() {
                precondition(phases.map { $0.0 } == ["common/flutter", "android/java", "android/platforms", "android/gradle", "android/pub"])
                let phaseRoute = platformRows["android"]!.route
                let track = phaseRoute.convert(phaseRoute.bounds, to: nil)
                let terminal = web.convert(web.bounds, to: nil)
                for id in ["platforms", "pub"] {
                    for index in 1...20 {
                        renderStage(SetupEvent(id: "\(id).scroll-\(index)",
                                          parent: id,
                                          title: "step \(index)",
                                          state: "succeeded",
                                          message: nil), for: "android")
                    }
                }
                window.contentView!.layoutSubtreeIfNeeded()
                let columnsToScroll = phases.map { columns[$0.0]!.enclosingScrollView! }
                precondition(Set(columnsToScroll.map { ObjectIdentifier($0) }).count == phases.count)
                let steps = columns["android/platforms"]!.enclosingScrollView!
                let other = columns["android/pub"]!.enclosingScrollView!
                let title = phaseTitles["android/platforms"]!
                let fixedTitle = title.convert(title.bounds, to: nil)
                steps.scrollerStyle = .legacy
                window.contentView!.layoutSubtreeIfNeeded()
                let entry = statusLabels["android/platforms.scroll-1"]!
                precondition(steps.contentView.frame.width < steps.bounds.width)
                precondition(abs(phaseRoute.convert(entry.bounds, from: entry).midX - phaseRoute.stationCenterX(at: 2)) <= 1)
                let wheel = CGEvent(scrollWheelEvent2Source: nil,
                                    units: .pixel,
                                    wheelCount: 1,
                                    wheel1: -70,
                                    wheel2: 0,
                                    wheel3: 0)!
                steps.scrollWheel(with: NSEvent(cgEvent: wheel)!)
                RunLoop.current.run(until: Date().addingTimeInterval(0.2))
                precondition(steps.documentVisibleRect.minY > 0, "No local scrolling: \(steps.documentVisibleRect) / \(steps.documentView!.frame)")
                precondition(other.documentVisibleRect.minY == 0)
                statusRows["android/platforms.scroll-20"]!.scrollToVisible(statusRows["android/platforms.scroll-20"]!.bounds)
                let tail = statusRows["android/platforms.scroll-20"]!.convert(statusRows["android/platforms.scroll-20"]!.bounds, to: columns["android/platforms"])
                let offset = steps.documentVisibleRect
                precondition(offset.maxY >= tail.maxY - 1, "Last row clipped")
                other.scrollWheel(with: NSEvent(cgEvent: wheel)!)
                RunLoop.current.run(until: Date().addingTimeInterval(0.2))
                precondition(other.documentVisibleRect.minY > 0 && steps.documentVisibleRect == offset)
                precondition(milestoneScroll.documentVisibleRect.minY == 0 && track == phaseRoute.convert(phaseRoute.bounds, to: nil))
                precondition(fixedTitle == title.convert(title.bounds, to: nil) && terminal == web.convert(web.bounds, to: nil))
                showStages(for: ["common", "android", "ios"])
                window.contentView!.layoutSubtreeIfNeeded()
                // 追加另一平台后原列仍应能看到最末一行。
                precondition(columns["android/platforms"]?.enclosingScrollView === steps && abs(steps.documentVisibleRect.maxY - offset.maxY) <= 1, "Scroll shifted from \(offset) to \(steps.documentVisibleRect), content \(steps.documentView!.frame)")
                showStages(for: ["common", "ios"])
                window.contentView!.layoutSubtreeIfNeeded()
                precondition(columns.values.allSatisfy { $0.enclosingScrollView!.documentVisibleRect.minY == 0 })
                print("PASS: independent stage scrolling, fixed titles, route and terminal")
            }

            func verifyHeader() {
                let content = window.contentView!
                func frames() -> [NSRect] {
                    content.layoutSubtreeIfNeeded()
                    return [start, themes, languages, toggle].map {
                        content.convert($0.bounds, from: $0)
                    }
                }
                let initial = frames()
                precondition(windowShouldClose(window))
                precondition(initial[0].width == 128 && initial[0].height == initial[0].width)
                let center = start.convert(NSPoint(x: start.bounds.midX, y: start.bounds.midY), to: start.superview)
                precondition(start.hitTest(center) === start)
                precondition(start.hitTest(start.frame.origin) == nil)
                precondition(initial[2].width == 144)
                precondition(toggle.count == 2 && !picker.isHidden && toggle.disclosureExpanded == nil)
                precondition(toggle.title == "选择需要配置的平台（多选）")
                for index in [0, 1, 2, 3, 2] {
                    themes.selectItem(at: index)
                    preferenceChanged(themes)
                    precondition(toggle.count == 2 && !picker.isHidden)
                    let actual = frames()
                    precondition(initial == actual, "Header shifted: \(initial) -> \(actual)")
                }
                let label = content.convert(projectButton.bounds, from: projectButton)
                precondition(abs(label.midX - content.bounds.midX) < 1 && abs(label.midY - initial[0].midY) < 1)
                let oldSize = content.bounds.size
                window.setContentSize(NSSize(width: 800, height: oldSize.height))
                let narrow = frames()
                projectButton.performClick(nil)
                precondition(projectButton.title == project && projectButton.cell?.wraps == true)
                for index in SetupPreferences.languages.indices {
                    languages.selectItem(at: index)
                    preferenceChanged(languages)
                    precondition(frames().prefix(3) == narrow.prefix(3), "Language \(index), \(narrow) -> \(frames())")
                    let left = content.convert(picker.bounds, from: picker)
                    let middle = content.convert(projectButton.bounds, from: projectButton)
                    precondition(left.maxX < middle.minX && middle.maxX < narrow[0].minX)
                    precondition(content.convert(toggle.bounds, from: toggle).maxX < middle.minX)
                    precondition(toggle.frame.width >= toggle.intrinsicContentSize.width - 1,
                                 "Platform button clipped: \(toggle.title) \(toggle.frame) / \(toggle.intrinsicContentSize)")
                    precondition(toggle.count == 2 && toggle.toolTip == preferences.text("全选可选平台"))
                    precondition(toggle.accessibilityLabel() == "\(toggle.title) (2)")
                    precondition(abs(middle.midX - content.bounds.midX) < 1)
                }
                languages.selectItem(at: 1)
                preferenceChanged(languages)
                window.setContentSize(oldSize)
                precondition(projectButton.title == project && frames() == initial)
                projectButton.performClick(nil)
                precondition(projectButton.title == projectName && frames() == initial)
                precondition(!content.subviews.contains { ($0 as? NSTextField)?.stringValue == "终端" })
                print("PASS: fixed header, platform count, centered project name and path")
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
                let phaseRoute = platformRows["ohos"]!.route
                let label = statusLabels["ohos/" + probe] as? SetupPulseStatus
                while Date() < deadline && (label?.pulseTime == nil || phaseRoute.pulseTime == nil) {
                    _ = RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.05))
                }
                guard label?.pulseTime != nil, phaseRoute.pulseTime != nil else {
                    fatalError("Active stage and substep indicators must animate")
                }
                reduceMotionEnabled = { true }
                refreshRunningAnimation()
                guard animationTimer == nil, !start.cometIsRotating, phaseRoute.pulseTime == nil, label?.pulseTime == nil else {
                    fatalError("Reduce Motion must stop all pulse indicators")
                }
                reduceMotionEnabled = { false }
                update(SetupEvent(id: probe, parent: "flutter", title: "SDK", state: "succeeded", message: nil))
                guard label?.pulseTime == nil else { fatalError("A completed substep still pulses") }
            }

            func verifyAttentionGuidance() {
                let probe = "platforms.ohos.test-issue"
                let message = "The installed SDK cannot locate its compiler."
                update(SetupEvent(id: probe, parent: "platforms.ohos", title: "DevEco / CLT", state: "attention", message: message))
                window.contentView!.layoutSubtreeIfNeeded()
                guard let button = attentionButtons["ohos/" + probe], !button.isHidden, button.isEnabled,
                      guidance(for: "ohos/" + probe).detail.contains(message), summary.stringValue.count < message.count, summary.toolTip == message else { fatalError("Missing contextual guidance for attention") }
                reveal(platformRows["ohos"]!)
                button.scrollToVisible(button.bounds)
                window.contentView!.layoutSubtreeIfNeeded()
                let route = platformRows["ohos"]!.route
                let index = platformRows["ohos"]!.keys.firstIndex(of: "ohos/platforms")!
                precondition(button.alignment == .center)
                precondition(abs(route.convert(button.bounds, from: button).midX - route.stationCenterX(at: index)) <= 1)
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
                update(SetupEvent(id: probe, parent: "platforms.ohos", title: "DevEco / CLT", state: "succeeded", message: nil))
                guard attentionButtons["ohos/" + probe]?.isHidden != false else { fatalError("Resolved substep shows obsolete guidance") }
            }

            func verifyEmbeddedTerminal() throws {
                let outcomes: [([String], [String: String], Int, SetupOutcome)] = [
                    ([], ["common": "succeeded"], 0, .complete),
                    ([], [:], 0, .incomplete),
                    (["ios"], ["common": "succeeded", "ios": "failed"], 64, .incomplete),
                    (["ios", "web"], ["ios": "succeeded", "web": "succeeded"], 0, .complete),
                    (["ios", "ohos"], ["ios": "succeeded", "ohos": "attention"], 0, .partial),
                    (["ios", "web"], ["ios": "succeeded"], 64, .partial),
                    (["ios", "web"], ["ios": "succeeded"], 130, .cancelled)
                ]
                for (targets, states, code, expected) in outcomes {
                    precondition(SetupOutcome.resolve(targets: targets,
                                                      states: states,
                                                      code: code,
                                                      cancelled: false) == expected)
                }
                let clock = SetupClock(start: 100)
                let samples = [(0, "0"), (9, "9"), (59, "59"), (60, "1:00"), (65, "1:05"),
                               (1829, "30:29"), (3599, "59:59"), (3600, "1:00:00"),
                               (3723, "1:02:03"), (360005, "100:00:05")]
                for (seconds, display) in samples {
                    precondition(clock.elapsed(at: 100 + Double(seconds), compact: true) == display)
                }
                precondition(clock.elapsed(at: 109) == "00:00:09")
                applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
                waitForTerminal()
                verifyTerminalCopy()
                precondition(selectedTargets == ["android", "ios"] && toggle.count == 2)
                precondition(visiblePlatformRows.map { $0.name.stringValue } == ["Android", "iOS"])
                precondition(targetButtons["web"]?.isEnabled == false && targetButtons["macos"]?.isEnabled == false)
                precondition(toggle.isEnabled && !picker.isHidden && !milestoneScroll.isHidden)
                let available = ["android", "ios", "ohos", "windows"]
                toggle.performClick(nil)
                precondition(selectedTargets == available && toggle.count == 4 && !picker.isHidden)
                precondition(toggle.toolTip == "取消所有可选平台的勾选")
                precondition(targetButtons["web"]?.state == .off && targetButtons["macos"]?.state == .off)
                targetButtons["ios"]!.performClick(nil)
                precondition(toggle.count == 3 && toggle.toolTip == "全选可选平台")
                toggle.performClick(nil)
                precondition(selectedTargets == available && toggle.count == 4 && !picker.isHidden)
                toggle.performClick(nil)
                precondition(selectedTargets.isEmpty && toggle.count == 0 && !picker.isHidden)
                precondition(phases.map { $0.0 } == ["common/flutter"] && !hasStarted)
                print("PASS: select all available platforms, refill partial selection, clear to zero")
                guard start.isEnabled, child == 0 else { fatalError("Common setup must allow empty selection") }
                precondition(themes.item(at: 1)!.title.contains("白天") && themes.item(at: 2)!.title.contains("黑夜"))
                showStages(for: ["common", "android"])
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
                precondition(toggle.toolTip == "Select all available platforms")
                guard start.title == "Start setup", child == 0, statusLabels["android/pub"]?.stringValue.isEmpty == true else { fatalError("Live English labels") }
                languages.selectItem(at: 1)
                preferenceChanged(languages)
                targetButtons["android"]?.state = .on
                targetButtons["ohos"]?.state = .on
                selectionChanged()
                window.contentView!.layoutSubtreeIfNeeded()
                guard heading.stringValue == "Flutter 项目配置", window.title == heading.stringValue,
                      projectButton.title == projectName,
                      targetButtons["macos"]?.title.hasPrefix("MacOS") == true,
                      start.frame.height == start.frame.width,
                      start.convert(start.bounds, to: nil).midX > window.frame.width * 0.75,
                      !milestoneScroll.isHidden, split.subviews[0].frame.height == 2 * SetupPlatformRow.headerHeight,
                      web.frame.height >= 180 else { fatalError("Both platforms should be visible before starting") }
                verifyGrid()
                precondition(!hasStarted && child == 0 && targetClocks.isEmpty && phaseClocks.isEmpty)
                precondition(visiblePlatformRows.allSatisfy { $0.name.textColor == .labelColor && $0.elapsed.stringValue == "耗时：—" })
                print("PASS: aligned platform preview without starting a task")
                verifyHeader()
                reduceMotionEnabled = { false }
                precondition(!start.cometIsRotating)
                for appearance in [NSAppearance.Name.aqua, .darkAqua] {
                    NSAppearance(named: appearance)!.performAsCurrentDrawingAppearance {
                        let green = SetupProgress.green.usingColorSpace(.sRGB)!
                        let blue = SetupProgress.completed.usingColorSpace(.sRGB)!
                        precondition(green.greenComponent > max(green.redComponent, green.blueComponent))
                        precondition(blue.blueComponent > max(blue.redComponent, blue.greenComponent))
                    }
                }
                precondition(phases.allSatisfy { id, _ in
                    phaseTitles[id]?.textColor == .secondaryLabelColor &&
                        statusRows[id]?.isHidden == true && statusLabels[id]?.stringValue.isEmpty == true &&
                        columns[id]?.fittingSize.height == 0
                })
                update(SetupEvent(id: "flutter.download", parent: "flutter", title: "下载 SDK", state: "running", message: nil))
                window.contentView!.layoutSubtreeIfNeeded()
                precondition(phaseTitles["common/flutter"]?.textColor == SetupProgress.green &&
                             statusRows["common/flutter"]?.isHidden == false &&
                             statusLabels["common/flutter.download"]?.textColor == SetupProgress.green)
                var counts = Set<Int>()
                var cycledToZero = false
                let animationDeadline = Date().addingTimeInterval(2.5)
                let originalStatusFrame = statusLabels["common/flutter.download"]!.frame
                while Date() < animationDeadline {
                    let count = (statusLabels["common/flutter.download"] as! SetupPulseStatus).dots
                    guard statusLabels["common/flutter"]?.stringValue.hasSuffix(".") == false else {
                        fatalError("The animated suffix must not change the timer string")
                    }
                    if counts.contains(5), count == 0 { cycledToZero = true }
                    counts.insert(count)
                    _ = RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.04))
                }
                guard counts == Set(0...5), cycledToZero,
                      statusLabels["common/flutter.download"]!.frame.size == originalStatusFrame.size,
                      phaseTitles["common/flutter"]?.stringValue == "Flutter SDK",
                      split.subviews[0].frame.height < 200 else { fatalError("Running dots must cycle 0...5 without title/layout jitter or large blank area: counts=\(counts), reset=\(cycledToZero), status=\(statusLabels["common/flutter.download"]!.frame) / \(originalStatusFrame), title=\(phaseTitles["common/flutter"]!.stringValue), height=\(split.subviews[0].frame.height)") }
                update(SetupEvent(id: "flutter.download", parent: "flutter", title: "下载 SDK", state: "failed", message: nil))
                guard statusLabels["common/flutter.download"]?.stringValue.hasSuffix("失败") == true else { fatalError("Stopped nodes must immediately clear animated dots") }
                print("PASS: separate titles, compact content height, stable 0...5 looping dots and stopped-node cleanup")
                update(SetupEvent(id: "flutter.sdk", parent: "flutter", title: "Flutter与Dart SDK", state: "succeeded", message: nil, version: "Flutter 3.50.3 · Dart 3.14.3"))
                renderStage(SetupEvent(id: "java.jdk", parent: "java", title: "Java SDK", state: "succeeded", message: nil, version: "Java 21.0.13.1"), for: "android")
                precondition(statusLabels["common/flutter.sdk"]!.stringValue.hasSuffix("Dart/Flutter SDK@3.50.3"))
                precondition(statusLabels["android/java.jdk"]!.stringValue.hasSuffix("Java SDK@21.0.13.1"))
                precondition(start.elapsedText.isEmpty && !start.cometIsRotating)
                precondition(!picker.isHidden && toggle.count == 2)
                start.performClick(nil)
                let sessionStart = sessionClock!.start
                precondition(!start.elapsedText.isEmpty)
                guard targetOrder == ["android","ohos"], !picker.isHidden, child > 0, start.cometIsRotating,
                      start.isEnabled, !start.isHidden, start.running,
                      start.title == preferences.text("暂停任务") else { fatalError("User-selected targets or power control lost") }
                precondition(toggle.count == 2 && !picker.isHidden)
                var sentChoice = false
                var sentLiteral = false
                var suspendedCapture = false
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
                        guard programTime.waiting, animationTimer == nil, dotCount == 0, start.cometIsRotating,
                              statusLabels["ohos/flutter"]!.stringValue.contains("等待中") else {
                            fatalError("The actual fzf prompt should pause the platform and stage")
                        }
                        pausedTime = programTime.now
                        let savedClock = sessionClock
                        sessionClock = SetupClock(start: pausedTime - 1829)
                        refreshClocks()
                        precondition(start.elapsedText == "30:29")
                        terminalToggle.performClick(nil)
                        precondition(web.isHidden && !inputPrompt.isHidden && inputPrompt.title.contains("HarmonyOS"))
                        precondition(statusLabels["ohos/flutter"]?.textColor == SetupProgress.inputRequired)
                        start.performClick(nil)
                        precondition(inputPrompt.isHidden && web.isHidden)
                        precondition(programTime.suspended && start.title == "继续执行" && !start.cometIsRotating && start.elapsedText.isEmpty)
                        start.performClick(nil)
                        precondition(!inputPrompt.isHidden && web.isHidden)
                        inputPrompt.performClick(nil)
                        precondition(inputPrompt.isHidden && !web.isHidden)
                        precondition(statusLabels["ohos/flutter"]?.textColor == SetupProgress.green)
                        precondition(programTime.waiting && !programTime.suspended && programTime.now == pausedTime && start.cometIsRotating)
                        precondition(start.elapsedText == "30:29")
                        sessionClock = savedClock
                        refreshClocks()
                        verifyAttentionGuidance()
                        let selectionID = "flutter.harmony.compatibility"
                        update(SetupEvent(id: selectionID, parent: "flutter", title: "选择兼容 SDK", state: "attention", message: "SDK 版本不兼容"))
                        let prompt = guidance(for: "ohos/" + selectionID)
                        guard summary.stringValue.contains("在终端按回车查询"),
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
                        let guide = guidance(for: "ohos/flutter")
                        guard summary.stringValue == recommendation, guide.advice == recommendation,
                              guide.followUp == nil, guide.detail == emptyDetail else {
                            fatalError("The recommendation must show installation, recheck and refresh with the available versions")
                        }
                        languages.selectItem(at: 4)
                        preferenceChanged(languages)
                        guard summary.stringValue == "In the terminal, press Enter to install and verify the latest stable Flutter SDK for HarmonyOS, or search again.",
                              guidance(for: "ohos/" + selectionID).advice == summary.stringValue else {
                            fatalError("The current recommendation must follow the selected language")
                        }
                        languages.selectItem(at: 1)
                        preferenceChanged(languages)
                        update(SetupEvent(id: selectionID, parent: "flutter", title: "安装推荐 SDK", state: "running", message: emptyDetail))
                        guard attentionButtons["ohos/" + selectionID]?.isHidden == true,
                              summary.stringValue == preferences.text("安装推荐 SDK") + " · " + preferences.text("等待中") else {
                            fatalError("Installing the recommendation must dismiss the selection prompt")
                        }
                        update(SetupEvent(id: selectionID, parent: "flutter", title: "暂无兼容正式版", state: "attention", message: emptyDetail))
                        let ended = guidance(for: "ohos/" + selectionID)
                        guard ended.followUp == nil, ended.advice.contains("发布兼容正式版后"), ended.detail == emptyDetail else {
                            fatalError("A completed empty result must keep its evidence and dismiss the input prompt")
                        }
                        update(SetupEvent(id: selectionID, parent: "flutter", title: "选择兼容 SDK", state: "running", message: nil))
                        guard attentionButtons["ohos/" + selectionID]?.isHidden == true,
                              !summary.stringValue.contains("按回车") else { fatalError("Installation must dismiss the input prompt") }
                        update(SetupEvent(id: selectionID, parent: "flutter", title: "选择兼容 SDK", state: "succeeded", message: nil))
                        guard targetButtons["ohos"]?.title.contains("HarmonyOS · 等待中") == true,
                              targetStates["android"] == "failed" else { fatalError("Failed target obscured the active platform") }
                        choiceReadyAt = Date()
                    }
                    if let ready = choiceReadyAt, Date().timeIntervalSince(ready) > 1.3, !sentChoice {
                        precondition(sessionClock?.start == sessionStart)
                        precondition(start.elapsedText == sessionClock!.elapsed(at: pausedTime, compact: true))
                        guard programTime.now == pausedTime,
                              targetButtons["ohos"]?.title.hasSuffix(targetClocks["ohos"]!.elapsed(at: pausedTime)) == true,
                              statusLabels["ohos/flutter"]!.stringValue.contains("等待中") else {
                            fatalError("Time advanced while a choice was pending")
                        }
                        terminalToggle.performClick(nil)
                        terminalToggle.performClick(nil)
                        precondition(!web.isHidden && programTime.waiting && !programTime.suspended)
                        sentChoice = true
                        // Directly use an encoded JSON value to preserve raw key bytes through JS.
                        let data = try JSONSerialization.data(withJSONObject: ["type": "input", "data": "\u{1b}[B\r"])
                        let json = String(decoding: data, as: UTF8.self)
                        web.evaluateJavaScript("window.webkit.messageHandlers.pty.postMessage(\(json))", completionHandler: nil)
                    }
                    if text.contains("CAPTURE_READY"), !suspendedCapture {
                        suspendedCapture = true
                        start.performClick(nil)
                        precondition(programTime.suspended && stoppedProcessGroup && !start.cometIsRotating)
                        RunLoop.current.run(until: Date().addingTimeInterval(0.18))
                        start.performClick(nil)
                        precondition(!programTime.suspended && !stoppedProcessGroup && start.cometIsRotating)
                    }
                    if text.contains("INPUT_READY"), !sentLiteral {
                        readEvents()
                        guard !programTime.waiting, programTime.now >= pausedTime + 0.7,
                              summary.stringValue.isEmpty, statusLabels["ohos/flutter"]!.stringValue.hasPrefix("耗时："),
                              (statusLabels["ohos/flutter"] as? SetupPulseStatus)?.dots == 0 else {
                            fatalError("Program time did not resume after the fzf selection")
                        }
                        verifyRunningIndicators()
                        sentLiteral = true
                        // 等 WebKit 视口、xterm 和 PTY 达到同一尺寸，避免把明细展开时的中间值当作拖动结果。
                        func terminalMatchesView() -> Bool {
                            var matches: Bool?
                            web.evaluateJavaScript("[innerHeight, term.rows, term.cols]") { value, _ in
                                guard let grid = value as? [Int], grid.count == 3 else {
                                    matches = false
                                    return
                                }
                                matches = abs(CGFloat(grid[0]) - self.web.bounds.height) <= 1 &&
                                    grid[1] == self.terminalSize.rows && grid[2] == self.terminalSize.cols
                            }
                            let limit = Date().addingTimeInterval(0.5)
                            while matches == nil && Date() < limit {
                                RunLoop.current.run(until: Date().addingTimeInterval(0.01))
                            }
                            return matches == true
                        }
                        window.contentView!.layoutSubtreeIfNeeded()
                        let beforeLimit = Date().addingTimeInterval(3)
                        while Date() < beforeLimit && !terminalMatchesView() {
                            RunLoop.current.run(until: Date().addingTimeInterval(0.03))
                        }
                        var before = winsize()
                        _ = ioctl(master, TIOCGWINSZ, &before)
                        originalRows = Int(before.ws_row)
                        let divider = split.subviews[0].frame.height
                        split.setPosition(divider + 80, ofDividerAt: 0)
                        split.didDragDivider?()
                        let resizeDeadline = Date().addingTimeInterval(3)
                        var lastResize = Date()
                        while Date() < resizeDeadline {
                            _ = RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.05))
                            var after = winsize()
                            _ = ioctl(master, TIOCGWINSZ, &after)
                            // 明细展开和分隔条拖动可能连续触发两次 PTY 更新，核对稳定后的尺寸。
                            if draggedRows != Int(after.ws_row) || draggedColumns != Int(after.ws_col) {
                                draggedRows = Int(after.ws_row)
                                draggedColumns = Int(after.ws_col)
                                lastResize = Date()
                            } else if draggedRows > 0 && draggedRows < originalRows &&
                                      Date().timeIntervalSince(lastResize) >= 0.2 && terminalMatchesView() &&
                                      terminalSize.rows == draggedRows && terminalSize.cols == draggedColumns {
                                break
                            }
                        }
                        precondition(terminalMatchesView() && terminalSize.rows == draggedRows && terminalSize.cols == draggedColumns)
                        guard !split.isVertical, split.dividerThickness >= 14, draggedRows > 0, draggedRows < originalRows else { fatalError("Dragging the actual vertical split did not resize xterm and PTY rows: before=\(originalRows) after=\(draggedRows) split=\(split.frame) web=\(web.frame) divider=\(divider) -> \(split.subviews[0].frame.height)") }
                        let data = try JSONSerialization.data(withJSONObject: ["type": "input", "data": "literal '$ touch NEVER\r"])
                        let json = String(decoding: data, as: UTF8.self)
                        web.evaluateJavaScript("window.webkit.messageHandlers.pty.postMessage(\(json))", completionHandler: nil)
                    }
                }
                for _ in 0..<5 { _ = RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.05)) }
                let log = session.appendingPathComponent("terminal.raw.log")
                let text = String(decoding: try Data(contentsOf: log), as: UTF8.self)
                guard finished, suspendedCapture, text.contains("SELECTION:second"),
                      text.contains("LITERAL:literal '$ touch NEVER"), text.contains("RAW_COMPLETE_最后一行"),
                      text.contains("\(draggedRows) \(draggedColumns)") else {
                    fatalError("PTY/fzf/input/resize failure (code \(finalCode), finished \(finished), suspended \(suspendedCapture), size \(draggedRows) \(draggedColumns), state \(targetStates)):\n\(text)")
                }
                guard states["ohos/flutter"] == "succeeded", states["android/platforms.android.sdk"] == "attention", attentionButtons["android/platforms.android.sdk"]?.title.contains("待处理") == true,
                      animationTimer == nil, visiblePlatformRows.allSatisfy({ $0.route.pulseTime == nil }), dotCount == 0, statusLabels.values.allSatisfy({ !$0.stringValue.hasSuffix(".") }) else { fatalError("Milestone state events were lost or animation survived completion") }
                guard targetStates == ["common": "succeeded", "android": "failed", "ohos": "succeeded"], targetClocks.values.allSatisfy({ $0.end != nil }) else { fatalError("Progress must follow actual platform outcomes") }
                precondition(platformRows["ohos"]!.name.textColor == SetupProgress.green)
                precondition(platformRows["android"]!.name.textColor == .labelColor)
                for (id, row) in platformRows {
                    precondition(row.elapsed.stringValue == "耗时：" + targetClocks[id]!.elapsed(at: programTime.now + 90))
                }
                print("PASS: platform completion color and frozen elapsed time")
                let stops = visiblePlatformRows.flatMap { $0.route.stops }
                guard stops.count == phases.count,
                      targetButtons["android"]?.title.contains("失败 · 00:") == true,
                      targetButtons["ohos"]?.title.contains("成功 · 00:") == true,
                      phaseClocks["ohos/flutter"]?.end != nil,
                      stops.first?.state == "succeeded" && stops[5].state == "succeeded" else { fatalError("Actual stage and platform routes or durations missing") }
                precondition(phaseTitles["ohos/flutter"]?.textColor == SetupProgress.completed &&
                             statusLabels["ohos/flutter"]?.textColor == SetupProgress.completed)
                print("PASS: platform list and stage route, measured independent durations")
                print("PASS: real NSSplitView divider drag changes xterm and PTY rows from \(originalRows) to \(draggedRows)")
                guard window.title == heading.stringValue, !start.isEnabled, !start.running, !start.cometIsRotating,
                      logs.toolTip?.contains("v1.2.1") == true, logs.toolTip?.contains("2026.12.13.1") == true,
                      statusLabels["ohos/flutter"]?.stringValue.range(of: #"^耗时：[0-9]{2}:[0-9]{2}$"#, options: .regularExpression) != nil,
                      statusLabels["ohos/flutter"]?.toolTip?.contains("3.47.8") == true,
                      statusLabels["ohos/flutter"]?.toolTip?.contains("Dart 3.13.7") == true,
                      attentionButtons["android/platforms.android.sdk"]?.title.contains("36.0.0") == true else {
                    fatalError("Compact status and attention controls must retain actual SDK/component versions")
                }
                precondition(sessionClock?.start == sessionStart && sessionClock?.end != nil)
                precondition(start.elapsedText == sessionClock!.elapsed(at: programTime.now + 300, compact: true))
                precondition(start.outcome == .partial && start.title == "部分完成" && inputPrompt.isHidden)
                let finalTime = start.elapsedText
                languages.selectItem(at: 4)
                preferenceChanged(languages)
                precondition(start.title == "Partly done" && start.elapsedText == finalTime)
                languages.selectItem(at: 1)
                preferenceChanged(languages)
                precondition(start.title == "部分完成" && start.elapsedText == finalTime)
                print("PASS: frozen duration and actual setup outcome after termination")
                print("PASS: compact session clock, overlapping input waits and pauses, no reset across platforms")
                print("PASS: comet lifecycle, visible platforms, elapsed headers and versioned substeps")
                for (id, name) in phases {
                    let parts = id.components(separatedBy: "/")
                    renderStage(SetupEvent(id: parts[1], parent: nil, title: name, state: "succeeded", message: nil, version: "1.0"), for: parts[0])
                }
                update(SetupEvent(id: "platforms.ohos", parent: "platforms", title: "DevEco / CLT", state: "succeeded", message: nil, version: "26"))
                update(SetupEvent(id: "platforms.ohos.hdc", parent: "platforms.ohos", title: "OpenHarmony 设备连接工具", state: "succeeded", message: nil, version: "3.2.0"))
                let normalSize = window.contentView!.bounds.size
                for width in [800.0, 1440.0] {
                    window.setContentSize(NSSize(width: width, height: 700))
                    window.contentView!.layoutSubtreeIfNeeded()
                    verifyStationAlignment()
                    guard phaseTitles.values.allSatisfy({ !$0.stringValue.contains("进行中") }),
                          columns.values.allSatisfy({ $0.frame.width >= (width == 800 ? 109 : 145) }),
                          web.frame.height >= 180 else { fatalError("Narrow/wide window must preserve phase titles, scrolling and terminal space") }
                }
                split.setPosition(300, ofDividerAt: 0)
                split.didDragDivider?()
                let draggedHeight = split.subviews[0].frame.height
                window.setContentSize(NSSize(width: 800, height: 538))
                window.contentView!.layoutSubtreeIfNeeded()
                guard manualStageHeight == draggedHeight, web.frame.height >= 180 else { fatalError("Manual divider height must preserve the terminal minimum when shrinking the window: \(draggedHeight), \(String(describing: manualStageHeight)), \(web.frame)") }
                let manualHeight = split.subviews[0].frame.height
                terminalToggle.performClick(nil)
                precondition(split.subviews[0].frame.height == split.bounds.height)
                terminalToggle.performClick(nil)
                precondition(abs(split.subviews[0].frame.height - manualHeight) < 1)
                update(SetupEvent(id: "pub", parent: nil, title: "依赖与插件", state: "pending", message: nil))
                precondition(statusRows["ohos/pub"]?.isHidden == true && phaseTitles["ohos/pub"]?.textColor == .secondaryLabelColor)
                print("PASS: pending rows collapse and stage colors follow execution")
                guard abs(split.subviews[0].frame.height - manualHeight) < 1 else { fatalError("State updates must preserve the manually chosen divider height") }
                window.setContentSize(normalSize)
                window.contentView!.layoutSubtreeIfNeeded()
                let requirement = "候选鸿蒙 SDK 不满足当前工程约束（Dart、Flutter）。Dart 3.12.2，工程 environment.sdk 要求 >=3.14.0 <4.0.0；Flutter 3.44.9+ohos-1.0.0，工程 environment.flutter 要求 >=3.50.0。"
                update(SetupEvent(id: "flutter", parent: nil, title: "Flutter SDK", state: "attention", message: requirement))
                update(SetupEvent(id: "targets.ohos", parent: nil, title: "HarmonyOS", state: "attention", message: requirement))
                finalCode = 65
                let help = guidance(for: "ohos/flutter")
                guard attentionButtons["ohos/flutter"]?.isHidden == false, finishMessage().contains("SDK 版本不兼容"),
                      help.detail == "× Dart 3.12.2 · 要求 >=3.14.0 <4.0.0\n× Flutter 3.44.9+ohos-1.0.0 · 要求 >=3.50.0",
                      help.advice.contains("筛选兼容的鸿蒙正式版"), displayedEvents["ohos/flutter"]?.message == requirement,
                      sdkRequirements("SDK report\n" + requirement) == "SDK report\n" + requirement else {
                    fatalError("SDK guidance must retain both exact versions, project ranges and the raw diagnostic")
                }
                guard let button = attentionButtons["ohos/flutter"], let cell = button.cell, button.title.hasPrefix("待处理") else {
                    fatalError("Missing warning control")
                }
                window.contentView!.layoutSubtreeIfNeeded()
                let icon = cell.imageRect(forBounds: button.bounds)
                let caption = cell.titleRect(forBounds: button.bounds)
                let gap = caption.minX - icon.maxX
                guard !icon.isEmpty, !caption.isEmpty, (-1...6).contains(gap) else {
                    fatalError("Warning icon and caption are separated: \(icon) \(caption)")
                }
                reveal(platformRows["ohos"]!)
                button.scrollToVisible(button.bounds)
                window.contentView!.layoutSubtreeIfNeeded()
                button.performClick(nil)
                guard let pop = guidancePopover, pop.isShown, let panel = pop.contentViewController?.view else {
                    fatalError("Missing SDK guidance popover \(button.visibleRect) \(button.bounds), \(milestoneScroll.documentVisibleRect) \(platformRows["ohos"]!.frame)")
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
                      guidance(for: "ohos/flutter").followUp == nil else {
                    fatalError("The finished platform must show the confirmed catalog result without a live input prompt")
                }
                let receipt = "鸿蒙 SDK 已就绪\nFlutter 3.44.9+ohos-1.0.0 · Dart 3.12.2\n项目要求 Flutter >=3.50.0"
                update(SetupEvent(id: resultID, parent: "flutter", title: "鸿蒙 SDK 已就绪", state: "attention", message: receipt))
                update(SetupEvent(id: "targets.ohos", parent: nil, title: "HarmonyOS", state: "attention", message: receipt))
                finalCode = 0
                let prepared = guidance(for: "ohos/flutter")
                guard finishMessage() == "鸿蒙 SDK 已就绪 · 工程待适配，已跳过鸿蒙构建",
                      attentionButtons["ohos/" + resultID]?.title == preferences.text("待处理") + " " + preferences.text("项目兼容性"),
                      prepared.followUp == nil, prepared.detail == receipt,
                      prepared.advice == preferences.text("适配仓库发布兼容正式版后，可重新配置 HarmonyOS。") else {
                    fatalError("Distinguish SDK readiness from project compatibility and retain the receipt")
                }
                languages.selectItem(at: 4)
                preferenceChanged(languages)
                guard summary.stringValue == "HarmonyOS SDK ready · Project needs a compatible SDK. HarmonyOS build skipped",
                      guidance(for: "ohos/" + resultID).detail == receipt else {
                    fatalError("Changing language must preserve the SDK result and its version evidence")
                }
                finalCode = 1
                guard finishMessage().contains(preferences.text("退出码")) else {
                    fatalError("An isolated SDK installation must never hide another target's failure")
                }
                let attrs = try FileManager.default.attributesOfItem(atPath: log.path)
                guard (attrs[.posixPermissions] as? NSNumber)?.intValue == 0o600 else { fatalError("Raw log must be private") }
                guard text.contains("\u{1b}[") else { fatalError("Raw log must retain ANSI output") }
                showStages(for: ["common", "android"])
                window.contentView!.layoutSubtreeIfNeeded()
                verifyIndependentScrolling()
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
            func verifyRN() throws {
                let isolated = URL(fileURLWithPath: project).appendingPathComponent("Platforms/ohos/harmony")
                try FileManager.default.createDirectory(at: isolated, withIntermediateDirectories: true)
                precondition(hasPlatformDirectory("ohos", roots: ["ohos": "Platforms/ohos"]))
                precondition(!hasPlatformDirectory("ohos", roots: ["ohos": "../ohos"]))
                let route = SetupRoute(frame: NSRect(x: 0, y: 0, width: 400, height: 32))
                for state in ["pending", "running", "succeeded", "failed", "attention"] {
                    route.stops = [("A", "succeeded"), ("B", state), ("C", "pending")]
                    route.checkDash(to: 1, pending: state == "pending")
                    route.checkDash(to: 2, pending: true)
                }
                applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
                waitForTerminal()
                precondition(window.title == "RN 项目配置" && summary.stringValue.contains("Node.js"))
                toggle.performClick(nil)
                precondition(picker.isHidden && toggle.disclosureExpanded == false && selectedTargets.isEmpty)
                toggle.performClick(nil)
                precondition(!picker.isHidden && toggle.disclosureExpanded == true && selectedTargets.isEmpty)
                precondition(Set(targetButtons.keys) == ["android", "ios", "macos", "web", "ohos", "windows"])
                for id in ["ohos", "macos", "web", "windows"] {
                    let box = targetButtons[id]!
                    precondition(box.isEnabled)
                    box.performClick(nil)
                    precondition(plannedTargets == ["common", id])
                    precondition(visiblePlatformRows.last?.keys.first?.hasPrefix(id + "/") == true)
                    box.performClick(nil)
                }
                let ios = targetButtons["ios"]!
                let android = targetButtons["android"]!
                ios.performClick(nil)
                android.performClick(nil)
                window.contentView!.layoutSubtreeIfNeeded()
                verifyGrid()
                precondition(visiblePlatformRows.map { $0.keys } == [
                    ["common/node", "common/manager", "common/packages"],
                    ["android/java", "android/platforms", "android/gradle"],
                    ["ios/xcode", "ios/pods"]
                ])
                for id in ["macos", "web", "ohos", "windows"] {
                    targetButtons[id]!.performClick(nil)
                }
                window.contentView!.layoutSubtreeIfNeeded()
                precondition(visiblePlatformRows.count == 7 && toggle.count == 6)
                precondition(phaseTitles["windows/rnw"] != nil && phaseTitles["ohos/rnoh"] != nil)
                for id in ["macos", "web", "ohos", "windows"] {
                    targetButtons[id]!.performClick(nil)
                }
                let common = platformRows["common"]!.route
                let apple = platformRows["ios"]!.route
                common.checkDash(to: 1, pending: true)
                apple.checkDash(to: 1, pending: true)
                android.performClick(nil)
                precondition(phaseTitles["android/java"] == nil)
                terminalToggle.performClick(nil)
                start.performClick(nil)
                func wait(_ condition: () -> Bool) {
                    let limit = Date().addingTimeInterval(15)
                    while !condition() && Date() < limit {
                        RunLoop.current.run(until: Date().addingTimeInterval(0.03))
                    }
                    precondition(condition())
                }
                wait { !self.inputPrompt.isHidden }
                precondition(self.states["common/manager"] == "running" && ios.isEnabled)
                common.checkDash(to: 1, pending: false)
                common.checkDash(to: 2, pending: true)
                apple.checkDash(to: 1, pending: true)
                try Data().write(to: session.appendingPathComponent("go"))
                wait { self.finished }
                precondition(start.outcome == .complete && states["ios/pods.dependencies"] == "succeeded")
                window.contentView!.layoutSubtreeIfNeeded()
                verifyStationAlignment()
                apple.checkDash(to: 1, pending: false)
                common.checkDash(to: 2, pending: false)
                window.delegate = nil
                window.close()
                reader?.cancel()
                if master >= 0 { Darwin.close(master) }
                try rawLog.close()
                try FileManager.default.removeItem(at: session)
                print("PASS: RN common, Android and iOS, shared PTY and live dashed connectors")
            }

            func verifyLiveSelection(empty: Bool) throws {
                let script = #"""
                #!/bin/zsh
                [[ "$JOBS_SETUP_LIVE" == 1 ]] || exit 97
                d="${JOBS_FLUTTER_SETUP_EVENTS:h}"
                emit() {
                    print -r -- "{\"id\":\"$1\",\"title\":\"$1\",\"state\":\"$2\"}" >> "$JOBS_FLUTTER_SETUP_EVENTS"
                }
                emit setup.input waiting
                for index in 1 2 3 4; do
                    until [[ -e "$d/go-$index" ]]; do sleep 0.03; done
                    case "$index" in
                        1) emit setup.input running ;;
                        2) emit targets.common succeeded ;;
                        3) emit pub.spm succeeded; emit targets.ios succeeded ;;
                        4) emit targets.android failed ;;
                    esac
                    emit "setup.next.$index" running
                    until [[ -f "$d/next-$index" ]]; do sleep 0.03; done
                    step="$(<"$d/next-$index")"
                    [[ "$step" != done ]] || exit 0
                    emit "targets.$step" running
                    if [[ "$step" == common ]]; then
                        print -r -- HIDDEN_PTY_MARKER
                        emit flutter running
                        emit flutter.sdk succeeded
                        emit flutter succeeded
                    elif [[ "$step" == ios ]]; then
                        emit platforms running
                        emit platforms.ios.xcode succeeded
                        emit platforms succeeded
                        emit pub running
                        emit pub.flutter succeeded
                        emit pub.spm running
                    elif [[ "$step" == android ]]; then
                        emit platforms running
                        emit pub running
                        emit pub.flutter running
                    fi
                done
                exit 98
                """#
                try script.write(to: tools.appendingPathComponent("SetupFlutterProject.zsh"), atomically: true, encoding: .utf8)
                applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
                waitForTerminal()
                func wait(_ condition: () -> Bool, line: Int = #line) {
                    let end = Date().addingTimeInterval(15)
                    while !condition() && Date() < end {
                        RunLoop.current.run(until: Date().addingTimeInterval(0.03))
                    }
                    precondition(condition(), "Queue test timeout \(line)")
                }
                func advance(_ index: Int) {
                    try! Data().write(to: session.appendingPathComponent("go-\(index)"))
                }
                let ios = targetButtons["ios"]!
                let android = targetButtons["android"]!
                precondition(selectedTargets == ["android", "ios"])
                android.performClick(nil)
                if empty {
                    ios.performClick(nil)
                    precondition(selectedTargets.isEmpty && toggle.count == 0)
                } else {
                    precondition(!milestoneScroll.isHidden && visiblePlatformRows.map { $0.name.stringValue } == ["iOS"])
                    android.performClick(nil)
                    window.contentView!.layoutSubtreeIfNeeded()
                    precondition(visiblePlatformRows.map { $0.keys.count } == [5, 3])
                    verifyGrid()
                    let originalSize = window.contentView!.bounds.size
                    window.setContentSize(NSSize(width: 800, height: originalSize.height))
                    window.contentView!.layoutSubtreeIfNeeded()
                    verifyGrid()
                    precondition(phaseTitles.values.allSatisfy { $0.intrinsicContentSize.width <= $0.frame.width })
                    window.setContentSize(originalSize)
                    android.performClick(nil)
                    ios.performClick(nil)
                    precondition(milestoneScroll.isHidden && targetOrder.isEmpty && child == 0)
                    terminalToggle.performClick(nil)
                    ios.performClick(nil)
                    terminalToggle.performClick(nil)
                    precondition(!web.isHidden && !milestoneScroll.isHidden && !hasStarted)
                    precondition(visiblePlatformRows.map { $0.keys.count } == [4])
                }
                start.performClick(nil)
                precondition(child > 0 && ios.isEnabled && android.isEnabled)
                wait { self.programTime.waiting }
                if !empty {
                    precondition(phases.map { $0.0 } == ["common/flutter", "ios/platforms", "ios/pub.flutter", "ios/pub.spm"])
                    precondition(phaseTitles["ios/platforms"]!.stringValue.contains("iOS SDK"))
                    precondition(phaseTitles["ios/pub.spm"]!.stringValue.contains("Swift Package"))
                    let original = columns["ios/platforms"]!
                    let initial = phases.map { $0.0 }
                    android.performClick(nil)
                    window.contentView!.layoutSubtreeIfNeeded()
                    precondition(phases.map { $0.0 } == initial + ["android/java", "android/platforms", "android/gradle", "android/pub"])
                    precondition(visiblePlatformRows.map { $0.name.stringValue } == ["iOS", "Android"])
                    precondition(visiblePlatformRows.map { $0.route.stops.count } == [4, 4])
                    visiblePlatformRows[0].route.checkDash(to: 1, pending: true)
                    visiblePlatformRows[1].route.checkDash(to: 3, pending: true)
                    precondition(visiblePlatformRows[0].frame.maxY <= visiblePlatformRows[1].frame.minY)
                    precondition(phaseTitles["android/java"]?.stringValue == "Java SDK" && phaseTitles["android/platforms"]?.stringValue == "Android SDK")
                    precondition(phaseTitles["ios/platforms"]!.stringValue.contains("iOS SDK") && columns["ios/platforms"] === original)
                    precondition(activeTarget == nil && programTime.waiting && ios.isEnabled && android.isEnabled)
                    android.performClick(nil)
                    precondition(phases.map { $0.0 } == initial && visiblePlatformRows.map { $0.route.stationColumns.count } == [4])
                    precondition(columns["ios/platforms"] === original && phaseTitles["android/java"] == nil)
                    precondition(phaseTitles["ios/pub.spm"]!.stringValue.contains("Swift Package"))
                    let harmony = targetButtons["ohos"]!
                    harmony.performClick(nil)
                    android.performClick(nil)
                    ios.performClick(nil)
                    precondition(plannedTargets == ["ohos", "common", "android"])
                    precondition(visiblePlatformRows.map { $0.name.stringValue } == ["HarmonyOS", "Android"])
                    precondition(phases.map { phaseTitles[$0.0]! } == visiblePlatformRows.flatMap { $0.headings.arrangedSubviews })
                    precondition(phases.map { columns[$0.0]!.enclosingScrollView! } == visiblePlatformRows.flatMap { $0.route.stationColumns })
                    harmony.performClick(nil)
                    android.performClick(nil)
                    precondition(phases.map { $0.0 } == ["common/flutter"])
                    ios.performClick(nil)
                }
                let terminal = web!
                let pid = child
                let saved = terminal.frame
                precondition(terminalToggle.title == "隐藏终端")
                precondition(terminalToggle.convert(terminalToggle.bounds, to: nil).maxX < logs.convert(logs.bounds, to: nil).minX)
                terminalToggle.performClick(nil)
                window.contentView!.layoutSubtreeIfNeeded()
                precondition(web.isHidden && terminalToggle.title == "显示终端")
                precondition(split.dividerThickness == 0 && terminalPane.bounds.height == 0)
                precondition(!inputPrompt.isHidden && inputPrompt.title.contains("等待终端输入"))
                precondition(inputPrompt.attributedTitle.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor == SetupProgress.inputRequired)
                precondition(inputPrompt.frame.height > 0 && inputPrompt.frame.minY >= milestoneScroll.frame.maxY)
                precondition(abs(split.bounds.height - milestoneScroll.frame.height - inputPrompt.frame.height) < 1)
                precondition(!programTime.suspended && child == pid && web.frame == saved)
                languages.selectItem(at: 2)
                preferenceChanged(languages)
                precondition(languages.titleOfSelectedItem == "🇨🇳 繁體中文" && preferences.language == "zh-Hant")
                precondition(terminalToggle.title == "顯示終端")
                precondition(inputPrompt.title.contains("等待終端輸入"))
                advance(1)
                wait { self.states["common/flutter"] == "succeeded" && self.activeTarget == "common" }
                precondition(inputPrompt.isHidden && split.terminalHidden)
                print("PASS: yellow input prompt during hidden terminal confirmation and no automatic reveal")
                let raw = session.appendingPathComponent("terminal.raw.log")
                wait { ((try? String(contentsOf: raw, encoding: .utf8)) ?? "").contains("HIDDEN_PTY_MARKER") }
                precondition(terminal.isHidden && web.frame == saved)
                terminalToggle.performClick(nil)
                window.contentView!.layoutSubtreeIfNeeded()
                precondition(terminalToggle.title == "隱藏終端" && !web.isHidden && web === terminal && child == pid)
                precondition(web.bounds.height >= 180 && split.dividerThickness == 14)
                var found = false
                terminal.evaluateJavaScript("Array.from({length:term.buffer.active.length}, (_,i)=>term.buffer.active.getLine(i).translateToString(true)).join('').includes('HIDDEN_PTY_MARKER')") { result, _ in
                    found = result as? Bool == true
                }
                wait { found }
                languages.selectItem(at: 1)
                preferenceChanged(languages)
                print("PASS: terminal visibility, hidden output and Chinese language flags")
                precondition(ios.isEnabled && android.isEnabled)
                if empty {
                    precondition(phases.count == 1 && targetOrder.isEmpty)
                    window.miniaturize(nil)
                    wait { self.window.isMiniaturized && self.backgroundItem != nil }
                    advance(2)
                } else {
                    let commonEnd = phaseClocks["common/flutter"]!.end
                    ios.performClick(nil)
                    android.performClick(nil)
                    precondition(phaseTitles["android/java"] != nil && phaseClocks["common/flutter"]!.end == commonEnd)
                    android.performClick(nil)
                    ios.performClick(nil)
                    advance(2)
                    wait { self.activeTarget == "ios" && self.states["ios/pub.spm"] == "running" }
                    precondition(!ios.isEnabled && android.isEnabled && self.states["android/pub"] == nil)
                    precondition(self.states["ios/pub.flutter"] == "succeeded" && self.states["android/java"] == nil)
                    precondition(self.phaseClocks["common/flutter"]!.end == commonEnd)
                    window.contentView!.layoutSubtreeIfNeeded()
                    precondition(visiblePlatformRows.map { $0.route.stationColumns.count } == [4])
                    let spm = columns["ios/pub.spm"]!
                    let started = phaseClocks["ios/pub.spm"]!.start
                    let powerFrame = start.frame
                    toggle.performClick(nil)
                    precondition(targetOrder == ["ios", "android", "ohos", "windows"] && toggle.count == 4)
                    precondition(!picker.isHidden && start.frame == powerFrame && ios.state == .on)
                    toggle.performClick(nil)
                    precondition(targetOrder == ["ios"] && toggle.count == 1 && !picker.isHidden)
                    precondition(ios.state == .on && !ios.isEnabled && android.state == .off)
                    precondition(columns["ios/pub.spm"] === spm && phaseClocks["ios/pub.spm"]!.start == started)
                    android.performClick(nil)
                    precondition(targetOrder == ["ios", "android"] && android.isEnabled)
                    precondition(phaseTitles["android/java"] != nil && phaseTitles["android/gradle"] != nil)
                    start.performClick(nil)
                    precondition(programTime.suspended && android.isEnabled)
                    precondition(platformRows["ios"]!.elapsed.stringValue == "耗时：" + targetClocks["ios"]!.elapsed(at: programTime.now))
                    precondition(platformRows["android"]!.elapsed.stringValue == "耗时：—")
                    android.performClick(nil)
                    precondition(targetOrder == ["ios"] && phaseTitles["android/java"] == nil)
                    android.performClick(nil)
                    precondition(columns["ios/pub.spm"] === spm && phaseClocks["ios/pub.spm"]!.start == started)
                    start.performClick(nil)
                    advance(3)
                    wait { self.activeTarget == "android" && self.states["android/pub.flutter"] == "running" }
                    precondition(states["ios/pub.flutter"] == "succeeded" && states["ios/platforms"] == "succeeded")
                    precondition(states["ios/pub.spm"] == "succeeded" && phaseClocks["ios/pub.spm"]?.end != nil)
                    precondition(!android.isEnabled && !ios.isEnabled && self.targetButtons["ohos"]!.isEnabled)
                    precondition(columns.count == 8 && columns["android/java"] != nil && columns["android/gradle"] != nil)
                    precondition(phaseClocks["common/flutter"]!.end == commonEnd && statusLabels["ios/pub.spm"] != nil)
                    platformRows["ios"]!.route.checkDash(to: 1, pending: false)
                    platformRows["ios"]!.route.checkDash(to: 3, pending: false)
                    advance(4)
                }
                wait { self.finished }
                precondition(!toggle.isEnabled && toggle.toolTip == nil && !picker.isHidden)
                precondition(toggle.count == (empty ? 0 : 2))
                precondition(finalCode == 0)
                precondition(start.outcome == (empty ? .complete : .partial))
                precondition(!start.elapsedText.isEmpty && !start.isEnabled && !start.cometIsRotating)
                if empty {
                    precondition(claimedTargets == ["common"] && backgroundItem != nil)
                    precondition(targetButtons["windows"] != nil)
                    showStages(for: ["common", "windows"])
                    precondition(phases.map { $0.0 } == ["common/flutter", "windows/platforms", "windows/pub", "windows/toolchain"])
                    window.deminiaturize(nil)
                    wait { !self.window.isMiniaturized && self.backgroundItem == nil }
                    let podfile = URL(fileURLWithPath: project).appendingPathComponent("ios/Podfile")
                    try Data().write(to: podfile)
                    showStages(for: ["common", "ios"])
                    precondition(phases.map { $0.0 } == ["common/flutter", "ios/platforms", "ios/pub.flutter", "ios/pub.pods", "ios/pub.spm"])
                    renderStage(SetupEvent(id: "platforms.ios.pod-install", parent: "platforms.ios", title: "Pods", state: "running", message: nil), for: "ios")
                    precondition(states["ios/pub.pods"] == "running" && states["ios/platforms"] == "pending", "Unexpected Apple stages: \(states)")
                    try FileManager.default.removeItem(at: podfile)
                    showStages(for: ["common", "ios", "macos", "web", "android", "ohos"],
                               revealAddition: true)
                    window.contentView!.layoutSubtreeIfNeeded()
                    precondition(Set(phases.map { $0.0 }).count == 16)
                    precondition(visiblePlatformRows.map { $0.route.stationColumns.count } == [4,3,2,4,3])
                    verifyGrid()
                    precondition(visiblePlatformRows.map { $0.name.stringValue } == ["iOS","MacOS","Web","Android","HarmonyOS"])
                    precondition(phaseTitles["macos/pub.spm"]!.stringValue != phaseTitles["ios/pub.spm"]!.stringValue)
                    precondition(states["common/flutter"] == "succeeded" && states["ohos/flutter"] == "pending")
                    window.setContentSize(NSSize(width: 800, height: 560))
                    window.contentView!.layoutSubtreeIfNeeded()
                    reveal(platformRows["ohos"]!)
                    verifyGrid()
                    precondition(milestoneScroll.documentVisibleRect.minX == 0 && milestoneScroll.documentVisibleRect.minY > 0)
                    precondition(abs(routeList.frame.width - milestoneScroll.contentView.bounds.width) < 1)
                    precondition(milestoneScroll.documentVisibleRect.maxY >= routeList.frame.height - 1)
                    precondition(phaseTitles.values.allSatisfy { $0.intrinsicContentSize.width <= $0.frame.width })
                    print("PASS: empty selection is Flutter only and optional Pods follow the project")
                } else {
                    precondition(states["android/pub.flutter"] == "failed" && phaseClocks["android/pub.flutter"]?.end != nil)
                    precondition(states["ios/pub.flutter"] == "succeeded" && states["ios/platforms"] == "succeeded")
                    print("PASS: live multi-platform route at intro, pause and platform transition")
                    print("PASS: live queue with preflight edits, paused additions, per-platform lock and preserved Flutter timing")
                }
                window.delegate = nil
                window.close()
                reader?.cancel()
                if master >= 0 { Darwin.close(master); master = -1 }
                try rawLog.close()
                try FileManager.default.removeItem(at: session)
            }

            func verifyCancellationFallback() throws {
                try "#!/bin/zsh\ntrap '' INT\nprint -r -- IGNORING_INTERRUPT_READY\nfor i in {1..400}; do print TICK; /bin/sleep 0.05; done\n".write(to: tools.appendingPathComponent("SetupFlutterProject.zsh"), atomically: true, encoding: .utf8)
                applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
                waitForTerminal()
                let expected = ["android", "ios", "macos", "web"]
                precondition(selectedTargets == expected && toggle.count == 4)
                precondition(targetButtons["ohos"]?.state == .off && targetButtons["windows"]?.state == .off)
                precondition(!milestoneScroll.isHidden && visiblePlatformRows.map { $0.name.stringValue } == ["Android", "iOS", "MacOS", "Web"])
                precondition(!hasStarted && child == 0 && targetClocks.isEmpty && phaseClocks.isEmpty)
                startSelection()
                precondition(targetOrder == expected)
                func wait(line: Int = #line, _ condition: () -> Bool) {
                    let end = Date().addingTimeInterval(15)
                    while !condition() && Date() < end {
                        RunLoop.current.run(until: Date().addingTimeInterval(0.03))
                    }
                    precondition(condition(), "Close action timed out at \(line), minimized=\(window.isMiniaturized), icon=\(backgroundItem != nil)")
                }
                func ticks() -> Int {
                    let log = session.appendingPathComponent("terminal.raw.log")
                    return ((try? String(contentsOf: log, encoding: .utf8)) ?? "").components(separatedBy: "TICK").count - 1
                }
                func closeChoices() -> [SetupCloseButton] {
                    window.performClose(nil)
                    wait { self.closeSheet?.isVisible == true }
                    let panel = closeSheet!
                    let content = panel.contentView!
                    content.layoutSubtreeIfNeeded()
                    let stack = content.subviews.compactMap { $0 as? NSStackView }.first!
                    let buttons = stack.arrangedSubviews.compactMap { $0 as? SetupCloseButton }
                    precondition((stack.arrangedSubviews.first as? NSImageView)?.image != nil)
                    precondition(buttons.map(\.title) == ["最小化到任务栏并后台任务", "完全关闭界面并结束任务"])
                    precondition(buttons[0].fill.blueComponent > buttons[0].fill.redComponent)
                    precondition(buttons[1].fill.redComponent > buttons[1].fill.blueComponent)
                    for button in buttons {
                        precondition(button.attributedTitle.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor == .white)
                        precondition(button.bounds.width > button.attributedTitle.size().width)
                    }
                    let frames = buttons.map { $0.convert($0.bounds, to: nil) }
                    precondition(frames[0].minY > frames[1].maxY && frames[0].width == frames[1].width)
                    return buttons
                }
                var cancelled = false
                let deadline = Date().addingTimeInterval(14)
                while Date() < deadline && !finished {
                    _ = RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.05))
                    let text = String(decoding: (try? Data(contentsOf: session.appendingPathComponent("terminal.raw.log"))) ?? Data(), as: UTF8.self)
                    if text.contains("IGNORING_INTERRUPT_READY"), !cancelled {
                        cancelled = true
                        wait { ticks() >= 2 }
                        let beforeHide = ticks()
                        terminalToggle.performClick(nil)
                        let beforeResize = terminalSize
                        let oldSize = window.contentView!.bounds.size
                        window.setContentSize(NSSize(width: oldSize.width + 24, height: oldSize.height + 32))
                        wait { ticks() >= beforeHide + 6 }
                        precondition(web.isHidden && terminalPane.bounds.height == 0 && terminalSize == beforeResize)
                        precondition(split.bounds.height == split.subviews[0].frame.height)
                        terminalToggle.performClick(nil)
                        wait { self.terminalSize.cols != beforeResize.cols }
                        precondition(!web.isHidden && !programTime.suspended && web.bounds.size == terminalPane.bounds.size)
                        print("PASS: hidden terminal keeps logging across window resize")
                        start.performClick(nil)
                        RunLoop.current.run(until: Date().addingTimeInterval(0.12))
                        let count = ticks()
                        let frozen = programTime.now
                        terminalToggle.performClick(nil)
                        terminalToggle.performClick(nil)
                        RunLoop.current.run(until: Date().addingTimeInterval(0.3))
                        precondition(ticks() == count && frozen == programTime.now && programTime.suspended)
                        closeChoices()[0].performClick(nil)
                        wait { self.window.isMiniaturized && ticks() > count }
                        precondition(!programTime.suspended && !cancellationRequested && !finished)
                        wait { self.backgroundItem != nil }
                        let button = backgroundItem!.button!
                        precondition(button.image != nil && button.toolTip!.contains(projectName))
                        button.performClick(nil)
                        wait { !self.window.isMiniaturized && self.closeSheet == nil && self.backgroundItem == nil }
                        print("PASS: status bar icon restores minimized window")
                        start.performClick(nil)
                        let red = closeChoices()[1]
                        window.delegate = nil
                        window.isReleasedWhenClosed = false
                        red.performClick(nil)
                        precondition(cancellationRequested && requestedClose && !start.isEnabled)
                    }
                }
                guard cancelled, finished, kill(child, 0) != 0 else { fatalError("Cancellation did not stop and reap the owned PTY child") }
                precondition(start.outcome == .cancelled && !start.elapsedText.isEmpty && inputPrompt.isHidden)
                precondition(!window.isVisible)
                print("PASS: pause, background, resume and close")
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
        try test.verifyEmbeddedTerminal()
        let fullProject = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent("full-project")
        let cancelTest = try SetupProjectWindow(project: fullProject.path,
                                               tools: URL(fileURLWithPath: CommandLine.arguments[2]),
                                               defaults: defaults)
        defaults.set("zh-Hans", forKey: "language")
        try cancelTest.verifyCancellationFallback()
        for empty in [true, false] {
            let live = try SetupProjectWindow(project: CommandLine.arguments[1], tools: URL(fileURLWithPath: CommandLine.arguments[2]), defaults: defaults)
            try live.verifyLiveSelection(empty: empty)
        }
        defaults.set("zh-Hans", forKey: "language")
        let rn = try SetupProjectWindow(project: CommandLine.arguments[1],
                                        tools: URL(fileURLWithPath: CommandLine.arguments[2]),
                                        kind: .reactNative,
                                        defaults: defaults)
        try rn.verifyRN()
      SWIFT
      # Only the encoded key path is used; avoid a redundant synthetic key sequence.
      main = File.join(directory, 'main.swift')
      File.write(main, source + harness)
      binary = File.join(directory, 'window-tests')
      out, err, status = Open3.capture3('/usr/bin/xcrun', 'swiftc', main, '-o', binary)
      assert status.success?, out + err
      out, err, status = Open3.capture3(binary, directory, tools)
      assert status.success?, out + err
      assert_includes out, 'PASS: empty selection is Flutter only'
      assert_includes out, 'PASS: select all available platforms'
      assert_includes out, 'PASS: aligned platform preview'
      assert_includes out, 'PASS: platform completion color'
      assert_includes out, 'PASS: live queue'
      assert_includes out, 'PASS: terminal visibility'
      assert_includes out, 'PASS: hidden terminal keeps logging'
      assert_includes out, 'PASS: live multi-platform route'
      assert_includes out, 'PASS: status bar icon'
      assert_includes out, 'PASS: fixed header'
      assert_includes out, 'PASS: pending rows collapse and stage colors'
      assert_includes out, 'PASS: pause, background, resume and close'
      assert_includes out, 'PASS: terminal Command+C, Command+A and empty selection'
      assert_includes out, 'PASS: real WKWebView + PTY'
      assert_includes out, 'PASS: Ctrl+C ignored branch'
      assert_includes out, 'PASS: comet lifecycle'
      assert_includes out, 'PASS: compact session clock'
      assert_includes out, 'PASS: frozen duration and actual setup outcome'
      assert_includes out, 'PASS: yellow input prompt'
      assert_includes out, 'PASS: RN common, Android and iOS, shared PTY and live dashed connectors'
      assert_includes out, 'PASS: green Gradle'
      assert_includes out, 'PASS: independent stage scrolling'
      assert_includes out, 'PASS: platform list and stage route'
      assert_includes out, 'PASS: real NSSplitView'
      assert_includes out, 'PASS: separate titles, compact content height'
      refute File.exist?(File.join(directory, 'NEVER'))
    end
  end
end
