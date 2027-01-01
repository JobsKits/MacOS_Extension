//
//  OrderedFinderMenu.swift
//  JobsOrderedFinderMenuFinderSync
//
//  Created by Jobs on 2026年11月19日，星期四.
//

import AppKit
import Darwin
import FinderSync

// Each Finder extension carries the resolver so it can still build independently.
private extension OrderedFinderMenu {

    static func finderTarget(from source: URL?) -> URL? {
        guard var source else {
            return nil
        }
        guard source.isFileURL else {
            return source
        }
        let accessed = source.startAccessingSecurityScopedResource()
        defer {
            if accessed {
                source.stopAccessingSecurityScopedResource()
            }
        }
        // Get fresh values when Finder calls us again with the same URL.
        source.removeAllCachedResourceValues()
        let keys: Set<URLResourceKey> = [.isAliasFileKey, .isSymbolicLinkKey]
        guard let values = try? source.resourceValues(forKeys: keys) else {
            return nil
        }
        // Foundation classifies POSIX symlinks as aliases too. Preserve each tool's symlink rules.
        guard values.isSymbolicLink != true, values.isAliasFile == true else {
            return source
        }
        guard let target = try? URL(resolvingAliasFileAt: source, options: [.withoutUI, .withoutMounting]),
              target.isFileURL,
              let resolvedValues = try? target.resourceValues(forKeys: keys),
              resolvedValues.isAliasFile != true, resolvedValues.isSymbolicLink != true else {
            return nil
        }
        return target
    }

    static func finderSelection(from sources: [URL]?) -> [URL]? {
        guard let sources else {
            return nil
        }
        let targets = sources.compactMap { finderTarget(from: $0) }
        // An invalid alias must not turn a multi-selection into a smaller actionable selection.
        return targets.count == sources.count ? targets : nil
    }
}

@objc(JobsOrderedFinderMenuFinderSync)
final class OrderedFinderMenu: FIFinderSync {

    struct Provider {
        let application: String
        let extensionName: String
        let make: (Bundle) -> FIFinderSync
        var withTargets: (URL?, [URL]?, () -> Void) -> Void = { _, _, body in body() }

        var managesExecutionPermission: Bool {
            return application == "JobsRunAuthorizer" || application == "JobsRunAuthorizationRevoker"
        }
    }

    private struct Context: Equatable {
        let kind: FIMenuKind
        let target: URL?
        let selection: [URL]
        let resolvedTarget: URL?
        let resolvedSelection: [URL]?

        var executePermissionProvider: String? {
            guard kind == .contextualMenuForItems,
                  let resolvedSelection, resolvedSelection.count == 1,
                  let file = resolvedSelection.first, file.isFileURL,
                  let attributes = try? FileManager.default.attributesOfItem(atPath: file.path),
                  attributes[.type] as? FileAttributeType == .typeRegular,
                  let permissions = attributes[.posixPermissions] as? NSNumber else {
                return nil
            }
            return permissions.intValue & 0o111 == 0 ? "JobsRunAuthorizer" : "JobsRunAuthorizationRevoker"
        }
    }

    private struct Action {
        let provider: Provider
        let delegate: FIFinderSync
        let original: NSMenuItem
        let context: Context
    }

    var applications = Bundle.main.bundleURL.deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var targetedURL: () -> URL? = { FIFinderSyncController.default().targetedURL() }
    var selectedURLs: () -> [URL]? = { FIFinderSyncController.default().selectedItemURLs() }
    var buildRouteDirectory = accountHomeDirectory()?.appendingPathComponent(
        "Library/Application Support/JobsFinderExtensions/OrderedFinderMenuBuildRoutes", isDirectory: true
    )
    private var delegates: [String: FIFinderSync] = [:]
    private var actions: [Int: Action] = [:]
    private var nextTag = 0
    private let readMountedNetworkVolumes: () -> Set<URL>?
    private let updateDirectoryURLs: (Set<URL>) -> Void
    private let notificationCenter: NotificationCenter
    private var volumeObservers: [NSObjectProtocol] = []
    private var observedDirectories: Set<URL> = []

