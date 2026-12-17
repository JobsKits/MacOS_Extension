//
//  FinderSync.swift
//  JobsDiskSpaceInfoFinderSync
//
//  Created by Jobs on 2026年11月15日，星期日.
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

    override init() {
        super.init()
        #if !JOBS_ORDERED_FINDER_MENU
        FIFinderSyncController.default()
            .byDirectoryURLs([URL(fileURLWithPath: "/", isDirectory: true)])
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

        switch menuKind {
        case .contextualMenuForItems, .contextualMenuForContainer, .contextualMenuForSidebar:
            return DiskSpaceSummary.makeMenu(action: #selector(cleanDiskSpace(_:)), target: self)
        default:
            return nil
        }
    }

    // Finder 将菜单 selector 派发给扩展主对象，再由协调器核验原始 tag 快照。
    @objc func performOrderedAction(_ sender: NSMenuItem) {
        orderedDesktopMenu.performOrderedAction(sender)
    }

    @objc private func cleanDiskSpace(_ sender: NSMenuItem) {
        guard let request = DiskCleanupRequest(menuTitle: sender.title).url,
              let app = DiskCleanupHost.applicationURL(forExtension: providerBundle.bundleURL) else {
            NSAlert.showDiskCleanupFailure("找不到当前扩展所属的完整宿主，请安装／更新本功能。")
            return
        }
        NSWorkspace.shared.byOpenDiskCleanup(request, application: app) { _, error in
            guard let error else {
                return
            }
            DispatchQueue.main.async {
                NSAlert.showDiskCleanupFailure(error.localizedDescription)
            }
        }
    }
}

private extension FIFinderSyncController {

    @discardableResult
    func byDirectoryURLs(_ value: Set<URL>) -> Self {
        directoryURLs = value
        return self
    }
}
