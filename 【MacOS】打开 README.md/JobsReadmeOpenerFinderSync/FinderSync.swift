//
//  FinderSync.swift
//  JobsReadmeOpenerFinderSync
//
//  Created by Jobs on 2026年12月15日，星期二.
//

#if os(OSX)
import AppKit
#endif
import FinderSync

final class FinderSync: FIFinderSync {
    private var requests: [Int: ReadmeTarget] = [:]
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
              plugin.lastPathComponent == "JobsReadmeOpenerFinderSync.appex",
              let host = Bundle(url: app),
              host.bundleIdentifier == "com.jobs.readmeopener",
              host.executableURL?.lastPathComponent == "JobsReadmeOpener",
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
        return coordinator.object(forInfoDictionaryKey: "JobsSupportsReadmeOpener") as? Bool == true
    }
    #endif

    private func target(for kind: FIMenuKind) -> ReadmeTarget? {
        #if JOBS_ORDERED_FINDER_MENU
        return ReadmeTarget(kind: kind,
                            selection: orderedFinderSelection(),
                            target: orderedFinderTarget())
        #else
        let controller = FIFinderSyncController.default()
        return ReadmeTarget(kind: kind,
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
                           action: #selector(openReadme(_:)),
                           tag: nextTag)
    }

    @objc private func openReadme(_ sender: NSMenuItem) {
        guard let request = requests.removeValue(forKey: sender.tag),
              request == target(for: request.kind) else {
            NSAlert.make(details: "目标或文档已变化，请重新右键。").runModal()
            return
        }
        guard let url = request.requestURL(),
              let app = Self.applicationURL(forExtension: plugin) else {
            NSAlert.make(details: "找不到配套应用，请重新安装“打开 README.md”。").runModal()
            return
        }
        // 扩展不能发起文稿目录授权。只让本次菜单所属的宿主接收请求。
        NSWorkspace.shared.open([url],
                                withApplicationAt: app,
                                configuration: NSWorkspace.OpenConfiguration.forReadmeHost()) { _, error in
            if let error {
                DispatchQueue.main.async {
                    NSAlert.make(details: error.localizedDescription).runModal()
                }
            }
        }
    }
}
