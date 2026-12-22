//
//  LanguageProject.swift
//  JobsLanguageTools
//
//  Created by Jobs on 2026年12月21日，星期一.
//

import Darwin
import Foundation

struct LanguageProject {
    typealias Action = (id: String, title: String)
    let name: String
    let title: String
    let actions: [Action]

    static let all: [LanguageProject] = [
        LanguageProject(name: "rust",
                        title: "🦀 Rust 开发辅助工具",
                        actions: [
            ("doctor", "🩺 工具链体检"),
            ("fetch", "📥 拉取依赖"),
            ("check", "🔍 检查代码"),
            ("build", "📦 调试构建"),
            ("release", "🚀 发布构建"),
            ("run", "▶️ 运行项目"),
            ("test", "🧪 运行测试"),
            ("fmt", "📐 检查格式"),
            ("clippy", "🔎 代码检查"),
            ("doc", "📚 生成文档"),
            ("clean", "🧹 清理构建产物")
        ]),
        LanguageProject(name: "java",
                        title: "☕ Java 开发辅助工具",
                        actions: [
            ("doctor", "🩺 工具链体检"),
            ("deps", "📥 解析依赖"),
            ("build", "📦 构建项目"),
            ("run", "▶️ 运行项目"),
            ("test", "🧪 运行测试"),
            ("clean", "🧹 清理构建产物")
        ]),
        LanguageProject(name: "go",
                        title: "🐹 Go 开发辅助工具",
                        actions: [
            ("doctor", "🩺 工具链体检"),
            ("deps", "📥 下载依赖"),
            ("build", "📦 构建项目"),
            ("run", "▶️ 运行项目"),
            ("test", "🧪 运行测试"),
            ("vet", "🔍 检查代码"),
            ("fmt", "📐 检查格式"),
            ("tidy", "🧩 整理依赖")
        ]),
        LanguageProject(name: "cpp",
                        title: "🔷 C++ 开发辅助工具",
                        actions: [
            ("doctor", "🩺 工具链体检"),
            ("configure", "⚙️ 配置构建"),
            ("build", "📦 调试构建"),
            ("release", "🚀 发布构建"),
            ("run", "▶️ 运行项目"),
            ("test", "🧪 运行测试"),
            ("clean", "🧹 清理构建产物")
        ]),
        LanguageProject(name: "c",
                        title: "🔹 C 开发辅助工具",
                        actions: [
            ("doctor", "🩺 工具链体检"),
            ("configure", "⚙️ 配置构建"),
            ("build", "📦 调试构建"),
            ("release", "🚀 发布构建"),
            ("run", "▶️ 运行项目"),
            ("test", "🧪 运行测试"),
            ("clean", "🧹 清理构建产物")
        ]),
        LanguageProject(name: "ruby",
                        title: "💎 Ruby 开发辅助工具",
                        actions: [
            ("doctor", "🩺 工具链体检"),
            ("deps", "📥 安装依赖"),
            ("check", "🔍 检查依赖"),
            ("run", "▶️ 运行项目"),
            ("test", "🧪 运行测试"),
            ("tasks", "📋 列出任务")
        ]),
        LanguageProject(name: "python",
                        title: "🐍 Python 开发辅助工具",
                        actions: [
            ("doctor", "🩺 工具链体检"),
            ("venv", "🐍 创建虚拟环境"),
            ("deps", "📥 安装依赖"),
            ("check", "🔍 检查依赖"),
            ("run", "▶️ 运行项目"),
            ("test", "🧪 运行测试"),
            ("build", "📦 构建分发包")
        ])
    ]

    // Finder 展示期间只查根目录标记和有限的文本，不启动构建工具或执行工程脚本。
    static func detect(at directory: URL) -> [LanguageProject] {
        guard directory.isFileURL,
              ["", "localhost"].contains(directory.host ?? ""),
              isDirectory(directory) else {
            return []
        }

        func containsFile(_ name: String) -> Bool {
            return isRegular(directory.appendingPathComponent(name))
        }
        var matches = Set<String>()
        if containsFile("Cargo.toml") {
            matches.insert("rust")
        }
        if containsFile("pom.xml") || isJavaGradleProject(directory) {
            matches.insert("java")
        }
        if containsFile("go.mod") {
            matches.insert("go")
        }
        if containsFile("CMakeLists.txt") {
            matches.formUnion(cmakeLanguages(in: directory))
        }
        if containsFile("Gemfile") || containsFile("Rakefile") {
            matches.insert("ruby")
        }
        if ["pyproject.toml", "setup.py", "requirements.txt", "Pipfile"].contains(where: containsFile) {
            matches.insert("python")
        }
        return all.filter { matches.contains($0.name) }
    }

