//
//  FrontendProject.swift
//  JobsFrontendTools
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import Darwin
import Foundation

enum FrontendProject: String, CaseIterable {
    case rn, android, harmony, web, uniapp

    var groupTitle: String {
        switch self {
        case .rn: return "⚛️ RN开发相关辅助工具"
        case .android: return "🤖 Android开发相关辅助工具"
        case .harmony: return "🕊️ 鸿蒙开发相关辅助工具"
        case .web: return "🌐 Web开发相关辅助工具"
        case .uniapp: return "🌈 uni-app开发相关辅助工具"
        }
    }

    var featureID: String {
        return "frontend-" + rawValue
    }

    static func detect(at directory: URL) -> FrontendProject? {
        guard directory.isFileURL, directory.host == nil || directory.host == "" || directory.host == "localhost",
              (try? directory.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else {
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
            return .uniapp
        }
        if !packages.isDisjoint(with: ["expo", "react-native"]) {
            return .rn
        }
        if containsFile(directory, "build-profile.json5"), containsFile(directory, "oh-package.json5") {
            return .harmony
        }
        if isAndroidProject(directory) {
            return .android
        }
        if isWebsite(directory) || !packages.isDisjoint(with: webPackages) {
            return .web
        }
        return nil
    }

    private static let webPackages: Set<String> = [
        "vite", "vue", "react-dom", "next", "nuxt", "nuxt3", "@angular/core", "svelte", "@sveltejs/kit",
        "astro", "@remix-run/react", "react-scripts", "@vue/cli-service", "solid-js", "preact", "@builder.io/qwik",
        "parcel", "@vitejs/plugin-react", "webpack-dev-server"
    ]

    private static func isWebsite(_ directory: URL) -> Bool {
        if ["index.html", "angular.json"].contains(where: { containsFile(directory, $0) }) {
            return true
        }
        return ["vite", "next", "nuxt", "svelte", "astro", "remix"].contains { tool in
            ["js", "ts", "mjs", "mts", "cjs", "cts"].contains { suffix in
                containsFile(directory, "\(tool).config.\(suffix)")
            }
        }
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

enum FrontendAction: String, CaseIterable {
    case setup
    case configure, run, build, pull, export, `import`, upgrade, automation, doctor, clean
    case openDevEco = "open-deveco"

    static func available(for project: FrontendProject) -> [FrontendAction] {
        return allCases.filter { action in
            switch action {
            case .setup:
                return project == .rn
            case .openDevEco:
                return project == .harmony
            default:
                return true
            }
        }
    }

    // RN 的配置窗口与原终端入口共用一个安装开关，URL 动作分别校验。
    static func installable(for project: FrontendProject) -> [FrontendAction] {
        return available(for: project).filter { $0 != .setup }
    }

    func identifier(for project: FrontendProject) -> String {
        return "\(project.featureID)-\(rawValue)"
    }

    var title: String {
        switch self {
        case .setup:
            return "⚙️ 一键配置 RN 项目"
        case .configure: return "🚀 配置开发环境"
        case .run: return "▶️ 从终端运行项目"
        case .build: return "📦 构建与打包"
        case .pull: return "📥 拉取项目依赖"
        case .export: return "🧩 提取依赖快照"
        case .import: return "📤 导入依赖快照"
        case .upgrade: return "⬆️ 升级项目依赖"
        case .automation: return "⚙️ 自动化工具"
        case .doctor: return "🩺 项目体检"
        case .clean: return "🧹 清理构建产物"
        case .openDevEco: return "🛠️ 用 DevEco-Studio 打开"
        }
    }
}

struct FrontendRequest {
    let project: FrontendProject
    let action: FrontendAction
    let directory: URL

    var url: URL? {
        var components = URLComponents()
        components.scheme = "jobsfrontendtools"
        components.host = project.rawValue
        components.path = "/" + action.rawValue
        components.queryItems = [URLQueryItem(name: "project", value: directory.path)]
        return components.url
    }

    init(project: FrontendProject, action: FrontendAction, directory: URL) {
        self.project = project
        self.action = action
        self.directory = directory
    }

    init?(url: URL) {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.scheme == "jobsfrontendtools", components.user == nil, components.password == nil,
              components.port == nil, components.fragment == nil,
              let type = components.host, let project = FrontendProject(rawValue: type),
              let action = FrontendAction(rawValue: String(components.path.dropFirst())),
              FrontendAction.available(for: project).contains(action),
              let items = components.queryItems, items.count == 1, let item = items.first, item.name == "project",
              let path = item.value, path.hasPrefix("/"), !path.contains("\0") else {
            return nil
        }
        self.init(project: project, action: action, directory: URL(fileURLWithPath: path).standardizedFileURL)
    }

    /// Xcode 原样复制 Support，旧版安装包则直接存放工作脚本。
    static func worker(in support: URL) -> URL? {
        let name = "【MacOS】JobsFrontendTools.sh"
        let candidates = [support.appendingPathComponent(name).appendingPathComponent(name),
                          support.appendingPathComponent("JobsFrontendTools.sh")]
        return candidates.first { url in
            guard let file = try? url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey]) else {
                return false
            }
            return file.isRegularFile == true && file.isSymbolicLink != true
        }
    }

    func setupArguments(tools: URL) -> [String] {
        return ["--project", directory.path, "--tools", tools.path, "--rn"]
    }

    func terminalCommand(script: URL) -> String {
        // 路径和菜单标题仅作为数据传递，末尾哨兵保留路径中的换行字节。
        let arguments = [
            Data(script.path.utf8).base64EncodedString(), project.rawValue, action.rawValue,
            Data(directory.path.utf8).base64EncodedString(), Data(action.title.utf8).base64EncodedString()
        ].map { "'" + $0 + "'" }.joined(separator: " ")
        let launcher = #"/bin/zsh -l -c 'decode() { printf %s "$1" | /usr/bin/base64 -D && printf .; }; tool=$(decode "$1") && root=$(decode "$4") && title=$(decode "$5") && JOBS_CONTEXT_MENU_TITLE="${title%.}" exec /bin/zsh "${tool%.}" "$2" "$3" "${root%.}"' -- "#
        return launcher + arguments
    }

    var isAllowed: Bool {
        return FrontendProject.detect(at: directory) == project &&
            FrontendConfiguration.enabledActions(for: project).contains(action)
    }
}

enum FrontendConfiguration {
    static func enabledActions(for project: FrontendProject, at configurationURL: URL? = defaultConfigurationURL) -> [FrontendAction] {
        guard let configurationURL else {
            return []
        }
        let limit = 8_192
        var info = stat()
        let lookup = configurationURL.path.withCString { lstat($0, &info) }
        guard lookup == 0, (info.st_mode & mode_t(S_IFMT)) == mode_t(S_IFREG), info.st_size <= limit,
              let text = try? String(contentsOf: configurationURL, encoding: .utf8), text.utf8.count <= limit,
              let ids = expandedIdentifiers(from: text) else {
            return []
        }
        return FrontendAction.available(for: project).filter { action in
            let feature = action == .setup ? FrontendAction.configure : action
            return ids.contains(feature.identifier(for: project))
        }
    }

