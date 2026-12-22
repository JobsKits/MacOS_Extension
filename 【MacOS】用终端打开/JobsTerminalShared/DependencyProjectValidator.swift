//
//  DependencyProjectValidator.swift
//  JobsTerminalShared
//
//  Created by Jobs on 2026年9月13日，星期日.
//

import Foundation

/// 新工程类型必须同时补充菜单识别、终端清理白名单及两端一致性测试。
enum BuildArtifactProjectKind: String {
    case flutter = "Flutter"
    case harmony = "OpenHarmony"
    case android = "Android"
    case ios = "iOS/Xcode"

    var menuTitle: String { "清理\(rawValue)构建产物" }

    var supportsAndroidOpenHarmonyCleanup: Bool {
        self == .flutter || self == .android || self == .harmony
    }
}

struct DependencyProjectValidator {
    private let fileManager = FileManager.default

    /// 菜单与宿主只检查元数据；文件正文留在可交互终端中读取。
    func isFileContentTarget(at fileURL: URL) -> Bool {
        guard fileURL.isFileURL,
              fileURL.host == nil || fileURL.host == "" || fileURL.host == "localhost",
              let values = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .isAliasFileKey]),
              values.isRegularFile == true,
              values.isSymbolicLink != true,
              values.isAliasFile != true,
              fileManager.isReadableFile(atPath: fileURL.path) else {
            return false
        }
        return true
    }

    func isCocoaPodsProject(at directoryURL: URL) -> Bool {
        guard isOrdinaryDirectory(directoryURL),
              isRegularFile(directoryURL.appendingPathComponent("Podfile")),
              let childURLs = try? fileManager.contentsOfDirectory(
                at: directoryURL,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: []
              ) else {
            return false
        }

        return childURLs.contains { childURL in
            guard childURL.pathExtension.lowercased() == "xcodeproj",
                  let values = try? childURL.resourceValues(forKeys: [.isDirectoryKey]),
                  values.isDirectory == true else {
                return false
            }
            return true
        }
    }

    func isFlutterProject(at directoryURL: URL) -> Bool {
        guard isOrdinaryDirectory(directoryURL),
              isOrdinaryDirectory(directoryURL.appendingPathComponent("lib", isDirectory: true)) else { return false }

        return isFlutterToolsProject(at: directoryURL)
    }

    /// 两平台与完整 Flutter 清理共用清单边界，不要求已创建 lib。
    func isFlutterToolsProject(at directoryURL: URL) -> Bool {
        guard directoryURL.isFileURL,
              let directory = try? directoryURL.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey, .isSymbolicLinkKey, .isAliasFileKey]),
              directory.isDirectory == true,
              directory.isPackage != true,
              directory.isSymbolicLink != true,
              directory.isAliasFile != true else {
            return false
        }
        let manifestURL = directoryURL.appendingPathComponent("pubspec.yaml")
        guard let manifest = try? manifestURL.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]),
              manifest.isRegularFile == true,
              manifest.isSymbolicLink != true,
              (manifest.fileSize ?? 0) <= 1_048_576,
              let data = try? Data(contentsOf: manifestURL),
              let text = String(data: data, encoding: .utf8) else {
            return false
        }
        return TerminalFlutterManifestParser().declaresFlutterSDK(in: text)
    }

    func isCodeGraphTargetFolder(at directoryURL: URL) -> Bool {
        isOrdinaryDirectory(directoryURL)
    }

    func isBuildArtifactTargetFolder(at directoryURL: URL) -> Bool {
        buildArtifactProjectKind(at: directoryURL) != nil
    }

    func isAndroidOpenHarmonyBuildArtifactTargetFolder(at directoryURL: URL) -> Bool {
        buildArtifactProjectKind(at: directoryURL)?.supportsAndroidOpenHarmonyCleanup == true
    }

    /// 只识别所选目录；Flutter 根目录优先，平台子目录单独选中时按平台识别。
    /// 与 CleanBuildArtifacts.zsh 保持一致，不执行工程脚本或构建工具。
    func buildArtifactProjectKind(at directoryURL: URL) -> BuildArtifactProjectKind? {
        guard directoryURL.isFileURL, isOrdinaryDirectory(directoryURL),
              buildArtifactDirectory(directoryURL) else { return nil }
        let root = directoryURL.resolvingSymlinksInPath().standardizedFileURL
        guard root.path != "/", root != fileManager.homeDirectoryForCurrentUser.resolvingSymlinksInPath() else { return nil }
        if isFlutterToolsProject(at: root) {
            return .flutter
        }
        if buildArtifactHarmonyProject(root) { return .harmony }
        if buildArtifactAndroidProject(root) { return .android }
        for project in buildArtifactChildren(root) where project.pathExtension == "xcodeproj" {
            if buildArtifactText(project.appendingPathComponent("project.pbxproj"), matches:
                #"(SDKROOT[ \t]*=[ \t]*"?iphone(os|simulator)|IPHONEOS_DEPLOYMENT_TARGET[ \t]*=|SUPPORTED_PLATFORMS[ \t]*=.*iphone)"#) {
                return .ios
            }
        }
        return nil
    }

    func isGitEmptyCommitPushTargetFolder(at directoryURL: URL) -> Bool {
        isOrdinaryDirectory(directoryURL)
    }
}

