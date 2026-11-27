//
//  FinderSync.swift
//  JobsFlutterPackagerFinderSync
//
//  Created by Jobs on 2026年10月22日，星期四.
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
        FIFinderSyncController.default().byDirectoryURLs([URL(fileURLWithPath: "/", isDirectory: true)])
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        guard let projectURL = candidateURL(for: menuKind),
              validator.isFlutterProject(at: projectURL) else {
            return nil
        }
        let action: Selector
        switch menuKind {
        case .contextualMenuForItems:
            action = #selector(packageSelectedProject(_:))
        case .contextualMenuForSidebar:
            action = #selector(packageSidebarProject(_:))
        default:
            action = #selector(packageContainerProject(_:))
        }
        let item = NSMenuItem.make(title: "📦 Flutter打包", action: action, keyEquivalent: "") {
            $0.byTarget(self)
        }
        return NSMenu.make(title: "").byAddItem(item)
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
        return FlutterPackagingMenuContext.candidateURL(
            isItems: menuKind == .contextualMenuForItems,
            isContainer: menuKind == .contextualMenuForContainer,
            targetedURL: Self.finderTarget(from: controller.targetedURL()),
            selectedURLs: Self.finderSelection(from: controller.selectedItemURLs())
        )
    }

    @objc private func packageSelectedProject(_ sender: NSMenuItem) {
        packageFlutter(for: .contextualMenuForItems)
    }

    @objc private func packageContainerProject(_ sender: NSMenuItem) {
        packageFlutter(for: .contextualMenuForContainer)
    }

    @objc private func packageSidebarProject(_ sender: NSMenuItem) {
        packageFlutter(for: .contextualMenuForSidebar)
    }

    private func packageFlutter(for menuKind: FIMenuKind) {
        // Finder 转发菜单动作时重新读取上下文，避免菜单展示后项目被移动或替换。
        guard let projectURL = candidateURL(for: menuKind),
              validator.isFlutterProject(at: projectURL) else {
            showFailure("当前文件夹不再是可识别的 Flutter 项目，请关闭菜单后重新右键。")
            return
        }
        guard let requestURL = FlutterPackagingRequest.url(for: projectURL) else {
            showFailure("无法创建 Flutter 打包请求，请重新选择项目。")
            return
        }
        NSLog("JobsFlutterPackagerFinderSync: 请求宿主处理 %@", projectURL.path)
        if !NSWorkspace.shared.open(requestURL) {
            showFailure("无法打开宿主，请重新安装 JobsFlutterPackager Finder 扩展。")
        }
    }

    private func showFailure(_ message: String) {
        NSLog("JobsFlutterPackagerFinderSync: %@", message)
        let alert = NSAlert.jobsMake {
            $0.byAlertStyle(.warning)
                .byMessageText("Flutter 打包未启动")
                .byInformativeText(message)
                .byAddButton("好")
        }
        alert.runModal()
    }
}
