//
//  FinderSync.swift
//  JobsFlutterRunFinderSync
//
//  Created by Jobs on 2026年10月20日，星期二.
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
    private let validator = FlutterProjectValidator()

    override init() {
        super.init()
        FIFinderSyncController.default().directoryURLs = [URL(fileURLWithPath: "/", isDirectory: true)]
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        guard menuKind == .contextualMenuForItems
                || menuKind == .contextualMenuForContainer
                || menuKind == .contextualMenuForSidebar,
              let projectURL = candidateURL(for: menuKind),
              (validator.isFlutterProject(at: projectURL) || (menuKind == .contextualMenuForItems && validator.runProjectURL(for: projectURL) != nil)) else {
            return nil
        }
        let menu = NSMenu(title: "")
        let action: Selector
        switch menuKind {
        case .contextualMenuForItems:
            action = #selector(runSelectedProject(_:))
        case .contextualMenuForSidebar:
            action = #selector(runSidebarProject(_:))
        default:
            action = #selector(runContainerProject(_:))
        }
        let title = projectURL.pathExtension.lowercased() == "dart" ? FlutterProjectValidator.demoMenuTitle() : "▶️ 从终端运行 Flutter 项目"
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return menu
    }

    private func candidateURL(for menuKind: FIMenuKind) -> URL? {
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
            guard let items = Self.finderSelection(from: controller.selectedItemURLs()), items.count == 1 else {
                return nil
            }
            return items.first
        }
        guard let targetURL = Self.finderTarget(from: controller.targetedURL()), targetURL.isFileURL,
              !FinderDesktopMenuPolicy.isDesktopContainer(targetURL) else {
            return nil
        }
        return targetURL
    }

    @objc private func runSelectedProject(_ sender: NSMenuItem) {
        runFlutter(for: .contextualMenuForItems)
    }

    @objc private func runContainerProject(_ sender: NSMenuItem) {
        runFlutter(for: .contextualMenuForContainer)
    }

    @objc private func runSidebarProject(_ sender: NSMenuItem) {
        runFlutter(for: .contextualMenuForSidebar)
    }

    private func runFlutter(for menuKind: FIMenuKind) {
        // Finder 转发菜单动作时不依赖 representedObject，重新查询本次菜单上下文。
        guard let projectURL = candidateURL(for: menuKind),
              (validator.isFlutterProject(at: projectURL) || (menuKind == .contextualMenuForItems && validator.runProjectURL(for: projectURL) != nil)) else {
            showFailure("当前菜单上下文已失效，或文件夹不再是可识别的 Flutter 项目，请关闭菜单后重新右键。")
            return
        }
        guard let requestURL = FlutterRunRequest.url(for: projectURL) else {
            showFailure("无法创建 Flutter 运行请求，请重新选择项目。")
            return
        }
        NSLog("JobsFlutterRunFinderSync: 请求宿主处理 %@", projectURL.path)
        if !NSWorkspace.shared.open(requestURL) {
            showFailure("无法打开宿主，请先运行 JobsFlutterRunner.app；仍失败时重新安装此扩展。")
        }
    }

    private func showFailure(_ message: String) {
        NSLog("JobsFlutterRunFinderSync: %@", message)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Flutter 项目运行未启动"
        alert.informativeText = message
        alert.addButton(withTitle: "好")
        alert.runModal()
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
