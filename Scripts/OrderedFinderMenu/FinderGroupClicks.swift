//
//  FinderGroupClicks.swift
//  JobsOrderedFinderMenu
//
//  Created by Jobs on 2026年12月21日，星期一.
//

import AppKit
import ApplicationServices

// 只识别来自 Finder 插件的 Jobs 分组。子组还要核对所属顶级菜单。
enum FinderGroup {
    private static let flutter = "🦋 Flutter开发相关辅助工具"
    private static let roots: Set<String> = [
        flutter, "🌿 Git操作", "🧑‍💻 iOS 开发辅助工具",
        "⚛️ RN开发相关辅助工具", "🤖 Android开发相关辅助工具", "🕊️ 鸿蒙开发相关辅助工具",
        "🌐 Web开发相关辅助工具", "🌈 uni-app开发相关辅助工具",
        "🦀 Rust 开发辅助工具", "☕ Java 开发辅助工具", "🐹 Go 开发辅助工具",
        "🔷 C++ 开发辅助工具", "🔹 C 开发辅助工具", "💎 Ruby 开发辅助工具",
        "🐍 Python 开发辅助工具",
        "📨 发送到", "📨 傳送到", "📨 སྐུར་ཡུལ།", "📨 Send to", "📨 送る",
        "📨 Envoyer vers", "📨 Enviar a", "📨 Senden an", "📨 Отправить в", "📨 보내기"
    ]

    static func matches(
        title: String,
        parent: String?,
        identifier: String?,
        hasSubmenu: Bool
    ) -> Bool {
        guard hasSubmenu, identifier == "executePlugInCommand:" else {
            return false
        }
        if let parent {
            return parent == flutter && !title.isEmpty
        }
        return roots.contains(title)
    }
}

private extension AXUIElement {
    func value(_ name: String) -> CFTypeRef? {
        var result: CFTypeRef?
        guard AXUIElementCopyAttributeValue(self, name as CFString, &result) == .success else {
            return nil
        }
        return result
    }

    var role: String? {
        return value(kAXRoleAttribute) as? String
    }

    var parentElement: AXUIElement? {
        guard let parent = value(kAXParentAttribute),
              CFGetTypeID(parent) == AXUIElementGetTypeID() else {
            return nil
        }
        return (parent as! AXUIElement)
    }

    func groupMenu(at point: CGPoint) -> AXUIElement? {
        var hit: AXUIElement?
        guard AXUIElementCopyElementAtPosition(self, Float(point.x), Float(point.y), &hit) == .success,
              let item = hit, item.role == kAXMenuItemRole,
              let title = item.value(kAXTitleAttribute) as? String,
              let menu = item.parentElement, menu.role == kAXMenuRole,
              let owner = menu.parentElement else {
            return nil
        }
        var root = menu
        var parent: String?
        if owner.role == kAXMenuItemRole {
            guard let name = owner.value(kAXTitleAttribute) as? String,
                  let outerMenu = owner.parentElement, outerMenu.role == kAXMenuRole else {
                return nil
            }
            root = outerMenu
            parent = name
        }
        let children = item.value(kAXChildrenAttribute) as? [AXUIElement] ?? []
        guard FinderGroup.matches(title: title,
                                  parent: parent,
                                  identifier: item.value(kAXIdentifierAttribute) as? String,
                                  hasSubmenu: children.contains { $0.role == kAXMenuRole }) else {
            return nil
        }
        return root
    }
}

