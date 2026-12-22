//
//  GitPushTerminal.swift
//  JobsGitPusher
//
//  Created by Jobs on 2026年12月21日，星期一.
//

import Darwin
import Foundation

/// Terminal 只接收私有启动文件，目录名不会成为交互式命令。
struct GitPushTerminal {
    let launcher: URL
    private let script: URL

    init(
        target: GitPushTarget,
        resource: URL,
        action: ProjectMenuAction = .gitPush
    ) throws {
        guard action.requiresRepositoryIdentity else {
            throw CocoaError(.fileReadUnsupportedScheme)
        }
        var template = Array(FileManager.default.temporaryDirectory
            .appendingPathComponent("JobsGitPusher-XXXXXX")
            .path.utf8CString)
        guard let path = mkdtemp(&template) else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        let directory = URL(fileURLWithPath: String(cString: path),
                            isDirectory: true)
        launcher = directory.appendingPathComponent("Git.command")
        script = directory.appendingPathComponent("PushGitRepository.zsh")
        do {
            // 固定本次点击的脚本版本。更新或卸载不影响已启动的终端。
            let data = try Data(contentsOf: resource)
            guard !data.isEmpty else {
                throw CocoaError(.fileReadCorruptFile)
            }
            try data.write(to: script,
                           options: .withoutOverwriting)
            let command = Self.command(for: target,
                                       action: action)
            try command.write(to: launcher,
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
        rmdir(launcher.deletingLastPathComponent().path)
    }

    private static func command(
        for target: GitPushTarget,
        action: ProjectMenuAction
    ) -> String {
        let folder = target.folder.path.replacingOccurrences(of: "'",
                                                            with: "'\\''")
        return """
        #!/bin/zsh -f
        # shell: zsh
        # 仅转交所选目录和业务脚本，清理本次私有文件。
        readonly runtime="${0:A:h}"
        TRAPEXIT() {
          local result=$?
          /bin/rm -f -- "$runtime/Git.command" "$runtime/PushGitRepository.zsh"
          /bin/rmdir -- "$runtime" 2>/dev/null
          return "$result"
        }
        main() {
          export JOBS_GIT_ACTION='\(action.rawValue)'
          export JOBS_GIT_PUSH_MENU_TITLE='\(action.title)'
          export JOBS_GIT_PUSH_EXPECTED_ID='\(target.identity)'
          export JOBS_GIT_PUSH_REPOSITORY_ID='\(target.repository)'
          /bin/zsh -f "$runtime/PushGitRepository.zsh" '\(folder)'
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
