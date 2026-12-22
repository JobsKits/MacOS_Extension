//
//  FinderSync.swift
//  JobsFlutterToolsFinderSync
//
//  Created by Jobs on 2026年10月22日，星期四.
//

import AppKit
import FinderSync
import Darwin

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
    private let validator = FlutterProjectValidator()
    private let diagnosticLock = NSLock()
    private let diagnosticURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("JobsFlutterToolsFinderMenu-\(getpid()).jsonl")

    override init() {
        super.init()
        #if !JOBS_ORDERED_FINDER_MENU
        FIFinderSyncController.default().directoryURLs = [URL(fileURLWithPath: "/", isDirectory: true)]
        writeDiagnostic(["event": "initialized", "observedRoot": "/"])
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
        guard menuKind == .contextualMenuForItems || menuKind == .contextualMenuForContainer
                || menuKind == .contextualMenuForSidebar else {
            recordMenuDiagnostic(menuKind, reason: "unsupported-kind")
            return nil
        }
        guard let projectURL = candidateURL(for: menuKind) else {
            recordMenuDiagnostic(menuKind, reason: "no-candidate")
            return nil
        }
        let isProject = validator.isFlutterProject(at: projectURL)
        guard isProject || (menuKind == .contextualMenuForItems && validator.runProjectURL(for: projectURL) != nil) else {
            recordMenuDiagnostic(menuKind, candidate: projectURL, valid: false, reason: "non-flutter")
            return nil
        }
        var enabled = FlutterFeatureConfiguration.enabledFeatures()
        // 文件入口只提供运行，工程维护动作仍只接受项目根目录。
        if !isProject {
            enabled = enabled.intersection([.run])
        }
        let configuredCount = enabled.count
        guard !enabled.isEmpty else {
            recordMenuDiagnostic(menuKind, candidate: projectURL, valid: true, enabled: configuredCount,
                                 available: 0, reason: "no-enabled-actions")
            return nil
        }
        let menu = NSMenu(title: "")
        let development = NSMenu(title: "🦋 Flutter开发相关辅助工具")
        for action in [FlutterToolsAction.projectSetup, .run] {
            if enabled.contains(action) {
                let item = makeItem(action, menuKind)
                if !isProject && action == .run {
                    item.title = FlutterProjectValidator.demoMenuTitle()
                }
                development.addItem(item)
            }
        }
        addGroup(title: "📥 拉取Flutter项目工程相关依赖",
                 actions: FlutterToolsAction.dependencyFetch,
                 enabled: enabled,
                 kind: menuKind,
                 to: development)
        addGroup(title: "⬆️ 升级 Flutter 项目依赖",
                 actions: FlutterToolsAction.dependencyUpgrades,
                 enabled: enabled,
                 kind: menuKind,
                 to: development)
        addGroup(title: "🧩 提取Flutter项目工程依赖",
                 actions: FlutterToolsAction.dependencyExports,
                 enabled: enabled,
                 kind: menuKind,
                 to: development)
        addGroup(title: "📤 导入Flutter项目工程依赖",
                 actions: FlutterToolsAction.dependencyImports,
                 enabled: enabled,
                 kind: menuKind,
                 to: development)
        addGroup(title: "🔀 安装/切换Flutter运行环境",
                 actions: FlutterToolsAction.environments,
                 enabled: enabled,
                 kind: menuKind,
                 to: development)
        addGroup(title: "🧱 Flutter 资源与构建依赖",
                 actions: FlutterToolsAction.resources,
                 enabled: enabled,
                 kind: menuKind,
                 to: development)
        addGroup(title: FlutterToolsAction.package.title,
                 actions: FlutterToolsAction.packaging,
                 enabled: enabled,
                 kind: menuKind,
                 to: development)
        if enabled.contains(.codegen) {
            development.addItem(makeItem(.codegen, menuKind))
        }
        addGroup(title: "🏥 Flutter项目体检",
                 actions: FlutterToolsAction.doctors,
                 enabled: enabled,
                 kind: menuKind,
                 to: development)
        addGroup(title: "🔧 Flutter项目修复",
                 actions: FlutterToolsAction.repairs,
                 enabled: enabled,
                 kind: menuKind,
                 to: development)
        addGroup(title: "🧹 Flutter清理维护",
                 actions: FlutterToolsAction.cleaning,
                 enabled: enabled,
                 kind: menuKind,
                 to: development)
        if let item = singleActionItem(in: development) {
            item.menu?.removeItem(item)
            menu.addItem(item)
        } else {
            menu.byAddFinderGroup(development)
        }
        recordMenuDiagnostic(menuKind, candidate: projectURL, valid: true, enabled: configuredCount,
                             available: enabled.count, returned: leafCount(in: menu), reason: "returned")
        return menu
    }

    /// 现场只记录菜单判定和数量；每个进程最多保留 128 KiB，不读取或回显 SDK 配置。
    private func recordMenuDiagnostic(_ kind: FIMenuKind, candidate: URL? = nil, valid: Bool? = nil,
                                      enabled: Int = -1, available: Int = -1, returned: Int = 0, reason: String) {
        writeDiagnostic([
            "event": "menu", "kind": kind.rawValue,
            "candidate": candidate.map { String($0.path.prefix(4096)) } ?? "",
            "validator": valid.map { $0 as Any } ?? NSNull(),
            "enabledCount": enabled, "availableCount": available,
            "returnedLeafCount": returned, "reason": reason
        ])
    }

    /// 唯一动作直接放在父菜单，保留原叶子的目标、图标和校验路径。
    private func singleActionItem(in menu: NSMenu) -> NSMenuItem? {
        guard menu.items.count == 1, let item = menu.items.first else {
            return nil
        }
        if let submenu = item.submenu {
            return singleActionItem(in: submenu)
        }
        return item.action == nil ? nil : item
    }

    private func leafCount(in menu: NSMenu) -> Int {
        menu.items.reduce(0) { count, item in
            count + (item.submenu.map { leafCount(in: $0) } ?? (item.action == nil ? 0 : 1))
        }
    }

    private func writeDiagnostic(_ fields: [String: Any]) {
        var record = fields
        record["time"] = Date().timeIntervalSince1970
        record["pid"] = getpid()
        guard var data = try? JSONSerialization.data(withJSONObject: record, options: [.sortedKeys]) else {
            return
        }
        data.append(0x0A)
        diagnosticLock.lock()
        defer {
            diagnosticLock.unlock()
        }
        let descriptor = diagnosticURL.path.withCString {
            open($0, O_WRONLY | O_APPEND | O_CREAT | O_NOFOLLOW | O_CLOEXEC, S_IRUSR | S_IWUSR)
        }
        guard descriptor >= 0 else {
            return
        }
        defer {
            close(descriptor)
        }
        var info = stat()
        guard fstat(descriptor, &info) == 0, info.st_uid == getuid(), info.st_nlink == 1,
              info.st_mode & mode_t(S_IFMT) == mode_t(S_IFREG), fchmod(descriptor, S_IRUSR | S_IWUSR) == 0 else {
            return
        }
        if info.st_size + off_t(data.count) > 131_072 && ftruncate(descriptor, 0) != 0 {
            return
        }
        data.withUnsafeBytes { storage in
            guard let address = storage.baseAddress else {
                return
            }
            var offset = 0
            while offset < storage.count {
                let written = write(descriptor, address.advanced(by: offset), storage.count - offset)
                if written < 0 && errno == EINTR {
                    continue
                }
                guard written > 0 else {
                    return
                }
                offset += written
            }
        }
    }

    private func addGroup(title: String, actions: [FlutterToolsAction], enabled: Set<FlutterToolsAction>, kind: FIMenuKind, to parent: NSMenu) {
        #if JOBS_ORDERED_FINDER_MENU
        // 用完整成员表定位子菜单，关闭其中一项不会移动整个入口。
        let identifiers = actions.map { "flutter-" + $0.installationFeature.rawValue }
        #endif
        let actions = actions.filter { FlutterFeatureConfiguration.permits($0, enabled: enabled) }
        guard !actions.isEmpty else {
            return
        }
        let submenu = NSMenu(title: title)
        for action in actions {
            submenu.addItem(makeItem(action, kind))
        }
        parent.byAddFinderGroup(submenu)
        #if JOBS_ORDERED_FINDER_MENU
        parent.items.last?.identifier = NSUserInterfaceItemIdentifier(identifiers.joined(separator: ","))
        #endif
    }

    private func makeItem(_ action: FlutterToolsAction, _ kind: FIMenuKind) -> NSMenuItem {
        let selected = kind == .contextualMenuForItems
        let selector: Selector
        switch action {
        case .upgradeDependencies:
            selector = selected ? #selector(upgradeDependenciesSelected(_:)) : #selector(upgradeDependenciesContainer(_:))
        case .upgradePub:
            selector = selected ? #selector(upgradePubSelected(_:)) : #selector(upgradePubContainer(_:))
        case .upgradeAndroid:
            selector = selected ? #selector(upgradeAndroidSelected(_:)) : #selector(upgradeAndroidContainer(_:))
        case .upgradeIOS:
            selector = selected ? #selector(upgradeIOSSelected(_:)) : #selector(upgradeIOSContainer(_:))
        case .upgradeMacOS:
            selector = selected ? #selector(upgradeMacOSSelected(_:)) : #selector(upgradeMacOSContainer(_:))
        case .upgradeHarmony:
            selector = selected ? #selector(upgradeHarmonySelected(_:)) : #selector(upgradeHarmonyContainer(_:))
        case .upgradeWeb:
            selector = selected ? #selector(upgradeWebSelected(_:)) : #selector(upgradeWebContainer(_:))
        case .upgradeLinux:
            selector = selected ? #selector(upgradeLinuxSelected(_:)) : #selector(upgradeLinuxContainer(_:))
        case .upgradeWindows:
            selector = selected ? #selector(upgradeWindowsSelected(_:)) : #selector(upgradeWindowsContainer(_:))
        case .upgradeNative:
            selector = selected ? #selector(upgradeNativeSelected(_:)) : #selector(upgradeNativeContainer(_:))
        case .cleanBuildArtifacts:
            selector = selected ? #selector(cleanBuildArtifactsSelected(_:)) : #selector(cleanBuildArtifactsContainer(_:))
        case .maintenance:
            selector = selected ? #selector(maintenanceSelected(_:)) : #selector(maintenanceContainer(_:))
        case .maintainGlobal:
            selector = selected ? #selector(maintainGlobalSelected(_:)) : #selector(maintainGlobalContainer(_:))
        case .maintainClean:
            selector = selected ? #selector(maintainCleanSelected(_:)) : #selector(maintainCleanContainer(_:))
        case .maintainIOS:
            selector = selected ? #selector(maintainIOSSelected(_:)) : #selector(maintainIOSContainer(_:))
        case .maintainAndroid:
            selector = selected ? #selector(maintainAndroidSelected(_:)) : #selector(maintainAndroidContainer(_:))
        case .maintainHarmony:
            selector = selected ? #selector(maintainHarmonySelected(_:)) : #selector(maintainHarmonyContainer(_:))
        case .maintainWeb:
            selector = selected ? #selector(maintainWebSelected(_:)) : #selector(maintainWebContainer(_:))
        case .maintainMacOS:
            selector = selected ? #selector(maintainMacOSSelected(_:)) : #selector(maintainMacOSContainer(_:))
        case .maintainWindows:
            selector = selected ? #selector(maintainWindowsSelected(_:)) : #selector(maintainWindowsContainer(_:))
        case .maintainLinux:
            selector = selected ? #selector(maintainLinuxSelected(_:)) : #selector(maintainLinuxContainer(_:))
        case .maintainCleanGet:
            selector = selected ? #selector(maintainCleanGetSelected(_:)) : #selector(maintainCleanGetContainer(_:))
        case .maintainGet:
            selector = selected ? #selector(maintainGetSelected(_:)) : #selector(maintainGetContainer(_:))
        case .maintainUpgrade:
            selector = selected ? #selector(maintainUpgradeSelected(_:)) : #selector(maintainUpgradeContainer(_:))
        case .maintainRepair:
            selector = selected ? #selector(maintainRepairSelected(_:)) : #selector(maintainRepairContainer(_:))
        case .maintainPub:
            selector = selected ? #selector(maintainPubSelected(_:)) : #selector(maintainPubContainer(_:))
        case .maintainGradle:
            selector = selected ? #selector(maintainGradleSelected(_:)) : #selector(maintainGradleContainer(_:))
        case .maintainSDK:
            selector = selected ? #selector(maintainSDKSelected(_:)) : #selector(maintainSDKContainer(_:))
        case .repairNamespace:
            selector = selected ? #selector(repairNamespaceSelected(_:)) : #selector(repairNamespaceContainer(_:))
        case .projectSetup:
            selector = selected ? #selector(projectSetupSelected(_:)) : #selector(projectSetupContainer(_:))
        case .gradleDownload:
            selector = selected ? #selector(gradleDownloadSelected(_:)) : #selector(gradleDownloadContainer(_:))
        case .run:
            selector = selected ? #selector(runSelected(_:)) : #selector(runContainer(_:))
        case .pubGet:
            selector = selected ? #selector(pubGetSelected(_:)) : #selector(pubGetContainer(_:))
        case .androidDependencies:
            selector = selected ? #selector(androidDependenciesSelected(_:)) : #selector(androidDependenciesContainer(_:))
        case .podsDependencies:
            selector = selected ? #selector(podsDependenciesSelected(_:)) : #selector(podsDependenciesContainer(_:))
        case .spmDependencies:
            selector = selected ? #selector(spmDependenciesSelected(_:)) : #selector(spmDependenciesContainer(_:))
        case .ohosDependencies:
            selector = selected ? #selector(ohosDependenciesSelected(_:)) : #selector(ohosDependenciesContainer(_:))
        case .nativeDependencies:
            selector = selected ? #selector(nativeDependenciesSelected(_:)) : #selector(nativeDependenciesContainer(_:))
        case .flutterPrecache:
            selector = selected ? #selector(flutterPrecacheSelected(_:)) : #selector(flutterPrecacheContainer(_:))
        case .webDependencies:
            selector = selected ? #selector(webDependenciesSelected(_:)) : #selector(webDependenciesContainer(_:))
        case .exportAllDependencies:
            selector = selected ? #selector(exportAllDependenciesSelected(_:)) : #selector(exportAllDependenciesContainer(_:))
        case .importAllDependencies:
            selector = selected ? #selector(importAllDependenciesSelected(_:)) : #selector(importAllDependenciesContainer(_:))
        case .exportPrivateDependencies:
            selector = selected ? #selector(exportPrivateDependenciesSelected(_:)) : #selector(exportPrivateDependenciesContainer(_:))
        case .importPrivateDependencies:
            selector = selected ? #selector(importPrivateDependenciesSelected(_:)) : #selector(importPrivateDependenciesContainer(_:))
        case .extract:
            selector = selected ? #selector(extractSelected(_:)) : #selector(extractContainer(_:))
        case .importDependencies:
            selector = selected ? #selector(importDependenciesSelected(_:)) : #selector(importDependenciesContainer(_:))
        case .exportGradleDependencies:
            selector = selected ? #selector(exportGradleDependenciesSelected(_:)) : #selector(exportGradleDependenciesContainer(_:))
        case .importGradleDependencies:
            selector = selected ? #selector(importGradleDependenciesSelected(_:)) : #selector(importGradleDependenciesContainer(_:))
        case .exportPodsDependencies:
            selector = selected ? #selector(exportPodsDependenciesSelected(_:)) : #selector(exportPodsDependenciesContainer(_:))
        case .importPodsDependencies:
            selector = selected ? #selector(importPodsDependenciesSelected(_:)) : #selector(importPodsDependenciesContainer(_:))
        case .exportSpmDependencies:
            selector = selected ? #selector(exportSpmDependenciesSelected(_:)) : #selector(exportSpmDependenciesContainer(_:))
        case .importSpmDependencies:
            selector = selected ? #selector(importSpmDependenciesSelected(_:)) : #selector(importSpmDependenciesContainer(_:))
        case .exportOhosDependencies:
            selector = selected ? #selector(exportOhosDependenciesSelected(_:)) : #selector(exportOhosDependenciesContainer(_:))
        case .importOhosDependencies:
            selector = selected ? #selector(importOhosDependenciesSelected(_:)) : #selector(importOhosDependenciesContainer(_:))
        case .exportNativeDependencies:
            selector = selected ? #selector(exportNativeDependenciesSelected(_:)) : #selector(exportNativeDependenciesContainer(_:))
        case .importNativeDependencies:
            selector = selected ? #selector(importNativeDependenciesSelected(_:)) : #selector(importNativeDependenciesContainer(_:))
        case .exportPrecacheDependencies:
            selector = selected ? #selector(exportPrecacheDependenciesSelected(_:)) : #selector(exportPrecacheDependenciesContainer(_:))
        case .importPrecacheDependencies:
            selector = selected ? #selector(importPrecacheDependenciesSelected(_:)) : #selector(importPrecacheDependenciesContainer(_:))
        case .exportWebDependencies:
            selector = selected ? #selector(exportWebDependenciesSelected(_:)) : #selector(exportWebDependenciesContainer(_:))
        case .importWebDependencies:
            selector = selected ? #selector(importWebDependenciesSelected(_:)) : #selector(importWebDependenciesContainer(_:))
        case .sdkVersion:
            selector = selected ? #selector(sdkVersionSelected(_:)) : #selector(sdkVersionContainer(_:))
        case .sdkManage:
            selector = selected ? #selector(sdkManageSelected(_:)) : #selector(sdkManageContainer(_:))
        case .harmonySdkManage:
            selector = selected ? #selector(harmonySdkManageSelected(_:)) : #selector(harmonySdkManageContainer(_:))
        case .javaManage:
            selector = selected ? #selector(javaManageSelected(_:)) : #selector(javaManageContainer(_:))
        case .package:
            selector = selected ? #selector(packageSelected(_:)) : #selector(packageContainer(_:))
        case .packageIOS:
            selector = selected ? #selector(packageIOSSelected(_:)) : #selector(packageIOSContainer(_:))
        case .packageAndroid:
            selector = selected ? #selector(packageAndroidSelected(_:)) : #selector(packageAndroidContainer(_:))
        case .packageHarmony:
            selector = selected ? #selector(packageHarmonySelected(_:)) : #selector(packageHarmonyContainer(_:))
        case .codegen:
            selector = selected ? #selector(codegenSelected(_:)) : #selector(codegenContainer(_:))
        case .nativeDoctor:
            selector = selected ? #selector(nativeDoctorSelected(_:)) : #selector(nativeDoctorContainer(_:))
        case .androidDoctor:
            selector = selected ? #selector(androidDoctorSelected(_:)) : #selector(androidDoctorContainer(_:))
        case .iosDoctor:
            selector = selected ? #selector(iosDoctorSelected(_:)) : #selector(iosDoctorContainer(_:))
        case .webDoctor:
            selector = selected ? #selector(webDoctorSelected(_:)) : #selector(webDoctorContainer(_:))
        case .macosDoctor:
            selector = selected ? #selector(macosDoctorSelected(_:)) : #selector(macosDoctorContainer(_:))
        case .windowsDoctor:
            selector = selected ? #selector(windowsDoctorSelected(_:)) : #selector(windowsDoctorContainer(_:))
        case .linuxDoctor:
            selector = selected ? #selector(linuxDoctorSelected(_:)) : #selector(linuxDoctorContainer(_:))
        case .harmonyDoctor:
            selector = selected ? #selector(harmonyDoctorSelected(_:)) : #selector(harmonyDoctorContainer(_:))
        case .repairAndroid:
            selector = selected ? #selector(repairAndroidSelected(_:)) : #selector(repairAndroidContainer(_:))
        case .repairImports:
            selector = selected ? #selector(repairImportsSelected(_:)) : #selector(repairImportsContainer(_:))
        case .repairPackageImports:
            selector = selected ? #selector(repairPackageImportsSelected(_:)) : #selector(repairPackageImportsContainer(_:))
        }
        let item = NSMenuItem(title: action.title, action: selector, keyEquivalent: "")
        item.target = self
        #if JOBS_ORDERED_FINDER_MENU
        item.identifier = NSUserInterfaceItemIdentifier("flutter-" + action.installationFeature.rawValue)
        #endif
        item.tag = kind == .contextualMenuForSidebar ? 1 : 0
        return item
    }

    private func targetedMenuKind(for sender: NSMenuItem) -> FIMenuKind {
        return sender.tag == 1 ? .contextualMenuForSidebar : .contextualMenuForContainer
    }

    private func candidateURL(for menuKind: FIMenuKind) -> URL? {
        let controller = FIFinderSyncController.default()
        if menuKind == .contextualMenuForItems {
            guard let items = Self.finderSelection(from: controller.selectedItemURLs()), items.count == 1 else {
                return nil
            }
            return items.first
        }
        if menuKind == .contextualMenuForSidebar {
            guard let targetURL = Self.finderTarget(from: controller.targetedURL()), targetURL.isFileURL,
                  (targetURL.host == nil || targetURL.host == "" || targetURL.host?.lowercased() == "localhost"),
                  (try? targetURL.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else {
                return nil
            }
            return targetURL.standardizedFileURL
        }
        guard menuKind == .contextualMenuForContainer else {
            return nil
        }
        guard let targetURL = Self.finderTarget(from: controller.targetedURL()), targetURL.isFileURL,
              !FinderDesktopMenuPolicy.isDesktopContainer(targetURL) else {
            return nil
        }
        return targetURL
    }

    @objc private func upgradeDependenciesSelected(_ sender: NSMenuItem) {
        perform(.upgradeDependencies, for: .contextualMenuForItems)
    }

    @objc private func upgradeDependenciesContainer(_ sender: NSMenuItem) {
        perform(.upgradeDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func upgradePubSelected(_ sender: NSMenuItem) {
        perform(.upgradePub, for: .contextualMenuForItems)
    }

    @objc private func upgradePubContainer(_ sender: NSMenuItem) {
        perform(.upgradePub, for: targetedMenuKind(for: sender))
    }

    @objc private func upgradeAndroidSelected(_ sender: NSMenuItem) {
        perform(.upgradeAndroid, for: .contextualMenuForItems)
    }

    @objc private func upgradeAndroidContainer(_ sender: NSMenuItem) {
        perform(.upgradeAndroid, for: targetedMenuKind(for: sender))
    }

    @objc private func upgradeIOSSelected(_ sender: NSMenuItem) {
        perform(.upgradeIOS, for: .contextualMenuForItems)
    }

    @objc private func upgradeIOSContainer(_ sender: NSMenuItem) {
        perform(.upgradeIOS, for: targetedMenuKind(for: sender))
    }

    @objc private func upgradeMacOSSelected(_ sender: NSMenuItem) {
        perform(.upgradeMacOS, for: .contextualMenuForItems)
    }

    @objc private func upgradeMacOSContainer(_ sender: NSMenuItem) {
        perform(.upgradeMacOS, for: targetedMenuKind(for: sender))
    }

    @objc private func upgradeHarmonySelected(_ sender: NSMenuItem) {
        perform(.upgradeHarmony, for: .contextualMenuForItems)
    }

    @objc private func upgradeHarmonyContainer(_ sender: NSMenuItem) {
        perform(.upgradeHarmony, for: targetedMenuKind(for: sender))
    }

    @objc private func upgradeWebSelected(_ sender: NSMenuItem) {
        perform(.upgradeWeb, for: .contextualMenuForItems)
    }

    @objc private func upgradeWebContainer(_ sender: NSMenuItem) {
        perform(.upgradeWeb, for: targetedMenuKind(for: sender))
    }

    @objc private func upgradeLinuxSelected(_ sender: NSMenuItem) {
        perform(.upgradeLinux, for: .contextualMenuForItems)
    }

    @objc private func upgradeLinuxContainer(_ sender: NSMenuItem) {
        perform(.upgradeLinux, for: targetedMenuKind(for: sender))
    }

    @objc private func upgradeWindowsSelected(_ sender: NSMenuItem) {
        perform(.upgradeWindows, for: .contextualMenuForItems)
    }

    @objc private func upgradeWindowsContainer(_ sender: NSMenuItem) {
        perform(.upgradeWindows, for: targetedMenuKind(for: sender))
    }

    @objc private func upgradeNativeSelected(_ sender: NSMenuItem) {
        perform(.upgradeNative, for: .contextualMenuForItems)
    }

    @objc private func upgradeNativeContainer(_ sender: NSMenuItem) {
        perform(.upgradeNative, for: targetedMenuKind(for: sender))
    }

    @objc private func cleanBuildArtifactsSelected(_ sender: NSMenuItem) {
        perform(.cleanBuildArtifacts, for: .contextualMenuForItems)
    }

    @objc private func cleanBuildArtifactsContainer(_ sender: NSMenuItem) {
        perform(.cleanBuildArtifacts, for: targetedMenuKind(for: sender))
    }

    @objc private func maintenanceSelected(_ sender: NSMenuItem) {
        perform(.maintenance, for: .contextualMenuForItems)
    }

    @objc private func maintenanceContainer(_ sender: NSMenuItem) {
        perform(.maintenance, for: targetedMenuKind(for: sender))
    }

    // 固定 selector 标识操作，Finder 复制条目或协调器重写 tag 都不会改变命令。
    @objc private func maintainGlobalSelected(_ sender: NSMenuItem) {
        perform(.maintainGlobal, for: .contextualMenuForItems)
    }

    @objc private func maintainGlobalContainer(_ sender: NSMenuItem) {
        perform(.maintainGlobal, for: targetedMenuKind(for: sender))
    }

    @objc private func maintainCleanSelected(_ sender: NSMenuItem) {
        perform(.maintainClean, for: .contextualMenuForItems)
    }

    @objc private func maintainCleanContainer(_ sender: NSMenuItem) {
        perform(.maintainClean, for: targetedMenuKind(for: sender))
    }

    @objc private func maintainIOSSelected(_ sender: NSMenuItem) {
        perform(.maintainIOS, for: .contextualMenuForItems)
    }

    @objc private func maintainIOSContainer(_ sender: NSMenuItem) {
        perform(.maintainIOS, for: targetedMenuKind(for: sender))
    }

    @objc private func maintainAndroidSelected(_ sender: NSMenuItem) {
        perform(.maintainAndroid, for: .contextualMenuForItems)
    }

    @objc private func maintainAndroidContainer(_ sender: NSMenuItem) {
        perform(.maintainAndroid, for: targetedMenuKind(for: sender))
    }

    @objc private func maintainHarmonySelected(_ sender: NSMenuItem) {
        perform(.maintainHarmony, for: .contextualMenuForItems)
    }

    @objc private func maintainHarmonyContainer(_ sender: NSMenuItem) {
        perform(.maintainHarmony, for: targetedMenuKind(for: sender))
    }

    @objc private func maintainWebSelected(_ sender: NSMenuItem) {
        perform(.maintainWeb, for: .contextualMenuForItems)
    }

    @objc private func maintainWebContainer(_ sender: NSMenuItem) {
        perform(.maintainWeb, for: targetedMenuKind(for: sender))
    }

    @objc private func maintainMacOSSelected(_ sender: NSMenuItem) {
        perform(.maintainMacOS, for: .contextualMenuForItems)
    }

    @objc private func maintainMacOSContainer(_ sender: NSMenuItem) {
        perform(.maintainMacOS, for: targetedMenuKind(for: sender))
    }

    @objc private func maintainWindowsSelected(_ sender: NSMenuItem) {
        perform(.maintainWindows, for: .contextualMenuForItems)
    }

    @objc private func maintainWindowsContainer(_ sender: NSMenuItem) {
        perform(.maintainWindows, for: targetedMenuKind(for: sender))
    }

    @objc private func maintainLinuxSelected(_ sender: NSMenuItem) {
        perform(.maintainLinux, for: .contextualMenuForItems)
    }

    @objc private func maintainLinuxContainer(_ sender: NSMenuItem) {
        perform(.maintainLinux, for: targetedMenuKind(for: sender))
    }

    @objc private func maintainCleanGetSelected(_ sender: NSMenuItem) {
        perform(.maintainCleanGet, for: .contextualMenuForItems)
    }

    @objc private func maintainCleanGetContainer(_ sender: NSMenuItem) {
        perform(.maintainCleanGet, for: targetedMenuKind(for: sender))
    }

    @objc private func maintainGetSelected(_ sender: NSMenuItem) {
        perform(.maintainGet, for: .contextualMenuForItems)
    }

    @objc private func maintainGetContainer(_ sender: NSMenuItem) {
        perform(.maintainGet, for: targetedMenuKind(for: sender))
    }

    @objc private func maintainUpgradeSelected(_ sender: NSMenuItem) {
        perform(.maintainUpgrade, for: .contextualMenuForItems)
    }

    @objc private func maintainUpgradeContainer(_ sender: NSMenuItem) {
        perform(.maintainUpgrade, for: targetedMenuKind(for: sender))
    }

    @objc private func maintainRepairSelected(_ sender: NSMenuItem) {
        perform(.maintainRepair, for: .contextualMenuForItems)
    }

    @objc private func maintainRepairContainer(_ sender: NSMenuItem) {
        perform(.maintainRepair, for: targetedMenuKind(for: sender))
    }

    @objc private func maintainPubSelected(_ sender: NSMenuItem) {
        perform(.maintainPub, for: .contextualMenuForItems)
    }

    @objc private func maintainPubContainer(_ sender: NSMenuItem) {
        perform(.maintainPub, for: targetedMenuKind(for: sender))
    }

    @objc private func maintainGradleSelected(_ sender: NSMenuItem) {
        perform(.maintainGradle, for: .contextualMenuForItems)
    }

    @objc private func maintainGradleContainer(_ sender: NSMenuItem) {
        perform(.maintainGradle, for: targetedMenuKind(for: sender))
    }

    @objc private func maintainSDKSelected(_ sender: NSMenuItem) {
        perform(.maintainSDK, for: .contextualMenuForItems)
    }

    @objc private func maintainSDKContainer(_ sender: NSMenuItem) {
        perform(.maintainSDK, for: targetedMenuKind(for: sender))
    }

    @objc private func repairNamespaceSelected(_ sender: NSMenuItem) {
        perform(.repairNamespace, for: .contextualMenuForItems)
    }

    @objc private func repairNamespaceContainer(_ sender: NSMenuItem) {
        perform(.repairNamespace, for: targetedMenuKind(for: sender))
    }

    @objc private func projectSetupSelected(_ sender: NSMenuItem) {
        perform(.projectSetup, for: .contextualMenuForItems)
    }

    @objc private func projectSetupContainer(_ sender: NSMenuItem) {
        perform(.projectSetup, for: targetedMenuKind(for: sender))
    }

    @objc private func gradleDownloadSelected(_ sender: NSMenuItem) {
        perform(.gradleDownload, for: .contextualMenuForItems)
    }

    @objc private func gradleDownloadContainer(_ sender: NSMenuItem) {
        perform(.gradleDownload, for: targetedMenuKind(for: sender))
    }

    @objc private func runSelected(_ sender: NSMenuItem) {
        perform(.run, for: .contextualMenuForItems, menuTitle: sender.title)
    }

    @objc private func runContainer(_ sender: NSMenuItem) {
        perform(.run, for: targetedMenuKind(for: sender), menuTitle: sender.title)
    }

    @objc private func pubGetSelected(_ sender: NSMenuItem) {
        perform(.pubGet, for: .contextualMenuForItems)
    }

    @objc private func pubGetContainer(_ sender: NSMenuItem) {
        perform(.pubGet, for: targetedMenuKind(for: sender))
    }

    @objc private func androidDependenciesSelected(_ sender: NSMenuItem) {
        perform(.androidDependencies, for: .contextualMenuForItems)
    }

    @objc private func androidDependenciesContainer(_ sender: NSMenuItem) {
        perform(.androidDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func podsDependenciesSelected(_ sender: NSMenuItem) {
        perform(.podsDependencies, for: .contextualMenuForItems)
    }

    @objc private func podsDependenciesContainer(_ sender: NSMenuItem) {
        perform(.podsDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func spmDependenciesSelected(_ sender: NSMenuItem) {
        perform(.spmDependencies, for: .contextualMenuForItems)
    }

    @objc private func spmDependenciesContainer(_ sender: NSMenuItem) {
        perform(.spmDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func ohosDependenciesSelected(_ sender: NSMenuItem) {
        perform(.ohosDependencies, for: .contextualMenuForItems)
    }

    @objc private func ohosDependenciesContainer(_ sender: NSMenuItem) {
        perform(.ohosDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func nativeDependenciesSelected(_ sender: NSMenuItem) {
        perform(.nativeDependencies, for: .contextualMenuForItems)
    }

    @objc private func nativeDependenciesContainer(_ sender: NSMenuItem) {
        perform(.nativeDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func flutterPrecacheSelected(_ sender: NSMenuItem) {
        perform(.flutterPrecache, for: .contextualMenuForItems)
    }

    @objc private func flutterPrecacheContainer(_ sender: NSMenuItem) {
        perform(.flutterPrecache, for: targetedMenuKind(for: sender))
    }

    @objc private func webDependenciesSelected(_ sender: NSMenuItem) {
        perform(.webDependencies, for: .contextualMenuForItems)
    }

    @objc private func webDependenciesContainer(_ sender: NSMenuItem) {
        perform(.webDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func exportAllDependenciesSelected(_ sender: NSMenuItem) {
        perform(.exportAllDependencies, for: .contextualMenuForItems)
    }

    @objc private func exportAllDependenciesContainer(_ sender: NSMenuItem) {
        perform(.exportAllDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func importAllDependenciesSelected(_ sender: NSMenuItem) {
        perform(.importAllDependencies, for: .contextualMenuForItems)
    }

    @objc private func importAllDependenciesContainer(_ sender: NSMenuItem) {
        perform(.importAllDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func exportPrivateDependenciesSelected(_ sender: NSMenuItem) {
        perform(.exportPrivateDependencies, for: .contextualMenuForItems)
    }

    @objc private func exportPrivateDependenciesContainer(_ sender: NSMenuItem) {
        perform(.exportPrivateDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func importPrivateDependenciesSelected(_ sender: NSMenuItem) {
        perform(.importPrivateDependencies, for: .contextualMenuForItems)
    }

    @objc private func importPrivateDependenciesContainer(_ sender: NSMenuItem) {
        perform(.importPrivateDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func extractSelected(_ sender: NSMenuItem) {
        perform(.extract, for: .contextualMenuForItems)
    }

    @objc private func extractContainer(_ sender: NSMenuItem) {
        perform(.extract, for: targetedMenuKind(for: sender))
    }

    @objc private func importDependenciesSelected(_ sender: NSMenuItem) {
        perform(.importDependencies, for: .contextualMenuForItems)
    }

    @objc private func importDependenciesContainer(_ sender: NSMenuItem) {
        perform(.importDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func exportGradleDependenciesSelected(_ sender: NSMenuItem) {
        perform(.exportGradleDependencies, for: .contextualMenuForItems)
    }

    @objc private func exportGradleDependenciesContainer(_ sender: NSMenuItem) {
        perform(.exportGradleDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func importGradleDependenciesSelected(_ sender: NSMenuItem) {
        perform(.importGradleDependencies, for: .contextualMenuForItems)
    }

    @objc private func importGradleDependenciesContainer(_ sender: NSMenuItem) {
        perform(.importGradleDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func exportPodsDependenciesSelected(_ sender: NSMenuItem) {
        perform(.exportPodsDependencies, for: .contextualMenuForItems)
    }

    @objc private func exportPodsDependenciesContainer(_ sender: NSMenuItem) {
        perform(.exportPodsDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func importPodsDependenciesSelected(_ sender: NSMenuItem) {
        perform(.importPodsDependencies, for: .contextualMenuForItems)
    }

    @objc private func importPodsDependenciesContainer(_ sender: NSMenuItem) {
        perform(.importPodsDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func exportSpmDependenciesSelected(_ sender: NSMenuItem) {
        perform(.exportSpmDependencies, for: .contextualMenuForItems)
    }

    @objc private func exportSpmDependenciesContainer(_ sender: NSMenuItem) {
        perform(.exportSpmDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func importSpmDependenciesSelected(_ sender: NSMenuItem) {
        perform(.importSpmDependencies, for: .contextualMenuForItems)
    }

    @objc private func importSpmDependenciesContainer(_ sender: NSMenuItem) {
        perform(.importSpmDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func exportOhosDependenciesSelected(_ sender: NSMenuItem) {
        perform(.exportOhosDependencies, for: .contextualMenuForItems)
    }

    @objc private func exportOhosDependenciesContainer(_ sender: NSMenuItem) {
        perform(.exportOhosDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func importOhosDependenciesSelected(_ sender: NSMenuItem) {
        perform(.importOhosDependencies, for: .contextualMenuForItems)
    }

    @objc private func importOhosDependenciesContainer(_ sender: NSMenuItem) {
        perform(.importOhosDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func exportNativeDependenciesSelected(_ sender: NSMenuItem) {
        perform(.exportNativeDependencies, for: .contextualMenuForItems)
    }

    @objc private func exportNativeDependenciesContainer(_ sender: NSMenuItem) {
        perform(.exportNativeDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func importNativeDependenciesSelected(_ sender: NSMenuItem) {
        perform(.importNativeDependencies, for: .contextualMenuForItems)
    }

    @objc private func importNativeDependenciesContainer(_ sender: NSMenuItem) {
        perform(.importNativeDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func exportPrecacheDependenciesSelected(_ sender: NSMenuItem) {
        perform(.exportPrecacheDependencies, for: .contextualMenuForItems)
    }

    @objc private func exportPrecacheDependenciesContainer(_ sender: NSMenuItem) {
        perform(.exportPrecacheDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func importPrecacheDependenciesSelected(_ sender: NSMenuItem) {
        perform(.importPrecacheDependencies, for: .contextualMenuForItems)
    }

    @objc private func importPrecacheDependenciesContainer(_ sender: NSMenuItem) {
        perform(.importPrecacheDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func exportWebDependenciesSelected(_ sender: NSMenuItem) {
        perform(.exportWebDependencies, for: .contextualMenuForItems)
    }

    @objc private func exportWebDependenciesContainer(_ sender: NSMenuItem) {
        perform(.exportWebDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func importWebDependenciesSelected(_ sender: NSMenuItem) {
        perform(.importWebDependencies, for: .contextualMenuForItems)
    }

    @objc private func importWebDependenciesContainer(_ sender: NSMenuItem) {
        perform(.importWebDependencies, for: targetedMenuKind(for: sender))
    }

    @objc private func sdkVersionSelected(_ sender: NSMenuItem) {
        perform(.sdkVersion, for: .contextualMenuForItems)
    }

    @objc private func sdkVersionContainer(_ sender: NSMenuItem) {
        perform(.sdkVersion, for: targetedMenuKind(for: sender))
    }

    @objc private func sdkManageSelected(_ sender: NSMenuItem) {
        perform(.sdkManage, for: .contextualMenuForItems)
    }

    @objc private func sdkManageContainer(_ sender: NSMenuItem) {
        perform(.sdkManage, for: targetedMenuKind(for: sender))
    }

    @objc private func harmonySdkManageSelected(_ sender: NSMenuItem) {
        perform(.harmonySdkManage, for: .contextualMenuForItems)
    }

    @objc private func harmonySdkManageContainer(_ sender: NSMenuItem) {
        perform(.harmonySdkManage, for: targetedMenuKind(for: sender))
    }

    @objc private func javaManageSelected(_ sender: NSMenuItem) {
        perform(.javaManage, for: .contextualMenuForItems)
    }

    @objc private func javaManageContainer(_ sender: NSMenuItem) {
        perform(.javaManage, for: targetedMenuKind(for: sender))
    }

    @objc private func packageSelected(_ sender: NSMenuItem) {
        perform(.package, for: .contextualMenuForItems)
    }

    @objc private func packageContainer(_ sender: NSMenuItem) {
        perform(.package, for: targetedMenuKind(for: sender))
    }

    @objc private func packageIOSSelected(_ sender: NSMenuItem) {
        perform(.packageIOS, for: .contextualMenuForItems)
    }

    @objc private func packageIOSContainer(_ sender: NSMenuItem) {
        perform(.packageIOS, for: targetedMenuKind(for: sender))
    }

    @objc private func packageAndroidSelected(_ sender: NSMenuItem) {
        perform(.packageAndroid, for: .contextualMenuForItems)
    }

    @objc private func packageAndroidContainer(_ sender: NSMenuItem) {
        perform(.packageAndroid, for: targetedMenuKind(for: sender))
    }

    @objc private func packageHarmonySelected(_ sender: NSMenuItem) {
        perform(.packageHarmony, for: .contextualMenuForItems)
    }

    @objc private func packageHarmonyContainer(_ sender: NSMenuItem) {
        perform(.packageHarmony, for: targetedMenuKind(for: sender))
    }

    @objc private func codegenSelected(_ sender: NSMenuItem) {
        perform(.codegen, for: .contextualMenuForItems)
    }

    @objc private func codegenContainer(_ sender: NSMenuItem) {
        perform(.codegen, for: targetedMenuKind(for: sender))
    }

    @objc private func nativeDoctorSelected(_ sender: NSMenuItem) {
        perform(.nativeDoctor, for: .contextualMenuForItems)
    }

    @objc private func nativeDoctorContainer(_ sender: NSMenuItem) {
        perform(.nativeDoctor, for: targetedMenuKind(for: sender))
    }

    @objc private func androidDoctorSelected(_ sender: NSMenuItem) {
        perform(.androidDoctor, for: .contextualMenuForItems)
    }

    @objc private func androidDoctorContainer(_ sender: NSMenuItem) {
        perform(.androidDoctor, for: targetedMenuKind(for: sender))
    }

    @objc private func iosDoctorSelected(_ sender: NSMenuItem) {
        perform(.iosDoctor, for: .contextualMenuForItems)
    }

    @objc private func iosDoctorContainer(_ sender: NSMenuItem) {
        perform(.iosDoctor, for: targetedMenuKind(for: sender))
    }

    @objc private func webDoctorSelected(_ sender: NSMenuItem) {
        perform(.webDoctor, for: .contextualMenuForItems)
    }

    @objc private func webDoctorContainer(_ sender: NSMenuItem) {
        perform(.webDoctor, for: targetedMenuKind(for: sender))
    }

    @objc private func macosDoctorSelected(_ sender: NSMenuItem) {
        perform(.macosDoctor, for: .contextualMenuForItems)
    }

    @objc private func macosDoctorContainer(_ sender: NSMenuItem) {
        perform(.macosDoctor, for: targetedMenuKind(for: sender))
    }

    @objc private func windowsDoctorSelected(_ sender: NSMenuItem) {
        perform(.windowsDoctor, for: .contextualMenuForItems)
    }

    @objc private func windowsDoctorContainer(_ sender: NSMenuItem) {
        perform(.windowsDoctor, for: targetedMenuKind(for: sender))
    }

    @objc private func linuxDoctorSelected(_ sender: NSMenuItem) {
        perform(.linuxDoctor, for: .contextualMenuForItems)
    }

    @objc private func linuxDoctorContainer(_ sender: NSMenuItem) {
        perform(.linuxDoctor, for: targetedMenuKind(for: sender))
    }

    @objc private func harmonyDoctorSelected(_ sender: NSMenuItem) {
        perform(.harmonyDoctor, for: .contextualMenuForItems)
    }

    @objc private func harmonyDoctorContainer(_ sender: NSMenuItem) {
        perform(.harmonyDoctor, for: targetedMenuKind(for: sender))
    }

    @objc private func repairAndroidSelected(_ sender: NSMenuItem) {
        perform(.repairAndroid, for: .contextualMenuForItems)
    }

    @objc private func repairAndroidContainer(_ sender: NSMenuItem) {
        perform(.repairAndroid, for: targetedMenuKind(for: sender))
    }

    @objc private func repairImportsSelected(_ sender: NSMenuItem) {
        perform(.repairImports, for: .contextualMenuForItems)
    }

    @objc private func repairImportsContainer(_ sender: NSMenuItem) {
        perform(.repairImports, for: targetedMenuKind(for: sender))
    }

    @objc private func repairPackageImportsSelected(_ sender: NSMenuItem) {
        perform(.repairPackageImports, for: .contextualMenuForItems)
    }

    @objc private func repairPackageImportsContainer(_ sender: NSMenuItem) {
        perform(.repairPackageImports, for: targetedMenuKind(for: sender))
    }

    private func perform(_ action: FlutterToolsAction, for menuKind: FIMenuKind, menuTitle: String? = nil) {
        // Finder 转发菜单动作时不依赖 representedObject，重新查询本次菜单上下文。
        guard FlutterFeatureConfiguration.permits(action, enabled: FlutterFeatureConfiguration.enabledFeatures()),
              let projectURL = candidateURL(for: menuKind),
              (action == .run ? validator.runProjectURL(for: projectURL) != nil : validator.isFlutterProject(at: projectURL)) else {
            showFailure("当前菜单上下文已失效，或文件夹不再是可识别的 Flutter 项目，请关闭菜单后重新右键。")
            return
        }
        guard action != .packageHarmony || validator.isHarmonyFlutterProject(at: projectURL) else {
            showFailure("鸿蒙打包需要当前 Flutter 工程包含普通 ohos 目录、ohos/build-profile.json5 和 ohos/oh-package.json5，请先完成鸿蒙适配。")
            return
        }
        guard let requestURL = FlutterToolsRequest.url(for: projectURL, action: action, menuTitle: menuTitle) else {
            showFailure("无法创建 Flutter 开发辅助工具请求，请重新选择项目。")
            return
        }
        NSLog("JobsFlutterToolsFinderSync: 请求宿主处理 %@", projectURL.path)
        if !NSWorkspace.shared.open(requestURL) {
            showFailure("无法打开宿主，请先运行 JobsFlutterTools.app；仍失败时重新安装此扩展。")
        }
    }

    private func showFailure(_ message: String) {
        NSLog("JobsFlutterToolsFinderSync: %@", message)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Flutter 开发辅助工具未启动"
        alert.informativeText = message
        alert.addButton(withTitle: "好")
        alert.runModal()
    }
}

// 独立工程各自携带同一策略；只屏蔽真实桌面容器，不影响选中的项目或同名目录。
private enum FinderDesktopMenuPolicy {
    static var desktopURLs: [URL] {
        var directories = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask)
        // 沙盒中的 Foundation Home 可能重定向，使用用户目录服务识别真实桌面。
        if let home = userHomeDirectoryURL() {
            directories.append(home.appendingPathComponent("Desktop", isDirectory: true))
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

    private static func userHomeDirectoryURL() -> URL? {
        var bufferSize = max(16_384, Int(sysconf(_SC_GETPW_R_SIZE_MAX)))
        while bufferSize <= 1_048_576 {
            var account = passwd()
            var result: UnsafeMutablePointer<passwd>?
            var buffer = [CChar](repeating: 0, count: bufferSize)
            let lookup = buffer.withUnsafeMutableBufferPointer { storage -> (status: Int32, home: String?) in
                let status = getpwuid_r(getuid(), &account, storage.baseAddress, storage.count, &result)
                guard status == 0, let home = result?.pointee.pw_dir else {
                    return (status, nil)
                }
                return (status, String(cString: home))
            }
            if lookup.status == 0 {
                guard let home = lookup.home, home.hasPrefix("/") else {
                    return nil
                }
                return URL(fileURLWithPath: home, isDirectory: true)
            }
            guard lookup.status == ERANGE else {
                return nil
            }
            bufferSize *= 2
        }
        return nil
    }

}