    private static func isDirectory(_ url: URL) -> Bool {
        var metadata = stat()
        return lstat(url.path, &metadata) == 0 && metadata.st_mode & S_IFMT == S_IFDIR
    }

    private static func isRegular(_ url: URL) -> Bool {
        var metadata = stat()
        return lstat(url.path, &metadata) == 0 && metadata.st_mode & S_IFMT == S_IFREG
    }

    // 对配置文件与命名管道、符号链接之间的替换也使用同一文件描述符校验。
    static func readText(
        _ url: URL,
        limit: Int = 131_072
    ) -> String? {
        let descriptor = open(url.path, O_RDONLY | O_NONBLOCK | O_CLOEXEC | O_NOFOLLOW)
        guard descriptor >= 0 else {
            return nil
        }
        let handle = FileHandle(fileDescriptor: descriptor,
                                closeOnDealloc: true)
        defer {
            try? handle.close()
        }
        var metadata = stat()
        guard fstat(descriptor, &metadata) == 0,
              metadata.st_mode & S_IFMT == S_IFREG,
              let data = try? handle.read(upToCount: limit) else {
            return nil
        }
        return String(decoding: data, as: UTF8.self)
    }

    private static func isJavaGradleProject(_ directory: URL) -> Bool {
        var scripts = [String]()
        for name in ["build.gradle", "build.gradle.kts"] {
            let file = directory.appendingPathComponent(name)
            if isRegular(file) {
                scripts.append(readText(file) ?? "")
            }
        }
        guard !scripts.isEmpty else {
            return false
        }
        // 保留引号中的 URL，避免把同一行的真实插件声明截掉。
        let quoted = #""(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'"#
        let content = scripts.joined(separator: "\n")
            .replacingOccurrences(of: #"(?s)(\#(quoted))|/\*.*?(?:\*/|\z)|//[^\n]*"#,
                                  with: "$1 ",
                                  options: .regularExpression)
        guard content.range(of: #"\b(com\.android\.|libs\.plugins\.android\.)"#,
                            options: .regularExpression) == nil,
              !isRegular(directory.appendingPathComponent("src/main/AndroidManifest.xml")) else {
            return false
        }
        let plugin = #"(?m)(?:\bid\s*\(?\s*|\bapply\s+plugin\s*:\s*)["'](?:java(?:-library)?|application)["']|(?:^|[;{])\s*(?:java|\x60java-library\x60|application)\s*(?:$|[;}])"#
        let declarations = content.replacingOccurrences(of: #"(["'](?:java(?:-library)?|application)["'])|\#(quoted)"#,
                                                        with: "$1 ",
                                                        options: .regularExpression)
        return isDirectory(directory.appendingPathComponent("src/main/java")) ||
            declarations.range(of: plugin, options: .regularExpression) != nil
    }

    private static func cmakeLanguages(in directory: URL) -> Set<String> {
        let file = directory.appendingPathComponent("CMakeLists.txt")
        let quoted = #""(?:\\.|[^"\\])*""#
        let content = (readText(file) ?? "")
            .replacingOccurrences(of: #"(?s)(\#(quoted))|#\[(=*)\[.*?(?:\]\2\]|\z)|#[^\n]*"#,
                                  with: "$1 ",
                                  options: .regularExpression)
        // 保留源码引用，但语言声明忽略项目名、说明和版本等元数据。
        let declarations = content.replacingOccurrences(of: quoted,
                                                        with: "_",
                                                        options: .regularExpression)
            .replacingOccurrences(of: #"(?i)\b(?:DESCRIPTION|HOMEPAGE_URL|VERSION)\s+[^\s)]+"#,
                                  with: "_",
                                  options: .regularExpression)
        var languages = Set<String>()
        // project(C) 中的 C 可能是项目名，只在语言参数位置匹配。
        for (token, suffix, language) in [("C", "c", "c"), ("CXX", "cpp|cc|cxx", "cpp")] {
            let parameter = #"(?i)\b(?:project\s*\(\s*[^\s)]+\s+|enable_language\s*\(\s*)(?:[^)]*?\s)?\#(token)(?=\s|\))"#
            let reference = #"(?i)\.(?:\#(suffix))(?=[\s";)]|$)"#
            if declarations.range(of: parameter, options: .regularExpression) != nil ||
                content.range(of: reference, options: .regularExpression) != nil {
                languages.insert(language)
            }
        }
        // 只读本层和 src 直接子文件。目录流避免大工程一次枚举全树。
        for folder in [directory, directory.appendingPathComponent("src")] where languages.count < 2 {
            guard isDirectory(folder), let stream = opendir(folder.path) else {
                continue
            }
            defer {
                closedir(stream)
            }
            while languages.count < 2, let entry = readdir(stream) {
                guard entry.pointee.d_type == DT_REG || entry.pointee.d_type == DT_UNKNOWN else {
                    continue
                }
                let name = withUnsafeBytes(of: &entry.pointee.d_name) { bytes in
                    String(decoding: bytes.prefix(Int(entry.pointee.d_namlen)), as: UTF8.self)
                }
                let suffix = (name as NSString).pathExtension.lowercased()
                if ["c", "cpp", "cc", "cxx"].contains(suffix), isRegular(folder.appendingPathComponent(name)) {
                    languages.insert(suffix == "c" ? "c" : "cpp")
                }
            }
        }
        return languages
    }
}

