//
//  FinderSync.swift
//  JobsDesktopToolsFinderSync
//
//  Created by Jobs on 2026年10月26日，星期一.
//

import AppKit
import FinderSync

final class FinderSync: FIFinderSync {

    private var providerBundle: Bundle {
        #if JOBS_ORDERED_FINDER_MENU
        return orderedFinderProviderBundle
        #else
        return Bundle.main
        #endif
    }

    private lazy var orderedDesktopMenu = OrderedDesktopMenuCoordinator(extensionURL: providerBundle.bundleURL)
    private var projectRequests: [Int: (directory: URL, project: SimulatorProject, request: DesktopMenuRequest)] = [:]
    private var nextProjectTag = 0
    var projectLanguage: () -> String = {
        return DesktopMenuAction.projectLanguage
    }
    var enabledFeatures: () -> Set<DesktopMenuAction> = {
        return DesktopMenuConfiguration.enabledFeatures()
    }
    var readHiddenFilesValue: () throws -> Any? = {
        return try FinderHiddenFilesPreferences().read()
    }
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
        let coordinated = orderedDesktopMenu.menu(
            isContainer: menuKind == .contextualMenuForContainer,
            targetedURL: FIFinderSyncController.default().targetedURL(),
            actionTarget: self
        )
        if coordinated.handled {
            return coordinated.menu
        }
        #endif

