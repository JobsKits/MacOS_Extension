//
//  FinderManagerProject.swift
//  JobsFinderManager
//
//  Created by Jobs on 2026年12月21日，星期一.
//

import AppKit
import Darwin

// Scheme 传入工程位置。离开 Xcode 双击成品时，按所在目录寻找配套后台。
@main
enum FinderManagerProject {
    static let worker = "Scripts/【MacOS】ManageFinderExtensions.zsh/【MacOS】ManageFinderExtensions.zsh"

    static func manager(in root: URL) -> URL? {
        let base = root.standardizedFileURL.resolvingSymlinksInPath()
        let script = base.appendingPathComponent(worker)
        for file in [script, base.appendingPathComponent("管理面板/SelectFinderExtensionFeatures.swift")] {
            guard file.resolvingSymlinksInPath().path == file.path,
                  (try? file.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true,
                  FileManager.default.isReadableFile(atPath: file.path) else {
                return nil
            }
        }
        return script
    }

    static func locateManager() -> URL? {
        let project: URL
        if let path = ProcessInfo.processInfo.environment["JOBS_FINDER_PROJECT_DIR"], path.hasPrefix("/") {
            project = URL(fileURLWithPath: path, isDirectory: true)
        } else {
            project = Bundle.main.bundleURL.deletingLastPathComponent()
        }
        let root = project.deletingLastPathComponent()
        if let script = manager(in: root) {
            return script
        }

        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate(ignoringOtherApps: true)
        let picker = NSOpenPanel()
        picker.canChooseDirectories = true
        picker.canChooseFiles = false
        picker.allowsMultipleSelection = false
        picker.message = "未找到配套管理脚本。请选择包含「管理面板」和 Scripts 的 MacOS@Extension 目录。\n已检查 " + root.path
        while picker.runModal() == .OK, let directory = picker.url {
            if let script = manager(in: directory) {
                return script
            }
            picker.message = "所选目录缺少面板源码或后台脚本，请重新选择。\n" + directory.path
        }
        return nil
    }

    static func main() {
        var arguments = Array(CommandLine.arguments.dropFirst())
        let environment = ProcessInfo.processInfo.environment
        #if DEBUG
        // 测试宿主只提供 AppKit 事件循环，不能唤起用户正在运行的管理面板。
        if environment["XCTestConfigurationFilePath"] != nil || environment["JOBS_FINDER_XCODE_TEST_HOST"] == "1" {
            NSApplication.shared.run()
            exit(0)
        }
        #endif
        setenv("JOBS_FINDER_RESPONSIBLE_APP", Bundle.main.bundleURL.path, 1)
        if !arguments.contains("--manager") {
            guard let manager = locateManager() else {
                exit(0)
            }
            arguments = ["--manager", manager.path]
        }
        runFinderPanel(arguments)
    }
}
