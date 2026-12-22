//
//  SimulatorProject.swift
//  JobsDesktopToolsFinderSync
//
//  Created by Jobs on 2026年12月20日，星期日.
//

import Darwin
import Foundation

/// 单独安装模拟器工具时，也按 Flutter 和前端辅助工具的工程边界筛选。
enum SimulatorProject {

    case flutter
    case android
    case harmony

    var actions: [DesktopMenuAction] {
        switch self {
        case .flutter:
            return [.createIOS, .createAndroid, .createHarmony, .repairAndroid, .repairHarmony]
        case .android:
            return [.createAndroid, .repairAndroid]
        case .harmony:
            return [.createHarmony, .repairHarmony]
        }
    }

    static func detect(at directory: URL) -> SimulatorProject? {
        guard directory.isFileURL,
              directory.host == nil || directory.host == "" || directory.host?.lowercased() == "localhost",
              let values = try? directory.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey]),
              values.isDirectory == true, values.isPackage != true else {
            return nil
        }
        if FlutterProjectValidator().isFlutterProject(at: directory) {
            return .flutter
        }

        // 先排除没有原生工程标记的目录，避免在普通文件夹读取前端依赖。
        let harmony = containsFile(directory, "build-profile.json5") && containsFile(directory, "oh-package.json5")
        guard harmony || isAndroidProject(directory) else {
            return nil
        }
        if let pubspec = readText(directory, "pubspec.yaml"),
           pubspec.range(of: #"(?m)^\s*sdk\s*:\s*flutter\b|^\s*uses-material-design\s*:|^flutter\s*:"#, options: .regularExpression) != nil {
            return nil
        }
        let packages = dependencies(in: directory)
        if packages.contains("@dcloudio/uni-app") || ["", "src/"].contains(where: { prefix in
            containsFile(directory, prefix + "manifest.json") && containsFile(directory, prefix + "pages.json")
        }) {
            return nil
        }
        if !packages.isDisjoint(with: ["expo", "react-native"]) {
            return nil
        }
        return harmony ? .harmony : .android
    }

    private static func dependencies(in directory: URL) -> Set<String> {
        guard let data = readData(directory.appendingPathComponent("package.json")),
              let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            return []
        }
        let sections = ["dependencies", "devDependencies", "peerDependencies", "optionalDependencies"]
        return Set(sections.flatMap { section -> [String] in
            guard let section = object[section] as? [String: Any] else {
                return []
            }
            return section.compactMap { name, version in version is String ? name : nil }
        })
    }

    /// 仅识别注释之外的插件 ID 或构建依赖，跳过普通字符串中的网址和标点。
    private static let gradleTokens = try? NSRegularExpression(pattern: #"(?s)//[^\r\n]*|/\*.*?(?:\*/|\z)|(["'])(com\.android\.(?:application|library|test|dynamic-feature|tools\.build:gradle:[^"'\r\n]+))\1|"(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*'"#)

    /// 逐个读取正式脚本。空配置仍允许通过当前项目内的清单识别。
    private static func isAndroidProject(_ directory: URL) -> Bool {
        var hasGradleScript = false
        for name in ["settings.gradle", "settings.gradle.kts", "build.gradle", "build.gradle.kts"] {
            guard containsFile(directory,
                               name) else {
                continue
            }
            hasGradleScript = true
            guard let script = readText(directory,
                                        name) else {
                continue
            }
            var found = false
            gradleTokens?.enumerateMatches(in: script,
                                           range: NSRange(location: 0,
                                                          length: script.utf16.count)) { match, _, stop in
                if let match, match.range(at: 2).location != NSNotFound {
                    found = true
                    stop.pointee = true
                }
            }
            if found {
                return true
            }
        }
        guard hasGradleScript else {
            return false
        }
        if containsFile(directory,
                        "src/main/AndroidManifest.xml") {
            return true
        }
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isSymbolicLinkKey]
        guard let modules = try? FileManager.default.contentsOfDirectory(at: directory,
                                                                          includingPropertiesForKeys: Array(keys),
                                                                          options: .skipsHiddenFiles) else {
            return false
        }
        return modules.contains { module in
            guard !["node_modules", "oh_modules", "build", "dist", "Pods", "DerivedData"].contains(module.lastPathComponent) else {
                return false
            }
            guard let values = try? module.resourceValues(forKeys: keys),
                  values.isDirectory == true, values.isSymbolicLink != true else {
                return false
            }
            return containsFile(module, "src/main/AndroidManifest.xml")
        }
    }

    /// 逐层核对本项目内的标记，避免通过 src 或 main 链接借用其它工程的清单。
    private static func containsFile(
        _ directory: URL,
        _ relativePath: String
    ) -> Bool {
        var url = directory
        var info = stat()
        for component in relativePath.split(separator: "/").dropLast() {
            url.appendPathComponent(String(component),
                                    isDirectory: true)
            guard lstat(url.path,
                        &info) == 0,
                  info.st_mode & S_IFMT == S_IFDIR else {
                return false
            }
        }
        let marker = directory.appendingPathComponent(relativePath,
                                                      isDirectory: false)
        return lstat(marker.path,
                     &info) == 0 && info.st_mode & S_IFMT == S_IFREG
    }

    private static func readText(_ directory: URL, _ relativePath: String) -> String? {
        guard let data = readData(directory.appendingPathComponent(relativePath)) else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    private static func readData(_ url: URL) -> Data? {
        let limit = 1_048_576
        let descriptor = url.path.withCString { open($0, O_RDONLY | O_NONBLOCK | O_CLOEXEC | O_NOFOLLOW) }
        guard descriptor >= 0 else {
            return nil
        }
        let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        defer {
            try? handle.close()
        }
        var metadata = stat()
        guard fstat(descriptor, &metadata) == 0, metadata.st_mode & mode_t(S_IFMT) == mode_t(S_IFREG),
              metadata.st_size <= limit else {
            return nil
        }
        guard let data = try? handle.read(upToCount: limit + 1), data.count <= limit else {
            return nil
        }
        return data
    }
}
