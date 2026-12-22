//
//  FinderSync.swift
//  JobsTerminalFinderSync
//
//  Created by Jobs on 2026年6月28日，星期日.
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
        return Bundle(for: FinderSync.self)
        #endif
    }
    private let dependencyProjectValidator = DependencyProjectValidator()
    private let logURL: URL = {
        let baseURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? FileManager.default.temporaryDirectory
        let directoryURL = baseURL.appendingPathComponent("JobsTerminalFinderSync", isDirectory: true)
        try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        return directoryURL.appendingPathComponent("FinderSync.log")
    }()

    override init() {
        super.init()
        #if !JOBS_ORDERED_FINDER_MENU
        configureObservedDirectories()
        #endif
        writeLog("FinderSync init, enabled features=\(enabledFeatures().map(\.rawValue).sorted().joined(separator: ","))")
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
        let isSidebar = menuKind == .contextualMenuForSidebar
        let urls = isSidebar ? sidebarCandidateURLs() : candidateURLs()
        writeLog("menu kind=\(menuKind.rawValue), candidates=\(urls.map(\.path).joined(separator: " | "))")
        guard menuKind == .contextualMenuForItems || menuKind == .contextualMenuForContainer || isSidebar else {
            return nil
        }
        let isContainer = menuKind == .contextualMenuForContainer
        let targets = isContainer ? Self.finderTarget(from: FIFinderSyncController.default().targetedURL()).map { [$0] } ?? [] : urls
        let enabledFeatures = enabledFeatures()
        if !isContainer, targets.count > 1 {
            guard enabledFeatures.contains(.fileMerge), FileVolumeSelection.canMerge(targets) else {
                return nil
            }
            let menu = NSMenu(title: "")
            let item = NSMenuItem(title: "🧩 合并分卷", action: #selector(mergeFiles(_:)), keyEquivalent: "")
            item.target = self
            #if JOBS_ORDERED_FINDER_MENU
            item.identifier = NSUserInterfaceItemIdentifier("file_merge")
            #endif
            menu.addItem(item)
            return menu
        }
        guard targets.count == 1 else {
            return nil
        }

        let menu = NSMenu(title: "")
        if !isContainer, enabledFeatures.contains(.open) {
            let action = isSidebar ? #selector(openSidebarInTerminal(_:)) : #selector(openInTerminal(_:))
            let openItem = NSMenuItem(title: "💻 用终端打开", action: action, keyEquivalent: "")
            openItem.target = self
            openItem.isEnabled = true
            #if JOBS_ORDERED_FINDER_MENU
            openItem.identifier = NSUserInterfaceItemIdentifier("terminal_open")
            #endif
            menu.addItem(openItem)
        }

        if !isContainer, enabledFeatures.contains(.fileContent),
           dependencyProjectValidator.isFileContentTarget(at: targets[0]) {
            let viewItem = NSMenuItem(title: "📄 用终端查看文件内容", action: #selector(viewFileContent(_:)), keyEquivalent: "")
            viewItem.target = self
            #if JOBS_ORDERED_FINDER_MENU
            viewItem.identifier = NSUserInterfaceItemIdentifier("file_content")
            #endif
            menu.addItem(viewItem)
        }

        if !isContainer, enabledFeatures.contains(.fileSplit), FileVolumeSelection.canSplit(targets) {
            let item = NSMenuItem(title: "✂️ 拆分文件", action: #selector(splitFile(_:)), keyEquivalent: "")
            item.target = self
            #if JOBS_ORDERED_FINDER_MENU
            item.identifier = NSUserInterfaceItemIdentifier("file_split")
            #endif
            menu.addItem(item)
        }

        let directoryURL = targets[0]
        // Flutter 根目录的此入口只清 Android / OpenHarmony，完整清理仍由 Flutter 子菜单负责。
        if enabledFeatures.contains(.cleanBuildArtifacts),
           dependencyProjectValidator.isAndroidOpenHarmonyBuildArtifactTargetFolder(at: directoryURL) {
            let action: Selector
            if isSidebar {
                action = #selector(cleanBuildArtifactsInSidebar(_:))
            } else {
                action = isContainer ? #selector(cleanBuildArtifactsInContainer(_:)) : #selector(cleanBuildArtifacts(_:))
            }
            let cleanItem = NSMenuItem(title: "🧯 清理 Android / OpenHarmony 构建产物", action: action, keyEquivalent: "")
            cleanItem.target = self
            #if JOBS_ORDERED_FINDER_MENU
            cleanItem.identifier = NSUserInterfaceItemIdentifier("clean_build_artifacts")
            #endif
            menu.addItem(cleanItem)
        }

        if !isContainer, enabledFeatures.contains(.codeGraphBootstrap),
           dependencyProjectValidator.isCodeGraphTargetFolder(at: directoryURL) {
            let action = isSidebar ? #selector(updateSidebarCodeGraph(_:)) : #selector(updateCodeGraph(_:))
            let codeGraphItem = NSMenuItem(title: "🗺️ 更新代码地图（.codegraph）", action: action, keyEquivalent: "")
            codeGraphItem.target = self
            codeGraphItem.isEnabled = true
            #if JOBS_ORDERED_FINDER_MENU
            codeGraphItem.identifier = NSUserInterfaceItemIdentifier("codegraph_bootstrap")
            #endif
            menu.addItem(codeGraphItem)
        }

        return menu.items.isEmpty ? nil : menu
    }
}

private extension FinderSync {
    func enabledFeatures() -> Set<FinderMenuFeature> {
        FinderMenuFeatureConfiguration.enabledFeatures(fallbackBundle: providerBundle)
    }

    func configureObservedDirectories() {
        let directoryURLs: Set<URL> = [URL(fileURLWithPath: "/", isDirectory: true)]
        FIFinderSyncController.default().directoryURLs = directoryURLs
        writeLog("observed=\(directoryURLs.map(\.path).sorted().joined(separator: " | "))")
    }

    @objc func openInTerminal(_ sender: Any?) {
        performTerminalAction(.open)
    }

    @objc func openSidebarInTerminal(_ sender: Any?) {
        performTerminalAction(.open, urls: sidebarCandidateURLs())
    }

    @objc func viewFileContent(_ sender: Any?) {
        performTerminalAction(.fileContent)
    }

    @objc func mergeFiles(_ sender: Any?) {
        performVolumeAction(.fileMerge)
    }

    @objc func splitFile(_ sender: Any?) {
        performVolumeAction(.fileSplit)
    }

    func performVolumeAction(_ action: TerminalAction) {
        let urls = candidateURLs()
        guard action == .fileMerge ? FileVolumeSelection.canMerge(urls) : FileVolumeSelection.canSplit(urls) else {
            return
        }
        var components = URLComponents()
        components.scheme = "jobsterminalopener"
        components.host = "open"
        components.queryItems = [URLQueryItem(name: "action", value: action.rawValue)] + urls.map {
            URLQueryItem(name: "path", value: $0.path)
        }
        guard let request = components.url, NSWorkspace.shared.open(request) else {
            showFailureAlert(title: action.failureTitle, messages: ["无法传递完整文件选择，请减少分卷数量后重试。"])
            return
        }
    }

    @objc func runPodInstallInTerminal(_ sender: Any?) {
        performTerminalAction(.podInstall)
    }

    @objc func runFlutterPubGetInTerminal(_ sender: Any?) {
        performTerminalAction(.flutterPubGet)
    }

    @objc func cleanBuildArtifacts(_ sender: Any?) {
        performTerminalAction(.cleanBuildArtifacts)
    }

    @objc func cleanBuildArtifactsInContainer(_ sender: Any?) {
        let urls = Self.finderTarget(from: FIFinderSyncController.default().targetedURL()).map { [$0] } ?? []
        performTerminalAction(.cleanBuildArtifacts, urls: urls)
    }

    @objc func cleanBuildArtifactsInSidebar(_ sender: Any?) {
        performTerminalAction(.cleanBuildArtifacts, urls: sidebarCandidateURLs())
    }

    @objc func updateCodeGraph(_ sender: Any?) {
        performTerminalAction(.codeGraphBootstrap)
    }

    @objc func updateSidebarCodeGraph(_ sender: Any?) {
        performTerminalAction(.codeGraphBootstrap, urls: sidebarCandidateURLs())
    }

    @objc func pushEmptyCommitInTerminal(_ sender: Any?) {
        performTerminalAction(.gitEmptyCommitPush)
    }

    func performTerminalAction(_ action: TerminalAction, urls: [URL]? = nil) {
        let urls = urls ?? candidateURLs()
        guard urls.count == 1 else { return }
        if action == .fileContent {
            guard urls.count == 1,
                  dependencyProjectValidator.isFileContentTarget(at: urls[0]) else {
                return
            }
        }
        if action == .cleanBuildArtifacts {
            guard urls.count == 1,
                  dependencyProjectValidator.isAndroidOpenHarmonyBuildArtifactTargetFolder(at: urls[0]) else {
                return
            }
        }
        var messages: [String] = []
        writeLog("action=\(action.rawValue), candidates=\(urls.map(\.path).joined(separator: " | "))")

        for url in urls {
            let didStartAccessing = url.startAccessingSecurityScopedResource()
            defer {
                if didStartAccessing {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            do {
                let requestURL = try terminalOpenRequestURL(fileURL: url, action: action)
                writeLog("request terminal open via \(requestURL.absoluteString)")
                guard NSWorkspace.shared.open(requestURL) else {
                    throw FinderSyncOpenError.requestFailed
                }
                writeLog("delegate terminal open request accepted \(url.path)")
                return
            } catch {
                writeLog("failed \(url.path): \(error.localizedDescription)")
                messages.append(error.localizedDescription)
            }
        }

        showFailureAlert(title: action.failureTitle, messages: messages)
    }

    func terminalOpenRequestURL(fileURL: URL, action: TerminalAction) throws -> URL {
        var components = URLComponents()
        components.scheme = "jobsterminalopener"
        components.host = "open"
        components.queryItems = [
            URLQueryItem(name: "path", value: fileURL.path),
            URLQueryItem(name: "action", value: action.rawValue)
        ]

        guard let requestURL = components.url else {
            throw FinderSyncOpenError.invalidRequestURL
        };return requestURL
    }

    func sidebarCandidateURLs() -> [URL] {
        guard let targetURL = Self.finderTarget(from: FIFinderSyncController.default().targetedURL()),
              targetURL.isFileURL,
              targetURL.host.map({ $0.isEmpty || $0.lowercased() == "localhost" }) ?? true,
              (try? targetURL.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else {
            return []
        }
        return [targetURL.standardizedFileURL]
    }

    func candidateURLs() -> [URL] {
        let controller = FIFinderSyncController.default()
        guard let selectedURLs = Self.finderSelection(from: controller.selectedItemURLs()), !selectedURLs.isEmpty,
              selectedURLs.allSatisfy({ $0.isFileURL }) else {
            return []
        }
        return selectedURLs
    }

    func showFailureAlert(title: String, messages: [String]) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = messages.isEmpty ? "请选择一个文件或文件夹后再试。" : messages.joined(separator: "\n")
        alert.addButton(withTitle: "好")
        alert.runModal()
    }

    func writeLog(_ message: String) {
        let line = "[\(Date())] \(message)\n"
        NSLog("JobsTerminalFinderSync %@", message)

        if FileManager.default.fileExists(atPath: logURL.path),
           let handle = try? FileHandle(forWritingTo: logURL) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: Data(line.utf8))
            return
        }

        try? Data(line.utf8).write(to: logURL)
    }
}

private enum TerminalAction: String {
    case open
    case fileContent = "file-content"
    case fileMerge = "file-merge"
    case fileSplit = "file-split"
    case podInstall = "pod-install"
    case flutterPubGet = "flutter-pub-get"
    case cleanBuildArtifacts = "clean-build-artifacts"
    case codeGraphBootstrap = "codegraph-bootstrap"
    case gitEmptyCommitPush = "git-empty-commit-push"

    var failureTitle: String {
        switch self {
        /// 普通打开终端请求失败
        case .open:
            return "用终端打开失败"
        case .fileContent:
            return "查看文件内容失败"
        /// 合并所选分卷失败。
        case .fileMerge:
            return "合并分卷失败"
        /// 拆分所选普通文件失败。
        case .fileSplit:
            return "拆分文件失败"
        /// 在目标文件夹执行 pod install 请求失败
        case .podInstall:
            return "执行 pod install 失败"
        /// 在目标文件夹执行 flutter pub get 请求失败
        case .flutterPubGet:
            return "执行 flutter pub get 失败"
        /// 清理当前工程构建产物请求失败
        case .cleanBuildArtifacts:
            return "清理构建产物失败"
        /// 更新目标文件夹代码地图请求失败
        case .codeGraphBootstrap:
            return "更新代码地图失败"
        /// 在当前文件夹创建空白 Commit 并 Push 请求失败
        case .gitEmptyCommitPush:
            return "空白 Commit 并 Push 失败"
        }
    }
}

private enum FinderSyncOpenError: LocalizedError {
    case invalidRequestURL
    case requestFailed

    var errorDescription: String? {
        switch self {
        /// 无法创建合法的宿主 App 请求地址
        case .invalidRequestURL:
            return "创建终端操作请求失败"
        /// 系统没有接受唤起宿主 App 的请求
        case .requestFailed:
            return "无法唤起 JobsTerminalOpener 宿主 App"
        }
    }
}
