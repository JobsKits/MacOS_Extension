//
//  GitInitializerTests.swift
//  MacOS@Extension
//
//  Created by Jobs on 2026年12月21日，星期一.
//

import AppKit
import FinderSync
import Foundation

/// 使用临时目录和替代脚本，测试菜单判定、宿主交接与终端参数，不触发安装或同步。
@main
struct GitInitializerTests {
    private static var checks = 0

    private static func expect(
        _ condition: Bool,
        _ description: String
    ) {
        precondition(condition,
                     description)
        checks += 1
    }

    private static func selection(_ folders: URL...) -> GitInitTarget? {
        return GitInitTarget(kind: .contextualMenuForItems,
                             selection: folders,
                             target: folders.first?.deletingLastPathComponent())
    }

    static func main() throws {
        let manager = FileManager.default
        let root = manager.temporaryDirectory.resolvingSymlinksInPath()
            .appendingPathComponent("Git-测试-" + UUID().uuidString,
                                    isDirectory: true)
        let folder = root.appendingPathComponent("中文 & ' \n $(echo danger) #?%",
                                                 isDirectory: true)
        try manager.createDirectory(at: folder,
                                    withIntermediateDirectories: true)
        defer {
            try? manager.removeItem(at: root)
        }
        let marker = folder.appendingPathComponent(".git")
        let alias = root.appendingPathComponent("替身")
        let file = root.appendingPathComponent("普通文件")
        let link = root.appendingPathComponent("符号链接")
        let package = root.appendingPathComponent("Test.app",
                                                  isDirectory: true)
        try manager.createDirectory(at: root.appendingPathComponent(".git"),
                                    withIntermediateDirectories: false)
        try manager.createDirectory(at: package,
                                    withIntermediateDirectories: false)
        try manager.createSymbolicLink(at: link,
                                       withDestinationURL: folder)
        try Data().write(to: file)
        expect(selection() == nil,
               "no selection")
        expect(selection(file) == nil,
               "file")
        expect(selection(URL(fileURLWithPath: "/")) == nil,
               "volume root")
        expect(selection(folder, root) == nil,
               "multiple selections")
        expect(selection(link) == nil,
               "symlink")
        expect(selection(package) == nil,
               "app bundle")
        let metadata = root.appendingPathComponent(".git",
                                                   isDirectory: true)
        let nested = metadata.appendingPathComponent("objects",
                                                     isDirectory: true)
        let upper = folder.appendingPathComponent("sub/.GiT",
                                                  isDirectory: true)
        try manager.createDirectory(at: nested,
                                    withIntermediateDirectories: false)
        try manager.createDirectory(at: upper,
                                    withIntermediateDirectories: true)
        expect(selection(metadata) == nil && selection(nested) == nil,
               "never initialize inside .git")
        expect(selection(upper) == nil,
               "metadata path case-insensitive")
        expect(selection(root) == nil,
               ".git directory")
        expect(GitInitTarget(kind: .contextualMenuForContainer,
                             selection: [folder],
                             target: folder) == nil,
               "background")
        expect(GitInitTarget(kind: .contextualMenuForSidebar,
                             selection: [file],
                             target: folder)?.folder.path == folder.path,
               "sidebar ignores content selection")
        guard let request = selection(folder),
              let url = request.requestURL() else {
            fatalError("the parent .git must not suppress a valid subfolder")
        }
        let bookmark = try folder.bookmarkData(options: [.suitableForBookmarkFile])
        try URL.writeBookmarkData(bookmark,
                                  to: alias)
        expect(selection(alias)?.identity == request.identity,
               "alias resolves to the actual folder")
        expect(GitInitTarget.parse(url)?.target == request,
               "request round-trip")
        expect(GitInitTarget.parse(URL(string: url.absoluteString + "&extra=1")!) == nil,
               "extra arguments")
        let item = NSMenu.make(target: NSApplication.shared,
                               action: #selector(NSApplication.terminate(_:)),
                               tag: 35).items.first
        expect(item?.title == "🌱 新建Git本地仓并同步" && item?.tag == 35,
               "title and action identity")
        try verifyTerminal(request,
                           fixture: file)
        try Data("gitdir: ../missing".utf8).write(to: marker)
        expect(selection(folder) == nil && selection(alias) == nil,
               "regular .git file")
        expect(GitInitTarget.parse(url) == nil,
               "new .git invalidates the old request")
        try manager.removeItem(at: marker)
        try manager.createSymbolicLink(at: marker,
                                       withDestinationURL: root.appendingPathComponent("missing"))
        expect(selection(folder) == nil,
               "dangling .git link")
        try manager.removeItem(at: marker)
        try manager.moveItem(at: folder,
                             to: root.appendingPathComponent("moved"))
        try manager.createDirectory(at: folder,
                                    withIntermediateDirectories: false)
        expect(selection(folder) != nil && GitInitTarget.parse(url) == nil,
               "replacement folder rejects stale request")
        if CommandLine.arguments.count == 2 {
            let app = URL(fileURLWithPath: CommandLine.arguments[1],
                          isDirectory: true)
            let plugin = app.appendingPathComponent("Contents/PlugIns/JobsGitInitializerFinderSync.appex")
            expect(FinderSync.applicationURL(forExtension: plugin)?.path == app.path,
                   "bundled host")
            expect(!FinderSync.isCoordinated(plugin),
                   "standalone menu")
        }
        print("GitInitializerTests: \(checks) checks passed")
    }

    private static func verifyTerminal(
        _ target: GitInitTarget,
        fixture: URL
    ) throws {
        let source = """
        [[ "$#" == 1 ]] || exit 97
        [[ -s "${0:A:h}/MarkdownToc/PrepareMarkdownToc.mjs" ]] || exit 98
        print -rn -- "$JOBS_GIT_INIT_MENU_TITLE|$JOBS_GIT_INIT_EXPECTED_ID|$1"
        exit 27
        """
        try source.write(to: fixture,
                         atomically: true,
                         encoding: .utf8)
        let tools = fixture.deletingLastPathComponent().appendingPathComponent("MarkdownToc")
        try FileManager.default.createDirectory(at: tools,
                                                withIntermediateDirectories: false)
        for name in ["MarkdownToc.mjs", "PrepareMarkdownToc.mjs", "README.md"] {
            try Data(name.utf8).write(to: tools.appendingPathComponent(name))
        }
        let request = try GitInitTerminal(target: target,
                                           resource: fixture)
        defer {
            request.cleanup()
        }
        let result = Pipe()
        let process = Process()
        process.executableURL = request.launcher
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = result
        try process.run()
        let bytes = result.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        expect(process.terminationStatus == 27,
               "preserve exit status")
        expect(String(decoding: bytes, as: UTF8.self) == "\(GitInitTarget.menuTitle)|\(target.identity)|\(target.folder.path)",
               "raw path and identity")
        expect(!FileManager.default.fileExists(atPath: request.launcher.deletingLastPathComponent().path),
               "clean private files")
    }
}
