//
//  FinderSync.swift
//  JobsFileHasherFinderSync
//
//  Created by Jobs on 2026年11月6日，星期五.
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

    private var providerBundle: Bundle {
        #if JOBS_ORDERED_FINDER_MENU
        return orderedFinderProviderBundle
        #else
        return Bundle.main
        #endif
    }

    private var nextRequestTag = 0
    private var requests: [Int: FileHashRequest] = [:]
    private let requestLimit = 64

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
        #endif
        guard menuKind == .contextualMenuForItems,
              let file = FileHashTarget.singleSelection(Self.finderSelection(from: FIFinderSyncController.default().selectedItemURLs())),
              let request = FileHashRequest(fileURL: file),
              nextRequestTag < Int.max else {
            return nil
        }
        nextRequestTag += 1
        let tag = nextRequestTag
        requests[tag] = request
        if requests.count > requestLimit,
           let oldest = requests.keys.min() {
            requests.removeValue(forKey: oldest)
        }
        return NSMenu.make().byAddItem(NSMenuItem.make(title: "🔎 查看文件指纹 Hash（SHA-256）",
                                                      action: #selector(showHash(_:)),
                                                      target: self,
                                                      tag: tag))
    }

    @objc private func showHash(_ sender: NSMenuItem) {
        // Finder 复制菜单只保留 tag，请求内容不依赖 representedObject。
        guard let request = requests.removeValue(forKey: sender.tag),
              let url = FileHashRequest(fileURL: request.fileURL, identifier: request.identifier, menuTitle: sender.title)?.url else {
            showFailure("所选文件已失效，请重新打开右键菜单。")
            return
        }
        guard let app = FileHasherHost.applicationURL(forExtension: providerBundle.bundleURL) else {
            showFailure("找不到当前扩展所属完整 App，请运行本功能管理入口安装 / 更新。")
            return
        }
        NSWorkspace.shared.byOpenURLs([url],
                                       withApplicationAt: app,
                                       configuration: NSWorkspace.OpenConfiguration.make()) { _, error in
            guard let error else {
                return
            }
            DispatchQueue.main.async {
                self.showFailure("无法启动文件指纹 App：\(error.localizedDescription)")
            }
        }
    }

    private func showFailure(_ details: String) {
        NSAlert.make(message: "无法查看文件指纹", details: details).runModal()
    }
}