/// 与 FlutterProjectValidator 使用同一清单解析，避免 Flutter 根目录回退为原生清理。
private struct TerminalFlutterManifestParser {
    func declaresFlutterSDK(in text: String) -> Bool {
        guard !text.utf8.contains(0) else {
            return false
        }
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        var entries: [(indent: Int, key: String, value: String)] = []
        for rawLine in lines {
            let line = rawLine.hasPrefix("\u{FEFF}") ? String(rawLine.dropFirst()) : rawLine
            let indent = line.prefix(while: { $0 == " " }).count
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || trimmed.hasPrefix("#") {
                continue
            }
            if trimmed == "---" || trimmed == "..." || line.prefix(while: { $0.isWhitespace }).contains("\t") {
                return false
            }
            guard let pair = mappingPair(String(line.dropFirst(indent))) else {
                entries.append((indent, "", ""))
                continue
            }
            entries.append((indent, pair.key, pair.value))
        }
        let roots = entries.indices.filter { entries[$0].indent == 0 && entries[$0].key == "dependencies" }
        guard roots.count == 1, let root = roots.first else {
            return false
        }
        let rootEntry = entries[root]
        if !rootEntry.value.isEmpty {
            guard let dependencies = flowMapping(rootEntry.value),
                  let flutter = dependencies["flutter"],
                  let flutterMap = flowMapping(flutter),
                  let sdk = flutterMap["sdk"] else {
                return false
            }
            return scalar(sdk) == "flutter"
        }
        let end = entries.indices.first { $0 > root && entries[$0].indent == 0 } ?? entries.endIndex
        let children = Array(entries[(root + 1)..<end])
        guard let dependencyIndent = children.map(\.indent).min(), dependencyIndent > 0 else {
            return false
        }
        let flutterPositions = children.indices.filter { children[$0].indent == dependencyIndent && children[$0].key == "flutter" }
        guard flutterPositions.count == 1, let flutterIndex = flutterPositions.first else {
            return false
        }
        let flutterEntry = children[flutterIndex]
        if !flutterEntry.value.isEmpty {
            guard let map = flowMapping(flutterEntry.value), let sdk = map["sdk"] else {
                return false
            }
            return scalar(sdk) == "flutter"
        }
        let flutterEnd = children.indices.first { $0 > flutterIndex && children[$0].indent <= dependencyIndent } ?? children.endIndex
        let fields = Array(children[(flutterIndex + 1)..<flutterEnd])
        guard let sdkIndent = fields.map(\.indent).min(), sdkIndent > dependencyIndent else {
            return false
        }
        let sdkFields = fields.filter { $0.indent == sdkIndent && $0.key == "sdk" }
        return sdkFields.count == 1 && scalar(sdkFields[0].value) == "flutter"
    }

