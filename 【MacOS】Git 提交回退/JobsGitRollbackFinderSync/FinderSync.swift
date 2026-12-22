//
//  FinderSync.swift
//  JobsGitRollbackFinderSync
//
//  Created by Jobs on 2026年10月26日，星期一.
//

import AppKit
import Darwin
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
    private let validator = GitRollbackMenuContext()

    override init() {
        super.init()
        FIFinderSyncController.default().directoryURLs = [URL(fileURLWithPath: "/", isDirectory: true)]
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        guard menuKind == .contextualMenuForItems
                || menuKind == .contextualMenuForContainer
                || menuKind == .contextualMenuForSidebar,
              let projectURL = candidateURL(for: menuKind),
              validator.isFolder(at: projectURL) else {
            return nil
        }
        let menu = NSMenu(title: "")
        let action: Selector
        switch menuKind {
        case .contextualMenuForItems:
            action = #selector(manageSelectedProject(_:))
        case .contextualMenuForSidebar:
            action = #selector(manageSidebarProject(_:))
        default:
            action = #selector(manageContainerProject(_:))
        }
        let item = NSMenuItem(title: "⏪ Git 提交回退", action: action, keyEquivalent: "")
        item.target = self
        let submenu = NSMenu(title: "🌿 Git操作")
        submenu.addItem(item)
        menu.byAddFinderGroup(submenu)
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

    @objc private func manageSelectedProject(_ sender: NSMenuItem) {
        rollbackGit(for: .contextualMenuForItems, menuTitle: sender.title)
    }

    @objc private func manageContainerProject(_ sender: NSMenuItem) {
        rollbackGit(for: .contextualMenuForContainer, menuTitle: sender.title)
    }

    @objc private func manageSidebarProject(_ sender: NSMenuItem) {
        rollbackGit(for: .contextualMenuForSidebar, menuTitle: sender.title)
    }

    private func rollbackGit(for menuKind: FIMenuKind, menuTitle: String) {
        // Finder 转发菜单动作时不依赖 representedObject，重新查询本次菜单上下文。
        guard let projectURL = candidateURL(for: menuKind),
              validator.isFolder(at: projectURL) else {
            showFailure("当前菜单上下文已失效，或文件夹已移走，请关闭菜单后重新右键。")
            return
        }
        guard let requestURL = GitRollbackRequest.url(for: projectURL, menuTitle: menuTitle) else {
            showFailure("无法创建 Git 提交回退请求，请重新选择文件夹。")
            return
        }
        NSLog("JobsGitRollbackFinderSync: 请求宿主处理 %@", projectURL.path)
        if !NSWorkspace.shared.open(requestURL) {
            showFailure("无法打开宿主，请先运行 JobsGitRollback.app；仍失败时重新安装此扩展。")
        }
    }

    private func showFailure(_ message: String) {
        NSLog("JobsGitRollbackFinderSync: %@", message)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Git 提交回退未启动"
        alert.informativeText = message
        alert.addButton(withTitle: "好")
        alert.runModal()
    }
}

// 独立工程各自携带同一策略；只屏蔽真实桌面容器，不影响选中的项目或同名目录。
private enum FinderDesktopMenuPolicy {
    static var desktopURLs: [URL] {
        var directories = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask)
        // Foundation 的用户目录可被沙盒重定向，passwd 返回真实 Home。
        var entry = passwd()
        var result: UnsafeMutablePointer<passwd>?
        var buffer = [CChar](repeating: 0, count: 16_384)
        let status = buffer.withUnsafeMutableBufferPointer { storage in
            getpwuid_r(getuid(), &entry, storage.baseAddress, storage.count, &result)
        }
        if status == 0, result != nil, let home = entry.pw_dir {
            let homePath = String(cString: home)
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
        let candidatePath = url.standardizedFileURL.path
        return desktopURLs.contains { desktopURL in
            desktopURL.isFileURL
                && (desktopURL.standardizedFileURL.path == candidatePath
                    || desktopURL.standardizedFileURL.resolvingSymlinksInPath().path == url.standardizedFileURL.resolvingSymlinksInPath().path)
        }
    }
}
