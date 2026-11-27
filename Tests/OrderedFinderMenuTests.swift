//
//  OrderedFinderMenuTests.swift
//  JobsOrderedFinderMenuFinderSync
//
//  Created by Jobs on 2026年11月19日，星期四.
//

import AppKit
import Darwin
import FinderSync

private final class MenuFixture: FIFinderSync {
    let title: String
    let nested: Bool
    let itemsOnly: Bool
    var original: NSMenuItem?
    var received: [NSMenuItem] = []
    var resolvedTarget: URL?
    var resolvedSelection: [URL]?

    init(_ title: String, nested: Bool = false, itemsOnly: Bool = false) {
        self.title = title
        self.nested = nested
        self.itemsOnly = itemsOnly
        super.init()
    }

    override func menu(for kind: FIMenuKind) -> NSMenu? {
        if itemsOnly && kind != .contextualMenuForItems {
            return nil
        }
        let menu = NSMenu(title: "")
        menu.autoenablesItems = false
        let item = NSMenuItem(title: nested ? "子命令" : title, action: #selector(record(_:)), keyEquivalent: "")
        item.target = self
        item.tag = 927
        item.representedObject = "中文参数 & 100%"
        original = item
        if nested {
            let root = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            let children = NSMenu(title: "")
            children.autoenablesItems = false
            children.addItem(item)
            let disabled = NSMenuItem(title: "不可用", action: nil, keyEquivalent: "")
            disabled.isEnabled = false
            children.addItem(disabled)
            root.submenu = children
            menu.addItem(root)
        } else {
            menu.addItem(item)
        }
        return menu
    }

    @objc private func record(_ sender: NSMenuItem) {
        received.append(sender)
    }
}

extension OrderedFinderMenu {
    fileprivate static let send = MenuFixture("发送到", nested: true)
    fileprivate static let add = MenuFixture("➕ 添加执行权限（chmod +x）", itemsOnly: true)
    fileprivate static let remove = MenuFixture("➖ 移除执行权限（chmod -x）", itemsOnly: true)
    fileprivate static let disk = MenuFixture("磁盘剩余")
    fileprivate static let absent = MenuFixture("未安装")

    static let providers: [Provider] = [
        fixture("JobsSendTo", send),
        fixture("JobsFileHasher", absent),
        fixture("JobsRunAuthorizer", add),
        fixture("JobsRunAuthorizationRevoker", remove),
        fixture("JobsDiskSpaceInfo", disk)
    ]

    private static func fixture(_ name: String, _ delegate: MenuFixture) -> Provider {
        return Provider(application: name, extensionName: name + "FinderSync", make: { bundle in
            precondition(bundle.bundleIdentifier == "com.jobs.tests." + name)
            return delegate
        }, withTargets: { target, selection, body in
            delegate.resolvedTarget = target
            delegate.resolvedSelection = selection
            body()
        })
    }
}

@main
struct OrderedFinderMenuTests {
    private static var checks = 0