struct LanguageRequest {
    let project: LanguageProject
    let action: LanguageProject.Action
    let directory: URL

    var identifier: String {
        return "language-\(project.name)-\(action.id)"
    }

    var url: URL? {
        var components = URLComponents()
        components.scheme = "jobslanguagetools"
        components.host = project.name
        components.path = "/" + action.id
        components.queryItems = [URLQueryItem(name: "project", value: directory.path)]
        return components.url
    }

    init(
        project: LanguageProject,
        action: LanguageProject.Action,
        directory: URL
    ) {
        self.project = project
        self.action = action
        self.directory = directory
    }

    init?(url: URL) {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.scheme == "jobslanguagetools",
              components.user == nil, components.password == nil,
              components.port == nil, components.fragment == nil,
              let project = LanguageProject.all.first(where: { $0.name == components.host }),
              let action = project.actions.first(where: { "/" + $0.id == components.path }),
              let items = components.queryItems, items.count == 1,
              let item = items.first, item.name == "project",
              let path = item.value, path.hasPrefix("/"), !path.contains("\0") else {
            return nil
        }
        self.init(project: project,
                  action: action,
                  directory: URL(fileURLWithPath: path).standardizedFileURL)
    }

    func terminalCommand(script: URL) -> String {
        // 菜单标题和路径只按数据传输，解码后去除哨兵，保留路径末尾的换行。
        let arguments = [
            Data(script.path.utf8).base64EncodedString(),
            project.name + "-" + action.id,
            Data(directory.path.utf8).base64EncodedString(),
            Data(action.title.utf8).base64EncodedString()
        ].map { "'" + $0 + "'" }.joined(separator: " ")
        let launcher = #"/bin/zsh -l -c 'decode() { printf %s "$1" | /usr/bin/base64 -D && printf .; }; tool=$(decode "$1") && root=$(decode "$3") && title=$(decode "$4") && JOBS_CONTEXT_MENU_TITLE="${title%.}" exec /bin/zsh "${tool%.}" "$2" "${root%.}"' -- "#
        return launcher + arguments
    }

    var isAllowed: Bool {
        return LanguageConfiguration.enabled().contains(identifier) &&
            LanguageProject.detect(at: directory).contains { $0.name == project.name }
    }
}

enum LanguageConfiguration {
    private static let allowedIDs = Set(LanguageProject.all.flatMap { project in
        project.actions.map { "language-\(project.name)-\($0.id)" }
    })

    static func enabled(at url: URL? = defaultConfigurationURL) -> Set<String> {
        guard let url, let text = LanguageProject.readText(url, limit: 8193), text.utf8.count <= 8192 else {
            return []
        }
        let ids = text.trimmingCharacters(in: .newlines).components(separatedBy: ",")
        let selected = Set(ids)
        guard selected.count == ids.count, selected.isSubset(of: allowedIDs) else {
            return []
        }
        return selected
    }

    static func ranks(at url: URL? = defaultOrderURL) -> [String: Int] {
        guard let url, let text = LanguageProject.readText(url, limit: 65_537),
              text.utf8.count <= 65_536 else {
            return [:]
        }
        var ranks = [String: Int]()
        for line in text.split(whereSeparator: { $0.isNewline }) {
            let id = String(line)
            if allowedIDs.contains(id), ranks[id] == nil {
                ranks[id] = ranks.count
            }
        }
        return ranks
    }

    private static var defaultOrderURL: URL? {
        return defaultConfigurationURL?.deletingLastPathComponent()
            .appendingPathComponent("feature-order.conf")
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
                    .appendingPathComponent("Library/Application Support/JobsFinderExtensions/language-tools-features.conf")
            }
            guard lookup.0 == ERANGE else {
                return nil
            }
            size *= 2
        }
        return nil
    }
}
