//
//  FinderSync.swift
//  JobsIOSToolsFinderSync
//
//  Created by Jobs on 2026年10月23日，星期五.
//

import AppKit
import FinderSync

private extension NSMenu {

    @discardableResult
    func byAddFinderGroup(_ children: NSMenu) -> Self {
        autoenablesItems = false
        let group = NSMenuItem.make(title: children.title,
                                    action: nil,
                                    keyEquivalent: "") {
            $0.bySubmenu(children)
        }
        // AppKit 关联子菜单时会自动填入 submenuAction:，Finder 组名只负责展开。
        group.action = nil
        group.target = nil
        addItem(group)
        return self
    }
}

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
    private let validator = IOSProjectValidator()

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
        guard menuKind == .contextualMenuForItems || menuKind == .contextualMenuForContainer
                || menuKind == .contextualMenuForSidebar,
              let candidate = candidateURL(for: menuKind), validator.isIOSProject(at: candidate) else {
            return nil
        }
        let enabled = IOSFeatureConfiguration.enabledFeatures()
        let actions = IOSToolsAction.allCases.filter { enabled.contains($0) && validator.supports($0, at: candidate) }
        guard !actions.isEmpty else {
            return nil
        }
        let menu = NSMenu.make(title: "")
        let tools = NSMenu.make(title: "🧑‍💻 iOS 开发辅助工具")
        menu.byAddFinderGroup(tools)
        for action in actions {
            let item = NSMenuItem.make(title: action.title, action: #selector(performAction(_:)), keyEquivalent: "") {
                $0.byTarget(self)
            }
            // tag 只传固定动作和菜单种类，路径在点击时重新读取。
            let context = menuKind == .contextualMenuForSidebar ? 2 : (menuKind == .contextualMenuForItems ? 1 : 0)
            #if JOBS_ORDERED_FINDER_MENU
            item.identifier = NSUserInterfaceItemIdentifier(action == .podInstall ? "pod_install" : action.rawValue)
            #endif
            item.tag = IOSToolsAction.allCases.firstIndex(of: action)! * 3 + context
            tools.byAddItem(item)
        }
        return menu
    }

    private func candidateURL(for kind: FIMenuKind) -> URL? {
        let controller = FIFinderSyncController.default()
        if kind == .contextualMenuForItems {
            guard let urls = Self.finderSelection(from: controller.selectedItemURLs()), urls.count == 1 else {
                return nil
            }
            return urls.first
        }
        if kind == .contextualMenuForSidebar {
            guard let target = Self.finderTarget(from: controller.targetedURL()), target.isFileURL,
                  (target.host == nil || target.host == "" || target.host?.lowercased() == "localhost"),
                  (try? target.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else {
                return nil
            }
            return target.standardizedFileURL
        }
        guard kind == .contextualMenuForContainer else {
            return nil
        }
        return Self.finderTarget(from: controller.targetedURL())
    }

    @objc private func performAction(_ sender: NSMenuItem) {
        let index = sender.tag / 3
        guard IOSToolsAction.allCases.indices.contains(index) else {
            return
        }
        let action = IOSToolsAction.allCases[index]
        let context = sender.tag % 3
        let kind: FIMenuKind = context == 2 ? .contextualMenuForSidebar : (context == 1 ? .contextualMenuForItems : .contextualMenuForContainer)
        guard IOSFeatureConfiguration.enabledFeatures().contains(action),
              let project = candidateURL(for: kind), validator.supports(action, at: project),
              let request = IOSToolsRequest.url(for: project, action: action, menuTitle: sender.title), NSWorkspace.shared.open(request) else {
            NSAlert.jobsMake {
                $0.byAlertStyle(.warning)
                    .byMessageText("iOS 辅助工具未启动")
                    .byInformativeText("当前项目或启用配置已变化，请关闭菜单后重新右键；仍失败时重新安装扩展。")
                    .byAddButton("好")
            }.runModal()
            return
        }
    }
}
