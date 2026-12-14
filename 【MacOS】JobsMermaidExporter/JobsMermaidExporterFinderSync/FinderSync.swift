//
//  FinderSync.swift
//  JobsMermaidExporterFinderSync
//
//  Created by Jobs on 2026年12月13日，星期日.
//

import AppKit
import FinderSync

final class FinderSync: FIFinderSync {
    private var targets: [Int: MermaidTarget] = [:]
    private var nextTag = 0

    private var plugin: URL {
        #if JOBS_ORDERED_FINDER_MENU
        return orderedFinderProviderBundle.bundleURL
        #else
        return Bundle.main.bundleURL
        #endif
    }

    override init() {
        super.init()
        #if !JOBS_ORDERED_FINDER_MENU
        FIFinderSyncController.default().directoryURLs = [URL(fileURLWithPath: "/",
                                                              isDirectory: true)]
        #endif
    }

    private func target(for kind: FIMenuKind) -> MermaidTarget? {
        switch kind {
        case .contextualMenuForContainer:
            #if JOBS_ORDERED_FINDER_MENU
            return .background(orderedFinderTarget())
            #else
            return .background(FIFinderSyncController.default().targetedURL())
            #endif
        case .contextualMenuForItems:
            #if JOBS_ORDERED_FINDER_MENU
            return .selection(orderedFinderSelection())
            #else
            guard let urls = FIFinderSyncController.default().selectedItemURLs() else {
                return nil
            }
            let resolved = urls.compactMap(Self.finderTarget)
            return urls.count == resolved.count ? .selection(resolved) : nil
            #endif
        default:
            return nil
        }
    }

    #if !JOBS_ORDERED_FINDER_MENU
    private static func finderTarget(_ url: URL) -> URL? {
        var source = url
        let scoped = source.startAccessingSecurityScopedResource()
        defer {
            if scoped {
                source.stopAccessingSecurityScopedResource()
            }
        }
        source.removeAllCachedResourceValues()
        let keys: Set<URLResourceKey> = [.isAliasFileKey, .isSymbolicLinkKey]
        guard source.isFileURL,
              let values = try? source.resourceValues(forKeys: keys),
              values.isSymbolicLink != true else {
            return nil
        }
        if values.isAliasFile == true {
            return try? URL(resolvingAliasFileAt: source,
                            options: [.withoutUI, .withoutMounting])
        }
        return source
    }
    #endif

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        #if !JOBS_ORDERED_FINDER_MENU
        guard !MermaidHost.isCoordinated(plugin) else {
            return nil
        }
        #endif
        guard let selection = target(for: menuKind),
              nextTag < Int.max else {
            return nil
        }
        // Finder 复制菜单时仅保留 tag，点击时再次核对菜单对应的选择。
        nextTag += 1
        targets[nextTag] = selection
        targets.removeValue(forKey: nextTag - 64)
        let menu = NSMenu()
        let item = menu.addItem(withTitle: "🧜 导出 Mermaid 图",
                                action: #selector(exportDiagrams(_:)),
                                keyEquivalent: "")
        item.tag = nextTag
        item.target = self
        return menu
    }

    @objc private func exportDiagrams(_ item: NSMenuItem) {
        guard let selection = targets.removeValue(forKey: item.tag),
              target(for: selection == .desktop ? .contextualMenuForContainer : .contextualMenuForItems) == selection,
              let request = selection.requestURL(),
              let app = MermaidHost.applicationURL(forExtension: plugin) else {
            showFailure("选择或扩展位置已变化，请重新右键。")
            return
        }
        // Finder 沙盒会忽略 NSWorkspace 的进程参数，改用单条带点击标识的请求。
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.allowsRunningApplicationSubstitution = false
        configuration.addsToRecentItems = false
        configuration.activates = false
        NSWorkspace.shared.open([request],
                                withApplicationAt: app,
                                configuration: configuration) { _, error in
            if let error {
                DispatchQueue.main.async {
                    self.showFailure(error.localizedDescription)
                }
            }
        }
    }

    private func showFailure(_ details: String) {
        let alert = NSAlert()
        alert.messageText = "无法导出 Mermaid 图"
        alert.informativeText = details
        alert.runModal()
    }
}
