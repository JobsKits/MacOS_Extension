//
//  GitHubSyncTerminal.swift
//  JobsGitHubSync
//
//  Created by Jobs on 2026年12月21日，星期一.
//

import Darwin
import Foundation

/// Terminal 只接收私有启动文件，目录名不会成为交互式命令。
struct GitHubSyncTerminal {
    let launcher: URL
    private let script: URL
    private static let filterFiles = ["PrepareMarkdownToc.mjs", "MarkdownToc.mjs", "README.md"]

    init(
        target: GitHubSyncTarget,
        resource: URL
    ) throws {
        var template = Array(FileManager.default.temporaryDirectory
            .appendingPathComponent("JobsGitHubSync-XXXXXX")
            .path.utf8CString)
        guard let path = mkdtemp(&template) else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        let directory = URL(fileURLWithPath: String(cString: path),
                            isDirectory: true)
        launcher = directory.appendingPathComponent("Git.command")
        script = directory.appendingPathComponent("CreateAndSyncGitHub.zsh")
        do {
            // 固定本次点击的脚本版本。更新或卸载不影响已启动的终端。
            let data = try Data(contentsOf: resource)
            guard !data.isEmpty else {
                throw CocoaError(.fileReadCorruptFile)
            }
            try data.write(to: script,
                           options: .withoutOverwriting)
            let tools = directory.appendingPathComponent("MarkdownToc")
            try FileManager.default.createDirectory(at: tools,
                                                    withIntermediateDirectories: false)
            for name in Self.filterFiles {
                let source = resource.deletingLastPathComponent()
                    .appendingPathComponent("MarkdownToc")
                    .appendingPathComponent(name)
                try Data(contentsOf: source).write(to: tools.appendingPathComponent(name),
                                                   options: .withoutOverwriting)
            }
            try Self.command(for: target).write(to: launcher,
                                                atomically: false,
                                                encoding: .utf8)
            guard chmod(launcher.path,
                        0o700) == 0 else {
                throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EACCES)
            }
        } catch {
            cleanup()
            throw error
        }
    }

    func cleanup() {
        unlink(launcher.path)
        unlink(script.path)
        let tools = launcher.deletingLastPathComponent().appendingPathComponent("MarkdownToc")
        for name in Self.filterFiles {
            unlink(tools.appendingPathComponent(name).path)
        }
        rmdir(tools.path)
        rmdir(launcher.deletingLastPathComponent().path)
    }

    private static func command(for target: GitHubSyncTarget) -> String {
        let folder = target.folder.path.replacingOccurrences(of: "'",
                                                            with: "'\\''")
        return """
        #!/bin/zsh -f
        # shell: zsh
        # 仅转交所选目录和业务脚本，清理本次私有文件。
        readonly runtime="${0:A:h}"
        TRAPEXIT() {
          local result=$?
          /bin/rm -f -- "$runtime/Git.command" "$runtime/CreateAndSyncGitHub.zsh"
          /bin/rm -f -- "$runtime/MarkdownToc/"{PrepareMarkdownToc.mjs,MarkdownToc.mjs,README.md}
          /bin/rmdir -- "$runtime/MarkdownToc" 2>/dev/null
          /bin/rmdir -- "$runtime" 2>/dev/null
          return "$result"
        }
        main() {
          export JOBS_GITHUB_SYNC_MENU_TITLE='\(GitHubSyncTarget.menuTitle)'
          export JOBS_GITHUB_SYNC_EXPECTED_ID='\(target.identity)'
          /bin/zsh -f "$runtime/CreateAndSyncGitHub.zsh" '\(folder)'
          local result=$?
          if [[ -t 0 && -t 1 && "$result" != 0 && "$result" != 130 ]]; then
            if [[ -n "$TERM" && "$TERM" != dumb && -z "${NO_COLOR+x}" && "${PLAIN_OUTPUT:-0}" != 1 ]]; then
              printf '\\033[1;31m按回车结束。\\033[0m'
            else
              printf '按回车结束。'
            fi
            IFS= read -r
          fi
          return "$result"
        }
        main "$@"
        """
    }
}
