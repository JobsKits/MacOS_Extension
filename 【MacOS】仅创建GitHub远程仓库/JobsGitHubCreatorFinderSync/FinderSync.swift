//
//  FinderSync.swift
//  JobsGitHubCreatorFinderSync
//
//  Created by Jobs on 2026年12月21日，星期一.
//

#if os(OSX)
import AppKit
#endif
import FinderSync

final class FinderSync: FIFinderSync {
    private var requests: [Int: GitHubCreateTarget] = [:]
    private var nextTag = 0

    private var plugin: URL {
        #if JOBS_ORDERED_FINDER_MENU
        return orderedFinderProviderBundle.bundleURL
        #else
        return Bundle.main.bundleURL
        #endif
    }

    static func applicationURL(forExtension plugin: URL) -> URL? {
        let app = plugin.deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        guard plugin.isFileURL,
              plugin.lastPathComponent == "JobsGitHubCreatorFinderSync.appex",
              let host = Bundle(url: app),
              host.bundleIdentifier == "com.jobs.githubcreator",
              host.executableURL?.lastPathComponent == "JobsGitHubCreator",
              host.builtInPlugInsURL?.appendingPathComponent(plugin.lastPathComponent)
                .standardizedFileURL.path == plugin.standardizedFileURL.path else {
            return nil
        }
        return app
    }

    override init() {
        super.init()
        #if !JOBS_ORDERED_FINDER_MENU
        FIFinderSyncController.default().byDirectoryURLs([URL(fileURLWithPath: "/",
                                                              isDirectory: true)])
        #endif
    }

    #if !JOBS_ORDERED_FINDER_MENU
    static func isCoordinated(_ plugin: URL) -> Bool {
        // 旧版联合菜单没有此功能，独立安装时保留本扩展的入口。
        let applications = plugin.deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let container = applications.deletingLastPathComponent()
            .deletingLastPathComponent()
        guard applications.lastPathComponent == "Applications",
              Bundle(url: container)?.bundleIdentifier == "com.jobs.finderextensions.manager",
              let coordinator = Bundle(url: applications.appendingPathComponent("JobsOrderedFinderMenu.app")),
              coordinator.bundleIdentifier == "com.jobs.finderextensions.orderedmenu" else {
            return false
        }
        return coordinator.object(forInfoDictionaryKey: "JobsSupportsGitHubCreator") as? Bool == true
    }
    #endif

    private func target(for kind: FIMenuKind) -> GitHubCreateTarget? {
        #if JOBS_ORDERED_FINDER_MENU
        return GitHubCreateTarget(kind: kind,
                            selection: orderedFinderSelection(),
                            target: orderedFinderTarget())
        #else
        let controller = FIFinderSyncController.default()
        return GitHubCreateTarget(kind: kind,
                            selection: kind == .contextualMenuForItems ? controller.selectedItemURLs() : nil,
                            target: kind == .contextualMenuForItems ? nil : controller.targetedURL())
        #endif
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        #if !JOBS_ORDERED_FINDER_MENU
        guard !Self.isCoordinated(plugin) else {
            return nil
        }
        #endif
        guard menuKind == .contextualMenuForItems || menuKind == .contextualMenuForSidebar,
              let request = target(for: menuKind),
              nextTag < Int.max else {
            return nil
        }
        // Finder 复制菜单时只保留 tag，限制没有点击的历史请求数量。
        nextTag += 1
        requests[nextTag] = request
        requests.removeValue(forKey: nextTag - 64)
        return NSMenu.make(target: self,
                           action: #selector(initializeGit(_:)),
                           tag: nextTag)
    }

    @objc private func initializeGit(_ sender: NSMenuItem) {
        guard let request = requests.removeValue(forKey: sender.tag),
              request == target(for: request.kind) else {
            NSAlert.make(details: "文件夹已变化或已有 .git，请重新右键。").runModal()
            return
        }
        guard let url = request.requestURL(),
              let app = Self.applicationURL(forExtension: plugin) else {
            NSAlert.make(details: "找不到配套应用，请重新安装“仅创建GitHub远程仓库”。").runModal()
            return
        }
        // 扩展不能发起文稿目录授权。只让本次菜单所属的宿主接收请求。
        NSWorkspace.shared.open([url],
                                withApplicationAt: app,
                                configuration: NSWorkspace.OpenConfiguration.forGitHubCreateHost()) { _, error in
            if let error {
                DispatchQueue.main.async {
                    NSAlert.make(details: error.localizedDescription).runModal()
                }
            }
        }
    }
}