    private static let projectIDs = Dictionary(uniqueKeysWithValues: FrontendProject.allCases.map { project in
        (project.featureID, FrontendAction.installable(for: project).map { $0.identifier(for: project) })
    })
    private static let allowedIDs = Set(projectIDs.values.flatMap { $0 })

    private static func expandedIdentifiers(from text: String) -> Set<String>? {
        let selection = text.trimmingCharacters(in: .newlines)
        guard !selection.isEmpty else {
            return []
        }
        var enabled = Set<String>()
        for token in selection.components(separatedBy: ",") {
            for identifier in projectIDs[token] ?? [token] {
                guard allowedIDs.contains(identifier), enabled.insert(identifier).inserted else {
                    return nil
                }
            }
        }
        return enabled
    }

    private static var defaultConfigurationURL: URL? {
        // Finder Sync 的沙盒 Home 会重定向。管理器始终写实际账户的 Home。
        var size = max(16_384, Int(sysconf(_SC_GETPW_R_SIZE_MAX)))
        while size <= 1_048_576 {
            var account = passwd()
            var result: UnsafeMutablePointer<passwd>?
            var buffer = [CChar](repeating: 0, count: size)
            let lookup = buffer.withUnsafeMutableBufferPointer { storage -> (Int32, String?) in
                let code = getpwuid_r(getuid(), &account, storage.baseAddress, storage.count, &result)
                return (code, result?.pointee.pw_dir.map { String(cString: $0) })
            }
            if lookup.0 == 0, let home = lookup.1, home.hasPrefix("/") {
                return URL(fileURLWithPath: home, isDirectory: true)
                    .appendingPathComponent("Library/Application Support/JobsFinderExtensions/frontend-tools-features.conf")
            }
            guard lookup.0 == ERANGE else {
                return nil
            }
            size *= 2
        }
        return nil
    }
}
