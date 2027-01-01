# frozen_string_literal: true
# Jobs：隔离验证真实功能行命中与原生按钮输入；不运行安装器或注册扩展。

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
require 'fileutils'
require 'digest'
require 'json'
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
require 'tmpdir'
require 'fileutils'
require 'digest'
require 'json'

class ManagerFeatureRowTests < Minitest::Test
  ROOT = File.expand_path('../..', __dir__)

  # 使用真实窗口派发鼠标，并为原生NSButton预排mouseup以完成tracking。
  def test_real_row_hit_testing_and_native_checkbox_actions
    original = File.read(ENV.fetch('JOBS_FINDER_PANEL_TEST_SOURCE', File.join(ROOT, '管理面板/SelectFinderExtensionFeatures.swift')))
    marker = %r{// MARK: - Entry point.*?// MARK: - Feature catalog}m
    assert_match marker, original, 'refuse to compile the production interactive entrypoint'
    source = original.sub(marker, '')
    harness = <<~'SWIFT'
      var checks = 0
      var eventSequence = 100
      func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
          checks += 1
          if !condition() {
              FileHandle.standardError.write(Data("FAILED: \(message)\n".utf8))
              exit(1)
          }
      }
      func pump() { RunLoop.current.run(until: Date().addingTimeInterval(0.015)) }
      func mouse(_ type: NSEvent.EventType, _ point: NSPoint, in window: NSWindow) -> NSEvent {
          eventSequence += 1
          return NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                                   timestamp: ProcessInfo.processInfo.systemUptime,
                                   windowNumber: window.windowNumber, context: nil,
                                   eventNumber: eventSequence, clickCount: 1,
                                   pressure: type == .leftMouseUp ? 0 : 1)!
      }
      final class RowActionProbe: NSObject {
          var count = 0
          var forward: ((NSButton) -> Void)?
          @objc func activated(_ sender: NSButton) { count += 1; forward?(sender) }
      }
      extension FeatureSelectionController {
          // 把待测行放在视口下部，避开真实吸顶标题覆盖的区域。
          func reveal(_ button: NSButton) {
              let scroll = featureScrollView!
              let document = featureDocument!
              let center = button.convert(NSPoint(x: 0, y: button.bounds.midY), to: document).y
              let offset = min(44, scroll.contentSize.height * 0.3)
              let y = max(0, min(document.bounds.height - scroll.contentSize.height, center - offset))
              scroll.contentView.scroll(to: NSPoint(x: 0, y: y))
              scroll.reflectScrolledClipView(scroll.contentView)
              document.updatePinnedHeaders()
              window!.makeKeyAndOrderFront(nil)
              pump()
          }
          func hit(_ point: NSPoint) -> NSView? {
              let content = window!.contentView!
              let inParent = content.superview!.convert(point, from: nil)
              return content.hitTest(inParent)
          }
          // 让NSWindow走原生命中；未被cell tracking消费的mouseup再交给window。
          func click(_ point: NSPoint) {
              let w = window!
              let down = mouse(.leftMouseDown, point, in: w)
              let up = mouse(.leftMouseUp, point, in: w)
              expect(down.window === w && up.window === w, "mouse fixture belongs to the actual window")
              NSApplication.shared.postEvent(up, atStart: true)
              w.sendEvent(down)
              if let pending = NSApplication.shared.nextEvent(matching: .leftMouseUp, until: Date(), inMode: .eventTracking, dequeue: true) {
                  w.sendEvent(pending)
              }
              pump()
          }
          private func point(_ role: String, button: NSButton, column: ManagerFeatureColumn, status: NSTextField, icon: NSImageView) -> NSPoint {
              let local: NSPoint
              switch role {
              case "checkbox": local = NSPoint(x: button.frame.minX + 7, y: button.frame.midY)
              case "title": local = NSPoint(x: button.frame.minX + min(60, button.frame.width - 5), y: button.frame.midY)
              case "status": local = NSPoint(x: status.frame.midX, y: status.frame.midY)
              case "icon": local = NSPoint(x: icon.frame.midX, y: icon.frame.midY)
              default:
                  expect(icon.frame.minX > button.frame.maxX, "real row retains a blank gap before status icons")
                  local = NSPoint(x: (button.frame.maxX + icon.frame.minX) / 2, y: button.frame.midY)
              }
              return column.convert(local, to: nil)
          }

          // 检查实际绘制的图标，空白 NSImage 也要判为缺失。
          private func iconData(_ button: NSButton) -> Data {
              guard let data = button.image?.tiffRepresentation,
                    let bitmap = NSBitmapImageRep(data: data) else {
                  return Data()
              }
              for y in 0..<bitmap.pixelsHigh {
                  for x in 0..<bitmap.pixelsWide {
                      let color = bitmap.colorAt(x: x,
                                                 y: y)
                      if (color?.alphaComponent ?? 0) > 0.5 {
                          return data
                      }
                  }
              }
              return Data()
          }

          func verifyMenuSections(
              _ size: NSSize,
              root: URL
          ) {
              featureOrder.url = root.appendingPathComponent(UUID().uuidString + "/feature-order.conf")
              buildWindow(screenSize: size)
              defer { window?.orderOut(nil) }
              expect(featureBoxes.count == 18 && checkboxes.count == 226,
                     "exercise the full management catalog")
              for group in FeatureGroup.all {
                  let box = featureBoxes[group.identifier]!
                  let column = box.contentView as! ManagerFeatureColumn
                  let edit = box.groupHeader!.editButton
                  let editWidth = edit.frame.width
                  let writingHand = iconData(edit)
                  expect(edit.title == "编辑" && edit.imagePosition == .imageLeading && !writingHand.isEmpty,
                         "\(group.identifier) ✍️ precedes 编辑")
                  expect(editWidth > 0 && editWidth <= 76,
                         "\(group.identifier) compact Chinese button width, got \(editWidth) pt")
                  toggleRowEditing(edit)
                  let checkmark = iconData(edit)
                  expect(column.editingRows && edit.title == "完成" && edit.imagePosition == .imageLeading,
                         "\(group.identifier) ✅ precedes 完成")
                  expect(!checkmark.isEmpty && checkmark != writingHand,
                         "\(group.identifier) Done and Edit have distinct visible icons")
                  expect(edit.frame.width == editWidth,
                         "\(group.identifier) button width stays fixed while editing")
                  if group.identifier == "general" {
                      print("zh-Hans \(Int(size.width)) pt layout: Edit \(editWidth) pt, Done \(edit.frame.width) pt")
                  }
                  expect(column.rows.count == group.identifiers.count,
                         "\(group.identifier) all rows present")
                  for (index, row) in column.rows.enumerated() {
                      let id = row.button.identifier!.rawValue
                      expect(!row.up.isHidden && row.up.isEnabled == (index > 0),
                             "\(id) up disabled only on first row")
                      expect(!row.down.isHidden && row.down.isEnabled == (index + 1 < column.rows.count),
                             "\(id) down disabled only on last row")
                  }
                  toggleRowEditing(edit)
                  expect(!column.editingRows && edit.title == "编辑" && edit.imagePosition == .imageLeading
                         && iconData(edit) == writingHand && edit.frame.width == editWidth,
                         "\(group.identifier) restores edit icon and width")
              }
              let swaps = [
                  ("general", "command-shortcut-create", "open-readme"),
                  ("general", "open-readme", "project-website"),
                  ("general", "terminal_open", "send-to"),
                  ("general", "codegraph_bootstrap", "disk-space-info"),
                  ("git", "git-filter", "git-pull"),
                  ("simulators", "harmony-simulator-create", "android-simulator-repair"),
                  ("frontend-harmony", "frontend-harmony-open-deveco", "frontend-harmony-configure")
              ]
              for (group, first, second) in swaps {
                  let box = featureBoxes[group]!
                  let column = box.contentView as! ManagerFeatureColumn
                  toggleRowEditing(box.groupHeader!.editButton)
                  let ids = column.rows.map { $0.button.identifier!.rawValue }
                  let source = ids.firstIndex(of: first) ?? ids.count
                  expect(source + 1 < ids.count && ids[source + 1] == second,
                         "\(first) and \(second) begin adjacent")
                  var expected = ids
                  expected.swapAt(source,
                                  source + 1)
                  let row = column.rows[source]
                  row.down.performClick(nil)
                  expect(column.rows.map { $0.button.identifier!.rawValue } == expected,
                         "\(first) crosses previous category boundary")
                  expect(visibleGroups.first { $0.identifier == group }!.identifiers == expected,
                         "\(first) stays moved after reload")
                  row.up.performClick(nil)
                  expect(visibleGroups.first { $0.identifier == group }!.identifiers == ids,
                         "\(first) moves back one slot")
                  toggleRowEditing(box.groupHeader!.editButton)
              }
              let column = featureBoxes["general"]!.contentView as! ManagerFeatureColumn
              column.setEditingRows(true)
              let first = column.rows[0]
              let point = NSPoint(x: 4,
                                  y: first.button.frame.midY + 1)
              let proposal = column.rowDrop(source: column,
                                            identifier: "permanent-delete",
                                            point: point)
              expect(proposal?.from == column.rows.count - 1 && proposal?.to == 0,
                     "one section supports last-to-first insertion")
              expect(column.moveRow(from: proposal!.from,
                                    to: proposal!.to),
                     "cross-category insertion committed")
              expect(visibleGroups.first { $0.identifier == "general" }!.identifiers.first == "permanent-delete",
                     "insertion survives reopening")
              expect(!column.rows[0].up.isEnabled && first.up.isEnabled && first.down.isEnabled,
                     "edge state follows the new row positions")
              expect(checkedIdentifiers().isEmpty,
                     "reordering leaves all selections untouched")
          }

          // 取按钮左侧底色，避免箭头和边缘抗锯齿影响判断。
          private func buttonFill(_ button: NSButton) -> NSColor {
              let bitmap = button.bitmapImageRepForCachingDisplay(in: button.bounds)!
              button.cacheDisplay(in: button.bounds,
                                  to: bitmap)
              return bitmap.colorAt(x: bitmap.pixelsWide / 5,
                                    y: bitmap.pixelsHigh / 2)!.usingColorSpace(.sRGB)!
          }

          func verifyOrdering(
              _ size: NSSize,
              root: URL
          ) {
              featureOrder.url = root.appendingPathComponent(UUID().uuidString + "/feature-order.conf")
              buildWindow(screenSize: size)
              window!.makeKeyAndOrderFront(nil)
              defer { window?.orderOut(nil) }
              let box = featureBoxes["language-rust"]!
              let edit = box.groupHeader!.editButton
              let column = box.contentView as! ManagerFeatureColumn
              let other = featureBoxes["language-go"]!.contentView as! ManagerFeatureColumn
              let first = column.rows[0]
              let second = column.rows[1]
              let third = column.rows[2]
              let original = column.rows.map { $0.button }
              let defaults = FeatureGroup.all.flatMap { $0.identifiers }
              let previousOrder = root.appendingPathComponent(UUID().uuidString)
              let legacy = defaults.filter { $0 != "git-filter" && $0 != "project-website" }.joined(separator: "\n")
              try! legacy.write(to: previousOrder,
                                atomically: true,
                                encoding: .utf8)
              let migrated = try! ManagerFeatureOrder(url: previousOrder).groups()
              expect(migrated.flatMap { $0.identifiers } == defaults, "older preferences retain the new Git filter and website positions")
              expect((try! String(contentsOf: previousOrder, encoding: .utf8)) == legacy, "reading an old order never writes to it")
              expect(edit.title == "编辑" && !column.editingRows && first.up.isHidden,
                     "editing is initially off")
              expect(!first.status.isHidden && !first.icon.isHidden,
                     "ordinary selection status visible")
              expect(first.status.textColor == NSColor.secondaryLabelColor,
                     "unselected status is gray")
              let log = logHeading!
              expect(followLogButton!.frame.minX == log.frame.maxX + 8,
                     "Auto-scroll immediately follows the live log heading")
              first.button.performClick(nil)
              expect(first.status.textColor == NSColor.systemBlue,
                     "selected status is blue")
              let selections = checkedIdentifiers()
              let center = NSPoint(x: edit.bounds.midX,
                                   y: edit.bounds.midY)
              let editPoint = edit.convert(center,
                                           to: nil)
              expect(hit(editPoint) === edit,
                     "edit button is reachable in the real header")
              click(editPoint)
              expect(edit.title == "完成" && column.editingRows && !other.editingRows,
                     "edit mode is scoped to the clicked group")
              expect(first.status.isHidden && first.icon.isHidden && !first.up.isHidden && !first.down.isHidden,
                     "arrows replace selection status")
              expect(!first.up.isEnabled && first.down.isEnabled && !third.down.isEnabled,
                     "edge arrows are disabled")
              let green = buttonFill(second.up)
              let yellow = buttonFill(second.down)
              expect(green.greenComponent > 0.8 && green.greenComponent > max(green.redComponent, green.blueComponent) + 0.05,
                     "light green up arrow background \(green)")
              expect(min(yellow.redComponent, yellow.greenComponent) > max(0.8, yellow.blueComponent + 0.1),
                     "light yellow down arrow background \(yellow)")
              expect(!column.moveRow(from: 0, to: -1), "reject move above the first row")
              reveal(first.button)
              let downPoint = first.down.convert(NSPoint(x: first.down.bounds.midX, y: first.down.bounds.midY), to: nil)
              expect(hit(downPoint) === first.down, "arrow is reachable \(downPoint) hit=\(String(describing: hit(downPoint))) frame=\(column.visibleRect) local=\(first.down.frame)")
              click(downPoint)
              expect(column.rows.map { $0.button } == [second.button, first.button, third.button], "arrow moves a single row by one slot")
              expect(first.button.frame.midY < second.button.frame.midY && first.up.isEnabled, "row geometry and controls follow the move")
              let previous = try! featureOrder.groups()
              let flat = previous.flatMap { $0.identifiers }
              expect(flat.count == defaults.count && Set(flat) == Set(defaults), "all groups and unselected items were persisted")
              let positions = defaults.indices.filter { defaults[$0] == "language-rust-doctor" || defaults[$0] == "language-rust-run" }
              var expected = defaults
              expected.swapAt(positions[0], positions[1])
              expect(flat == expected, "scoped ordering preserves hidden sibling slots and all other groups")
              first.up.performClick(nil)
              expect(column.rows.map { $0.button } == original, "up restores previous position")
              let id = first.button.identifier!.rawValue
              let point = NSPoint(x: 4, y: third.button.frame.minY)
              expect(column.rowDrop(source: other, identifier: id, point: point) == nil, "cross-group row drops rejected")
              expect(column.rowDrop(source: column, identifier: id, point: .init(x: -1, y: point.y)) == nil, "outside drops rejected")
              let drop = column.rowDrop(source: column, identifier: id, point: point)!
              expect(drop.from == 0 && drop.to == 2 && column.bounds.contains(drop.indicator), "drop after the last row")
              expect(column.moveRow(from: drop.from, to: drop.to), "drop committed")
              let reverse = column.rowDrop(source: column, identifier: id, point: .init(x: 5, y: second.button.frame.maxY))!
              expect(reverse.from == 2 && reverse.to == 0, "upward insertion uses the destination midpoint")
              expect(visibleGroups.first { $0.identifier == "language-rust" }!.identifiers == ["language-rust-run", "language-rust-test", "language-rust-doctor"], "reopening reads the saved order")
              edit.performClick(nil)
              expect(!column.editingRows && edit.title == "编辑" && first.up.isHidden && !first.status.isHidden && !first.icon.isHidden, "done restores the exact selection")
              expect(!column.moveRow(from: 2, to: 0) && checkedIdentifiers() == selections, "reorder never runs a checkbox action")
              expect(first.status.textColor == NSColor.systemBlue, "blue survives edits")
              reveal(first.button)
              let statusPoint = first.icon.convert(NSPoint(x: first.icon.bounds.midX, y: first.icon.bounds.midY), to: nil)
              click(statusPoint)
              expect(first.button.state == .off && first.status.textColor == NSColor.secondaryLabelColor, "trailing circle toggles and restores gray")
              let sentinel = root.appendingPathComponent(UUID().uuidString)
              try! "do not overwrite".write(to: sentinel, atomically: true, encoding: .utf8)
              let link = root.appendingPathComponent(UUID().uuidString)
              try! FileManager.default.createSymbolicLink(at: link, withDestinationURL: sentinel)
              let invalid = ManagerFeatureOrder(url: link)
              expect((try? invalid.save([id], in: "language-rust")) == nil, "symlink order file is rejected")
              expect((try? String(contentsOf: sentinel)) == "do not overwrite", "symlink target preserved")
          }

          func verifyRows(_ screen: NSSize, root: URL) {
              featureOrder.url = root.appendingPathComponent(UUID().uuidString)
              buildWindow(screenSize: screen)
              window!.makeKeyAndOrderFront(nil)
              NSApplication.shared.activate(ignoringOtherApps: true)
              defer { worker = nil; window?.orderOut(nil) }
              let identifier = "git-pull"
              let button = checkboxes.first { $0.option.identifier == identifier }!.button
              let column = button.superview as! ManagerFeatureColumn
              let status = statusLabels[identifier]!
              let icon = statusIcons[identifier]!
              let probe = RowActionProbe()
              let originalTarget = button.target
              let originalAction = button.action!
              probe.forward = { sender in
                  expect(NSApplication.shared.sendAction(originalAction, to: originalTarget, from: sender), "row forwards the original selection action")
              }
              button.target = probe
              button.action = #selector(RowActionProbe.activated(_:))
              defer { button.target = originalTarget; button.action = originalAction }
              func reset() {
                  worker = nil; featureStates.removeAll(); logURL = nil
                  clearAllClicked()
              }
              func single(_ role: String) {
                  reset(); reveal(button)
                  let target = point(role, button: button, column: column, status: status, icon: icon)
                  let receiver = hit(target)
                  if role == "checkbox" || role == "title" {
                      expect(receiver === button || receiver?.isDescendant(of: button) == true, "native checkbox and title keep their original mouse target")
                  } else { expect(receiver === column, "ordinary \(role) routes to the row interaction owner") }
                  let before = probe.count
                  click(target)
                  expect(probe.count == before + 1 && button.state == .on, "\(role) activates exactly once")
                  expect(checkedIdentifiers() == [identifier], "row click selects only its own feature")
                  let expectedSummary = preferences.text("已选 1 / \(checkboxes.count) 项；空选不能执行，切换操作保留勾选。")
                  expect(summaryLabel!.stringValue == expectedSummary, "row click refreshes localized selection count: \(summaryLabel!.stringValue), expected \(expectedSummary)")
              }
              for language in ManagerPanelPreferences.languages where language != "system" {
                  preferences.language = language
                  preferences.theme = language == "bo" ? "dark" : "light"
                  applyPanelPreferences()
                  for role in ["checkbox", "title", "status", "icon", "blank"] { single(role) }
              }
              preferences.language = "zh-Hans"; applyPanelPreferences()
              reset(); reveal(button)
              let accessible = NSAccessibility.unignoredDescendant(of: button) as! NSButtonCell
              expect(accessible.accessibilityRole() == .checkBox && accessible.isAccessibilityEnabled(), "native unignored checkbox accessibility remains enabled")
              let beforeAX = probe.count
              _ = accessible.accessibilityPerformPress()
              expect(button.state == .on && probe.count == beforeAX + 1, "native accessibility press toggles once")
              reset(); reveal(button)
              expect(window!.makeFirstResponder(button), "checkbox remains a native keyboard responder")
              let keyDown = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                                            windowNumber: window!.windowNumber, context: nil, characters: " ",
                                            charactersIgnoringModifiers: " ", isARepeat: false, keyCode: 49)!
              let keyUp = NSEvent.keyEvent(with: .keyUp, location: .zero, modifierFlags: [], timestamp: 0,
                                          windowNumber: window!.windowNumber, context: nil, characters: " ",
                                          charactersIgnoringModifiers: " ", isARepeat: false, keyCode: 49)!
              NSApplication.shared.postEvent(keyUp, atStart: true)
              let beforeKey = probe.count
              window!.sendEvent(keyDown)
              if let pending = NSApplication.shared.nextEvent(matching: .keyUp, until: Date(), inMode: .eventTracking, dequeue: true) { window!.sendEvent(pending) }
              pump()
              expect(button.state == .on && probe.count == beforeKey + 1, "native Space key toggles once: state=\(button.state.rawValue), actions=\(probe.count-beforeKey), first=\(String(describing:window!.firstResponder)), key=\(window!.isKeyWindow), active=\(NSApplication.shared.isActive)")
              reset(); reveal(button)
              let blank = point("blank", button: button, column: column, status: status, icon: icon)
              let down = mouse(.leftMouseDown, blank, in: window!)
              let up = mouse(.leftMouseUp, blank, in: window!)
              let beforeCanceled = probe.count
              column.mouseDown(with: down)
              column.mouseDragged(with: mouse(.leftMouseDragged, NSPoint(x: blank.x + 4, y: blank.y), in: window!))
              column.mouseUp(with: up)
              expect(button.state == .off && probe.count == beforeCanceled, "4px drag cancels row activation even after returning")
              column.mouseDown(with: down)
              column.mouseUp(with: mouse(.leftMouseUp, NSPoint(x: blank.x + 4, y: blank.y), in: window!))
              expect(button.state == .off, "release distance alone also cancels a drag")
              column.mouseDown(with: down)
              let cg = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: 0, wheel2: 0, wheel3: 0)!
              cg.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
              column.scrollWheel(with: NSEvent(cgEvent: cg)!)
              column.mouseUp(with: up)
              expect(button.state == .off && probe.count == beforeCanceled, "native wheel cancels pending activation")
              reveal(button)
              let currentBlank = point("blank", button: button, column: column, status: status, icon: icon)
              let currentDown = mouse(.leftMouseDown, currentBlank, in: window!)
              let currentUp = mouse(.leftMouseUp, currentBlank, in: window!)
              column.mouseDown(with: currentDown)
              worker = Process(); refreshSelectionState()
              column.mouseUp(with: currentUp)
              expect(button.state == .off && probe.count == beforeCanceled, "task beginning between press and release cannot select")
              column.mouseDown(with: currentDown); column.mouseUp(with: currentUp)
              _ = accessible.accessibilityPerformPress()
              expect(button.state == .off && probe.count == beforeCanceled, "busy row and native AX cannot bypass disabled state")
              worker = nil; refreshSelectionState()
              reveal(button)
              let beforeHidden = probe.count
              let hiddenPoint = point("blank", button: button, column: column, status: status, icon: icon)
              window!.resignKey()
              column.mouseDown(with: mouse(.leftMouseDown, hiddenPoint, in: window!))
              sendPanelToBackground()
              restorePanelWindow()
              column.mouseUp(with: mouse(.leftMouseUp, hiddenPoint, in: window!))
              expect(button.state == .off && probe.count == beforeHidden, "background and restore cannot commit a press from an already non-key window")
              let alien = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 100, height: 100), styleMask: [.titled], backing: .buffered, defer: false)
              column.mouseDown(with: currentDown)
              column.mouseUp(with: mouse(.leftMouseUp, currentBlank, in: alien))
              expect(button.state == .off, "mouseup from a different window cannot commit")
              for cancel in ["focus", "resize", "layout"] {
                  reveal(button)
                  let p = point("blank", button: button, column: column, status: status, icon: icon)
                  column.mouseDown(with: mouse(.leftMouseDown, p, in: window!))
                  if cancel == "focus" { windowDidResignKey(Notification(name: NSWindow.didResignKeyNotification, object: window)) }
                  else if cancel == "resize" { windowDidResize(Notification(name: NSWindow.didResizeNotification, object: window)) }
                  else { layoutFeatureGroups() }
                  column.mouseUp(with: mouse(.leftMouseUp, p, in: window!))
                  expect(button.state == .off && probe.count == beforeCanceled, "\(cancel) invalidates an old row press")
              }
              let ownRow = column.rows.first { $0.button === button }!
              let border = button.frame.midY - max(ownRow.height, button.frame.height) / 2 - column.rowSpacing / 2
              let localBlankX = column.convert(currentBlank, from: nil).x
              let justInside = column.convert(NSPoint(x: localBlankX, y: border + 0.5), to: nil)
              let neighboring = column.convert(NSPoint(x: localBlankX, y: border - 0.5), to: nil)
              column.mouseDown(with: mouse(.leftMouseDown, justInside, in: window!))
              column.mouseDragged(with: mouse(.leftMouseDragged, neighboring, in: window!))
              column.mouseDragged(with: mouse(.leftMouseDragged, justInside, in: window!))
              column.mouseUp(with: mouse(.leftMouseUp, justInside, in: window!))
              expect(button.state == .off && probe.count == beforeCanceled, "crossing another row then returning under 4px still cancels")
              let lastRow = column.rows.min { $0.button.frame.midY < $1.button.frame.midY }!
              let lastButton = lastRow.button
              clearAllClicked()
              let localX = column.bounds.maxX - 1
              let inside = column.convert(NSPoint(x: localX, y: column.bounds.minY + 0.5), to: nil)
              let outside = column.convert(NSPoint(x: localX, y: column.bounds.minY - 1.5), to: nil)
              column.mouseDown(with: mouse(.leftMouseDown, inside, in: window!))
              column.mouseUp(with: mouse(.leftMouseUp, outside, in: window!))
              expect(lastButton.state == .off, "half-spacing outside the column never commits")
              column.mouseDown(with: mouse(.leftMouseDown, inside, in: window!))
              column.mouseDragged(with: mouse(.leftMouseDragged, outside, in: window!))
              column.mouseDragged(with: mouse(.leftMouseDragged, inside, in: window!))
              column.mouseUp(with: mouse(.leftMouseUp, inside, in: window!))
              expect(lastButton.state == .off, "leaving bounds and returning under 4px still cancels")
              reset(); reveal(button)
              var logActions = 0
              logURL = root.appendingPathComponent("missing-log-never-opens-Terminal")
              logErrorPresenter = { _ in logActions += 1 }
              featureStates[identifier] = "failed"
              refreshExecutionState()
              let logPoint = point("status", button: button, column: column, status: status, icon: icon)
              expect(hit(logPoint) === status, "enabled failure link retains the real NSTextField target")
              let beforeLog = probe.count
              click(logPoint)
              expect(logActions == 1 && probe.count == beforeLog && button.state == .off, "failure link invokes its independent action without selecting")
              worker = Process(); refreshSelectionState(); reveal(button)
              click(point("status", button: button, column: column, status: status, icon: icon))
              expect(logActions == 2 && probe.count == beforeLog && button.state == .off, "failure diagnostics stay usable while feature selection is busy")
              worker = nil; featureStates.removeAll(); logURL = nil; refreshSelectionState()
              single("blank")
              let selected = checkedIdentifiers()
              let oldButton = button
              let originalColumnWidth = column.bounds.width
              expect(moveFeatureGroup("git", toColumn: 1, before: nil), "production group movement succeeds")
              expect(checkboxes.first { $0.option.identifier == identifier }!.button === oldButton && checkedIdentifiers() == selected, "group movement reuses controls and preserves selection")
              expect(column.bounds.width >= originalColumnWidth - 1, "equal-column relayout retains full row width")
              single("status")
              let box = featureBoxes["git"]!
              let header = box.groupHeader!
              let document = featureDocument!
              let scroll = featureScrollView!
              let headerTop = column.convert(box.groupHeaderFrame, to: document).maxY
              let headerOffset = max(0, min(document.bounds.height - scroll.contentSize.height,
                                            headerTop - scroll.contentSize.height + 6))
              scroll.contentView.scroll(to: NSPoint(x: 0, y: headerOffset))
              scroll.reflectScrolledClipView(scroll.contentView)
              document.updatePinnedHeaders()
              pump()
              let headerRect = header.convert(header.bounds, to: document)
              let cardRect = box.bodyBox.convert(box.bodyBox.bounds, to: document)
              expect(abs(headerRect.minX - cardRect.minX) < 0.5 && abs(headerRect.maxX - cardRect.maxX) < 0.5,
                     "group header aligns with both outer card edges")
              let headerCheckX = header.checkbox.convert(.zero, to: document).x
              let rowCheckX = button.convert(.zero, to: document).x
              expect(abs(headerCheckX - rowCheckX) < 0.5, "group and row checkboxes retain the same left edge")
              let titlePoint = header.convert(NSPoint(x: header.titleField.frame.midX, y: header.bounds.midY), to: nil)
              let countPoint = header.convert(NSPoint(x: header.summary.frame.midX, y: header.bounds.midY), to: nil)
              let backgroundPoint = header.convert(NSPoint(x: header.titleField.frame.midX, y: 1), to: nil)
              let checkboxPoint = header.checkbox.convert(NSPoint(x: header.checkbox.bounds.midX, y: header.checkbox.bounds.midY), to: nil)
              let handlePoint = header.convert(NSPoint(x: header.dragHandleTrailingX - 4, y: header.bounds.midY), to: nil)
              let ringRight = icon.convert(NSPoint(x: icon.bounds.maxX, y: icon.bounds.midY), to: nil).x
              let rightDot = header.convert(NSPoint(x: header.dragHandleTrailingX, y: header.bounds.midY), to: nil).x
              expect(abs(ringRight - rightDot) <= 2, "rightmost handle dot aligns with the right edge of the status indicator")
              expect(hit(titlePoint) === header && hit(handlePoint) === header, "group title and drag handle are reachable")
              expect(header.checkbox.state == .mixed, "a partially selected group stays mixed")
              expect(featureBoxes.values.allSatisfy { $0.groupHeader?.iconLabel.stringValue.isEmpty == false },
                     "every displayed group has an icon")
              expect(featureBoxes["flutter"]?.title == "Flutter 工具", "Flutter group title omits the submenu suffix")
              let animationKey = "groupSelectionFeedback"
              let groupIcon = header.iconLabel
              let originalIconFrame = groupIcon.frame
              let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
              func expectIconFeedback(_ input: String) {
                  let animation = groupIcon.layer?.animation(forKey: animationKey)
                  if reduceMotion {
                      expect(animation == nil, "\(input) respects Reduce Motion")
                  } else {
                      expect(animation?.repeatCount == 0 && animation?.repeatDuration == 0,
                             "\(input) runs one icon animation")
                  }
                  expect(groupIcon.frame == originalIconFrame, "\(input) leaves icon layout unchanged")
                  groupIcon.layer?.removeAnimation(forKey: animationKey)
              }
              expect(groupIcon.layer?.animation(forKey: animationKey) == nil, "leaf selection does not animate the group icon")
              let beforeHeader = probe.count
              click(handlePoint)
              expect(checkedIdentifiers() == [identifier], "clicking the drag handle preserves selection")
              expect(groupIcon.layer?.animation(forKey: animationKey) == nil, "clicking the drag handle does not animate the group icon")
              click(titlePoint)
              expect(Set(checkedIdentifiers()) == Set([identifier, "git-rollback"]) && header.checkbox.state == .on,
                     "clicking the group title selects the whole partially selected group")
              expectIconFeedback("group title selection")
              refreshSelectionState()
              expect(groupIcon.layer?.animation(forKey: animationKey) == nil, "refresh does not replay group feedback")
              click(countPoint)
              expect(checkedIdentifiers().isEmpty && header.checkbox.state == .off, "clicking the group count clears the group")
              expectIconFeedback("group count deselection")
              click(checkboxPoint)
              expect(Set(checkedIdentifiers()) == Set([identifier, "git-rollback"]), "clicking the group checkbox selects the group")
              expectIconFeedback("group checkbox selection")
              click(checkboxPoint)
              expect(checkedIdentifiers().isEmpty, "clicking the group checkbox again clears the group")
              expectIconFeedback("group checkbox deselection")
              click(backgroundPoint)
              expect(Set(checkedIdentifiers()) == Set([identifier, "git-rollback"]), "clicking the blue background selects the group")
              expectIconFeedback("group background selection")
              click(backgroundPoint)
              expect(checkedIdentifiers().isEmpty, "clicking the blue background again clears the group")
              expectIconFeedback("group background deselection")
              worker = Process(); refreshSelectionState()
              click(titlePoint)
              expect(checkedIdentifiers().isEmpty && !header.checkbox.isEnabled, "busy group title preserves locked selection")
              expect(groupIcon.layer?.animation(forKey: animationKey) == nil, "busy group title does not animate the icon")
              worker = nil; refreshSelectionState()
              header.animateSelection(isSelected: true, reduceMotion: false)
              expect(groupIcon.layer?.animation(forKey: animationKey) != nil, "group feedback can animate on the icon layer")
              header.animateSelection(isSelected: true, reduceMotion: true)
              expect(groupIcon.layer?.animation(forKey: animationKey) == nil, "Reduce Motion clears ongoing group feedback")
              expect(probe.count == beforeHeader, "group interactions do not dispatch the individual row action")
              print("rows \(Int(screen.width)) checks complete")
          }

          func verifyGroupSelectionIcons(
              _ screen: NSSize,
              root: URL
          ) {
              featureOrder.url = root.appendingPathComponent(UUID().uuidString)
              buildWindow(screenSize: screen)
              window!.makeKeyAndOrderFront(nil)
              defer { window?.orderOut(nil) }
              let document = featureDocument!
              let scroll = featureScrollView!
              let animationKey = "groupSelectionFeedback"
              let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
              let motions = [
                  ("general", "folder-front", "path"),
                  ("flutter", "wings", "transform.scale.x"),
                  ("simulators", "monitor-screen", "fillColor"),
                  ("frontend-rn", "atom-orbits", "transform.rotation.z"),
                  ("frontend-harmony", "wings", "transform.scale.x"),
                  ("frontend-web", "globe-map", "transform.translation.x")
              ]
              func motionLayer(_ name: String, in layer: CALayer) -> CALayer? {
                  if layer.name == name { return layer }
                  return layer.sublayers?.lazy.compactMap { motionLayer(name, in: $0) }.first
              }
              for (group, layerName, keyPath) in motions {
                  let box = featureBoxes[group]!
                  let header = box.groupHeader!
                  let icon = header.selectionIcon!
                  let layer = motionLayer(layerName, in: icon.layer!)!
                  let leafRows = checkboxes.filter { $0.button.superview === box.contentView }
                  let groupIdentifiers = Set(leafRows.map { $0.option.identifier })
                  expect(leafRows.count == 2, "\(group) has two independent options in the fixture")
                  let headerTop = box.contentView!.convert(box.groupHeaderFrame, to: document).maxY
                  let offset = max(0, min(document.bounds.height - scroll.contentSize.height,
                                          headerTop - scroll.contentSize.height + 6))
                  scroll.contentView.scroll(to: NSPoint(x: 0, y: offset))
                  scroll.reflectScrolledClipView(scroll.contentView)
                  document.updatePinnedHeaders()
                  pump()
                  let originalFrame = icon.frame
                  let shape = layer as? CAShapeLayer
                  let closedFolder = group == "general" ? shape?.path : nil
                  if group == "general" {
                      expect(closedFolder != nil, "folder has a visible front path")
                  }
                  func verifyState(_ selected: Bool, context: String) {
                      expect(icon.isSelected == selected, "\(group) \(context) tracks whether all leaves are selected")
                      expect(icon.frame == originalFrame, "\(group) \(context) preserves its icon slot")
                      if let closedFolder {
                          expect(shape?.path.map { CFEqual(closedFolder, $0) } == !selected,
                                 "folder front path reflects \(context)")
                      }
                      if group == "simulators" {
                          let fill = shape?.fillColor
                          let color = fill.flatMap { NSColor(cgColor: $0)?.usingColorSpace(.sRGB) }
                          let level: CGFloat = selected ? 1 : 0
                          let matches = color.map { color in
                              return [color.redComponent, color.greenComponent, color.blueComponent].allSatisfy { abs($0 - level) < 0.01 }
                          }
                          expect(matches == true,
                                 "simulator monitor has the expected white or black screen for \(context)")
                      }
                  }
                  func verifyMotion(_ selected: Bool, context: String, motionReduced: Bool) {
                      verifyState(selected, context: context)
                      let animation = layer.animation(forKey: animationKey)
                      if motionReduced {
                          expect(animation == nil, "\(group) \(context) respects Reduce Motion")
                      } else {
                          expect((animation as? CAPropertyAnimation)?.keyPath == keyPath &&
                                 animation?.repeatCount == 0 && animation?.repeatDuration == 0,
                                 "\(group) \(context) runs its specific motion once")
                      }
                  }
                  expect(!icon.isHiddenOrHasHiddenAncestor && icon.window === window!, "\(group) uses visible native icon art")
                  verifyState(false, context: "initial")
                  leafRows[0].button.performClick(nil)
                  expect(header.checkbox.state == .mixed, "\(group) first leaf leaves the group partially selected")
                  verifyState(false, context: "partial")
                  leafRows[1].button.performClick(nil)
                  verifyState(true, context: "all individual leaves")
                  expect(layer.animation(forKey: animationKey) == nil, "\(group) leaf selection starts no group feedback")
                  clearAllClicked()
                  verifyState(false, context: "cleared")
                  selectAllClicked()
                  verifyState(true, context: "global selection")
                  expect(layer.animation(forKey: animationKey) == nil, "\(group) global selection starts no group feedback")
                  clearAllClicked()
                  let titlePoint = header.convert(NSPoint(x: header.titleField.frame.midX, y: header.bounds.midY), to: nil)
                  expect(hit(titlePoint) === header, "\(group) group title is in the native hit chain")
                  click(titlePoint)
                  expect(Set(checkedIdentifiers()) == groupIdentifiers, "\(group) title selects only its own leaves")
                  verifyMotion(true, context: "title selection", motionReduced: reduceMotion)
                  let checkboxPoint = header.checkbox.convert(NSPoint(x: header.checkbox.bounds.midX,
                                                                      y: header.checkbox.bounds.midY), to: nil)
                  click(checkboxPoint)
                  expect(checkedIdentifiers().isEmpty, "\(group) checkbox clears its own leaves")
                  verifyMotion(false, context: "checkbox deselection", motionReduced: reduceMotion)
                  header.animateSelection(isSelected: true, reduceMotion: false)
                  verifyMotion(true, context: "animation enabled", motionReduced: false)
                  header.animateSelection(isSelected: false, reduceMotion: true)
                  verifyMotion(false, context: "animation reduced", motionReduced: true)
              }
              print("group-specific icon feedback checked at width \(Int(screen.width))")
          }
      }
      let application = NSApplication.shared
      application.setActivationPolicy(.accessory)
      application.finishLaunching()
      let suite = "local.jobs.row-regression.\(UUID().uuidString)"
      let defaults = UserDefaults(suiteName: suite)!
      defer { defaults.removePersistentDomain(forName: suite) }
      let preferences = ManagerPanelPreferences(defaults: defaults, systemLanguages: { ["zh-Hans"] })
      let scope = ["git-pull", "git-rollback", "path_copier", "file-hash", "flutter-native-dependencies", "flutter-gradle-download", "pod_install"]
      let motionScope = ["path_copier", "file-create", "flutter-run", "flutter-native-dependencies",
                         "ios-simulator-create", "android-simulator-create", "frontend-rn-run", "frontend-rn-build",
                         "frontend-harmony-run", "frontend-harmony-build", "frontend-web-run", "frontend-web-build"]
      let bootstrap = NSWindow(contentRect: NSRect(x: 100, y: 100, width: 200, height: 100), styleMask: [.titled], backing: .buffered, defer: false)
      bootstrap.makeKeyAndOrderFront(nil)
      application.activate(ignoringOtherApps: true)
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
          let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
          for size in [NSSize(width: 1440, height: 900), NSSize(width: 800, height: 600)] {
              FeatureSelectionController(scope: scope, preferences: preferences).verifyRows(size, root: root)
              FeatureSelectionController(scope: motionScope, preferences: preferences).verifyGroupSelectionIcons(size, root: root)
              let rowScope = ["language-rust-doctor", "language-rust-run", "language-rust-test", "language-go-doctor", "language-go-test"]
              FeatureSelectionController(scope: rowScope, preferences: preferences).verifyOrdering(size, root: root)
              FeatureSelectionController(preferences: preferences).verifyMenuSections(size, root: root)
          }
          print("feature row checks passed: \(checks)")
          application.stop(nil)
          let wake = NSEvent.otherEvent(with: .applicationDefined, location: .zero, modifierFlags: [], timestamp: 0,
                                       windowNumber: 0, context: nil, subtype: 0, data1: 0, data2: 0)!
          application.postEvent(wake, atStart: false)
      }
      application.run()
      bootstrap.orderOut(nil)
    SWIFT
    Dir.mktmpdir('jobs-manager-feature-row-') do |dir|
      path = File.join(dir, 'main.swift')
      binary = File.join(dir, 'row-regression')
      File.write(path, source + "\n" + harness)
      output, status = Open3.capture2e('/usr/bin/xcrun', 'swiftc', path, '-o', binary)
      assert status.success?, output
      output, status = Open3.capture2e({ 'HOME' => dir, 'CFFIXED_USER_HOME' => dir }, binary, dir)
      artifacts = ENV.fetch('JOBS_MANAGER_ROW_ARTIFACTS_DIR', '')
      FileUtils.mkdir_p(artifacts) unless artifacts.empty?
      File.write(File.join(artifacts, 'appkit-stdout.log'), output) unless artifacts.empty?
      assert status.success?, output
      assert_match(/feature row checks passed: \d+/, output)
      total = output[/passed: (\d+)/, 1].to_i
      assert_operator total, :>=, 500
      puts "AppKit feature-row checks: #{total}"
      unless artifacts.empty?
        File.write(File.join(artifacts, 'receipt.json'), JSON.pretty_generate({ source_sha256: Digest::SHA256.hexdigest(original),
          appkit_checks: total, sizes: [1440, 800], languages: 10, installed_or_registered: false }) + "\n")
        puts "AppKit feature-row artifacts: #{File.expand_path(artifacts)}"
      end
    end
  end
end
