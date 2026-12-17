//
//  FinderSync.swift
//  JobsRunAuthorizationRevokerFinderSync
//
//  Created by Jobs on 2026年10月24日，星期六.
//

import AppKit
import FinderSync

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
    private let validator = RunRevocationValidator()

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
        #endif
        guard menuKind == .contextualMenuForItems,
              selectedFile() != nil else {
            return nil
        }
        let menu = NSMenu.make(title: "")
            .byAutoenablesItems(false)
        let item = NSMenuItem.make(title: RunRevocationRequest.menuTitle,
                                   action: #selector(revokeSelectedFile(_:)),
                                   keyEquivalent: "") {
            $0.byTarget(self)
                .byEnabled(true)
        }
        menu.byAddItem(item)
        return menu
    }

    private func selectedFile() -> URL? {
        guard let selection = validator.selectedFileWithExecutionPermission(from: Self.finderSelection(from: FIFinderSyncController.default().selectedItemURLs())),
              selection.hasExecutionPermission else {
            return nil
        }
        return selection.url
    }

    @objc private func revokeSelectedFile(_ sender: NSMenuItem) {
        // 权限可能在菜单打开后改变，派发前重新读取文件状态。
        guard let fileURL = selectedFile(),
              let requestURL = RunRevocationRequest.url(for: fileURL, menuTitle: sender.title) else {
            showFailure("请重新右键单个已有执行权限的普通文件。")
            return
        }
        guard NSWorkspace.shared.open(requestURL) else {
            showFailure("无法打开移除执行权限宿主，请重新安装此扩展后重试。")
            return
        }
    }

    private func showFailure(_ message: String) {
        NSLog("JobsRunAuthorizationRevokerFinderSync: %@", message)
        NSAlert.jobsMake {
            $0.byAlertStyle(.warning)
                .byMessageText("移除执行权限未启动")
                .byInformativeText(message)
                .byAddButton("好")
        }.runModal()
    }
}