    override convenience init() {
        self.init(readMountedNetworkVolumes: Self.mountedNetworkVolumes,
                  updateDirectoryURLs: { FIFinderSyncController.default().directoryURLs = $0 },
                  notificationCenter: NSWorkspace.shared.notificationCenter)
    }

    init(readMountedNetworkVolumes: @escaping () -> Set<URL>?,
         updateDirectoryURLs: @escaping (Set<URL>) -> Void,
         notificationCenter: NotificationCenter) {
        self.readMountedNetworkVolumes = readMountedNetworkVolumes
        self.updateDirectoryURLs = updateDirectoryURLs
        self.notificationCenter = notificationCenter
        super.init()
        for name in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification,
                     NSWorkspace.didRenameVolumeNotification] {
            let observer = notificationCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.refreshObservedDirectories()
            }
            volumeObservers.append(observer)
        }
        refreshObservedDirectories()
    }

    deinit {
        for observer in volumeObservers {
            notificationCenter.removeObserver(observer)
        }
    }

    private func refreshObservedDirectories() {
        let root = URL(fileURLWithPath: "/", isDirectory: true)
        let mountedVolumes = readMountedNetworkVolumes()
        // 挂载表暂时不可读时，保留已登记的共享卷。
        guard mountedVolumes != nil || observedDirectories.isEmpty else {
            return
        }
        let directories = (mountedVolumes ?? []).union([root])
        guard directories != observedDirectories else {
            return
        }
        observedDirectories = directories
        updateDirectoryURLs(directories)
    }

    static func isBrowsableNetworkVolume(flags: UInt32) -> Bool {
        return flags & UInt32(MNT_LOCAL | MNT_DONTBROWSE) == 0
    }

    private static func mountedNetworkVolumes() -> Set<URL>? {
        // 只读取内核挂载快照，避免等待离线共享卷响应。
        var pointer: UnsafeMutablePointer<statfs>?
        let count = getmntinfo_r_np(&pointer, MNT_NOWAIT)
        guard let pointer else {
            return nil
        }
        defer {
            free(pointer)
        }
        guard count > 0 else {
            return nil
        }
        var volumes: Set<URL> = []
        for entry in UnsafeBufferPointer(start: pointer, count: Int(count))
            where isBrowsableNetworkVolume(flags: entry.f_flags) {
            let url = withUnsafeBytes(of: entry.f_mntonname) { bytes -> URL? in
                guard let path = bytes.bindMemory(to: CChar.self).baseAddress,
                      path.pointee == CChar(UInt8(ascii: "/")) else {
                    return nil
                }
                return URL(fileURLWithFileSystemRepresentation: path, isDirectory: true, relativeTo: nil)
            }
            if let url {
                volumes.insert(url)
            }
        }
        return volumes
    }


    // 菜单只读取排序偏好。功能开关、上下文验证和点击派发继续由提供者负责。
    var orderURL = accountHomeDirectory()?.appendingPathComponent(
        "Library/Application Support/JobsFinderExtensions/feature-order.conf"
    )

    private static let moduleIDs = [
        "JobsFileCreator": "file-create", "JobsGitInitializer": "git-init",
        "JobsGitHubCreator": "github-create", "JobsGitHubSync": "github-init-push",
        "JobsGitFilter": "git-filter",
        "JobsEnvironmentUpdater": "environment-update", "JobsSendTo": "send-to",
        "JobsFileVisibility": "file-visibility", "JobsFileHasher": "file-hash",
        "JobsMermaidExporter": "mermaid-export", "JobsReadmeOpener": "open-readme",
        "JobsProjectWebsite": "project-website",
        "JobsPathCopier": "path_copier", "JobsRunAuthorizer": "run-authorize",
        "JobsRunAuthorizationRevoker": "run-revoke", "JobsCommandShortcutCreator": "command-shortcut-create",
        "JobsIPAResigner": "ipa-resign", "JobsDiskSpaceInfo": "disk-space-info",
        "JobsPermanentDeleter": "permanent-delete"
    ]

    // 默认按用途排列。每个面板组独占一组位置，允许组内动作跨越原有的用途分界。
    private static let layout: [(group: String, ids: [String])] = [
        ("general", ["file-create", "command-shortcut-create"]),
        ("git", ["git-init", "github-create", "github-init-push", "git-filter"]),
        ("simulators", ["ios-simulator-create", "android-simulator-create", "harmony-simulator-create"]),
        ("general", ["open-readme", "project-website", "terminal_open"]),
        ("ide", ["android_studio_opener", "vscode_opener", "xcode_opener"]),
        ("frontend-harmony", ["frontend-harmony-open-deveco"]),
        ("simulators", ["android-simulator-repair", "harmony-simulator-repair"]),
        ("general", ["send-to", "file-visibility", "file-hash", "mermaid-export", "path_copier",
                     "run-authorize", "run-revoke", "hidden-files-toggle", "file_content", "file_merge",
                     "file_split", "environment-update", "codegraph_bootstrap"]),
        ("git", ["JobsProjectTools"]),
        ("ios", ["JobsIOSTools", "ipa-resign"]),
        ("flutter", ["JobsFlutterTools"]),
        ("frontend-harmony", ["frontend-harmony"]),
        ("frontend", ["JobsFrontendTools"]),
        ("languages", ["JobsLanguageTools"]),
        ("general", ["disk-space-info", "clean_build_artifacts", "permanent-delete"])
    ]

    private static let groupSlots: [[(id: String, index: Int)]] = {
        var slots: [String: [(id: String, index: Int)]] = [:]
        var index = 0
        for (group, ids) in layout {
            for id in ids {
                slots[group, default: []].append((id, index))
                index += 1
            }
        }
        return Array(slots.values)
    }()

    // 同一组中同时有一级动作和子菜单时，子菜单取全部成员中最靠前的位置。
    private static let submenuMembers = [
        "JobsProjectTools": ["git-pull", "git-add", "git-add-commit", "git-add-commit-push",
                             "git_empty_commit_push", "git-push", "git-add-to-parent", "git-rollback", "git_remote",
                             "git_remote_copier", "git-proxy-configure"],
        "JobsIOSTools": ["pod_install", "ios-pod-update", "ios-disable-sandbox", "ios-install-cocoapods",
                         "ios-pods-source-github", "ios-extract-pods", "ios-xcode-dependencies",
                         "ios-pod-repo-update", "ios-pod-build-check", "ios-code-snippets",
                         "ios-clean-build-artifacts", "ios-create-simulator", "ios-run-project",
                         "ios-package-project", "ios-pif-unlock"],
        "frontend-harmony": ["configure", "run", "build", "pull", "export", "import", "upgrade",
                             "automation", "doctor", "clean"].map { "frontend-harmony-" + $0 }
    ]

    private static let defaultIDs = layout.flatMap { section in
        return section.ids.flatMap { submenuMembers[$0] ?? [$0] }
    } + [
        "flutter-project-setup", "flutter-run",
        "flutter-pub-get", "flutter-android-dependencies", "flutter-pods-dependencies",
        "flutter-spm-dependencies", "flutter-ohos-dependencies", "flutter-native-dependencies",
        "flutter-flutter-precache", "flutter-web-dependencies", "flutter-upgrade-dependencies",
        "flutter-upgrade-pub", "flutter-upgrade-android", "flutter-upgrade-ios",
        "flutter-upgrade-macos", "flutter-upgrade-harmony", "flutter-upgrade-web",
        "flutter-upgrade-linux", "flutter-upgrade-windows", "flutter-upgrade-native",
        "flutter-export-all-dependencies", "flutter-extract", "flutter-export-private-dependencies",
        "flutter-import-all-dependencies", "flutter-import-dependencies", "flutter-import-private-dependencies",
        "flutter-export-gradle-dependencies", "flutter-import-gradle-dependencies", "flutter-export-pods-dependencies",
        "flutter-import-pods-dependencies", "flutter-export-spm-dependencies", "flutter-import-spm-dependencies",
        "flutter-export-ohos-dependencies", "flutter-import-ohos-dependencies", "flutter-export-native-dependencies",
        "flutter-import-native-dependencies", "flutter-export-precache-dependencies", "flutter-import-precache-dependencies",
        "flutter-export-web-dependencies", "flutter-import-web-dependencies", "flutter-sdk-version",
        "flutter-sdk-manage", "flutter-ohos-sdk-manage", "flutter-java-manage",
        "flutter-gradle-download", "flutter-codegen", "flutter-package-ios",
        "flutter-package-android", "flutter-package-ohos", "flutter-native-doctor",
        "flutter-harmony-doctor", "flutter-android-doctor", "flutter-ios-doctor",
        "flutter-web-doctor", "flutter-macos-doctor", "flutter-windows-doctor",
        "flutter-linux-doctor", "flutter-repair-android", "flutter-repair-imports",
        "flutter-repair-namespace", "flutter-repair-package-imports", "flutter-clean-build-artifacts",
        "flutter-maintenance"
    ]

    static func featurePositions(
        at url: URL?
    ) -> [String: Int] {
        var positions: [String: Int] = [:]
        if let url {
            let descriptor = open(url.path, O_RDONLY | O_NONBLOCK | O_CLOEXEC | O_NOFOLLOW)
            if descriptor >= 0 {
                defer {
                    close(descriptor)
                }
                var info = stat()
                if fstat(descriptor, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
                   info.st_uid == getuid(), info.st_size > 0, info.st_size <= 65_536 {
                    var bytes = [UInt8](repeating: 0, count: Int(info.st_size))
                    let count = bytes.withUnsafeMutableBytes { read(descriptor, $0.baseAddress, $0.count) }
                    if count == bytes.count, let text = String(bytes: bytes, encoding: .utf8) {
                        var keys = text.split(whereSeparator: { $0.isNewline }).map(String.init)
                        if Set(keys).count == keys.count {
                            // 与管理面板一致，补入旧版排序缺少的入口。
                            if !keys.contains("project-website"),
                               let anchor = keys.firstIndex(of: "open-readme") {
                                keys.insert("project-website",
                                            at: anchor + 1)
                            }
                            if !keys.contains("git-filter"),
                               let anchor = keys.firstIndex(of: "github-init-push") {
                                keys.insert("git-filter",
                                            at: anchor + 1)
                            }
                            // 旧版默认顺序把提交排在组尾。只迁移未改动的顺序，保留用户自定义的相对位置。
                            let previous = ["git-pull", "git-push", "git-rollback", "git_remote",
                                            "git_remote_copier", "git-proxy-configure", "git_empty_commit_push"]
                            let added = ["git-add", "git-add-commit", "git-add-commit-push"]
                            if !keys.contains(where: added.contains),
                               let anchor = keys.firstIndex(of: "git-pull") {
                                var inserted = added
                                if keys.filter({ previous.contains($0) }) == previous {
                                    keys.removeAll { $0 == "git_empty_commit_push" }
                                    inserted.append("git_empty_commit_push")
                                }
                                keys.insert(contentsOf: inserted,
                                             at: anchor + 1)
                            }
                            if !keys.contains("git-add-to-parent"),
                               let anchor = keys.firstIndex(of: "git-push") {
                                keys.insert("git-add-to-parent",
                                            at: anchor + 1)
                            }
                            for key in keys {
                                positions[key] = positions.count
                            }
                        }
                    }
                }
            }
        }
        for key in defaultIDs where positions[key] == nil {
            positions[key] = positions.count
        }
        return positions
    }

    // 先为全部动作分配位置，最后才显示当前可见的条目，防止开关、选区变化引发跳位。
    private static func rootPositions(using positions: [String: Int]) -> [String: Int] {
        var result: [String: Int] = [:]
        for slots in groupSlots {
            let ordered = slots.map { slot in
                let rank = submenuMembers[slot.id]?.compactMap { positions[$0] }.min() ?? positions[slot.id]
                return (id: slot.id, rank: rank ?? Int.max)
            }.sorted { $0.rank < $1.rank }
            for (slot, item) in zip(slots, ordered) {
                result[item.id] = slot.index
            }
        }
        return result
    }

    // 只移动现有条目，完整保留 tag、selector、可用状态及原有子菜单。
    static func applyOrder(
        to menu: NSMenu,
        positions: [String: Int],
        topLevel: Bool = true
    ) {
        let items = menu.items
        guard items.count > 1 else {
            return
        }
        let ranks = topLevel ? rootPositions(using: positions) : positions
        let keys: [(Int, Int)] = items.enumerated().map { offset, item in
            let id = item.identifier?.rawValue ?? ""
            let rank = id.split(separator: ",").compactMap { ranks[String($0)] }.min() ?? Int.max
            return (rank, offset)
        }
        let indices = items.indices.sorted { keys[$0] < keys[$1] }
        guard indices != Array(items.indices) else {
            return
        }
        menu.removeAllItems()
        for index in indices {
            menu.addItem(items[index])
        }
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        switch menuKind {
        case .contextualMenuForItems, .contextualMenuForContainer, .contextualMenuForSidebar:
            break
        default:
            return nil
        }
        let context = context(for: menuKind)
        let permissionProvider = context.executePermissionProvider
        let menu = NSMenu.orderedFinderMenu()
        let positions = Self.featurePositions(at: orderURL)
        for provider in Self.providers {
            guard !provider.managesExecutionPermission || provider.application == permissionProvider else {
                continue
            }
            guard let bundle = providerBundle(provider) else {
                delegates.removeValue(forKey: provider.application)
                continue
            }
            let delegate = delegates[provider.application] ?? provider.make(bundle)
            delegates[provider.application] = delegate
            provider.withTargets(context.resolvedTarget, context.resolvedSelection) {
                if let contribution = delegate.menu(for: menuKind) {
                    append(contribution, to: menu, provider: provider, delegate: delegate,
                           context: context, positions: positions, topLevel: true)
                }
            }
        }
        Self.applyOrder(to: menu, positions: positions)
        if menu.items.contains(where: { $0.isEnabled && $0.hasSubmenu }) {
            Self.prepareGroupClicks()
        }
        return menu.items.isEmpty ? nil : menu
    }

    // 只唤醒本扩展所在的菜单宿主。请求不包含工程路径、文件名或命令。
    private static func prepareGroupClicks() {
        let plugin = Bundle.main
        let host = plugin.bundleURL.deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        guard plugin.bundleIdentifier == "com.jobs.finderextensions.orderedmenu.findersync",
              Bundle(url: host)?.bundleIdentifier == "com.jobs.finderextensions.orderedmenu",
              NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.apple.finder",
              let request = URL(string: "jobs-ordered-menu://groups") else {
            return
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        configuration.addsToRecentItems = false
        configuration.promptsUserIfNeeded = false
        configuration.allowsRunningApplicationSubstitution = false
        NSWorkspace.shared.open([request],
                                withApplicationAt: host,
                                configuration: configuration)
    }

    private func context(for kind: FIMenuKind) -> Context {
        let target = targetedURL()
        let selection = kind == .contextualMenuForItems ? selectedURLs() ?? [] : []
        return Context(kind: kind, target: target, selection: selection,
                       resolvedTarget: kind == .contextualMenuForItems ? target : Self.finderTarget(from: target),
                       resolvedSelection: Self.finderSelection(from: selection))
    }

    private func providerBundle(_ provider: Provider) -> Bundle? {
        let app = applications.appendingPathComponent(provider.application + ".app", isDirectory: true)
        let plugin = app.appendingPathComponent("Contents/PlugIns/" + provider.extensionName + ".appex", isDirectory: true)
        guard plugin.resolvingSymlinksInPath().path == plugin.path,
              let bundle = Bundle(url: plugin), let bundleID = bundle.bundleIdentifier,
              !hasBuildRoute(for: bundleID),
              let version = bundle.object(forInfoDictionaryKey: "JobsOrderedFinderMenuVersion") as? Int,
              version == 1 || (bundleID == "com.jobs.JobsFrontendTools.FinderSyncExtension" && version == 2),
              let info = bundle.object(forInfoDictionaryKey: "NSExtension") as? [String: Any],
              info["NSExtensionPointIdentifier"] as? String == "com.apple.FinderSync",
              bundle.executableURL.map({ FileManager.default.isExecutableFile(atPath: $0.path) }) == true else {
            return nil
        }
        return bundle
    }

    private func hasBuildRoute(for bundleID: String) -> Bool {
        guard bundleID.hasPrefix("com.jobs."), bundleID.range(of: #"^[A-Za-z0-9.-]+$"#, options: .regularExpression) != nil,
              let marker = buildRouteDirectory?.appendingPathComponent(bundleID) else {
            return false
        }
        return (try? FileManager.default.attributesOfItem(atPath: marker.path)) != nil
    }

    // Finder 沙盒中的 Home 会重定向，管理器的安装位置标记使用真实账户目录。
    private static func accountHomeDirectory() -> URL? {
        var bufferSize = max(16_384, Int(sysconf(_SC_GETPW_R_SIZE_MAX)))
        while bufferSize <= 1_048_576 {
            var account = passwd()
            var result: UnsafeMutablePointer<passwd>?
            var buffer = [CChar](repeating: 0, count: bufferSize)
            let lookup = buffer.withUnsafeMutableBufferPointer { storage -> (Int32, String?) in
                let code = getpwuid_r(getuid(), &account, storage.baseAddress, storage.count, &result)
                guard code == 0, let path = result?.pointee.pw_dir else {
                    return (code, nil)
                }
                return (code, String(cString: path))
            }
            if lookup.0 == 0, let path = lookup.1, path.hasPrefix("/") {
                return URL(fileURLWithPath: path, isDirectory: true)
            }
            guard lookup.0 == ERANGE else {
                return nil
            }
            bufferSize *= 2
        }
        return nil
    }

    private func append(
        _ source: NSMenu,
        to destination: NSMenu,
        provider: Provider,
        delegate: FIFinderSync,
        context: Context,
        positions: [String: Int],
        topLevel: Bool
    ) {
        for original in source.items {
            guard let item = original.copy() as? NSMenuItem else {
                continue
            }
            item.identifier = original.identifier
            if topLevel {
                let module = provider.application
                // 未显式赋值时 AppKit 也可能返回 selector 名，单一功能按模块标识确定。
                if let id = Self.moduleIDs[module] {
                    item.identifier = NSUserInterfaceItemIdentifier(id)
                } else if module == "JobsFrontendTools",
                          original.submenu?.items.first?.identifier?.rawValue.hasPrefix("frontend-harmony-") == true {
                    // DevEco 仅影响鸿蒙项目，不改变 RN、Android、Web 和 uni-app 所在位置。
                    item.identifier = NSUserInterfaceItemIdentifier("frontend-harmony")
                } else if original.hasSubmenu || module == "JobsFlutterTools" {
                    item.identifier = NSUserInterfaceItemIdentifier(module)
                }
            }
            if let submenu = original.submenu {
                let children = NSMenu.orderedFinderMenu(title: submenu.title)
                append(submenu, to: children, provider: provider, delegate: delegate,
                       context: context, positions: positions, topLevel: false)
                Self.applyOrder(to: children, positions: positions, topLevel: false)
                item.byFinderSubmenu(children)
            } else if original.action != nil, original.isEnabled {
                nextTag += 1
                actions[nextTag] = Action(provider: provider, delegate: delegate, original: original, context: context)
                actions.removeValue(forKey: nextTag - 2048)
                item.tag = nextTag
                item.target = self
                item.action = #selector(performOrderedFinderAction(_:))
            }
            destination.addItem(item)
        }
    }

    @objc func performOrderedFinderAction(_ item: NSMenuItem) {
        // Finder 保留 tag 并将点击送给 principal。同一菜单的原始条目保留业务参数和 selector。
        guard let action = actions.removeValue(forKey: item.tag) else {
            return
        }
        let currentContext = context(for: action.context.kind)
        guard action.context == currentContext,
              providerBundle(action.provider) != nil,
              !action.provider.managesExecutionPermission || currentContext.executePermissionProvider == action.provider.application,
              let selector = action.original.action,
              let target = action.original.target as? NSObject,
              target.responds(to: selector) else {
            return
        }
        action.provider.withTargets(currentContext.resolvedTarget, currentContext.resolvedSelection) {
            _ = target.perform(selector, with: action.original)
        }
    }
}

private extension NSMenuItem {

    @discardableResult
    func byFinderSubmenu(_ children: NSMenu) -> Self {
        // 复制或重新挂载子菜单都会恢复 submenuAction:，在最后一次挂载后清除。
        submenu = children
        action = nil
        target = nil
        return self
    }
}

private extension NSMenu {

    static func orderedFinderMenu(title: String = "") -> NSMenu {
        let menu = NSMenu(title: title)
        menu.autoenablesItems = false
        return menu
    }
}
