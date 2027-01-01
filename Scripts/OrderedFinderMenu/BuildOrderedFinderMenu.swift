//
//  BuildOrderedFinderMenu.swift
//  JobsOrderedFinderMenu
//
//  Created by Jobs on 2026年11月19日，星期四.
//

import Darwin
import Foundation

private struct BuildError: LocalizedError {
    let message: String

    var errorDescription: String? {
        return message
    }
}

private struct Provider {
    let application: String
    let extensionName: String

    init(_ application: String, extensionName: String? = nil) {
        self.application = application
        self.extensionName = extensionName ?? application + "FinderSync"
    }

    var module: String {
        return "OrderedMenu_" + application
    }
}

private let providers = [
    Provider("JobsFileCreator"),
    Provider("JobsDesktopTools"),
    Provider("JobsEnvironmentUpdater"),
    Provider("JobsSendTo"),
    Provider("JobsFileVisibility"),
    Provider("JobsFileHasher"),
    Provider("JobsMermaidExporter"),
    Provider("JobsReadmeOpener"),
    Provider("JobsProjectWebsite"),
    Provider("JobsPathCopier", extensionName: "JobsPathCopyFinderSync"),
    Provider("JobsRunAuthorizer"),
    Provider("JobsRunAuthorizationRevoker"),
    Provider("JobsCommandShortcutCreator"),
    Provider("JobsProjectTools"),
    Provider("JobsGitInitializer"),
    Provider("JobsGitHubCreator"),
    Provider("JobsGitHubSync"),
    Provider("JobsGitFilter"),
    Provider("JobsIOSTools"),
    Provider("JobsIPAResigner"),
    Provider("JobsFlutterTools"),
    Provider("JobsFrontendTools"),
    Provider("JobsLanguageTools"),
    Provider("JobsTerminalOpener", extensionName: "JobsTerminalFinderSync"),
    Provider("JobsDiskSpaceInfo"),
    Provider("JobsPermanentDeleter")
]

private let executableName = "JobsOrderedFinderMenuFinderSync"

private struct XcodeProject {
    typealias Object = [String: Any]

    let directory: URL
    let project: Object
    let objects: [String: Object]

    init(workspace: URL, provider: Provider) throws {
        // 中文目录不参与模块命名，按工程文件定位每个独立功能包。
        let candidates = try FileManager.default.contentsOfDirectory(at: workspace,
                                                                    includingPropertiesForKeys: [.isSymbolicLinkKey],
                                                                    options: [.skipsHiddenFiles])
        let projectName = provider.application + ".xcodeproj"
        let sources = try candidates.filter { folder in
            guard folder.lastPathComponent.hasPrefix("【MacOS】"),
                  try folder.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink != true else {
                return false
            }
            return FileManager.default.fileExists(atPath: folder.appendingPathComponent(projectName).path)
        }
        guard sources.count == 1, let source = sources.first else {
            throw BuildError(message: "应在 \(workspace.path) 的功能目录中找到唯一的 \(projectName)，实际找到 \(sources.count) 个")
        }
        directory = source
        let file = directory.appendingPathComponent(provider.application + ".xcodeproj", isDirectory: true)
            .appendingPathComponent("project.pbxproj", isDirectory: false)
        let data: Data
        do {
            data = try Data(contentsOf: file)
        } catch {
            throw BuildError(message: "无法读取 \(provider.application) 的 Xcode 工程 \(file.path)（\(error.localizedDescription)）")
        }
        guard let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as? Object,
              let references = plist["objects"] as? [String: Object],
              let root = plist["rootObject"] as? String,
              let project = references[root] else {
            throw BuildError(message: "无法读取 Xcode 工程 \(file.path)")
        }
        objects = references
        self.project = project
    }

