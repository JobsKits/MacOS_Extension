//
//  FinderSync.swift
//  JobsFileVisibilityFinderSync
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import AppKit
import FinderSync

// Each Finder extension carries the resolver so it can still build independently.
private extension FinderSync {

    static func normalizedTarget(_ url: URL) -> URL {
        // Standardization removes the host even from a non-local file URL.
        guard url.isFileURL, url.host == nil || url.host == "" || url.host == "localhost" else {
            return url
        }
        return url.standardizedFileURL
    }

    static func finderTarget(from read: @autoclosure () -> URL?) -> URL? {
        #if JOBS_ORDERED_FINDER_MENU
        let candidate = orderedFinderTarget()
        #else
        let candidate = read()
        #endif
        guard var source = candidate else {
            return nil
        }
        guard source.isFileURL, source.host == nil || source.host == "" || source.host == "localhost" else {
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
            return normalizedTarget(source)
        }
        guard let target = try? URL(resolvingAliasFileAt: source, options: [.withoutUI, .withoutMounting]),
              target.isFileURL,
              let resolvedValues = try? target.resourceValues(forKeys: keys),
              resolvedValues.isAliasFile != true, resolvedValues.isSymbolicLink != true else {
            return nil
        }
        return normalizedTarget(target)
    }

    static func finderSelection(from read: @autoclosure () -> [URL]?) -> [URL]? {
        #if JOBS_ORDERED_FINDER_MENU
        return orderedFinderSelection()?.map(normalizedTarget)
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

    private var nextTag = 0
    private var requests: [Int: FileVisibilityRequest] = [:]

    override init() {
        super.init()
        #if !JOBS_ORDERED_FINDER_MENU
        FIFinderSyncController.default().byDirectoryURLs([URL(fileURLWithPath: "/", isDirectory: true)])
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
        let urls: [URL]
        let target: URL?
        switch menuKind {
        /// Finder supplies the actual selected files and folders.
        case .contextualMenuForItems:
            urls = Self.finderSelection(from: FIFinderSyncController.default().selectedItemURLs()) ?? []
            target = urls.count > 1 ? Self.finderTarget(from: FIFinderSyncController.default().targetedURL()) : nil
        /// The sidebar's targeted URL is the actual folder.
        case .contextualMenuForSidebar:
            urls = Self.finderTarget(from: FIFinderSyncController.default().targetedURL()).map { [$0] } ?? []
            target = nil
        /// Background and virtual locations do not represent selected objects.
        default:
            return nil
        }
        guard !urls.isEmpty else {
            return nil
        }
        let selection = urls.count <= 128 ? urls.compactMap(FileVisibilityContext.inspect) : []
        let complete = selection.count == urls.count
        let actions = complete
            ? FileVisibilityContext.actions(for: selection, targetedItem: target.flatMap(FileVisibilityContext.snapshot))
            : [true, false]
        let items = selection.map(\.item)
        let menu = NSMenu.make()
        for hidden in actions {
            let title = FileVisibilityLocalization.text(hidden ? "hide" : "show")
            guard complete, let request = FileVisibilityRequest(items: items, hidden: hidden),
                  nextTag < Int.max else {
                menu.byAddItem(NSMenuItem.make(title: title, enabled: false))
                continue
            }
            nextTag += 1
            requests[nextTag] = request
            // Retain a bounded set of immutable right-click snapshots; never query a later selection.
            if requests.count > 128, let oldest = requests.keys.min() {
                requests.removeValue(forKey: oldest)
            }
            menu.byAddItem(NSMenuItem.make(title: title, action: #selector(changeVisibility(_:)), target: self)
                .byTag(nextTag))
        }
        return menu
    }

    @objc private func changeVisibility(_ sender: NSMenuItem) {
        guard let request = requests.removeValue(forKey: sender.tag),
              let url = request.url,
              let host = FileVisibilityHost.applicationURL(forExtension: providerBundle.bundleURL) else {
            NSAlert.make()
                .byMessageText(FileVisibilityLocalization.text("failureTitle"))
                .byInformativeText(FileVisibilityLocalization.text("expired"))
                .byAddButton(FileVisibilityLocalization.text("ok"))
                .runModal()
            return
        }
        NSWorkspace.shared.byOpenURLs([url], withApplicationAt: host, configuration: NSWorkspace.OpenConfiguration.make()) { _, error in
            guard let error else {
                return
            }
            DispatchQueue.main.async {
                NSAlert.make()
                    .byMessageText(FileVisibilityLocalization.text("failureTitle"))
                    .byInformativeText(error.localizedDescription)
                    .byAddButton(FileVisibilityLocalization.text("ok"))
                    .runModal()
            }
        }
    }
}
