//
//  GitPusherTests.swift
//  MacOS@Extension
//
//  Created by Jobs on 2026年12月21日，星期一.
//

import AppKit
import FinderSync
import Foundation

private var selected: [URL]?
private var targetFolder: URL?

func orderedFinderTarget() -> URL? {
    return targetFolder
}

func orderedFinderSelection() -> [URL]? {
    return selected
}

/// 使用临时目录和替代脚本，测试菜单判定、宿主交接与终端参数，不触发安装或同步。
@main
struct GitPusherTests {
    private static var checks = 0

    private static func expect(
        _ condition: Bool,
        _ description: String
    ) {
        precondition(condition,
                     description)
        checks += 1
    }

    private static let provider = FinderSync()

    private static func selection(_ folders: URL...) -> GitPushTarget? {
        selected = folders
        targetFolder = folders.first?.deletingLastPathComponent()
        let canPush = provider.menu(for: .contextualMenuForItems,
                                    enabled: [.gitPush]) != nil
        let canJoin = provider.menu(for: .contextualMenuForItems,
                                    enabled: [.gitAddToParent]) != nil
        expect(canPush == canJoin,
               "joining a parent repository is independently available on exactly the selectable Git roots")
        guard canPush,
              let folder = folders.first else {
            return nil
        }
        return GitRepositoryValidator().pushTarget(at: folder)
    }

