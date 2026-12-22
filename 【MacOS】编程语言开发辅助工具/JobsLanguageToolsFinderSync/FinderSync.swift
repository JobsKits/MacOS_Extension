//
//  FinderSync.swift
//  JobsLanguageToolsFinderSync
//
//  Created by Jobs on 2026年12月21日，星期一.
//

import AppKit
import FinderSync

private extension NSMenu {

    @discardableResult
    func byAddFinderGroup(_ children: NSMenu) -> Self {
        autoenablesItems = false
        let group = NSMenuItem(title: children.title,
                               action: nil,
                               keyEquivalent: "")
        // AppKit 关联子菜单时会自动填入 submenuAction:，Finder 组名只负责展开。
        group.submenu = children
        group.action = nil
        group.target = nil
        addItem(group)
        return self
    }
}

final class FinderSync: FIFinderSync {
    private var requests: [Int: LanguageRequest] = [:]
    private var nextTag = 0

    override init() {
        super.init()
        #if !JOBS_ORDERED_FINDER_MENU
        FIFinderSyncController.default().directoryURLs = [URL(fileURLWithPath: "/", isDirectory: true)]
        #endif
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        guard menuKind == .contextualMenuForItems, !isManagedByOrderedMenu,
              let directory = selectedDirectory() else {
            return nil
        }
        // 联合入口已经对所有提供者统一排序。独立安装时只读取本包的组内顺序。
        #if JOBS_ORDERED_FINDER_MENU
        let ranks = [String: Int]()
        #else
        let ranks = LanguageConfiguration.ranks()
        #endif
        return makeMenu(directory: directory,
                        enabled: LanguageConfiguration.enabled(),
                        ranks: ranks)
    }

    // 同一根目录可能包含多种语言。只创建已启用且有实际动作的分组。
    func makeMenu(
        directory: URL,
        enabled: Set<String>,
        ranks: [String: Int] = [:]
    ) -> NSMenu? {
        guard !enabled.isEmpty else {
            return nil
        }
        let menu = NSMenu(title: "")
        for project in LanguageProject.detect(at: directory) {
            let submenu = NSMenu(title: project.title)
            var children = project.actions.map { action in
                return LanguageRequest(project: project,
                                       action: action,
                                       directory: directory)
            }.filter { enabled.contains($0.identifier) }
            if !ranks.isEmpty {
                // 未保存过的新动作附在尾部，稳定排序保留默认相对位置。
                children.sort { (ranks[$0.identifier] ?? Int.max) < (ranks[$1.identifier] ?? Int.max) }
            }
            for request in children {
                // Finder 复制菜单时只保证 tag 保留。
                nextTag += 1
                requests[nextTag] = request
                requests.removeValue(forKey: nextTag - 256)
                let item = NSMenuItem(title: request.action.title,
                                      action: #selector(performLanguageAction(_:)),
                                      keyEquivalent: "")
                #if JOBS_ORDERED_FINDER_MENU
                item.identifier = NSUserInterfaceItemIdentifier(request.identifier)
                #endif
                item.tag = nextTag
                item.target = self
                submenu.addItem(item)
            }
            if !submenu.items.isEmpty {
                menu.byAddFinderGroup(submenu)
            }
        }
        return menu.items.isEmpty ? nil : menu
    }

    @objc private func performLanguageAction(_ sender: NSMenuItem) {
        guard let request = requests.removeValue(forKey: sender.tag),
              request.isAllowed, let url = request.url else {
            return
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        NSWorkspace.shared.open([url],
                                withApplicationAt: hostURL,
                                configuration: configuration)
    }

    private func selectedDirectory() -> URL? {
        #if JOBS_ORDERED_FINDER_MENU
        guard let selection = orderedFinderSelection(), selection.count == 1, let source = selection.first else {
            return nil
        }
        return directoryURL(source)
        #else
        guard let selection = FIFinderSyncController.default().selectedItemURLs(), selection.count == 1,
              var source = selection.first, source.isFileURL else {
            return nil
        }
        let accessed = source.startAccessingSecurityScopedResource()
        defer {
            if accessed {
                source.stopAccessingSecurityScopedResource()
            }
        }
        source.removeAllCachedResourceValues()
        guard let values = try? source.resourceValues(forKeys: [.isAliasFileKey, .isSymbolicLinkKey]) else {
            return nil
        }
        if values.isAliasFile == true, values.isSymbolicLink != true {
            guard let target = try? URL(resolvingAliasFileAt: source, options: [.withoutUI, .withoutMounting]) else {
                return nil
            }
            return directoryURL(target)
        }
        return directoryURL(source)
        #endif
    }

    private func directoryURL(_ source: URL) -> URL? {
        guard source.isFileURL else {
            return nil
        }
        let directory = source.resolvingSymlinksInPath().standardizedFileURL
        guard (try? directory.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else {
            return nil
        }
        return directory
    }

    private var hostURL: URL {
        #if JOBS_ORDERED_FINDER_MENU
        let bundle = orderedFinderProviderBundle
        #else
        let bundle = Bundle.main
        #endif
        return bundle.bundleURL.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    private var isManagedByOrderedMenu: Bool {
        #if JOBS_ORDERED_FINDER_MENU
        return false
        #else
        let applications = hostURL.deletingLastPathComponent()
        let container = applications.deletingLastPathComponent().deletingLastPathComponent()
        guard applications.lastPathComponent == "Applications",
              Bundle(url: container)?.bundleIdentifier == "com.jobs.finderextensions.manager",
              let coordinator = Bundle(url: applications.appendingPathComponent("JobsOrderedFinderMenu.app")) else {
            return false
        }
        return coordinator.bundleIdentifier == "com.jobs.finderextensions.orderedmenu"
            && coordinator.object(forInfoDictionaryKey: "JobsLanguageToolsProvider") as? Bool == true
        #endif
    }
}
