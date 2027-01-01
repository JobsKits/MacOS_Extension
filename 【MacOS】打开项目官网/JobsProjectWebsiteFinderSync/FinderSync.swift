//
//  FinderSync.swift
//  JobsProjectWebsiteFinderSync
//
//  Created by Jobs on 2026年12月28日，星期一.
//

#if os(OSX)
import AppKit
#endif
import FinderSync

final class FinderSync: FIFinderSync {
    private var requests: [Int: ProjectWebsiteTarget] = [:]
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
              plugin.lastPathComponent == "JobsProjectWebsiteFinderSync.appex",
              let host = Bundle(url: app),
              host.bundleIdentifier == "com.jobs.projectwebsite",
              host.executableURL?.lastPathComponent == "JobsProjectWebsite",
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
        return coordinator.object(forInfoDictionaryKey: "JobsSupportsProjectWebsite") as? Bool == true
    }
    #endif

    private func target(for kind: FIMenuKind) -> ProjectWebsiteTarget? {
        #if JOBS_ORDERED_FINDER_MENU
        return ProjectWebsiteTarget(kind: kind,
                                    selection: orderedFinderSelection(),
                                    target: orderedFinderTarget())
        #else
        let controller = FIFinderSyncController.default()
        return ProjectWebsiteTarget(kind: kind,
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
        guard let request = target(for: menuKind),
              nextTag < Int.max else {
            return nil
        }
        // Finder 复制菜单时只保留 tag，限制没有点击的历史请求数量。
        nextTag += 1
        requests[nextTag] = request
        requests.removeValue(forKey: nextTag - 64)
        return NSMenu.make(target: self,
                           action: #selector(openProjectWebsite(_:)),
                           tag: nextTag)
    }

    @objc private func openProjectWebsite(_ sender: NSMenuItem) {
        guard let request = requests.removeValue(forKey: sender.tag),
              request == target(for: request.kind) else {
            return
        }
        guard let url = request.requestURL(),
              let app = Self.applicationURL(forExtension: plugin) else {
            NSAlert.make(details: "找不到配套应用，请重新安装“打开项目官网”。").runModal()
            return
        }
        // 扩展不能发起文稿目录授权。只让本次菜单所属的宿主接收请求。
        NSWorkspace.shared.open([url],
                                withApplicationAt: app,
                                configuration: NSWorkspace.OpenConfiguration.forProjectWebsiteHost()) { _, error in
            if let error {
                DispatchQueue.main.async {
                    NSAlert.make(details: error.localizedDescription).runModal()
                }
            }
        }
    }
}