    private static func makeGitDirectory(at path: URL) throws {
        let manager = FileManager.default
        for name in ["objects", "refs"] {
            try manager.createDirectory(at: path.appendingPathComponent(name),
                                        withIntermediateDirectories: true)
        }
        try Data("ref: refs/heads/main\n".utf8).write(to: path.appendingPathComponent("HEAD"))
        try Data("[core]\n\tbare = false\n".utf8).write(to: path.appendingPathComponent("config"))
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
        try makeGitDirectory(at: nested.appendingPathComponent(".git"))
        try makeGitDirectory(at: upper.appendingPathComponent(".git"))
        expect(selection(metadata) == nil && selection(nested) == nil,
               "never push from inside .git")
        expect(selection(upper) == nil,
               "metadata path case-insensitive")
        expect(selection(root) == nil,
               "incomplete .git directory")
        try makeGitDirectory(at: metadata)
        expect(selection(root) != nil,
               "ordinary .git")
        expect(selection(folder) == nil,
               "parent repository does not authorize a subdirectory")
        try makeGitDirectory(at: marker)
        targetFolder = folder
        selected = [folder]
        expect(provider.menu(for: .contextualMenuForContainer,
                             enabled: [.gitPush, .gitAddToParent]) == nil,
               "background")
        selected = [file]
        expect(provider.menu(for: .contextualMenuForSidebar,
                             enabled: [.gitAddToParent]) != nil,
               "sidebar ignores content selection")
        guard let request = selection(folder),
              let url = ProjectMenuRequest(action: .gitPush,
                                           fileURL: folder).url else {
            fatalError("a nested repository must be selectable")
        }
        let bookmark = try folder.bookmarkData(options: [.suitableForBookmarkFile])
        try URL.writeBookmarkData(bookmark,
                                  to: alias)
        let resolved = try URL(resolvingAliasFileAt: alias,
                               options: [.withoutUI, .withoutMounting])
        expect(selection(resolved)?.identity == request.identity,
               "alias resolves to the actual folder")
        expect(ProjectMenuRequest(url: url)?.pushTarget == request,
               "request round-trip")
        expect(ProjectMenuRequest(url: URL(string: url.absoluteString + "&extra=1")!) == nil,
               "extra arguments")
        let unsigned = url.absoluteString.components(separatedBy: "&identity=")[0]
        expect(ProjectMenuRequest(url: URL(string: unsigned)!) == nil,
               "missing directory identity")
        let pull = ProjectMenuRequest(action: .gitPull,
                                      fileURL: folder).url!
        expect(ProjectMenuRequest(url: pull)?.action == .gitPull,
               "original request format still works")
        let menu = provider.menu(for: .contextualMenuForItems,
                                 enabled: [.gitPush, .gitAddToParent, .gitPull, .gitRollback])
        expect(menu?.items.map(\.title) == ["🌿 Git操作"],
               "only the existing Git group is visible")
        let children = menu?.items.first?.submenu?.items ?? []
        expect(children.map(\.title) == ["⬇️ 拉取 Git 到最新", "⏫ 仅push", "🪆 加入父仓库", "⏪ Git 提交回退"],
               "join parent follows push and precedes rollback")
        expect(children[2].target === provider && children[2].action != nil,
               "join parent uses the same repository identity check")
        expect(children[1].target === provider && children[1].action != nil,
               "delegates push to the same Finder provider")
        expect(provider.menu(for: .contextualMenuForItems,
                             enabled: [.gitPull])?.items.first?.submenu?.items.map(\.title) == ["⬇️ 拉取 Git 到最新"],
               "disabling push preserves pull")
        expect(selection(folder, root) == nil,
               "two valid repositories are not one selectable root")
        expect(selection(link) == nil,
               "symbolic links to real repositories stay hidden")
        selected = [folder]
        let actions: [ProjectMenuAction] = [.gitAdd, .gitAddCommit, .gitAddCommitPush, .gitCommitPush,
                                            .gitPush, .gitAddToParent, .gitRemote, .gitRemoteCopy]
        let expected = ["➕ 仅add", "📝 add+commit", "🚀 add+commit+push", "📤 commit+push",
                        "⏫ 仅push", "🪆 加入父仓库", "🌐 打开 Git 远程地址", "🔗 复制 Git 远程地址"]
        let active = provider.menu(for: .contextualMenuForItems,
                                   enabled: Set(actions))?.items.first?.submenu?.items ?? []
        expect(active.map(\.title) == expected,
               "independent menu titles and default order")
        expect(Set(active.map(\.tag)).count == actions.count,
               "every Git action has its own pinned click")
        let child = folder.appendingPathComponent("Sources",
                                                 isDirectory: true)
        try manager.createDirectory(at: child,
                                    withIntermediateDirectories: false)
        selected = [child]
        let nestedMenu = provider.menu(for: .contextualMenuForItems,
                                       enabled: Set(actions))?.items.first?.submenu?.items ?? []
        expect(nestedMenu.map(\.title) == expected.filter { $0 != "⏫ 仅push" && $0 != "🪆 加入父仓库" },
               "push and join remain root-only, other actions resolve the nearest working tree")
        expect(ProjectMenuRequest(action: .gitAddToParent,
                                  fileURL: child).url == nil,
               "a subdirectory cannot be promoted by a forged URL")
        let config = file.deletingLastPathComponent().appendingPathComponent("menu.conf")
        try "git_empty_commit_push,git-add-commit".write(to: config,
                                                        atomically: true,
                                                        encoding: .utf8)
        expect(ProjectMenuConfiguration.enabledFeatures(at: config) == [.gitCommitPush, .gitAddCommit],
               "old commit preference survives separately from new switches")
        var clicked: [URL] = []
        for action in actions {
            guard let event = ProjectMenuRequest(action: action,
                                                 fileURL: action.requiresSelectedRoot ? folder : child).url else {
                fatalError("unable to encode \(action.rawValue)")
            }
            clicked.append(event)
            let parsed = ProjectMenuRequest(url: event)
            expect(parsed?.action == action && parsed?.pushTarget == request,
                   "request pin for \(action.rawValue)")
            let unsigned = event.absoluteString.components(separatedBy: "&identity=")[0]
            expect(ProjectMenuRequest(url: URL(string: unsigned)!) == nil,
                   "missing identity for \(action.rawValue)")
            try verifyTerminal(request,
                               fixture: file,
                               action: action)
        }
        let external = root.appendingPathComponent("外部仓库",
                                                  isDirectory: true)
        try manager.moveItem(at: marker,
                             to: external)
        expect(selection(folder) == nil && ProjectMenuRequest(url: url) == nil,
               "missing marker invalidates stale clicks")
        expect(clicked.allSatisfy { ProjectMenuRequest(url: $0) == nil },
               "no stale request may switch to the parent repository")
        try Data("gitdir: ../外部仓库\n".utf8).write(to: marker)
        expect(selection(folder) != nil,
               "relative gitfile")
        try Data("gitdir: \(external.path)\n".utf8).write(to: marker)
        expect(selection(folder) != nil,
               "absolute gitfile")
        try Data("gitdir: ../.git\n".utf8).write(to: marker)
        expect(selection(folder) != nil && ProjectMenuRequest(url: url) == nil,
               "different Git directory invalidates an old selection")
        let linked = external.appendingPathComponent("worktrees/example",
                                                      isDirectory: true)
        try manager.createDirectory(at: linked,
                                    withIntermediateDirectories: true)
        try Data((String(repeating: "a", count: 40) + "\n").utf8).write(to: linked.appendingPathComponent("HEAD"))
        try Data("../..\n".utf8).write(to: linked.appendingPathComponent("commondir"))
        try Data("gitdir: ../外部仓库/worktrees/example\n".utf8).write(to: marker)
        expect(selection(folder) != nil,
               "linked worktree with detached HEAD")
        try Data("no repo".utf8).write(to: linked.appendingPathComponent("HEAD"))
        expect(selection(folder) == nil,
               "invalid HEAD")
        try Data("[core]\n bare = true\n".utf8).write(to: external.appendingPathComponent("config"))
        try Data("gitdir: ../外部仓库\n".utf8).write(to: marker)
        expect(selection(folder) == nil,
               "bare repository")
        try Data("gitdir: ../missing".utf8).write(to: marker)
        expect(selection(folder) == nil && selection(alias) == nil,
               "dangling gitfile")
        expect(ProjectMenuRequest(url: url) == nil,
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
        try makeGitDirectory(at: marker)
        expect(selection(folder) != nil && ProjectMenuRequest(url: url) == nil,
               "replacement folder rejects stale request")
        if CommandLine.arguments.count == 2 {
            let app = URL(fileURLWithPath: CommandLine.arguments[1],
                          isDirectory: true)
            let script = app.appendingPathComponent("Contents/Resources/PushGitRepository.zsh")
            expect(manager.fileExists(atPath: script.path),
                   "JobsProjectTools contains the push script")
            let parent = app.appendingPathComponent("Contents/Resources/AddToParent.zsh")
            expect(manager.fileExists(atPath: parent.path),
                   "JobsProjectTools contains the independent submodule script")
        }
        print("GitPusherTests: \(checks) checks passed")
    }

    private static func verifyTerminal(
        _ target: GitPushTarget,
        fixture: URL,
        action: ProjectMenuAction
    ) throws {
        let source = """
        [[ "$#" == 1 ]] || exit 97
        print -rn -- "$JOBS_GIT_ACTION|$JOBS_GIT_PUSH_MENU_TITLE|$JOBS_GIT_PUSH_EXPECTED_ID|$JOBS_GIT_PUSH_REPOSITORY_ID|$1"
        exit 27
        """
        try source.write(to: fixture,
                         atomically: true,
                         encoding: .utf8)
        let request = try GitPushTerminal(target: target,
                                           resource: fixture,
                                           action: action)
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
        expect(String(decoding: bytes, as: UTF8.self) == "\(action.rawValue)|\(action.title)|\(target.identity)|\(target.repository)|\(target.folder.path)",
               "raw path and identity")
        expect(!FileManager.default.fileExists(atPath: request.launcher.deletingLastPathComponent().path),
               "clean private files")
    }
}