    private func mappingPair(_ source: String) -> (key: String, value: String)? {
        guard let clean = uncomment(source), let colon = delimiter(in: clean, character: ":") else {
            return nil
        }
        let keyText = String(clean[..<colon]).trimmingCharacters(in: .whitespaces)
        guard let key = scalar(keyText), !key.isEmpty else {
            return nil
        }
        let value = String(clean[clean.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
        return (key, value)
    }

    private func flowMapping(_ source: String) -> [String: String]? {
        let source = source.trimmingCharacters(in: .whitespaces)
        guard source.first == "{", source.last == "}" else {
            return nil
        }
        var remaining = String(source.dropFirst().dropLast()).trimmingCharacters(in: .whitespaces)
        var result: [String: String] = [:]
        while !remaining.isEmpty {
            let comma = delimiter(in: remaining, character: ",")
            let part = comma.map { String(remaining[..<$0]) } ?? remaining
            guard let pair = mappingPair(part), result[pair.key] == nil, !pair.value.isEmpty else {
                return nil
            }
            result[pair.key] = pair.value
            guard let comma else {
                break
            }
            remaining = String(remaining[remaining.index(after: comma)...]).trimmingCharacters(in: .whitespaces)
        }
        return result
    }

    private func scalar(_ source: String) -> String? {
        let source = source.trimmingCharacters(in: .whitespaces)
        guard !source.isEmpty else {
            return nil
        }
        if source.first == "\"" {
            guard let data = source.data(using: .utf8),
                  let value = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) as? String else {
                return nil
            }
            return value
        }
        if source.first == "'" {
            guard source.count >= 2, source.last == "'" else {
                return nil
            }
            let body = String(source.dropFirst().dropLast())
            guard !body.replacingOccurrences(of: "''", with: "").contains("'") else {
                return nil
            }
            return body.replacingOccurrences(of: "''", with: "'")
        }
        guard source.rangeOfCharacter(from: CharacterSet(charactersIn: "{}[],:#&*!|>\"'")) == nil else {
            return nil
        }
        return source
    }

    private func uncomment(_ source: String) -> String? {
        guard let hash = delimiter(in: source, character: "#", comments: true) else {
            return source
        }
        return String(source[..<hash]).trimmingCharacters(in: .whitespaces)
    }

    private func delimiter(in source: String, character: Character, comments: Bool = false) -> String.Index? {
        var quote: Character?
        var depth = 0
        var escaped = false
        var index = source.startIndex
        while index < source.endIndex {
            let current = source[index]
            if let activeQuote = quote {
                if activeQuote == "\"" && current == "\\" && !escaped {
                    escaped = true
                    index = source.index(after: index)
                    continue
                }
                if current == activeQuote && !escaped {
                    let next = source.index(after: index)
                    if activeQuote == "'" && next < source.endIndex && source[next] == "'" {
                        index = source.index(after: next)
                        continue
                    }
                    quote = nil
                }
                escaped = false
            } else if current == "\"" || current == "'" {
                quote = current
            } else if current == character && depth == 0 {
                if !comments || index == source.startIndex || source[source.index(before: index)].isWhitespace {
                    return index
                }
            } else if current == "{" || current == "[" {
                depth += 1
            } else if current == "}" || current == "]" {
                depth -= 1
            }
            index = source.index(after: index)
        }
        return nil
    }
}

private extension DependencyProjectValidator {
    func buildArtifactDirectory(_ url: URL) -> Bool {
        guard let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]) else { return false }
        return values.isDirectory == true && values.isSymbolicLink != true
    }

    func buildArtifactFile(_ url: URL) -> Bool {
        guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey]) else { return false }
        return values.isRegularFile == true && values.isSymbolicLink != true
    }

    func buildArtifactText(
        _ url: URL,
        matches pattern: String
    ) -> Bool {
        guard buildArtifactFile(url),
              let text = try? String(contentsOf: url, encoding: .utf8) else {
            return false
        }
        return text.range(of: pattern, options: .regularExpression) != nil
    }

    // 与清理脚本一致，跳过注释和普通字符串，只有插件声明可以作为删除依据。
    static let androidPlugin = try? NSRegularExpression(pattern: #"((?:\bid\s*\(?\s*|\bapply\s*\(?\s*plugin\s*[:=]\s*)["']com\.android\.(?:application|library|test|dynamic-feature|asset-pack)["'])|(?s:/\*.*?(?:\*/|\z))|//[^\n]*|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'"#)

    func declaresAndroidPlugin(_ url: URL) -> Bool {
        guard buildArtifactFile(url),
              let pattern = Self.androidPlugin,
              let text = try? String(contentsOf: url, encoding: .utf8) else {
            return false
        }
        let range = NSRange(text.startIndex..., in: text)
        return pattern.matches(in: text,
                               range: range).contains {
            $0.range(at: 1).location != NSNotFound
        }
    }

    func buildArtifactChildren(_ url: URL) -> [URL] {
        let children = (try? fileManager.contentsOfDirectory(at: url, includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey], options: [])) ?? []
        return children.filter { !$0.lastPathComponent.hasPrefix(".") && buildArtifactDirectory($0) }
    }

    func buildArtifactHasAnyFile(_ directory: URL, _ names: [String]) -> Bool {
        names.contains { buildArtifactFile(directory.appendingPathComponent($0)) }
    }

    func buildArtifactHarmonyProject(_ root: URL) -> Bool {
        buildArtifactHasAnyFile(root, ["hvigorfile.ts", "hvigorfile.js"]) &&
            buildArtifactFile(root.appendingPathComponent("build-profile.json5")) &&
            buildArtifactFile(root.appendingPathComponent("oh-package.json5")) &&
            (buildArtifactFile(root.appendingPathComponent("AppScope/app.json5")) ||
             buildArtifactFile(root.appendingPathComponent("src/main/module.json5")))
    }

    func buildArtifactAndroidProject(_ root: URL) -> Bool {
        let gradleFiles = ["build.gradle", "build.gradle.kts"]
        let settingsFiles = ["settings.gradle", "settings.gradle.kts"]
        guard buildArtifactHasAnyFile(root, gradleFiles + settingsFiles) else { return false }
        let excluded: Set<String> = ["build", "node_modules", "oh_modules", "Pods", "vendor", "third_party", "DerivedData"]
        var pending = [root]
        while let directory = pending.popLast() {
            if buildArtifactHasAnyFile(directory, gradleFiles) {
                if buildArtifactDirectory(directory.appendingPathComponent("src")),
                   buildArtifactDirectory(directory.appendingPathComponent("src/main")),
                   buildArtifactFile(directory.appendingPathComponent("src/main/AndroidManifest.xml")) {
                    return true
                }
                if gradleFiles.contains(where: { declaresAndroidPlugin(directory.appendingPathComponent($0)) }) {
                    return true
                }
            }
            pending += buildArtifactChildren(directory).filter { child in
                !excluded.contains(child.lastPathComponent) && !["xcodeproj", "xcworkspace"].contains(child.pathExtension) &&
                    !fileManager.fileExists(atPath: child.appendingPathComponent(".git").path) &&
                    !fileManager.fileExists(atPath: child.appendingPathComponent("pubspec.yaml").path) &&
                    !buildArtifactHasAnyFile(child, settingsFiles) && !buildArtifactHarmonyProject(child)
            }
        }
        return false
    }

    func isOrdinaryDirectory(_ url: URL) -> Bool {
        guard let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey]) else { return false };return values.isDirectory == true && values.isPackage != true
    }

    func isRegularFile(_ url: URL) -> Bool {
        guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey]) else { return false };return values.isRegularFile == true
    }
}

