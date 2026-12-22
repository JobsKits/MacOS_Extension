//
//  FinderSync.swift
//  JobsFrontendToolsFinderSync
//
//  Created by Jobs on 2026年11月28日，星期六.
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
    private var requests: [Int: FrontendRequest] = [:]
    private var nextTag = 0

    override init() {
        super.init()
        #if !JOBS_ORDERED_FINDER_MENU
        FIFinderSyncController.default().directoryURLs = [URL(fileURLWithPath: "/", isDirectory: true)]
        #endif
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        guard menuKind == .contextualMenuForItems, !isManagedByOrderedMenu,
              let directory = selectedDirectory(),
              let project = FrontendProject.detect(at: directory) else {
            return nil
        }
        let enabledActions = FrontendConfiguration.enabledActions(for: project)
        guard !enabledActions.isEmpty else {
            return nil
        }

        let menu = NSMenu(title: "")
        let submenu = NSMenu(title: project.groupTitle)
        for action in enabledActions {
            // Finder 复制菜单时保留 tag，可能丢弃 representedObject。
            nextTag += 1
            requests[nextTag] = FrontendRequest(project: project, action: action, directory: directory)
            requests.removeValue(forKey: nextTag - 128)
            let item = NSMenuItem(title: action.title, action: #selector(performFrontendAction(_:)), keyEquivalent: "")
            #if JOBS_ORDERED_FINDER_MENU
            item.identifier = NSUserInterfaceItemIdentifier((action == .setup ? FrontendAction.configure : action).identifier(for: project))
            #endif
            item.tag = nextTag
            item.target = self
            if action == .openDevEco {
                menu.addItem(item)
            } else {
                submenu.addItem(item)
            }
        }
        if !submenu.items.isEmpty {
            menu.byAddFinderGroup(submenu)
        }
        return menu
    }

    @objc private func performFrontendAction(_ sender: NSMenuItem) {
        guard let request = requests.removeValue(forKey: sender.tag),
              request.isAllowed, let url = request.url else {
            return
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        NSWorkspace.shared.open([url], withApplicationAt: hostURL, configuration: configuration)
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
            && coordinator.object(forInfoDictionaryKey: "JobsFrontendToolsLeafProvider") as? Bool == true
        #endif
    }
}
