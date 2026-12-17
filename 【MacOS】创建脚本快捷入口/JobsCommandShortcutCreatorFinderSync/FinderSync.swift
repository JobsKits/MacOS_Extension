//
//  FinderSync.swift
//  JobsCommandShortcutCreatorFinderSync
//
//  Created by Jobs on 2026年11月13日，星期五.
//

import AppKit
import FinderSync

// Each Finder extension carries the resolver so it can still build independently.
private extension FinderSync {

    static func finderTarget(from read: @autoclosure () -> URL?) -> URL? {
        #if JOBS_ORDERED_FINDER_MENU
        return orderedFinderTarget()
        #else
        guard var source = read() else {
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
        #endif
    }

    static func finderSelection(from read: @autoclosure () -> [URL]?) -> [URL]? {
        #if JOBS_ORDERED_FINDER_MENU
        return orderedFinderSelection()
        #else
        guard let sources = read() else {
            return nil
        }
        let targets = sources.compactMap { finderTarget(from: $0) }
        // An invalid alias must not turn a multi-selection into a smaller actionable selection.
        return targets.count == sources.count ? targets : nil
        #endif
    }
}

final class FinderSync: FIFinderSync {

    private var providerBundle: Bundle {
        #if JOBS_ORDERED_FINDER_MENU
        return orderedFinderProviderBundle
        #else
        return Bundle.main
        #endif
    }

    private var nextRequestTag = 0
    private var requests: [Int: CommandShortcutRequest] = [:]
    private let requestLimit = 64

    override init() {
        super.init()
        #if !JOBS_ORDERED_FINDER_MENU
        FIFinderSyncController.default().byDirectoryURLs([URL(fileURLWithPath: "/",
                                                             isDirectory: true)])
        #endif
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        #if !JOBS_ORDERED_FINDER_MENU
        let host = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let applications = host.deletingLastPathComponent()
        let container = applications.deletingLastPathComponent().deletingLastPathComponent()
        if applications.lastPathComponent == "Applications",
           Bundle(url: container)?.bundleIdentifier == "com.jobs.finderextensions.manager",
           let coordinator = Bundle(url: applications.appendingPathComponent("JobsOrderedFinderMenu.app")),
           coordinator.bundleIdentifier == "com.jobs.finderextensions.orderedmenu",
           coordinator.object(forInfoDictionaryKey: "JobsOrderedFinderMenuVersion") as? Int == 1 {
            return nil
        }
        #endif
        guard let directory = selectedDirectory(for: menuKind),
              let request = CommandShortcutRequest(directoryURL: directory),
              nextRequestTag < Int.max else {
            return nil
        }
        nextRequestTag += 1
        let tag = nextRequestTag
        requests[tag] = request
        if requests.count > requestLimit,
           let oldest = requests.keys.min() {
            requests.removeValue(forKey: oldest)
        }
        return NSMenu.make()
            .byAddItem(NSMenuItem.make(title: CommandShortcutLocalization.text("menu") + "…",
                                        action: #selector(createShortcut(_:)),
                                        target: self)
                .byTag(tag))
    }

    private func selectedDirectory(for menuKind: FIMenuKind) -> URL? {
        let target: URL?
        switch menuKind {
        case .contextualMenuForItems:
            let selected = Self.finderSelection(from: FIFinderSyncController.default().selectedItemURLs()) ?? []
            guard selected.count == 1 else {
                return nil
            }
            target = selected[0]
        case .contextualMenuForSidebar:
            target = Self.finderTarget(from: FIFinderSyncController.default().targetedURL())
        default:
            return nil
        }
        return CommandShortcutContext.directory(isContainer: true,
                                                  targetedURL: target)
    }

    @objc private func createShortcut(_ sender: NSMenuItem) {
        // Finder 复制菜单时保留 tag；使用本次右键的目录快照，不改用后来选中的目录。
        guard let request = requests.removeValue(forKey: sender.tag) else {
            showFailure(CommandShortcutLocalization.text("expired"))
            return
        }
        guard CommandShortcutContext.directory(isContainer: true,
                                                 targetedURL: request.directoryURL) != nil,
              let url = request.url else {
            showFailure(CommandShortcutLocalization.text("invalidTarget"))
            return
        }
        guard let applicationURL = CommandShortcutHost.applicationURL(forExtension: providerBundle.bundleURL) else {
            showFailure(CommandShortcutLocalization.text("hostMissing"))
            return
        }
        NSWorkspace.shared.byOpenURLs([url],
                                       withApplicationAt: applicationURL,
                                       configuration: NSWorkspace.OpenConfiguration.make()) { _, error in
            guard let error else {
                return
            }
            DispatchQueue.main.async {
                self.showFailure(CommandShortcutLocalization.text("openFailed") + ": " + error.localizedDescription)
            }
        }
    }

    private func showFailure(_ message: String) {
        NSAlert.make()
            .byMessageText(CommandShortcutLocalization.text("failureTitle"))
            .byInformativeText(message)
            .byAlertStyle(.warning)
            .byAddButton(CommandShortcutLocalization.text("ok"))
            .runModal()
    }
}