    static func main() throws {
        verifyNetworkMountLifecycle()

        let manager = FileManager.default
        let root = manager.temporaryDirectory.appendingPathComponent("Finder菜单 中文 " + UUID().uuidString)
        try manager.createDirectory(at: root, withIntermediateDirectories: true)
        defer {
            try? manager.removeItem(at: root)
        }
        let diskApp = try installProvider("JobsDiskSpaceInfo", in: root)
        try installProvider("JobsRunAuthorizationRevoker", in: root)
        try installProvider("JobsRunAuthorizer", in: root)
        try installProvider("JobsSendTo", in: root)
        let selected = root.appendingPathComponent("示例 & 100%.dart")
        let other = root.appendingPathComponent("another.dart")
        try Data("non-executable test contents".utf8).write(to: selected)
        try Data().write(to: other)
        let link = root.appendingPathComponent("link.dart")
        try manager.createSymbolicLink(at: link, withDestinationURL: selected)

        let principal = OrderedFinderMenu()
        principal.applications = root
        let buildRoutes = root.appendingPathComponent("build-route-markers")
        try manager.createDirectory(at: buildRoutes, withIntermediateDirectories: true)
        principal.buildRouteDirectory = buildRoutes
        var target = root
        var selection = [selected]
        principal.targetedURL = { target }
        principal.selectedURLs = { selection }

        let addTitle = OrderedFinderMenu.add.title
        let removeTitle = OrderedFinderMenu.remove.title
        for _ in 0..<5 {
            try setPermissions(0o644, for: selected)
            expect(titles(principal) == ["发送到", addTitle, "磁盘剩余"], "non-executable order")
            try setPermissions(0o755, for: selected)
            expect(titles(principal) == ["发送到", removeTitle, "磁盘剩余"], "executable occupies the same slot")
        }
        expect(OrderedFinderMenu.absent.original == nil, "absent provider does not build a menu contribution")
        try installProvider("JobsFileHasher", in: root, extensionPoint: "com.jobs.tests.invalid")
        expect(titles(principal) == ["发送到", removeTitle, "磁盘剩余"], "unrelated extension does not contribute")
        for permissions in [0o654, 0o645] {
            try setPermissions(permissions, for: selected)
            expect(titles(principal) == ["发送到", removeTitle, "磁盘剩余"], "any execution bit enables removal")
        }
        expect(titles(principal, .contextualMenuForContainer) == ["发送到", "磁盘剩余"], "background order")
        expect(titles(principal, .contextualMenuForSidebar) == ["发送到", "磁盘剩余"], "sidebar order")
        let missing = root.appendingPathComponent("missing.dart")
        for unsupported in [[], [selected, other], [root], [link], [missing]] {
            selection = unsupported
            expect(titles(principal) == ["发送到", "磁盘剩余"], "unsupported selection hides both permission actions")
        }
        selection = [selected]

        let menu = principal.menu(for: .contextualMenuForItems)!
        let nested = menu.items[0].submenu!
        let expectedOriginal = OrderedFinderMenu.send.original!
        expect(nested.items.map(\.title) == ["子命令", "不可用"], "nested menu maintains its own layout")
        expect(!nested.items[1].isEnabled, "disabled item remains disabled")
        let nestedItem = nested.items[0]
        expect(nestedItem.tag != expectedOriginal.tag, "coordinator assigns a unique route tag")
        dispatch(nestedItem, to: principal)
        let received = OrderedFinderMenu.send.received.last
        expect(received === expectedOriginal, "delegate receives the exact original item")
        expect(received?.tag == 927, "provider tag is preserved")
        expect(received?.representedObject as? String == "中文参数 & 100%", "provider argument is preserved")
        dispatch(nestedItem, to: principal)
        expect(OrderedFinderMenu.send.received.count == 1, "a consumed route cannot run twice")

        let staleSelection = principal.menu(for: .contextualMenuForItems)!.items.last!
        selection = [other]
        dispatch(staleSelection, to: principal)
        expect(OrderedFinderMenu.disk.received.isEmpty, "changed selection makes the click stale")
        selection = [selected]
        let staleTarget = principal.menu(for: .contextualMenuForItems)!.items.last!
        target = other
        dispatch(staleTarget, to: principal)
        expect(OrderedFinderMenu.disk.received.isEmpty, "changed target makes the click stale")
        target = root

        try setPermissions(0o644, for: selected)
        let staleAdd = principal.menu(for: .contextualMenuForItems)!.items[1]
        try setPermissions(0o755, for: selected)
        dispatch(staleAdd, to: principal)
        expect(OrderedFinderMenu.add.received.isEmpty, "permission change invalidates the add action")
        let staleRemove = principal.menu(for: .contextualMenuForItems)!.items[1]
        try setPermissions(0o644, for: selected)
        dispatch(staleRemove, to: principal)
        expect(OrderedFinderMenu.remove.received.isEmpty, "permission change invalidates the remove action")
        dispatch(principal.menu(for: .contextualMenuForItems)!.items[1], to: principal)
        expect(OrderedFinderMenu.add.received.count == 1, "current permission action reaches its original delegate")

        let fileAlias = root.appendingPathComponent("权限 替身")
        let aliasChain = root.appendingPathComponent("替身的替身")
        try writeAlias(at: fileAlias, targeting: selected)
        try writeAlias(at: aliasChain, targeting: fileAlias)
        selection = [aliasChain]
        expect(titles(principal) == ["发送到", addTitle, "磁盘剩余"], "an alias chain uses the target permissions")
        expect(OrderedFinderMenu.send.resolvedSelection?.map({ $0.resolvingSymlinksInPath().path }) == [selected.resolvingSymlinksInPath().path],
               "providers receive the coordinator's resolved menu selection")
        try setPermissions(0o755, for: selected)
        expect(titles(principal) == ["发送到", removeTitle, "磁盘剩余"], "permission changes on the original update the alias menu")
        try setPermissions(0o644, for: selected)
        selection = [fileAlias]
        let staleAliasAction = principal.menu(for: .contextualMenuForItems)!.items[1]
        try setPermissions(0o644, for: other)
        try manager.removeItem(at: fileAlias)
        try writeAlias(at: fileAlias, targeting: other)
        dispatch(staleAliasAction, to: principal)
        expect(OrderedFinderMenu.add.received.count == 1, "retargeting invalidates a click even if permissions match")
        let brokenTarget = root.appendingPathComponent("待删除原件.txt")
        let brokenAlias = root.appendingPathComponent("失效替身")
        try Data().write(to: brokenTarget)
        try writeAlias(at: brokenAlias, targeting: brokenTarget)
        try manager.removeItem(at: brokenTarget)
        selection = [selected, brokenAlias]
        expect(titles(principal) == ["发送到", "磁盘剩余"], "a broken alias is not an executable permission candidate")
        expect(OrderedFinderMenu.send.resolvedSelection == nil, "a broken alias invalidates the whole selection")
        selection = [selected]

        let aliasFolder = root.appendingPathComponent("原文件夹", isDirectory: true)
        let sidebarAlias = root.appendingPathComponent("侧边栏替身")
        try manager.createDirectory(at: aliasFolder, withIntermediateDirectories: false)
        try writeAlias(at: sidebarAlias, targeting: aliasFolder)
        target = sidebarAlias
        let staleSidebarAction = principal.menu(for: .contextualMenuForSidebar)!.items.last!
        expect(OrderedFinderMenu.send.resolvedTarget?.resolvingSymlinksInPath().path == aliasFolder.resolvingSymlinksInPath().path,
               "providers receive the resolved sidebar target")
        try manager.removeItem(at: sidebarAlias)
        try writeAlias(at: sidebarAlias, targeting: root)
        dispatch(staleSidebarAction, to: principal)
        expect(OrderedFinderMenu.disk.received.isEmpty, "retargeting a sidebar alias invalidates the old menu")
        target = root

        let buildRoute = buildRoutes.appendingPathComponent("com.jobs.tests.JobsDiskSpaceInfo")
        let movedProvider = principal.menu(for: .contextualMenuForItems)!.items.last!
        try Data().write(to: buildRoute)
        dispatch(movedProvider, to: principal)
        expect(OrderedFinderMenu.disk.received.isEmpty, "a build-route provider cannot receive a combined menu click")
        expect(titles(principal) == ["发送到", addTitle], "a retained build-route app does not contribute")
        try manager.removeItem(at: buildRoute)
        expect(titles(principal) == ["发送到", addTitle, "磁盘剩余"], "returning to the combined route restores the same slot")

        let staleProvider = principal.menu(for: .contextualMenuForItems)!.items.last!
        try manager.removeItem(at: diskApp)
        dispatch(staleProvider, to: principal)
        expect(OrderedFinderMenu.disk.received.isEmpty, "removed provider cannot receive an old click")
        expect(titles(principal) == ["发送到", addTitle], "removed provider leaves remaining order intact")
        principal.applications = root.appendingPathComponent("missing")
        expect(principal.menu(for: .contextualMenuForItems) == nil, "no installed providers yields no menu")
        print("PASS: \(checks) ordered Finder menu assertions")
    }

