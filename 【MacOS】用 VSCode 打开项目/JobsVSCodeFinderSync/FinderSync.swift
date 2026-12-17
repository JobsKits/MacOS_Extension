//
//  FinderSync.swift
//  JobsVSCodeFinderSync
//
//  Created by Jobs on 2026年10月18日，星期日.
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
    override init() {
        super.init()
        FIFinderSyncController.default().directoryURLs = [URL(fileURLWithPath: "/", isDirectory: true)]
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        guard menuKind == .contextualMenuForItems
                || menuKind == .contextualMenuForContainer
                || menuKind == .contextualMenuForSidebar,
              let selectedURL = candidateURL(for: menuKind),
              ProjectOpener.canOpen(selectedURL) else {
            return nil
        }

        let menu = NSMenu(title: "")
        let action: Selector
        switch menuKind {
        case .contextualMenuForItems:
            action = #selector(openSelectedProject(_:))
        case .contextualMenuForSidebar:
            action = #selector(openSidebarProject(_:))
        default:
            action = #selector(openContainerProject(_:))
        }
        let item = NSMenuItem(title: "📝 用 VSCode 打开项目", action: action, keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return menu
    }
}

private extension FinderSync {
    func candidateURL(for menuKind: FIMenuKind) -> URL? {
        let controller = FIFinderSyncController.default()
        if menuKind == .contextualMenuForSidebar {
            // 侧边栏目标独立于主区域的选中项，也不套用桌面空白处的过滤规则。
            guard let targetURL = Self.finderTarget(from: controller.targetedURL()), targetURL.isFileURL,
                  targetURL.host == nil || targetURL.host == "" || targetURL.host == "localhost",
                  (try? targetURL.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else {
                return nil
            }
            return targetURL.standardizedFileURL
        }
        if menuKind == .contextualMenuForItems {
            guard let selectedURLs = Self.finderSelection(from: controller.selectedItemURLs()), selectedURLs.count == 1,
                  let selectedURL = selectedURLs.first, selectedURL.isFileURL else {
                return nil
            }
            return selectedURL.standardizedFileURL
        }

        guard let targetURL = Self.finderTarget(from: controller.targetedURL()), targetURL.isFileURL,
              !FinderDesktopMenuPolicy.isDesktopContainer(targetURL) else {
            return nil
        }
        return targetURL.standardizedFileURL
    }

    @objc func openSelectedProject(_ sender: NSMenuItem) {
        openProject(for: .contextualMenuForItems)
    }

    @objc func openContainerProject(_ sender: NSMenuItem) {
        openProject(for: .contextualMenuForContainer)
    }

    @objc func openSidebarProject(_ sender: NSMenuItem) {
        openProject(for: .contextualMenuForSidebar)
    }

    func openProject(for menuKind: FIMenuKind) {
        // Finder 转发菜单动作时不保留 representedObject，点击时重新查询对应上下文。
        guard let selectedURL = candidateURL(for: menuKind) else {
            showFailure("当前菜单上下文已失效，请关闭菜单后重新选择本地文件或文件夹。")
            return
        }
        guard ProjectOpener.canOpen(selectedURL) else {
            showFailure("请选择非空的普通非 iOS 项目文件夹；iOS 项目请使用 Xcode。")
            return
        }
        NSLog("JobsVSCodeFinderSync: request host path=%@", selectedURL.path)
        handOffToHost(selectedURL)
    }

    func showFailure(_ message: String) {
        NSLog("JobsVSCodeFinderSync: %@", message)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "VSCode 打开请求未发送"
        alert.informativeText = message
        alert.addButton(withTitle: "好")
        alert.runModal()
    }

    /// 沙盒扩展进程调用 LaunchServices 启动外部 App 可能静默失败，
    /// 因此菜单点击只把路径交给宿主 App，由宿主完成查找、打开与错误提示。
    func handOffToHost(_ selectedURL: URL) {
        let path = selectedURL.path
        guard let requestURL = ProjectRequest.url(forPath: path) else {
            NSLog("JobsVSCodeFinderSync: encode failed path=%@", path)
            return
        }

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        NSWorkspace.shared.open(requestURL, configuration: configuration) { _, error in
            guard let error else {
                NSLog("JobsVSCodeFinderSync: handoff ok path=%@", path)
                return
            }
            // 宿主尚未被 LaunchServices 登记时退而通知已在运行的宿主。
            NSLog("JobsVSCodeFinderSync: handoff failed %@", error.localizedDescription)
            DistributedNotificationCenter.default().postNotificationName(
                ProjectRequest.notificationName,
                object: ProjectRequest.distributedObject,
                userInfo: [ProjectRequest.pathUserInfoKey: path],
                deliverImmediately: true
            )
        }
    }
}

// 独立工程各自携带同一策略；只屏蔽真实桌面容器，不影响选中的项目或同名目录。
private enum FinderDesktopMenuPolicy {
    static var desktopURLs: [URL] {
        var directories = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask)
        // Finder 扩展运行在沙盒内，额外从用户目录服务解析真实 Home。
        if let homePath = NSHomeDirectoryForUser(NSUserName()) {
            let desktop = URL(fileURLWithPath: homePath, isDirectory: true)
                .appendingPathComponent("Desktop", isDirectory: true)
            directories.append(desktop)
        }
        return directories
    }

    static func isDesktopContainer(_ url: URL, desktopURLs: [URL] = Self.desktopURLs) -> Bool {
        guard url.isFileURL else {
            return false
        }
        let candidatePath = url.standardizedFileURL.resolvingSymlinksInPath().path
        return desktopURLs.contains { desktopURL in
            desktopURL.isFileURL
                && desktopURL.standardizedFileURL.resolvingSymlinksInPath().path == candidatePath
        }
    }
}