    func sourceFiles(for provider: Provider, workspace: URL) throws -> [String] {
        guard let targetReferences = project["targets"] as? [String],
              let target = targetReferences.compactMap({ objects[$0] }).first(where: {
                  $0["name"] as? String == provider.extensionName &&
                      $0["productType"] as? String == "com.apple.product-type.app-extension"
              }),
              let phaseReferences = target["buildPhases"] as? [String],
              let sources = phaseReferences.compactMap({ objects[$0] }).first(where: {
                  $0["isa"] as? String == "PBXSourcesBuildPhase"
              }),
              let buildFiles = sources["files"] as? [String],
              !buildFiles.isEmpty, let mainGroup = project["mainGroup"] as? String else {
            throw BuildError(message: "找不到 \(provider.extensionName) 的 FinderSync 编译源文件")
        }
        var groupPaths: [String: URL] = [:]
        indexGroup(mainGroup, parent: directory, paths: &groupPaths)

        return try buildFiles.map { buildFile in
            guard let entry = objects[buildFile], entry["settings"] == nil,
                  let reference = entry["fileRef"] as? String,
                  let file = objects[reference], let path = file["path"] as? String,
                  let url = sourceURL(file: file, path: path, group: groupPaths[reference]),
                  url.pathExtension == "swift",
                  url.path.hasPrefix(workspace.path + "/"),
                  FileManager.default.isReadableFile(atPath: url.path) else {
                throw BuildError(message: "\(provider.extensionName) 含不可读取或不受支持的编译源文件 \(buildFile)")
            }
            return url.path
        }
    }

    private func indexGroup(_ reference: String, parent: URL, paths: inout [String: URL]) {
        guard let group = objects[reference], let children = group["children"] as? [String],
              let groupPath = sourceURL(file: group, path: group["path"] as? String ?? "", group: parent) else {
            return
        }
        for child in children {
            paths[child] = groupPath
            if objects[child]?["isa"] as? String == "PBXGroup" {
                indexGroup(child, parent: groupPath, paths: &paths)
            }
        }
    }

    private func sourceURL(file: Object, path: String, group: URL?) -> URL? {
        switch file["sourceTree"] as? String {
        case "SOURCE_ROOT":
            return directory.appendingPathComponent(path).standardizedFileURL
        case "<group>":
            return group?.appendingPathComponent(path).standardizedFileURL
        default:
            return nil
        }
    }
}

private func runXcodeTool(_ arguments: [String]) throws {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
    process.arguments = arguments
    try process.run()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else {
        throw BuildError(message: "Xcode \(arguments[0]) 执行失败，退出码 \(process.terminationStatus)")
    }
}

private func writeBuildSources(at directory: URL) throws -> (URL, URL) {
    let bridge = directory.appendingPathComponent("OrderedFinderProvider.swift")
    try """
        import FinderSync
        import Foundation

        private var providerBundle: Bundle?
        private let providerTargets = TaskLocal<(target: URL?, selection: [URL]?)?>(wrappedValue: nil)

        var orderedFinderProviderBundle: Bundle {
            return providerBundle ?? .main
        }

        func orderedFinderTarget() -> URL? {
            return providerTargets.get()?.target
        }

        func orderedFinderSelection() -> [URL]? {
            return providerTargets.get()?.selection
        }

        public enum OrderedFinderProvider {
            public static func make(bundle: Bundle) -> FIFinderSync {
                providerBundle = bundle
                return FinderSync()
            }

            public static func withTargets(_ target: URL?, _ selection: [URL]?, _ body: () -> Void) {
                providerTargets.withValue((target, selection), operation: body)
            }
        }
        """.write(to: bridge, atomically: true, encoding: .utf8)

    let registry = directory.appendingPathComponent("OrderedFinderProviders.swift")
    let imports = providers.map { "import \($0.module)" }.joined(separator: "\n")
    let entries = providers.map { provider in
        return """
                Provider(application: "\(provider.application)", extensionName: "\(provider.extensionName)",
                         make: \(provider.module).OrderedFinderProvider.make,
                         withTargets: \(provider.module).OrderedFinderProvider.withTargets)
            """
    }.joined(separator: ",\n")
    try """
        \(imports)

        extension OrderedFinderMenu {
            static let providers: [Provider] = [
        \(entries)
            ]
        }
        """.write(to: registry, atomically: true, encoding: .utf8)
    return (bridge, registry)
}

