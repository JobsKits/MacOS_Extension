//
//  GitFilterTerminal.swift
//  JobsGitFilter
//
//  Created by Jobs on 2026年12月21日，星期一.
//

import Darwin
import Foundation

/// Terminal 只接收私有启动文件，目录名不会成为交互式命令。
struct GitFilterTerminal {

    let launcher: URL
    private let script: URL
    private static let tools = ["PrepareMarkdownToc.mjs", "MarkdownToc.mjs", "README.md"]

    init(
        target: GitFilterTarget,
        resource: URL
    ) throws {
        var template = Array(FileManager.default.temporaryDirectory
            .appendingPathComponent("JobsGitFilter-XXXXXX")
            .path.utf8CString)
        guard let path = mkdtemp(&template) else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        let directory = URL(fileURLWithPath: String(cString: path),
                            isDirectory: true)
        launcher = directory.appendingPathComponent("Git.command")
        script = directory.appendingPathComponent("ConfigureGitFilter.zsh")
        do {
            // 固定本次点击的脚本版本。更新或卸载不影响已启动的终端。
            let source = resource.deletingLastPathComponent().appendingPathComponent("MarkdownToc")
            let tools = directory.appendingPathComponent("MarkdownToc")
            try FileManager.default.createDirectory(at: tools,
                                                    withIntermediateDirectories: false)
            try Self.copy(resource,
                          to: script)
            for file in Self.tools {
                try Self.copy(source.appendingPathComponent(file),
                              to: tools.appendingPathComponent(file))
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

    private static func copy(
        _ source: URL,
        to destination: URL
    ) throws {
        let values = try source.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
        guard values.isRegularFile == true,
              values.isSymbolicLink != true else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let data = try Data(contentsOf: source)
        guard !data.isEmpty else {
            throw CocoaError(.fileReadCorruptFile)
        }
        try data.write(to: destination,
                       options: .withoutOverwriting)
    }

    func cleanup() {
        let directory = launcher.deletingLastPathComponent()
        let tools = directory.appendingPathComponent("MarkdownToc")
        for file in Self.tools {
            unlink(tools.appendingPathComponent(file).path)
        }
        rmdir(tools.path)
        unlink(launcher.path)
        unlink(script.path)
        rmdir(directory.path)
    }

    private static func command(for target: GitFilterTarget) -> String {
        let folder = target.folder.path.replacingOccurrences(of: "'",
                                                            with: "'\\''")
        return """
        #!/bin/zsh -f
        # shell: zsh
        # 仅转交所选目录和业务脚本，清理本次私有文件。
        readonly runtime="${0:A:h}"
        TRAPEXIT() {
          local result=$?
          /bin/rm -f -- "$runtime/Git.command" "$runtime/ConfigureGitFilter.zsh"
          /bin/rm -f -- "$runtime/MarkdownToc/"{PrepareMarkdownToc.mjs,MarkdownToc.mjs,README.md}
          /bin/rmdir -- "$runtime/MarkdownToc" "$runtime" 2>/dev/null
          return "$result"
        }
        main() {
          export JOBS_GIT_FILTER_MENU_TITLE='\(GitFilterTarget.menuTitle)'
          export JOBS_GIT_FILTER_EXPECTED_ID='\(target.identity)'
          /bin/zsh -f "$runtime/ConfigureGitFilter.zsh" '\(folder)'
          local result=$?
          if [[ -t 0 && -t 1 && "$result" != 130 ]]; then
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