#if !FINDER_GROUP_TESTS
@main
private final class FinderGroupClicks:
    NSObject,
    NSApplicationDelegate {
    private var finder: NSRunningApplication?
    private var application: AXUIElement?
    private var tap: CFMachPort?
    private var observer: AXObserver?
    private var root: AXUIElement?
    private var consumeUp = false
    private var expiry: Timer?

    static func main() {
        if CommandLine.arguments.contains("--request-accessibility") {
            let option = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
            _ = AXIsProcessTrustedWithOptions([option: true] as CFDictionary)
            return
        }
        let app = NSApplication.shared
        let delegate = FinderGroupClicks()
        app.delegate = delegate
        withExtendedLifetime(delegate) {
            app.run()
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if tap == nil {
            expire(after: 2)
        }
        NSWorkspace.shared.notificationCenter.addObserver(self,
                                                         selector: #selector(didActivate(_:)),
                                                         name: NSWorkspace.didActivateApplicationNotification,
                                                         object: nil)
    }

    @objc private func didActivate(_ notification: Notification) {
        if finder?.isActive != true {
            stop()
        }
    }

    func application(
        _ sender: NSApplication,
        open urls: [URL]
    ) {
        guard urls.count == 1, urls.first?.absoluteString == "jobs-ordered-menu://groups",
              let current = NSWorkspace.shared.frontmostApplication,
              current.bundleIdentifier == "com.apple.finder",
              AXIsProcessTrusted() else {
            return
        }
        // 未授权时保留原生悬停，右键菜单本身不弹系统授权框。
        if tap == nil || finder?.processIdentifier != current.processIdentifier {
            reset()
            watch(current)
        }
        root = nil
        consumeUp = false
        expire(after: tap == nil ? 1 : 120)
    }

    private func watch(_ current: NSRunningApplication) {
        let pid = current.processIdentifier
        let mask = (CGEventMask(1) << CGEventType.leftMouseDown.rawValue)
            | (CGEventMask(1) << CGEventType.leftMouseUp.rawValue)
        let context = Unmanaged.passUnretained(self).toOpaque()
        let callback: CGEventTapCallBack = { _, type, event, pointer in
            if let pointer {
                let host = Unmanaged<FinderGroupClicks>.fromOpaque(pointer).takeUnretainedValue()
                if host.consumes(type, event: event) {
                    return nil
                }
            }
            return .passUnretained(event)
        }
        guard let port = CGEvent.tapCreateForPid(pid: pid,
                                                 place: .headInsertEventTap,
                                                 options: .defaultTap,
                                                 eventsOfInterest: mask,
                                                 callback: callback,
                                                 userInfo: context),
              let source = CFMachPortCreateRunLoopSource(nil, port, 0) else {
            return
        }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.04)
        finder = current
        application = app
        tap = port
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)

        let closed: AXObserverCallback = { _, element, _, pointer in
            if let pointer {
                let host = Unmanaged<FinderGroupClicks>.fromOpaque(pointer).takeUnretainedValue()
                host.menuClosed(element)
            }
        }
        var listener: AXObserver?
        if AXObserverCreate(pid, closed, &listener) == .success, let listener {
            observer = listener
            CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(listener), .commonModes)
            AXObserverAddNotification(listener,
                                      AXUIElementCreateApplication(pid),
                                      kAXMenuClosedNotification as CFString,
                                      context)
        }
    }

    private func consumes(
        _ type: CGEventType,
        event: CGEvent
    ) -> Bool {
        if type == .leftMouseUp {
            defer {
                consumeUp = false
            }
            return consumeUp
        }
        consumeUp = false
        guard type == .leftMouseDown,
              finder?.isActive == true,
              !event.flags.contains(.maskControl),
              let menu = application?.groupMenu(at: event.location) else {
            return false
        }
        root = menu
        consumeUp = true
        return true
    }

    private func menuClosed(_ menu: AXUIElement) {
        // 切换子菜单也会收到关闭通知。只在最外层菜单关闭时撤销处理。
        if let root {
            if CFEqual(root, menu) {
                stop()
            }
        } else if menu.parentElement?.role == kAXApplicationRole {
            stop()
        }
    }

    private func expire(after seconds: TimeInterval) {
        expiry?.invalidate()
        expiry = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            self?.stop()
        }
    }

    private func reset() {
        if let tap {
            CFMachPortInvalidate(tap)
        }
        if let observer {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        }
        tap = nil
        observer = nil
        finder = nil
        application = nil
        root = nil
        consumeUp = false
    }

    private func stop() {
        reset()
        NSApp.terminate(nil)
    }
}
#endif