/// Finder、宿主和终端共用同一分卷命名边界；不读取正文或扫描相邻文件。
struct FileVolumeSelection {
    static func canSplit(_ urls: [URL]) -> Bool {
        urls.count == 1 && isOrdinaryFile(urls[0])
    }

    static func canMerge(_ urls: [URL]) -> Bool {
        guard urls.count >= 2 else {
            return false
        }
        var groupName: String?
        var directory: String?
        var groupTotal: Int?
        var indices = Set<Int>()
        for url in urls {
            guard isOrdinaryFile(url),
                  let match = url.lastPathComponent.range(of: "^(.+)@([0-9]{1,9})of([0-9]{1,9})$", options: .regularExpression) else {
                return false
            }
            let filename = String(url.lastPathComponent[match])
            guard let separator = filename.lastIndex(of: "@") else {
                return false
            }
            let name = String(filename[..<separator])
            let numbers = filename[filename.index(after: separator)...].components(separatedBy: "of")
            guard numbers.count == 2, let index = Int(numbers[0]), let total = Int(numbers[1]),
                  name != ".", name != "..", total == urls.count,
                  index >= 1, index <= total,
                  groupName == nil || groupName == name,
                  groupTotal == nil || groupTotal == total,
                  directory == nil || directory == url.deletingLastPathComponent().standardizedFileURL.path,
                  indices.insert(index).inserted,
                  let values = try? url.resourceValues(forKeys: [.fileSizeKey]),
                  let size = values.fileSize, size > 0 else {
                return false
            }
            groupName = name
            groupTotal = total
            directory = url.deletingLastPathComponent().standardizedFileURL.path
        }
        return indices.count == urls.count
    }

    private static func isOrdinaryFile(_ url: URL) -> Bool {
        guard url.path.hasPrefix("/"), !url.path.utf8.contains(0),
              !url.path.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) }) else {
            return false
        }
        return DependencyProjectValidator().isFileContentTarget(at: url)
    }
}
