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
                    append(contribution, to: menu, provider: provider, delegate: delegate, context: context)
                }
            }
        }
        return menu.items.isEmpty ? nil : menu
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

    private func append(_ source: NSMenu, to destination: NSMenu, provider: Provider,
                        delegate: FIFinderSync, context: Context) {
        for original in source.items {
            guard let item = original.copy() as? NSMenuItem else {
                continue
            }
            if let submenu = original.submenu {
                let children = NSMenu.orderedFinderMenu(title: submenu.title)
                append(submenu, to: children, provider: provider, delegate: delegate, context: context)
                item.submenu = children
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

private extension NSMenu {

    static func orderedFinderMenu(title: String = "") -> NSMenu {
        let menu = NSMenu(title: title)
        menu.autoenablesItems = false
        return menu
    }
}