    private static func writeAlias(at url: URL, targeting target: URL) throws {
        let data = try target.bookmarkData(options: [.suitableForBookmarkFile])
        try URL.writeBookmarkData(data, to: url)
    }

    private static func verifyNetworkMountLifecycle() {
        let root = URL(fileURLWithPath: "/", isDirectory: true)
        let firstShare = URL(fileURLWithPath: "/Volumes/网络共享 1", isDirectory: true)
        let secondShare = URL(fileURLWithPath: "/Volumes/网络共享 2", isDirectory: true)
        let renamedShare = URL(fileURLWithPath: "/Volumes/共享卷新名称", isDirectory: true)
        let center = NotificationCenter()
        var mountedShares: Set<URL>? = [firstShare]
        var registrations: [Set<URL>] = []
        weak var observedPrincipal: OrderedFinderMenu?
        var principal: OrderedFinderMenu? = OrderedFinderMenu(
            readMountedNetworkVolumes: {
                return mountedShares
            },
            updateDirectoryURLs: {
                registrations.append($0)
            },
            notificationCenter: center
        )
        observedPrincipal = principal
        expect(registrations == [[root, firstShare]], "startup registers existing network shares and the local root")

        mountedShares = [firstShare, secondShare]
        center.post(name: NSWorkspace.didMountNotification, object: nil)
        expect(registrations.last == [root, firstShare, secondShare], "mount registers the new network share")

        let unchangedRegistrationCount = registrations.count
        center.post(name: NSWorkspace.didMountNotification, object: nil)
        expect(registrations.count == unchangedRegistrationCount, "unchanged mounts do not re-register directories")

        mountedShares = nil
        center.post(name: NSWorkspace.didUnmountNotification, object: nil)
        expect(registrations.count == unchangedRegistrationCount, "a failed scan retains the last successful registration")

        mountedShares = [firstShare, renamedShare]
        center.post(name: NSWorkspace.didRenameVolumeNotification, object: nil)
        expect(registrations.last == [root, firstShare, renamedShare], "rename replaces the obsolete mount path")

        mountedShares = []
        center.post(name: NSWorkspace.didUnmountNotification, object: nil)
        expect(registrations.last == [root], "unmount removes network paths and keeps the local root")
        let finalRegistrationCount = registrations.count
        principal = nil
        expect(observedPrincipal == nil, "the notification observer does not retain the extension")
        mountedShares = [firstShare]
        center.post(name: NSWorkspace.didMountNotification, object: nil)
        expect(registrations.count == finalRegistrationCount, "a released extension no longer registers paths")

        var startupRegistrations: [Set<URL>] = []
        _ = OrderedFinderMenu(readMountedNetworkVolumes: {
            return nil
        }, updateDirectoryURLs: {
            startupRegistrations.append($0)
        }, notificationCenter: center)
        expect(startupRegistrations == [[root]], "an unavailable initial mount snapshot still registers the root")

        expect(OrderedFinderMenu.isBrowsableNetworkVolume(flags: 0), "browsable remote mounts are eligible")
        expect(OrderedFinderMenu.isBrowsableNetworkVolume(flags: UInt32(MNT_RDONLY)), "read-only remote mounts still allow menu discovery")
        expect(!OrderedFinderMenu.isBrowsableNetworkVolume(flags: UInt32(MNT_LOCAL)), "local mounts are outside network menu registration")
        expect(!OrderedFinderMenu.isBrowsableNetworkVolume(flags: UInt32(MNT_DONTBROWSE)), "non-browsable mounts are excluded")
    }

