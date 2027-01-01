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
    var groupIdentifier: String?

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
        if title == "模拟器" {
            item.identifier = NSUserInterfaceItemIdentifier("android-simulator-create")
        }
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
            let groups = NSMenu(title: title)
            groups.autoenablesItems = false
            let group = groups.addItem(withTitle: "子分组",
                                       action: nil,
                                       keyEquivalent: "")
            if let groupIdentifier {
                group.identifier = NSUserInterfaceItemIdentifier(groupIdentifier)
            }
            group.submenu = children
            let unavailable = groups.addItem(withTitle: "不可用分组",
                                             action: nil,
                                             keyEquivalent: "")
            unavailable.submenu = NSMenu(title: unavailable.title)
            unavailable.isEnabled = false
            root.submenu = groups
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
    fileprivate static let simulators = MenuFixture("模拟器")
    fileprivate static let frontend = MenuFixture("开发辅助工具", nested: true)

    static let providers: [Provider] = [
        fixture("JobsDesktopTools", simulators),
        fixture("JobsSendTo", send),
        fixture("JobsFileHasher", absent),
        fixture("JobsRunAuthorizer", add),
        fixture("JobsRunAuthorizationRevoker", remove),
        fixture("JobsFrontendTools", frontend),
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
        #if FINDER_GROUP_TESTS
        verifyGroupClicks()
        #endif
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
        principal.orderURL = root.appendingPathComponent("feature-order.conf")
        try verifyStablePositions(in: root)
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
        let groups = menu.items[0].submenu!
        menu.update()
        groups.update()
        for header in [menu.items[0], groups.items[0], groups.items[1]] {
            expect(header.hasSubmenu, "group keeps its submenu after copying")
            expect(header.action == nil && header.target == nil, "group exposes no action to Finder")
        }
        expect(menu.items[0].isEnabled && groups.items[0].isEnabled, "group navigation survives validation")
        expect(!groups.items[1].isEnabled, "a disabled group stays disabled")
        let nested = groups.items[0].submenu!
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
        try installProvider("JobsDesktopTools", in: root)
        try installProvider("JobsFrontendTools", in: root)
        expect(titles(principal) == ["模拟器", "发送到", addTitle, "开发辅助工具"], "project creation stays first")
        expect(titles(principal, .contextualMenuForContainer) == ["模拟器", "发送到", "开发辅助工具"], "background retains registry order")
        dispatch(principal.menu(for: .contextualMenuForItems)!.items.first!, to: principal)
        expect(OrderedFinderMenu.simulators.received.count == 1, "project action reaches desktop provider")
        let customOrder = ["frontend-harmony-run", "frontend-harmony-open-deveco", "file-create",
                           "command-shortcut-create", "open-readme", "project-website", "terminal_open", "run-authorize", "send-to"]
        try customOrder.joined(separator: "\n").write(to: principal.orderURL!,
                                                     atomically: true,
                                                     encoding: .utf8)
        OrderedFinderMenu.frontend.groupIdentifier = "frontend-harmony-clean"
        expect(titles(principal) == ["模拟器", "开发辅助工具", addTitle, "发送到"],
               "hidden first Harmony member anchors its submenu in the former DevEco slot")
        OrderedFinderMenu.frontend.groupIdentifier = "frontend-android-run"
        expect(titles(principal) == ["模拟器", addTitle, "发送到", "开发辅助工具"],
               "the Harmony preference cannot move another project type")
        let reordered = principal.menu(for: .contextualMenuForItems)!
        dispatch(reordered.items[1], to: principal)
        expect(OrderedFinderMenu.add.received.last === OrderedFinderMenu.add.original,
               "reordered action still dispatches to the original target")
        principal.applications = root.appendingPathComponent("missing")
        expect(principal.menu(for: .contextualMenuForItems) == nil, "no installed providers yields no menu")
        print("PASS: \(checks) ordered Finder menu assertions")
    }

    private static func verifyStablePositions(
        in root: URL
    ) throws {
        let url = root.appendingPathComponent("feature-order.conf")
        let ids = ["ios-simulator-create", "android-simulator-create", "harmony-simulator-create",
                   "open-readme", "project-website", "terminal_open", "vscode_opener",
                   "android-simulator-repair", "harmony-simulator-repair", "path_copier",
                   "JobsFlutterTools", "disk-space-info", "clean_build_artifacts", "permanent-delete"]
        let defaults = OrderedFinderMenu.featurePositions(at: url)
        func sortedIDs(
            _ identifiers: [String],
            using positions: [String: Int],
            topLevel: Bool = true
        ) -> [String] {
            let menu = NSMenu()
            for id in identifiers {
                let item = NSMenuItem(title: "同一译文", action: nil, keyEquivalent: "")
                item.identifier = NSUserInterfaceItemIdentifier(id)
                menu.addItem(item)
            }
            OrderedFinderMenu.applyOrder(to: menu,
                                         positions: positions,
                                         topLevel: topLevel)
            return menu.items.compactMap { $0.identifier?.rawValue }
        }
        // 改变输入次序和可见集合，幸存项的相对顺序必须保持一致。
        for offset in ids.indices {
            let rotated = Array(ids[offset...] + ids[..<offset])
            expect(sortedIDs(rotated, using: defaults) == ids, "fixed root sections")
            let subset = ids.filter { $0 != ids[offset] }
            expect(sortedIDs(subset.reversed(), using: defaults) == subset, "hidden items leave no holes")
        }
        // 覆盖有多个一级位置的每个面板组，尤其是原来「新建」「打开」「清理」之间的边界。
        let general = ["file-create", "command-shortcut-create", "open-readme", "project-website", "terminal_open", "send-to",
                       "file-visibility", "file-hash", "mermaid-export", "path_copier", "run-authorize",
                       "run-revoke", "hidden-files-toggle", "file_content", "file_merge", "file_split",
                       "environment-update", "codegraph_bootstrap", "disk-space-info", "clean_build_artifacts",
                       "permanent-delete"]
        let git = ["git-init", "github-create", "github-init-push", "git-filter", "JobsProjectTools"]
        let simulators = ["ios-simulator-create", "android-simulator-create", "harmony-simulator-create",
                          "android-simulator-repair", "harmony-simulator-repair"]
        let ide = ["android_studio_opener", "vscode_opener", "xcode_opener"]
        let ios = ["JobsIOSTools", "ipa-resign"]
        let harmony = ["frontend-harmony-open-deveco", "frontend-harmony"]
        let groups = [general, git, simulators, ide, ios, harmony]
        let all = groups.flatMap { $0 } + ["JobsFlutterTools", "JobsLanguageTools"]
        let baseline = sortedIDs(all, using: defaults)
        let member = ["JobsProjectTools": "git-push", "JobsIOSTools": "ios-pod-update",
                      "frontend-harmony": "frontend-harmony-run"]
        for group in groups {
            let slots = baseline.indices.filter { group.contains(baseline[$0]) }
            expect(slots.map { baseline[$0] } == group, "panel defaults match Finder for " + group[0])
            for index in 1..<group.count {
                var moved = group
                moved.swapAt(index - 1, index)
                let keys = moved.map { member[$0] ?? $0 }
                try keys.joined(separator: "\n").write(to: url,
                                                      atomically: true,
                                                      encoding: .utf8)
                let saved = OrderedFinderMenu.featurePositions(at: url)
                var expected = baseline
                expected.swapAt(slots[index - 1], slots[index])
                expect(sortedIDs(all.reversed(), using: saved) == expected,
                       "adjacent move changes only its own slots: " + group[index])
                for hidden in [group[index - 1], group[index]] {
                    let visible = all.filter { $0 != hidden }
                    expect(sortedIDs(visible, using: saved) == expected.filter { $0 != hidden },
                           "remaining slots stay stable when filtering " + hidden)
                }
            }
        }
        let legacyGit = "git-init\ngithub-create\ngithub-init-push\ngit-pull"
        try legacyGit.write(to: url,
                            atomically: true,
                            encoding: .utf8)
        let upgraded = OrderedFinderMenu.featurePositions(at: url)
        expect(sortedIDs(git.reversed(), using: upgraded) == git, "legacy Git order includes the new filter beside creation")
        let oldOrder = ["git-pull", "git-push", "git-rollback", "git_remote", "git_remote_copier",
                        "git-proxy-configure", "git_empty_commit_push"]
        let order = ["git-pull", "git-add", "git-add-commit", "git-add-commit-push", "git_empty_commit_push",
                     "git-push", "git-add-to-parent", "git-rollback", "git_remote", "git_remote_copier", "git-proxy-configure"]
        expect(sortedIDs(order.reversed(), using: defaults, topLevel: false) == order,
               "the default Git submenu groups staging and commit actions")
        try oldOrder.joined(separator: "\n").write(to: url,
                                                  atomically: true,
                                                  encoding: .utf8)
        expect(sortedIDs(order.reversed(), using: OrderedFinderMenu.featurePositions(at: url), topLevel: false) == order,
               "the former default order is upgraded consistently")
        try oldOrder.reversed().joined(separator: "\n").write(to: url,
                                                             atomically: true,
                                                             encoding: .utf8)
        expect(sortedIDs(oldOrder, using: OrderedFinderMenu.featurePositions(at: url), topLevel: false) == oldOrder.reversed(),
               "custom ordering is preserved")
        let lastVersion = order.filter { $0 != "git-add-to-parent" }
        try lastVersion.joined(separator: "\n").write(to: url,
                                                      atomically: true,
                                                      encoding: .utf8)
        expect(sortedIDs(order.reversed(), using: OrderedFinderMenu.featurePositions(at: url), topLevel: false) == order,
               "the new action follows push in a previously saved menu")
        let moved = ["git-add-to-parent", "git-rollback", "git-push"]
        try moved.joined(separator: "\n").write(to: url,
                                                atomically: true,
                                                encoding: .utf8)
        expect(sortedIDs(moved.reversed(), using: OrderedFinderMenu.featurePositions(at: url), topLevel: false) == moved,
               "explicitly positioned submodule action stays in its saved location")
        let oldOpenOrder = ["open-readme", "terminal_open"]
        try oldOpenOrder.joined(separator: "\n").write(to: url,
                                                    atomically: true,
                                                    encoding: .utf8)
        expect(sortedIDs(["terminal_open", "project-website", "open-readme"],
                         using: OrderedFinderMenu.featurePositions(at: url)) == [
            "open-readme", "project-website", "terminal_open"
        ], "older preferences place the website after README")
        let pinned = ["permanent-delete", "terminal_open", "open-readme",
                      "android-simulator-repair", "harmony-simulator-create", "ios-simulator-create",
                      "git-push", "github-init-push", "git-init", "git-filter", "github-create", "git-pull",
                      "flutter-run", "flutter-check", "flutter-project-setup",
                      "language-rust-run", "language-rust-doctor"]
        try pinned.joined(separator: "\n").write(to: url,
                                                atomically: true,
                                                encoding: .utf8)
        let custom = OrderedFinderMenu.featurePositions(at: url)
        expect(sortedIDs(Array(pinned.prefix(6)), using: custom) == [
            "permanent-delete", "terminal_open", "android-simulator-repair", "harmony-simulator-create",
            "ios-simulator-create", "open-readme"
        ], "user moves can cross the default creation, repair and deletion boundaries")
        expect(sortedIDs(git, using: custom) == ["JobsProjectTools", "github-init-push", "git-init", "git-filter", "github-create"],
               "the complete Git submenu takes the earliest saved member's position")
        expect(sortedIDs(["git-pull", "git-push"], using: custom, topLevel: false) == ["git-push", "git-pull"],
               "Git children retain their saved relative order")
        expect(sortedIDs(["language-rust-test", "language-rust-doctor", "language-rust-run"],
                         using: custom, topLevel: false) == [
            "language-rust-run", "language-rust-doctor", "language-rust-test"
        ], "known entries precede new commands")
        expect(sortedIDs(["flutter-project-setup", "flutter-check,flutter-pub-get", "flutter-run"],
                         using: custom, topLevel: false) == [
            "flutter-run", "flutter-check,flutter-pub-get", "flutter-project-setup"
        ], "nested menus use the earliest configured member")
        try "terminal_open\nterminal_open\n".write(to: url, atomically: true, encoding: .utf8)
        expect(OrderedFinderMenu.featurePositions(at: url) == defaults, "duplicate data restores defaults")
        try FileManager.default.removeItem(at: url)
        try FileManager.default.createSymbolicLink(at: url, withDestinationURL: root)
        expect(OrderedFinderMenu.featurePositions(at: url) == defaults, "symbolic link is ignored")
        try FileManager.default.removeItem(at: url)
    }

    #if FINDER_GROUP_TESTS
    private static func verifyGroupClicks() {
        let flutter = "🦋 Flutter开发相关辅助工具"
        func matches(
            _ title: String,
            parent: String? = nil,
            identifier: String? = "executePlugInCommand:",
            submenu: Bool = true
        ) -> Bool {
            return FinderGroup.matches(title: title,
                                       parent: parent,
                                       identifier: identifier,
                                       hasSubmenu: submenu)
        }
        for title in [flutter, "🌿 Git操作", "📨 发送到", "📨 Send to", "🧑‍💻 iOS 开发辅助工具",
                      "⚛️ RN开发相关辅助工具", "🤖 Android开发相关辅助工具", "🕊️ 鸿蒙开发相关辅助工具",
                      "🌐 Web开发相关辅助工具", "🌈 uni-app开发相关辅助工具"] {
            expect(matches(title), "recognizes Jobs group " + title)
        }
        expect(matches("🧹 Flutter清理维护", parent: flutter), "nested maintenance group")
        expect(!matches("🧹 Flutter清理维护", parent: "其他工具"), "different menu owner")
        expect(!matches("🧰 服务"), "native Finder submenu")
        expect(!matches(flutter, identifier: nil), "absent plugin identity")
        expect(!matches(flutter, identifier: "other:"), "different plugin identity")
        expect(!matches(flutter, submenu: false), "same name on a command")
        expect(!matches("清理构建产物", parent: flutter, submenu: false), "pass through leaf")
    }
    #endif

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