private func compileArchitecture(_ architecture: String, directory: URL, main: URL, bridge: URL, registry: URL,
                                 inputs: [[String]]) throws -> URL {
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
    let common = [
        "swiftc", "-target", architecture + "-apple-macosx12.0", "-application-extension",
        "-swift-version", "5", "-O", "-whole-module-optimization", "-parse-as-library"
    ]
    var libraries: [String] = []
    for (provider, sources) in zip(providers, inputs) {
        let file = directory.appendingPathComponent("lib" + provider.module + ".a").path
        let module = directory.appendingPathComponent(provider.module + ".swiftmodule").path
        print("构建 \(architecture) \(provider.extensionName)")
        try runXcodeTool(common + [
            "-D", "JOBS_ORDERED_FINDER_MENU", "-emit-library", "-static", "-emit-module",
            "-module-name", provider.module, "-emit-module-path", module, "-o", file
        ] + sources + [bridge.path])
        libraries.append(file)
    }

    let executable = directory.appendingPathComponent(executableName)
    try runXcodeTool(common + [
        "-emit-executable", "-module-name", executableName, "-I", directory.path,
        "-Xlinker", "-e", "-Xlinker", "_NSExtensionMain", "-o", executable.path,
        main.path, registry.path
    ] + libraries)
    return executable
}

private func main(_ arguments: [String]) throws {
    guard arguments.count == 6, arguments[0] == "--workspace", arguments[2] == "--build-dir",
          arguments[4] == "--sources" else {
        throw BuildError(message: "用法 /usr/bin/xcrun swift BuildOrderedFinderMenu.swift --workspace <MacOS@Extension> --build-dir <构建目录> --sources <菜单源码目录>")
    }
    let workspace = URL(fileURLWithPath: arguments[1], isDirectory: true).resolvingSymlinksInPath()
    let buildDirectory = URL(fileURLWithPath: arguments[3], isDirectory: true)
    let main = URL(fileURLWithPath: arguments[5], isDirectory: true).appendingPathComponent("OrderedFinderMenu.swift")
    guard FileManager.default.isReadableFile(atPath: main.path) else {
        throw BuildError(message: "找不到 Finder 主菜单源码 \(main.path)")
    }
    let inputs = try providers.map { provider in
        return try XcodeProject(workspace: workspace, provider: provider).sourceFiles(for: provider, workspace: workspace)
    }

    let directory = buildDirectory.appendingPathComponent(".ordered-finder-menu-" + UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer {
        try? FileManager.default.removeItem(at: directory)
    }
    let (bridge, registry) = try writeBuildSources(at: directory)
    let slices = try ["arm64", "x86_64"].map { architecture in
        return try compileArchitecture(
            architecture, directory: directory.appendingPathComponent(architecture),
            main: main, bridge: bridge, registry: registry, inputs: inputs
        )
    }
    let binary = directory.appendingPathComponent(executableName)
    try runXcodeTool(["lipo", "-create", "-output", binary.path] + slices.map(\.path))
    let destination = buildDirectory.appendingPathComponent(executableName)
    guard rename(binary.path, destination.path) == 0 else {
        throw BuildError(message: "无法写入构建成品 \(destination.path)（\(String(cString: strerror(errno)))）")
    }
    print(destination.path)
}

do {
    try main(Array(CommandLine.arguments.dropFirst()))
} catch {
    FileHandle.standardError.write(Data(("Finder 菜单构建失败 \(error.localizedDescription)\n").utf8))
    exit(EXIT_FAILURE)
}