    @discardableResult
    private static func installProvider(_ id: String,
                                        in root: URL,
                                        extensionPoint: String = "com.apple.FinderSync") throws -> URL {
        let app = root.appendingPathComponent(id + ".app")
        let executable = id + "FinderSync"
        let contents = app.appendingPathComponent("Contents/PlugIns/\(executable).appex/Contents")
        let binaries = contents.appendingPathComponent("MacOS")
        try FileManager.default.createDirectory(at: binaries, withIntermediateDirectories: true)
        let info: [String: Any] = [
            "CFBundleIdentifier": "com.jobs.tests." + id,
            "CFBundleExecutable": executable,
            "CFBundlePackageType": "XPC!",
            "JobsOrderedFinderMenuVersion": 1,
            "NSExtension": ["NSExtensionPointIdentifier": extensionPoint]
        ]
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            .write(to: contents.appendingPathComponent("Info.plist"))
        let binary = binaries.appendingPathComponent(executable)
        try Data("fixture".utf8).write(to: binary)
        try setPermissions(0o755, for: binary)
        return app
    }

    private static func setPermissions(_ permissions: Int, for url: URL) throws {
        try FileManager.default.setAttributes([.posixPermissions: permissions], ofItemAtPath: url.path)
    }

    private static func titles(_ principal: OrderedFinderMenu, _ kind: FIMenuKind = .contextualMenuForItems) -> [String] {
        return principal.menu(for: kind)?.items.map(\.title) ?? []
    }

    private static func dispatch(_ original: NSMenuItem, to principal: OrderedFinderMenu) {
        guard let item = original.copy() as? NSMenuItem, let action = item.action else {
            preconditionFailure("Missing actionable menu item")
        }
        item.target = nil
        item.representedObject = nil
        expect(principal.responds(to: action), "principal responds after Finder drops the original target")
        expect(NSApplication.shared.sendAction(action, to: principal, from: item), "AppKit delivers the menu action")
    }

    private static func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
        precondition(condition(), message)
        checks += 1
    }
}