        if menuKind == .contextualMenuForItems {
            return projectMenu()
        }
        guard menuKind == .contextualMenuForContainer else {
            return nil
        }
        let actions = visibleActions()
        guard !actions.isEmpty else {
            return nil
        }
        let menu = NSMenu.make(title: "")
        for action in actions {
            if action == .hiddenFiles {
                do {
                    let visible = try HiddenFilesToggleService.booleanValue(readHiddenFilesValue())
                    menu.byAddItem(NSMenuItem.make(
                        title: visible ? "🙈 隐藏文件" : "👁️ 显示文件",
                        action: visible ? #selector(hideFiles(_:)) : #selector(showFiles(_:)),
                        target: self
                    ))
                } catch {
                    menu.byAddItem(NSMenuItem.make(title: "⚠️ 隐藏文件状态不可用", action: nil, target: self, enabled: false))
                    NSLog("JobsDesktopTools Finder preference read failed: %@", error.localizedDescription)
                }
            } else {
                menu.byAddItem(NSMenuItem.make(title: action.title, action: selector(for: action), target: self))
            }
            #if JOBS_ORDERED_FINDER_MENU
            menu.items.last?.identifier = NSUserInterfaceItemIdentifier(action.rawValue)
            #endif
        }
        return menu
    }

    private func selectedDirectory() -> URL? {
        #if JOBS_ORDERED_FINDER_MENU
        let selection = orderedFinderSelection()
        #else
        let selection = FIFinderSyncController.default().selectedItemURLs()
        #endif
        guard let selection, selection.count == 1, var source = selection.first, source.isFileURL,
              source.host == nil || source.host == "" || source.host?.lowercased() == "localhost" else {
            return nil
        }
        source.removeAllCachedResourceValues()
        #if !JOBS_ORDERED_FINDER_MENU
        let accessed = source.startAccessingSecurityScopedResource()
        defer {
            if accessed {
                source.stopAccessingSecurityScopedResource()
            }
        }
        guard let values = try? source.resourceValues(forKeys: [.isAliasFileKey, .isSymbolicLinkKey]) else {
            return nil
        }
        if values.isAliasFile == true, values.isSymbolicLink != true {
            return try? URL(resolvingAliasFileAt: source,
                            options: [.withoutUI, .withoutMounting])
        }
        #endif
        return source
    }

    private func projectMenu() -> NSMenu? {
        guard let directory = selectedDirectory(),
              let project = SimulatorProject.detect(at: directory) else {
            return nil
        }
        let enabled = enabledFeatures()
        let language = projectLanguage()
        let menu = NSMenu.make(title: "")
        for action in project.actions where enabled.contains(action) {
            let request = DesktopMenuRequest(action: action,
                                             projectLanguage: language)
            let item = NSMenuItem.make(title: request.menuTitle,
                                       action: #selector(performProjectAction(_:)),
                                       target: self)
            // Finder 复制菜单后只依赖 tag，过期或已消费的菜单不再派发。
            nextProjectTag += 1
            #if JOBS_ORDERED_FINDER_MENU
            item.identifier = NSUserInterfaceItemIdentifier(action.rawValue)
            #endif
            item.tag = nextProjectTag
            projectRequests[item.tag] = (directory, project, request)
            projectRequests.removeValue(forKey: item.tag - 128)
            menu.byAddItem(item)
        }
        return menu.items.isEmpty ? nil : menu
    }

    @objc private func performProjectAction(_ sender: NSMenuItem) {
        guard let saved = projectRequests.removeValue(forKey: sender.tag),
              let directory = selectedDirectory(), directory == saved.directory,
              SimulatorProject.detect(at: directory) == saved.project,
              enabledFeatures().contains(saved.request.action) else {
            return
        }
        #if JOBS_ORDERED_FINDER_MENU
        // 只更新了排序扩展时，旧宿主仍只接受原桌面动作 URL。
        if providerBundle.object(forInfoDictionaryKey: "JobsProjectSimulatorTitles") as? Bool != true {
            open(DesktopMenuRequest(action: saved.request.action))
            return
        }
        #endif
        open(saved.request)
    }

    // Finder 将菜单 selector 派发给扩展主对象，再由协调器核验原始 tag 快照。
    @objc func performOrderedAction(_ sender: NSMenuItem) {
        orderedDesktopMenu.performOrderedAction(sender)
    }

    private func visibleActions() -> [DesktopMenuAction] {
        let target = FIFinderSyncController.default().targetedURL()
        let desktop = DesktopMenuContext.candidateURL(isContainer: true, targetedURL: target, selectedURLs: nil) != nil
        let hidden = HiddenFilesMenuContext.allowsMenu(isContainer: true, targetedURL: target)
        return DesktopMenuAction.visible(enabled: enabledFeatures(), isDesktop: desktop, allowsHiddenFiles: hidden)
    }

    private func selector(for action: DesktopMenuAction) -> Selector? {
        switch action {
        /// 使用 iOS 模拟器新建动作。
        case .createIOS:
            return #selector(createIOS(_:))
        /// 使用 Android 模拟器新建动作。
        case .createAndroid:
            return #selector(createAndroid(_:))
        /// 使用 Harmony 模拟器新建动作。
        case .createHarmony:
            return #selector(createHarmony(_:))
        /// 检测和修复现有 Android 模拟器。
        case .repairAndroid:
            return #selector(repairAndroid(_:))
        /// 检测和修复现有 Harmony 模拟器。
        case .repairHarmony:
            return #selector(repairHarmony(_:))
        /// 显示或隐藏当前用户的隐藏文件。
        case .hiddenFiles:
            return nil
        }
    }

    private func perform(
        _ action: DesktopMenuAction,
        showsHiddenFiles: Bool? = nil
    ) {
        guard visibleActions().contains(action) else {
            DesktopAlert.show("上下文或功能选择已变化，请关闭菜单后重新右键。")
            return
        }
        open(DesktopMenuRequest(action: action,
                                showsHiddenFiles: showsHiddenFiles))
    }

    private func open(_ request: DesktopMenuRequest) {
        guard let url = request.url, NSWorkspace.shared.open(url) else {
            DesktopAlert.show("无法打开 JobsDesktopTools，请重新运行安装入口注册完整宿主。")
            return
        }
    }

    @objc private func createIOS(_ sender: NSMenuItem) {
        perform(.createIOS)
    }

    @objc private func createAndroid(_ sender: NSMenuItem) {
        perform(.createAndroid)
    }

    @objc private func createHarmony(_ sender: NSMenuItem) {
        perform(.createHarmony)
    }

    @objc private func repairAndroid(_ sender: NSMenuItem) {
        perform(.repairAndroid)
    }

    @objc private func repairHarmony(_ sender: NSMenuItem) {
        perform(.repairHarmony)
    }

    @objc private func showFiles(_ sender: NSMenuItem) {
        perform(.hiddenFiles, showsHiddenFiles: true)
    }

    @objc private func hideFiles(_ sender: NSMenuItem) {
        perform(.hiddenFiles, showsHiddenFiles: false)
    }
}
