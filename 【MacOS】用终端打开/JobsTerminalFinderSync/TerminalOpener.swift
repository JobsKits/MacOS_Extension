//
//  TerminalOpener.swift
//  JobsTerminalFinderSync
//
//  Created by Jobs on 2026年6月28日，星期日.
//

import AppKit
import Darwin

struct TerminalOpener {
    enum Action: String {
        case open
        case fileContent = "file-content"
        case fileMerge = "file-merge"
        case fileSplit = "file-split"
        case podInstall = "pod-install"
        case flutterPubGet = "flutter-pub-get"
        case cleanBuildArtifacts = "clean-build-artifacts"
        case codeGraphBootstrap = "codegraph-bootstrap"
        case gitEmptyCommitPush = "git-empty-commit-push"

        var menuTitle: String {
            switch self {
            case .open:
                return "💻 用终端打开"
            case .fileContent:
                return "📄 用终端查看文件内容"
            case .fileMerge:
                return "🧩 合并分卷"
            case .fileSplit:
                return "✂️ 拆分文件"
            case .podInstall:
                return "📦 拉取 CocoaPods 依赖"
            case .flutterPubGet:
                return "📥 拉取 Flutter 依赖"
            case .cleanBuildArtifacts:
                return "🧯 清理 Android / OpenHarmony 构建产物"
            case .codeGraphBootstrap:
                return "🗺️ 更新代码地图（.codegraph）"
            case .gitEmptyCommitPush:
                return "📤 在终端创建空白 Commit 并 Push"
            }
        }
    }

    struct PreparedTerminalRequest {
        let commandLine: String
        let runtimeDirectoryURL: URL?
        let scriptURL: URL?
    }

    private let dependencyProjectValidator = DependencyProjectValidator()
    private let executeAppleScript: ((String, String) throws -> Void)?
    private let writeLog: (String) -> Void

    init(writeLog: @escaping (String) -> Void = { _ in }) {
        self.executeAppleScript = nil
        self.writeLog = writeLog
    }

    init(
        executeAppleScript: @escaping (String, String) throws -> Void,
        writeLog: @escaping (String) -> Void = { _ in }
    ) {
        self.executeAppleScript = executeAppleScript
        self.writeLog = writeLog
    }

    func openTerminal(from fileURL: URL, action: Action) throws -> URL {
        if action == .fileMerge || action == .fileSplit {
            return try openFileVolumes(from: [fileURL], action: action)
        }
        if action == .fileContent, !dependencyProjectValidator.isFileContentTarget(at: fileURL) {
            throw TerminalOpenError.terminalCommandFailed("请选择一个可读取的普通文件；不支持文件夹、链接、替身或特殊文件。")
        }
        let standardizedURL = action == .fileContent ? fileURL : fileURL.standardizedFileURL
        guard standardizedURL.isFileURL else {
            throw TerminalOpenError.unsupportedURL(fileURL)
        }

        let directoryURL = try terminalWorkingDirectory(from: standardizedURL, action: action)
        try runTerminalCommand(directoryURL: directoryURL, action: action)
        return directoryURL
    }
}

extension TerminalOpener {
    // 把可交互短命令与异步执行的私有脚本分开准备，目标路径只按字面量传递。
    func prepareTerminalRequest(directoryURL: URL, action: Action) throws -> PreparedTerminalRequest {
        if action == .fileMerge || action == .fileSplit {
            return try prepareFileVolumeRequest(urls: [directoryURL], action: action)
        }
        let targetDirectoryURL = try terminalWorkingDirectory(from: directoryURL, action: action)
        let targetWord = terminalShellWord(targetDirectoryURL.path)
        let businessScript: String
        var businessScriptName: String? = nil

        switch action {
        /// 普通打开保留交互 Shell 的工作目录。
        case .open:
            return PreparedTerminalRequest(
                commandLine: "cd -- \(targetWord)",
                runtimeDirectoryURL: nil,
                scriptURL: nil
            )
        /// 文件正文不进入 AppleScript，交互确认与流式读取由打包脚本负责。
        case .fileContent:
            guard let scriptURL = Bundle.main.url(forResource: "ViewFileContent", withExtension: "zsh") else {
                throw TerminalOpenError.terminalCommandFailed("缺少文件内容查看脚本，请重新构建或安装扩展。")
            }
            businessScript = try String(contentsOf: scriptURL, encoding: .utf8)
            businessScriptName = scriptURL.lastPathComponent
        /// 多文件请求由完整选择专用入口准备。
        case .fileMerge, .fileSplit:
            throw TerminalOpenError.terminalCommandFailed("请从文件选择入口启动分卷操作。")
        /// Flutter 命令本身很短，继续在新终端中切目录后执行。
        case .flutterPubGet:
            return PreparedTerminalRequest(
                commandLine: "cd -- \(targetWord) && flutter pub get",
                runtimeDirectoryURL: nil,
                scriptURL: nil
            )
        /// Pod 直接使用当前终端环境，进入目标目录后执行安装。
        case .podInstall:
            return PreparedTerminalRequest(
                commandLine: "cd -- \(targetWord) && pod install",
                runtimeDirectoryURL: nil,
                scriptURL: nil
            )
        /// 打包的清理脚本在 Terminal 执行时重新识别当前工程。
        case .cleanBuildArtifacts:
            guard let scriptURL = Bundle.main.url(forResource: "CleanBuildArtifacts", withExtension: "zsh") else {
                throw TerminalOpenError.terminalCommandFailed("缺少构建产物清理脚本，请重新构建或安装扩展。")
            }
            businessScript = "set -- \"$1\" --android-openharmony\n" + (try String(contentsOf: scriptURL, encoding: .utf8))
            businessScriptName = scriptURL.lastPathComponent
        /// CodeGraph 的依赖链与地图操作使用同一个私有载体。
        case .codeGraphBootstrap:
            businessScript = codeGraphDependencyCommand()
        /// Git 动作在私有子进程中进入目录，保留原有提交与推送校验。
        case .gitEmptyCommitPush:
            businessScript = "cd -- \"$1\" || exit 1\n" + gitEmptyCommitPushCommand()
        }

        return try preparePrivateScript(businessScript: businessScript, arguments: [targetDirectoryURL.path],
                                        action: action, businessScriptName: businessScriptName)
    }

    /// 多选参数只进入权限为 0600 的私有载体；Terminal 输入始终是一条短命令。
    func prepareFileVolumeRequest(urls: [URL], action: Action) throws -> PreparedTerminalRequest {
        guard action == .fileMerge || action == .fileSplit,
              action == .fileMerge ? FileVolumeSelection.canMerge(urls) : FileVolumeSelection.canSplit(urls) else {
            throw TerminalOpenError.terminalCommandFailed("合并须完整选中同一组分卷；拆分须选择一个普通文件。")
        }
        guard let scriptURL = Bundle.main.url(forResource: "FileVolumes", withExtension: "zsh") else {
            throw TerminalOpenError.terminalCommandFailed("缺少分卷脚本，请重新构建或安装扩展。")
        }
        let script = try String(contentsOf: scriptURL, encoding: .utf8)
        return try preparePrivateScript(
            businessScript: script,
            arguments: [action == .fileMerge ? "merge" : "split"] + urls.map(\.path),
            action: action,
            businessScriptName: scriptURL.lastPathComponent
        )
    }

    func openFileVolumes(from urls: [URL], action: Action) throws -> URL {
        _ = try terminalApplicationURL()
        let request = try prepareFileVolumeRequest(urls: urls, action: action)
        do {
            if let executeAppleScript {
                try executeAppleScript(terminalOpenAppleScript(), request.commandLine)
            } else {
                try runTerminalAppleScript(commandLine: request.commandLine)
            }
        } catch {
            cleanupPreparedTerminalRequest(request)
            throw error
        }
        activateTerminalWhenAvailable()
        return urls[0].deletingLastPathComponent()
    }

    private func preparePrivateScript(businessScript: String, arguments: [String], action: Action,
                                      businessScriptName: String?) throws -> PreparedTerminalRequest {
        var directoryTemplate = Array(
            FileManager.default.temporaryDirectory
                .appendingPathComponent("JobsTerminalOpener-XXXXXX", isDirectory: true)
                .path.utf8CString
        )
        guard let createdPath = mkdtemp(&directoryTemplate) else {
            throw TerminalOpenError.terminalCommandFailed("无法创建终端私有临时目录：\(String(cString: strerror(errno)))")
        }

        let runtimeDirectoryURL = URL(fileURLWithPath: String(cString: createdPath), isDirectory: true)
        let scriptURL = runtimeDirectoryURL.appendingPathComponent("action.zsh")
        let request = PreparedTerminalRequest(
            commandLine: "/bin/zsh \(terminalShellWord(scriptURL.path))",
            runtimeDirectoryURL: runtimeDirectoryURL,
            scriptURL: scriptURL
        )

        do {
            let displayName = businessScriptName ?? scriptURL.lastPathComponent
            let argumentsLine = "set -- " + arguments.map(terminalShellWord).joined(separator: " ")
            let script = terminalScriptCleanupPrefix() + "\nJOBS_TERMINAL_BUSINESS_SCRIPT_NAME=" +
                terminalShellWord(displayName) + "\nJOBS_CONTEXT_MENU_TITLE=" + terminalShellWord(action.menuTitle) +
                "\n" + argumentsLine + "\n" + businessScript + "\n"
            guard FileManager.default.createFile(
                atPath: scriptURL.path,
                contents: Data(script.utf8),
                attributes: [.posixPermissions: 0o600]
            ) else {
                throw TerminalOpenError.terminalCommandFailed("无法写入终端私有脚本：\(scriptURL.path)")
            }
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: runtimeDirectoryURL.path)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: scriptURL.path)
        } catch {
            cleanupPreparedTerminalRequest(request)
            throw error
        }

        writeLog("terminal prepared script=\(scriptURL.path), action=\(action.rawValue)")
        return request
    }

    // 请求未被 Terminal 接受时，只清理当前请求的文件及空目录。
    func cleanupPreparedTerminalRequest(_ request: PreparedTerminalRequest) {
        if let scriptURL = request.scriptURL {
            _ = unlink(scriptURL.path)
        }
        if let runtimeDirectoryURL = request.runtimeDirectoryURL {
            _ = rmdir(runtimeDirectoryURL.path)
        }
    }

    // 发送单行启动命令；成功只代表已调度，脚本由自己的退出陷阱清理。
    func openDirectoryInTerminal(_ directoryURL: URL, action: Action) throws {
        let request = try prepareTerminalRequest(directoryURL: directoryURL, action: action)

        do {
            if let executeAppleScript {
                try executeAppleScript(terminalOpenAppleScript(), request.commandLine)
            } else {
                try runTerminalAppleScript(commandLine: request.commandLine)
            }
        } catch {
            cleanupPreparedTerminalRequest(request)
            throw error
        }
    }

    // ANSI-C 引用保持命令为物理单行，并将路径中的控制符与 Shell 元字符视为数据。
    func terminalShellWord(_ value: String) -> String {
        var escapedValue = ""
        for scalar in value.unicodeScalars {
            switch scalar.value {
            /// 保护 ANSI-C 引用中的反斜杠。
            case 0x5C:
                escapedValue += "\\\\"
            /// 保护 ANSI-C 引用本身使用的单引号。
            case 0x27:
                escapedValue += "\\'"
            /// 换行与回车只以转义文本进入交互命令。
            case 0x0A:
                escapedValue += "\\n"
            /// 回车不能成为 Terminal 的另一个输入行。
            case 0x0D:
                escapedValue += "\\r"
            /// 其余 ASCII 控制符保持字节语义，不直接发送终端控制字符。
            case 0x00...0x1F, 0x7F:
                escapedValue += String(format: "\\x%02x", scalar.value)
            /// Unicode 换行字符同样编码为单行文本。
            case 0x85, 0x2028, 0x2029:
                escapedValue += String(format: "\\u%04x", scalar.value)
            /// 普通字符由单引号保护，无需展开变量、命令替换或通配符。
            default:
                escapedValue += String(scalar)
            }
        }
        return "$'\(escapedValue)'"
    }
}

private extension TerminalOpener {
    enum TerminalOpenError: LocalizedError {
        case unsupportedURL(URL)
        case missingTerminal
        case invalidCocoaPodsProject(URL)
        case invalidFlutterProject(URL)
        case invalidCodeGraphTargetFolder(URL)
        case invalidGitEmptyCommitPushTargetFolder(URL)
        case terminalCommandFailed(String)

        var errorDescription: String? {
            switch self {
            /// 请求目标不是本地文件 URL
            case .unsupportedURL(let url):
                return "不是本地文件路径：\(url.absoluteString)"
            /// 系统没有安装 Terminal.app
            case .missingTerminal:
                return "没有找到系统 Terminal.app"
            /// pod install 目标缺少同层的工程包或依赖清单
            case .invalidCocoaPodsProject(let url):
                return "当前文件夹需要同层同时存在 *.xcodeproj 目录和 Podfile 文件：\(url.path)"
            /// flutter pub get 请求目标不是合法的 Flutter 工程目录
            case .invalidFlutterProject(let url):
                return "当前文件夹不是合法的 Flutter 工程目录，需要存在 pubspec.yaml、lib/，且清单声明 sdk: flutter：\(url.path)"
            /// CodeGraph 请求目标不是普通文件夹
            case .invalidCodeGraphTargetFolder(let url):
                return "代码地图只能在普通文件夹中更新：\(url.path)"
            /// 空白 Commit 与 Push 请求目标不是普通文件夹
            case .invalidGitEmptyCommitPushTargetFolder(let url):
                return "空白 Commit 并 Push 只能对普通文件夹执行：\(url.path)"
            /// 请求 Terminal.app 执行命令失败
            case .terminalCommandFailed(let message):
                return message
            }
        }
    }

    func terminalWorkingDirectory(from fileURL: URL, action: TerminalOpener.Action) throws -> URL {
        switch action {
        case .fileMerge, .fileSplit:
            throw TerminalOpenError.terminalCommandFailed("分卷操作需要完整的文件选择。")
        case .fileContent:
            guard dependencyProjectValidator.isFileContentTarget(at: fileURL) else {
                throw TerminalOpenError.terminalCommandFailed("请选择一个可读取的普通文件；不支持文件夹、链接、替身或特殊文件。")
            }
            return fileURL
        /// 普通打开终端时，文件或包文件使用父目录
        case .open:
            if let values = try? fileURL.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey]),
               values.isDirectory == true,
               values.isPackage != true {
                return fileURL
            };return fileURL.deletingLastPathComponent()
        /// pod install 只允许在同层含工程包和 Podfile 的目录执行
        case .podInstall:
            guard dependencyProjectValidator.isCocoaPodsProject(at: fileURL) else {
                throw TerminalOpenError.invalidCocoaPodsProject(fileURL)
            }
            return fileURL
        /// flutter pub get 只允许在合法的 Flutter 工程目录执行
        case .flutterPubGet:
            guard dependencyProjectValidator.isFlutterProject(at: fileURL) else {
                throw TerminalOpenError.invalidFlutterProject(fileURL)
            };return fileURL
        /// 菜单和宿主都要求已识别的工程；脚本执行时再次识别。
        case .cleanBuildArtifacts:
            guard dependencyProjectValidator.isAndroidOpenHarmonyBuildArtifactTargetFolder(at: fileURL) else {
                throw TerminalOpenError.terminalCommandFailed("请选择可识别的 Flutter、Android 或 OpenHarmony 工程文件夹。")
            }
            return fileURL
        /// 代码地图只允许在当前普通文件夹中创建或更新
        case .codeGraphBootstrap:
            guard dependencyProjectValidator.isCodeGraphTargetFolder(at: fileURL) else {
                throw TerminalOpenError.invalidCodeGraphTargetFolder(fileURL)
            };return fileURL
        /// 空白 Commit 与 Push 的 Git 管理状态会在 Terminal 内校验
        case .gitEmptyCommitPush:
            guard dependencyProjectValidator.isGitEmptyCommitPushTargetFolder(at: fileURL) else {
                throw TerminalOpenError.invalidGitEmptyCommitPushTargetFolder(fileURL)
            };return fileURL
        }
    }

    func runTerminalCommand(directoryURL: URL, action: TerminalOpener.Action) throws {
        let terminalURL = try terminalApplicationURL()

        writeLog("terminal action=\(action.rawValue), target directory=\(directoryURL.path)")
        writeLog("terminal app=\(terminalURL.path)")
        try openDirectoryInTerminal(directoryURL, action: action)
        activateTerminalWhenAvailable()
    }

    func terminalApplicationURL() throws -> URL {
        if let terminalURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") {
            return terminalURL
        }

        let candidateURLs = [
            URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app", isDirectory: true),
            URL(fileURLWithPath: "/Applications/Utilities/Terminal.app", isDirectory: true)
        ]

        for candidateURL in candidateURLs where FileManager.default.fileExists(atPath: candidateURL.path) {
            return candidateURL
        }

        throw TerminalOpenError.missingTerminal
    }

    func terminalRunningApplication() -> NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Terminal").first
    }

    func runTerminalAppleScript(commandLine: String) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = [
            "-e",
            terminalOpenAppleScript(),
            commandLine
        ]

        let outputPipe = Pipe()
        process.standardOutput = outputPipe
        process.standardError = outputPipe

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            throw TerminalOpenError.terminalCommandFailed("请求 Terminal.app 执行命令失败：\(error.localizedDescription)")
        }

        let outputData = outputPipe.fileHandleForReading.readDataToEndOfFile()
        let output = String(data: outputData, encoding: .utf8) ?? ""
        writeLog("terminal command exit=\(process.terminationStatus), output=\(output)")
        guard process.terminationStatus == 0 else {
            throw TerminalOpenError.terminalCommandFailed("Terminal.app 执行命令失败：\(output)")
        }
    }

    func terminalOpenAppleScript() -> String {
        """
        on run argv
            set terminalCommand to item 1 of argv
            tell application "Terminal"
                activate
                do script terminalCommand
            end tell
        end run
        """
    }

    // 在脚本最外层注册清理，覆盖正常结束、业务失败及用户在确认阶段中断。
    func terminalScriptCleanupPrefix() -> String {
        #"""
        # shell: zsh
        # 脚本自述：本文件是当前终端动作的私有载体，业务自述与确认由后续动作负责。
        # 生命周期：仅删除本次脚本及其空目录；不会清理其它运行实例或关闭终端窗口。
        # JOBS_INPUT_CHOICE_STYLE_BEGIN
        # 只展示提示选项；不读取答案、不改变默认值、返回码或业务环境。
        jobs_prompt_color_ready() {
          [ -z "${NO_COLOR+x}" ] && [ -n "${TERM:-}" ] && [ "${TERM:-}" != dumb ] &&
            [ "${PLAIN_OUTPUT:-0}" != 1 ] && [ "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]
        }
        # 原生 awk 分段着色；任意/非空输入优先，括号内外沿用同一个选项。
        jobs_prompt_format() {
          /usr/bin/awk -v color="${1:-0}" -v lines="${2:-0}" -v keep="${3:-0}" '
            function typedEnter(value, start, prefix) {
              prefix = substr(value, 1, start - 1)
              gsub(/[“”‘’「」『』"]/, "", prefix)
              gsub(sprintf("%c", 39), "", prefix)
              if (prefix ~ /(空格|[Ss][Pp][Aa][Cc][Ee])[[:space:]]*(后|再|并|[Tt][Hh][Ee][Nn])?[[:space:]]*$/) return 1
              return prefix ~ /(输入|键入|填写|[Tt]ype)[^；;|]*[[:alnum:]_+-]+[[:space:]]*(后|再|并)?[[:space:]]*$/
            }
            function greenPosition(value, token, start) {
              if (match(value, /(直接|仅|只需|只|按下|按)?[[:space:]]*(回车|回車)/)) {
                start = RSTART
                return typedEnter(value, start) ? 0 : start
              }
              if (!match(value, /(^|[^[:alnum:]_])([Ee][Nn][Tt][Ee][Rr]|[Rr][Ee][Tt][Uu][Rr][Nn])([^[:alnum:]_]|$)/)) return 0
              start = RSTART
              token = substr(value, RSTART, RLENGTH)
              match(token, /[Ee][Nn][Tt][Ee][Rr]|[Rr][Ee][Tt][Uu][Rr][Nn]/)
              start += RSTART - 1
              return typedEnter(value, start) ? 0 : start
            }
            function segment(value, inherited, start, kind, prefix, body, red, green, connector, left, right, splitAt) {
              if (value == "") return value
              kind = inherited
              start = 1
              if (!kind) {
                if (match(value, /(输入)?(任意|任何)(非空)?(字符|内容|输入|键)|非空(字符|内容|输入)?|其它输入|其他输入|[Tt]ype (anything|any[^ ]*)|[Pp]ress any key/)) {
                  red = RSTART
                }
                green = greenPosition(value)
                if (red && green && green < red) {
                  left = substr(value, 1, red - 1)
                  right = substr(value, red)
                  connector = ""
                  if (match(left, /(或者|或)[[:space:]]*$/)) {
                    connector = substr(left, RSTART)
                    left = substr(left, 1, RSTART - 1)
                  }
                  return segment(left, 0) connector segment(right, 31)
                }
                if (red && green && red < green && match(value, /或[[:space:]]*(直接|仅|只需|只|按下|按)?(回车|回車)/)) {
                  splitAt = RSTART
                  return segment(substr(value, 1, splitAt - 1), 31) "或" segment(substr(value, splitAt + length("或")), 0)
                }
                if (red) {
                  kind = 31
                  start = red
                } else if (green) {
                  kind = 32
                  start = green
                }
              }
              if (!kind || !color) return value
              prefix = substr(value, 1, start - 1)
              body = substr(value, start)
              return prefix esc "[1;" kind "m" body esc "[0m"
            }
            function render(value, output, part, boundary, inherited, kind, consumed, depth, original) {
              original = value
              gsub(esc "\\[[0-9;]*m", "", value)
              if (color && keep && !greenPosition(value) && value !~ /(任意|任何|非空|其它输入|其他输入|[Tt]ype (anything|any[^ ]*)|[Pp]ress any key)/) return original
              output = ""
              inherited = 0
              depth = 0
              while (match(value, /[；;\/|，,、？?：:=＝（）()\[\]【】]/)) {
                part = substr(value, 1, RSTART - 1)
                boundary = substr(value, RSTART, RLENGTH)
                consumed = RSTART + RLENGTH
                output = output segment(part, inherited) boundary
                if (boundary ~ /[（(\[【]/) {
                  depth++
                  if (part ~ /(任意|任何|非空|其它输入|其他输入|[Tt]ype (anything|any[^ ]*)|[Pp]ress any key)/) inherited = 31
                  else if (greenPosition(part)) inherited = 32
                } else if (boundary ~ /[）)\]】]/) {
                  if (depth) depth--
                } else if (boundary ~ /[：:=＝]/) {
                  if (!inherited) {
                    if (part ~ /(任意|任何|非空|其它输入|其他输入)/) inherited = 31
                    else if (greenPosition(part)) inherited = 32
                  }
                } else if (!depth) inherited = 0
                value = substr(value, consumed)
              }
              return output segment(value, inherited)
            }
            BEGIN { esc = sprintf("%c", 27); first = 1 }
            {
              if (lines == 2) {
                if (!first) printf "%s\n", render(pending)
                pending = $0
                first = 0
                next
              }
              if (!lines && !first) printf "\n"
              printf "%s", render($0)
              if (lines) printf "\n"
              first = 0
            }
            END {
              if (lines == 2 && !first) {
                sub(sprintf("%c", 1) "$", "", pending)
                printf "%s", render(pending)
              }
            }
          '
        }
        # read 的命令替换会使 stdout 成为管道，按输入与提示所在 stderr 判断终端。
        jobs_prompt_render() {
          local jobs_prompt_color=0
          if [ -t 0 ] && [ -t 2 ] && jobs_prompt_color_ready; then jobs_prompt_color=1; fi
          printf "%s" "$1" | jobs_prompt_format "$jobs_prompt_color" 0
        }
        # 仅放在显示链末端；tee 在此函数之前接收纯文本，不把 ANSI 写入日志。
        jobs_prompt_stream() {
          local jobs_prompt_color=0
          if [ -t 1 ] && jobs_prompt_color_ready; then jobs_prompt_color=1; fi
          jobs_prompt_format "$jobs_prompt_color" 1 1
        }
        # 显示管道保留原末尾换行；只删除本轮追加的最后一个结束标记。
        jobs_prompt_filter() {
          local jobs_prompt_color=0
          if [ -t 1 ] && jobs_prompt_color_ready; then jobs_prompt_color=1; fi
          { /bin/cat; printf '\001'; } | jobs_prompt_format "$jobs_prompt_color" 2 1
        }
        # 仅包装原 printf/echo/print 展示，原参数、尾换行与显示命令退出码保持不变。
        jobs_prompt_output() {
          local jobs_prompt_status=0 jobs_prompt_stderr=0 jobs_prompt_arg="" jobs_prompt_previous=""
          if [ "${1:-}" = print ]; then
            for jobs_prompt_arg in "$@"; do
              case "$jobs_prompt_arg" in -?*u2*|-u2) jobs_prompt_stderr=1 ;; esac
              if [ "$jobs_prompt_previous" = -u ] && [ "$jobs_prompt_arg" = 2 ]; then jobs_prompt_stderr=1; fi
              jobs_prompt_previous="$jobs_prompt_arg"
              [ "$jobs_prompt_arg" != -- ] || break
            done
          fi
          if [ -n "${ZSH_VERSION:-}" ]; then
            if [ "$jobs_prompt_stderr" = 1 ]; then
              "$@" 2>&1 | jobs_prompt_filter >&2
              jobs_prompt_status=$(( ${pipestatus[1]} != 0 ? ${pipestatus[1]} : ${pipestatus[2]} ))
            else
              "$@" | jobs_prompt_filter
              jobs_prompt_status=$(( ${pipestatus[1]} != 0 ? ${pipestatus[1]} : ${pipestatus[2]} ))
            fi
          elif [ -n "${BASH_VERSION:-}" ]; then
            "$@" | jobs_prompt_filter
            jobs_prompt_status=$(( ${PIPESTATUS[0]} != 0 ? ${PIPESTATUS[0]} : ${PIPESTATUS[1]} ))
          else
            "$@" | jobs_prompt_filter
            jobs_prompt_status=$?
          fi
          return "$jobs_prompt_status"
        }
        # 仅替换日志 primitive 的 tee：磁盘同步追加纯文，终端保留非选项原色。
        jobs_prompt_tee() {
          local jobs_prompt_log="$1" jobs_prompt_line="" jobs_prompt_newline=0
          while :; do
            jobs_prompt_line=""
            if IFS= read -r jobs_prompt_line; then jobs_prompt_newline=1; else jobs_prompt_newline=0; [ -n "$jobs_prompt_line" ] || break; fi
            if [ "$jobs_prompt_newline" = 1 ]; then
              { printf '%s\n' "$jobs_prompt_line"; printf '\001'; } | jobs_prompt_format 0 2 >> "$jobs_prompt_log" || return $?
              printf '%s\n' "$jobs_prompt_line" | jobs_prompt_filter || return $?
            else
              { printf '%s' "$jobs_prompt_line"; printf '\001'; } | jobs_prompt_format 0 2 >> "$jobs_prompt_log" || return $?
              printf '%s' "$jobs_prompt_line" | jobs_prompt_filter || return $?
            fi
          done
        }
        # JOBS_INPUT_CHOICE_STYLE_END
        typeset -r JOBS_TERMINAL_RUNTIME_SCRIPT="${0:A}"
        typeset -r JOBS_TERMINAL_RUNTIME_DIRECTORY="${JOBS_TERMINAL_RUNTIME_SCRIPT:h}"
        # 保留业务退出码，只移除当前进程已经读取的专用载体。
        jobs_terminal_cleanup_runtime() {
          local business_result=$?
          /bin/rm -f -- "$JOBS_TERMINAL_RUNTIME_SCRIPT"
          /bin/rmdir -- "$JOBS_TERMINAL_RUNTIME_DIRECTORY" 2>/dev/null
          return "$business_result"
        }
        trap 'jobs_terminal_cleanup_runtime' EXIT
        trap 'exit 130' INT
        trap 'exit 129' HUP
        trap 'exit 143' TERM
        """#
    }

    // 只更新目标目录地图；CLI 缺失时沿 Homebrew、Node/npm 安装链逐层自检。
    func codeGraphDependencyCommand() -> String {
        #"""
        # shell: zsh
        # 脚本自述：
        # - 脚本名称：更新代码地图（.codegraph）。
        # - 核心用途：更新当前目录地图，旧引擎索引全量重建，首次创建地图。
        # - 影响范围：目标目录的 .codegraph；缺失工具安装仅在终端确认后执行。
        # - 运行提示：先阅读自述并回车；安装另行提示回车确认，Ctrl+C 可取消。
        typeset CODEGRAPH_TARGET_DIRECTORY="${1:-}"
        typeset CODEGRAPH_LOG_FILE=""
        typeset CODEGRAPH_BIN=""
        typeset CODEGRAPH_NODE_BIN=""
        typeset CODEGRAPH_NPM_BIN=""
        typeset CODEGRAPH_PREFIX="$HOME/.local/share/jobs-codegraph"
        typeset -r CODEGRAPH_UPSTREAM_URL="https://github.com/colbymchenry/codegraph"
        typeset CODEGRAPH_NPM_REGISTRY=""
        typeset CODEGRAPH_STATUS_JSON=""
        typeset CODEGRAPH_COLOR_OUTPUT=0
        # 仅在用户未要求纯文本且当前终端确实支持时启用展示色彩。
        codegraph_configure_output_mode() {
          CODEGRAPH_COLOR_OUTPUT=0
          [[ -t 1 && -n "${TERM:-}" && "${TERM:-}" != dumb ]] || return 0
          [[ -z "${NO_COLOR+x}" && "${PLAIN_OUTPUT:-0}" != 1 && "${FORCE_COLOR:-}" != 0 &&
             "${CLICOLOR:-1}" != 0 && "${ANSI_COLORS_DISABLED:-0}" != 1 ]] || return 0
          CODEGRAPH_COLOR_OUTPUT=1
        }
        # 按结果层级输出到终端；日志始终由纯文本写入函数负责。
        codegraph_console_line() {
          local message="$1"
          if (( CODEGRAPH_COLOR_OUTPUT )); then
            local match number tone=31 restore=0
            if [[ "$message" =~ '退出码 ([0-9]+)' ]]; then
              number="$match[1]"
              [[ "$number" != 0 ]] || tone=32
              case "$message" in '✖ '*) restore=31 ;; '⚠ '*) restore=33 ;; '✔ '*) restore=32 ;; esac
              local colored=$'\033['"${tone}m$number"$'\033['"${restore}m"
              message="${message/退出码 $number/退出码 $colored}"
            fi
            case "$message" in
              '✔ '*) printf '\033[1;32m%s\033[0m\n' "$message" ;;
              '⚠ '*) printf '\033[1;33m%s\033[0m\n' "$message" ;;
              '✖ '*) printf '\033[1;31m%s\033[0m\n' "$message" ;;
              *"$CODEGRAPH_UPSTREAM_URL")
                printf '%s\033[32;4m%s\033[0m\n' "${message%$CODEGRAPH_UPSTREAM_URL}" "$CODEGRAPH_UPSTREAM_URL"
                ;;
              *) print -r -- "$message" ;;
            esac
          else
            print -r -- "$message"
          fi
        }
        # 复用外层交互提示格式；独立提取执行时保留可读的纯文本回退。
        codegraph_prompt_render() {
          if (( $+functions[jobs_prompt_render] )); then
            jobs_prompt_render "$1"
          else
            print -r -- "$1"
          fi
        }
        # 为自述提供红色标题、蓝色正文和纯文本降级。
        codegraph_intro_line() {
          local role="$1" message="$2"
          if (( CODEGRAPH_COLOR_OUTPUT )); then
            if [[ "$role" == title ]]; then
              printf '\033[1;31m%s\033[0m\n' "$message"
            else
              printf '\033[0;34m%s\033[0m\n' "$message"
            fi
          else
            print -r -- "$message"
          fi
        }
        # 在任何运行准备或写入之前展示真实行为并等待回车。
        show_script_intro_and_wait() {
          local answer=""
          codegraph_configure_output_mode
          local context_title="${JOBS_CONTEXT_MENU_TITLE:-${JOBS_TERMINAL_BUSINESS_SCRIPT_NAME}｜更新代码地图（.codegraph）}"
          unset JOBS_CONTEXT_MENU_TITLE
          codegraph_intro_line title "$context_title"
          codegraph_intro_line body "1、目标目录：$CODEGRAPH_TARGET_DIRECTORY；仅处理该目录自身的 .codegraph。"
          codegraph_intro_line body '2、已有地图执行 sync；索引过旧或未完成时执行 index 全量重建；首次执行 init --yes。复用健康 CLI，不主动升级全局工具。'
          codegraph_intro_line body '3、每次体检 CodeGraph、Node/npm、Homebrew、bash/curl/Git/Command Line Tools 和地图校验工具；未参与本次执行的安装上游异常会明确警告。'
          codegraph_intro_line body '4、先用已安装的 Node.js 复检 CLI；仍不可用时另行回车确认。仅缺少可用 Node/npm 时才通过 Homebrew 准备 node，再由 npm 安装所需的官方包。'
          codegraph_intro_line body '5、没有可确认的官方 CodeGraph Brew 公式；不会猜测同名 formula 或第三方 tap，不修改 Shell 配置和网络代理。'
          codegraph_intro_line body '6、日志为系统临时目录中的 JobsTerminalOpener-CodeGraph.*；按 Ctrl+C 可取消。'
          [[ -t 0 ]] || { print -u2 -r -- '✖ 当前没有可交互输入，请在 Terminal 中重新执行。'; exit 1; }
          IFS= read -r "answer?$(codegraph_prompt_render '👉 已了解用途与影响，直接回车更新；输入任意内容后回车跳过，或按 Ctrl+C 取消：')" || exit 1
          if [[ -n "$answer" ]]; then
            codegraph_console_line 'ℹ 已跳过代码地图更新。'
            exit 0
          fi
        }
        # 确认后建立独立日志，所有环境覆盖均限定当前子进程。
        codegraph_initialize_runtime() {
          setopt NO_NOMATCH
          codegraph_configure_output_mode
          CODEGRAPH_LOG_FILE="$(/usr/bin/mktemp "${TMPDIR:-/tmp}/JobsTerminalOpener-CodeGraph.XXXXXX")" || exit 1
          export CODEGRAPH_DIR=.codegraph CODEGRAPH_TELEMETRY=0 DO_NOT_TRACK=1
          export CODEGRAPH_NO_DOWNLOAD=1 CODEGRAPH_NO_WATCH=0
          export NODE_DISABLE_COMPILE_CACHE=1 NO_COLOR=1 FORCE_COLOR=0
          export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1
          export HOMEBREW_NO_ANALYTICS=1
          codegraph_log "ℹ 日志：$CODEGRAPH_LOG_FILE"
          codegraph_log "ℹ CodeGraph 上游仓库：$CODEGRAPH_UPSTREAM_URL" || codegraph_stop 'CodeGraph 来源无法写入日志'
        }
        # 只向本次独立日志写入纯文本，避免 ANSI 控制码污染排查内容。
        codegraph_log_raw() {
          print -r -- "$1" >> "$CODEGRAPH_LOG_FILE"
        }
        # 同步纯文本日志与按终端能力格式化的运行提示。
        codegraph_log() {
          codegraph_log_raw "$*" || return 1
          codegraph_console_line "$*"
        }
        # 给出具体阻塞层级并停止，保留外部命令的非零状态。
        codegraph_stop() {
          codegraph_log "✖ $1；日志：$CODEGRAPH_LOG_FILE"
          exit "${2:-1}"
        }
        # 透传业务与日志写入失败，不用管道最后一项掩盖真实错误。
        codegraph_run_logged() {
          local -a results
          codegraph_log "▶ 执行：${(j: :)${(q)@}}"
          "$@" 2>&1 | /usr/bin/tee -a "$CODEGRAPH_LOG_FILE"
          results=( "${pipestatus[@]}" )
          (( results[1] == 0 )) || return "${results[1]}"
          (( results[2] == 0 )) || return "${results[2]}"
        }
        # 固定到目标的真实路径，拒绝让地图符号链接把写入带到其它项目。
        codegraph_check_target() {
          local map_entry=""
          [[ -n "$CODEGRAPH_TARGET_DIRECTORY" && -d "$CODEGRAPH_TARGET_DIRECTORY" ]] || codegraph_stop "目标目录不存在：$CODEGRAPH_TARGET_DIRECTORY"
          cd -P -- "$CODEGRAPH_TARGET_DIRECTORY" || codegraph_stop "无法进入目标目录：$CODEGRAPH_TARGET_DIRECTORY"
          CODEGRAPH_TARGET_DIRECTORY="$PWD"
          [[ ! -L "$PWD/.codegraph" ]] || codegraph_stop '目标 .codegraph 是符号链接，已停止以免写入其它位置'
          [[ ! -e "$PWD/.codegraph" || -d "$PWD/.codegraph" ]] || codegraph_stop '目标 .codegraph 已存在但不是目录'
          for map_entry in "$PWD/.codegraph"/*(DN); do
            [[ ! -L "$map_entry" ]] || codegraph_stop "地图直属条目是符号链接，已停止以免数据库、锁文件或内部配置写到其它位置：$map_entry"
          done
          [[ -x /usr/bin/plutil ]] || codegraph_stop '缺少 macOS plutil，无法核对地图 JSON 结果'
          [[ "$(print -r -- '{"health":true}' | /usr/bin/plutil -extract health raw -o - - 2>> "$CODEGRAPH_LOG_FILE")" == true ]] || codegraph_stop '系统 plutil 无法解析 JSON，停止地图操作'
          [[ -x /usr/bin/sqlite3 ]] && /usr/bin/sqlite3 -batch -init /dev/null -version >> "$CODEGRAPH_LOG_FILE" 2>&1 || codegraph_stop '系统 SQLite 不可用，无法在不访问父项目的前提下核对地图数据库'
          [[ "$(/usr/bin/sqlite3 -batch -readonly -init /dev/null :memory: 'SELECT 1;' 2>> "$CODEGRAPH_LOG_FILE")" == 1 ]] || codegraph_stop '系统 SQLite 只读查询失败，停止地图操作'
          codegraph_log '✔ 地图校验工具：SQLite 只读接口、plutil JSON 解析健康。'
        }
        # 每个安装上游均给出实际执行结果，诊断失败不等于本次地图运行依赖失败。
        codegraph_health_probe() {
          local label="$1" result=0
          shift
          if [[ -z "${1:-}" ]]; then
            codegraph_log "⚠ 体检：$label 缺失；本次未使用的安装上游不会自动安装。"
            return 0
          fi
          "$@" >> "$CODEGRAPH_LOG_FILE" 2>&1 || result=$?
          if (( result == 0 )); then
            codegraph_log "✔ 体检：$label 可用（$1）。"
          else
            codegraph_log "✖ 体检：$label 不可用（$1，退出码 $result）；需要该层时必须先修复。"
          fi
        }
        # Homebrew doctor 的非零退出表示维护诊断，不能单独推断 Homebrew 本体不可用。
        codegraph_homebrew_doctor_probe() {
          local brew_bin="$1" result=0
          "$brew_bin" doctor >> "$CODEGRAPH_LOG_FILE" 2>&1 || result=$?
          if (( result == 0 )); then
            codegraph_log "✔ 体检：Homebrew doctor 未发现维护诊断（$brew_bin）。"
          else
            codegraph_log "⚠ 体检：Homebrew doctor 报告维护诊断（$brew_bin，退出码 $result）；Homebrew 配置仍可用，本次依赖继续按实际 Node/npm 健康检查判断。"
          fi
        }
        # 在子 Shell 内检查完整安装链，避免探测失败的 Node 候选污染业务 PATH。
        codegraph_report_toolchain_health() {
          codegraph_probe_toolchain_health || codegraph_stop '必需运行工具体检失败，停止地图操作'
        }
        # 隔离只读探测中为 Node/npm 候选临时调整的 PATH。
        codegraph_probe_toolchain_health() (
          local brew_bin="" selector_bin="$(command -v xcode-select 2>/dev/null)"
          local xcrun_bin="$(command -v xcrun 2>/dev/null)" developer_path="" clang_bin=""
          codegraph_log '━━━━━━━━━━ 工具链健康体检 ━━━━━━━━━━'
          codegraph_log "✔ 体检：CodeGraph 版本与 init/index/sync/status 接口可用（$CODEGRAPH_BIN）。"
          /bin/zsh -f -c 'print -r -- "$ZSH_VERSION"' >> "$CODEGRAPH_LOG_FILE" 2>&1 || codegraph_stop 'zsh 运行时体检失败'
          codegraph_log '✔ 体检：zsh 运行时、SQLite 和 JSON 校验工具可用。'
          codegraph_health_probe bash /bin/bash --version
          codegraph_health_probe curl "$(command -v curl 2>/dev/null)" --version
          codegraph_health_probe Git "$(command -v git 2>/dev/null)" --version
          if [[ -n "$selector_bin" && -n "$xcrun_bin" ]] &&
             developer_path="$("$selector_bin" -p 2>> "$CODEGRAPH_LOG_FILE")" && [[ -d "$developer_path" ]] &&
             clang_bin="$("$xcrun_bin" --find clang 2>> "$CODEGRAPH_LOG_FILE")" && [[ -x "$clang_bin" ]] &&
             "$clang_bin" --version >> "$CODEGRAPH_LOG_FILE" 2>&1; then
            codegraph_log "✔ 体检：Command Line Tools 可用（$developer_path）。"
          else
            codegraph_log '⚠ 体检：Command Line Tools 缺失或不可用；安装链需要该层时停止并提示修复。'
          fi
          if brew_bin="$(jobs_brew_find)"; then
            JOBS_HOMEBREW_BIN="$brew_bin"
            codegraph_health_probe 'Homebrew 配置' "$brew_bin" config
            codegraph_homebrew_doctor_probe "$brew_bin"
          else
            JOBS_HOMEBREW_BIN=""
            codegraph_log '⚠ 体检：Homebrew 缺失或版本/前缀检查失败；健康 CodeGraph 可继续使用。'
          fi
          if codegraph_with_node_runtime codegraph_node_npm_ok; then
            codegraph_log "✔ 体检：Node.js 执行 JS、npm 版本/前缀/全局目录均可用（$CODEGRAPH_NODE_BIN / $CODEGRAPH_NPM_BIN）。"
          else
            codegraph_log '⚠ 体检：未找到能实际执行的 Node.js / npm 组合；已通过复检的 CodeGraph 可继续使用。'
          fi
          codegraph_log 'ℹ 体检结束；上游诊断不会升级健康工具，完整输出见本次日志。'
        )
        # 版本与所需 CLI 接口都可执行才复用，健康探测禁止 shim 隐式下载。
        codegraph_candidate_ok() {
          local candidate="$1"
          [[ -n "$candidate" && -x "$candidate" ]] || return 1
          "$candidate" --version >> "$CODEGRAPH_LOG_FILE" 2>&1 || return 1
          "$candidate" init --help >> "$CODEGRAPH_LOG_FILE" 2>&1 || return 1
          "$candidate" index --help >> "$CODEGRAPH_LOG_FILE" 2>&1 || return 1
          "$candidate" sync --help >> "$CODEGRAPH_LOG_FILE" 2>&1 || return 1
          "$candidate" status --help >> "$CODEGRAPH_LOG_FILE" 2>&1 || return 1
        }
        # 复用当前命令或既有用户安装，避免因 PATH 未加载就重复安装。
        codegraph_find_cli() {
          local candidate=""
          local -aU candidates=( "$CODEGRAPH_PREFIX/bin/codegraph" "$(command -v codegraph 2>/dev/null)"
            /opt/homebrew/bin/codegraph /usr/local/bin/codegraph "$HOME/.local/bin/codegraph"
            "$HOME/.npm-global/bin/codegraph" "${JOBS_HOMEBREW_INSTALL_PREFIX:-$HOME/.local/homebrew}/bin/codegraph"
            "$HOME/.homebrew/bin/codegraph" )
          for candidate in "${candidates[@]}"; do
            if codegraph_candidate_ok "$candidate"; then
              CODEGRAPH_BIN="$candidate"
              return 0
            fi
          done
          return 1
        }
        # CLI 缺失时明确说明实际安装通道，只有直接回车才开始修复依赖链。
        codegraph_confirm_installation() {
          local answer=""
          codegraph_log '⚠ 未发现健康 CodeGraph；实际依赖链为 CodeGraph → npm/Node.js → Homebrew → bash/curl/Command Line Tools。'
          codegraph_log "ℹ 安装来源：npm @colbymchenry/codegraph（按出口地区选源）；目标：$CODEGRAPH_PREFIX"
          codegraph_log 'ℹ 健康组件会复用；仅缺失或损坏的组件修复一次。Homebrew 缺失时仍需选择系统目录或用户目录。'
          IFS= read -r "answer?$(codegraph_prompt_render '👉 按回车确认安装缺失组件；输入任意内容后回车取消，或按 Ctrl+C 取消：')" || exit 1
          if [[ -n "$answer" ]]; then
            codegraph_log 'ℹ 已取消安装，未更新代码地图。'
            exit 0
          fi
        }
        # 体检本次安装真正依赖的系统引导层；CLT 安装请求后停止并等待人工完成。
        codegraph_check_installation_tools() {
          local curl_bin="$(command -v curl 2>/dev/null)" selector_bin="$(command -v xcode-select 2>/dev/null)"
          local xcrun_bin="$(command -v xcrun 2>/dev/null)" clang_bin="" developer_path=""
          [[ -x /bin/bash ]] && /bin/bash --version >> "$CODEGRAPH_LOG_FILE" 2>&1 || codegraph_stop '系统 bash 不可用，无法引导 Homebrew'
          [[ -n "$curl_bin" ]] && "$curl_bin" --version >> "$CODEGRAPH_LOG_FILE" 2>&1 || codegraph_stop 'curl 不可用，请先修复系统下载工具'
          [[ -n "$selector_bin" && -n "$xcrun_bin" ]] || codegraph_stop '缺少 xcode-select/xcrun，请先准备 Apple Command Line Tools'
          developer_path="$("$selector_bin" -p 2>> "$CODEGRAPH_LOG_FILE")"
          clang_bin="$("$xcrun_bin" --find clang 2>> "$CODEGRAPH_LOG_FILE")"
          if [[ -z "$developer_path" || ! -d "$developer_path" || -z "$clang_bin" || ! -x "$clang_bin" ]] ||
             ! "$clang_bin" --version >> "$CODEGRAPH_LOG_FILE" 2>&1; then
            codegraph_log '⚠ Command Line Tools 不可用，将请求系统安装；安装完成后请重新点击本入口。'
            codegraph_run_logged "$selector_bin" --install || codegraph_stop '系统未能启动 Command Line Tools 安装'
            codegraph_stop 'Command Line Tools 尚未就绪，本次未继续安装下游组件'
          fi
          codegraph_log '✔ bash、curl 和 Command Line Tools 健康检查通过。'
        }
        # 只复用或安装 Homebrew，不更新公式元数据、不写用户启动配置。
        codegraph_ensure_homebrew() {
          if ! JOBS_HOMEBREW_BIN="$(jobs_brew_find)"; then
            codegraph_log '━━━━━━━━━━ 来源｜Homebrew ━━━━━━━━━━'
            codegraph_log '📥 系统安装器：https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh'
            codegraph_log '📥 用户目录来源：https://github.com/Homebrew/brew.git（官方最新稳定发布）'
            jobs_brew_choose_installation || codegraph_stop 'Homebrew 安装路径选择已取消'
            case "$JOBS_HOMEBREW_INSTALL_MODE" in
              system) jobs_brew_install_system || codegraph_stop '系统目录 Homebrew 安装失败' ;;
              user) jobs_brew_install_user || codegraph_stop '用户目录 Homebrew 安装失败' ;;
              *) codegraph_stop 'Homebrew 安装路径选择无效' ;;
            esac
          fi
          jobs_brew_activate || codegraph_stop 'Homebrew 当前进程环境激活失败'
          codegraph_run_logged "$JOBS_HOMEBREW_BIN" --version || codegraph_stop 'Homebrew 版本检查失败'
          codegraph_run_logged "$JOBS_HOMEBREW_BIN" config || codegraph_stop 'Homebrew 配置检查失败'
          if ! codegraph_run_logged "$JOBS_HOMEBREW_BIN" doctor; then
            codegraph_log '⚠ Homebrew doctor 有诊断提示；用户前缀或无关公式警告不等于本次依赖不可用，继续按实际 Node/npm 健康检查判断。'
          fi
        }
        # 用真实 JavaScript 验证宿主 Node 能启动，CLI 会另外复检自己的命令。
        codegraph_node_ok() {
          local node_bin="$1"
          [[ -x "$node_bin" ]] || return 1
          "$node_bin" --version >> "$CODEGRAPH_LOG_FILE" 2>&1 || return 1
          "$node_bin" -e 'require("node:fs"); require("node:path");' >> "$CODEGRAPH_LOG_FILE" 2>&1
        }
        # 只有 npm 安装分支需要同一运行时目录内的 npm。
        codegraph_node_npm_ok() {
          local npm_bin="${1:h}/npm"
          [[ -x "$npm_bin" ]] || return 1
          "$npm_bin" --version >> "$CODEGRAPH_LOG_FILE" 2>&1 || return 1
          "$npm_bin" config get prefix >> "$CODEGRAPH_LOG_FILE" 2>&1 || return 1
          "$npm_bin" root --global >> "$CODEGRAPH_LOG_FILE" 2>&1 || return 1
          CODEGRAPH_NPM_BIN="$npm_bin"
        }
        # 逐个用实际业务复检候选。活动公式可用时，依然能绕过失效的全局 bin 链接。
        codegraph_with_node_runtime() {
          local probe="$1" original_path="$PATH" brew_bin="" formula="" prefix="" node_bin=""
          local -aU candidates=( "${(@f)$(whence -ap node 2>/dev/null)}" )
          local -a formulas=( node )
          if brew_bin="$(jobs_brew_find)"; then
            for formula in "${(@f)$("$brew_bin" list --formula 2>> "$CODEGRAPH_LOG_FILE")}"; do
              [[ "$formula" != node@<-> ]] || formulas+=( "$formula" )
            done
            for formula in "${formulas[@]}"; do
              prefix="$("$brew_bin" --prefix "$formula" 2>> "$CODEGRAPH_LOG_FILE")" || continue
              [[ "$prefix" != /* ]] || candidates+=( "$prefix/bin/node" )
            done
          fi
          for node_bin in "${candidates[@]}"; do
            [[ "$node_bin" == /* && -x "$node_bin" ]] || continue
            export PATH="${node_bin:h}:$original_path"
            rehash
            if codegraph_node_ok "$node_bin" && "$probe" "$node_bin"; then
              CODEGRAPH_NODE_BIN="$node_bin"
              return 0
            fi
          done
          export PATH="$original_path"
          rehash
          return 1
        }
        # 缺失或损坏的 Node/npm 只通过已体检的 Homebrew 修复一次并立即复检。
        codegraph_ensure_node_npm() {
          local node_prefix="" operation=install
          if codegraph_with_node_runtime codegraph_node_npm_ok; then
            codegraph_log "✔ 复用健康 Node/npm：$CODEGRAPH_NODE_BIN / $CODEGRAPH_NPM_BIN"
            return 0
          fi
          "$JOBS_HOMEBREW_BIN" list --versions node >> "$CODEGRAPH_LOG_FILE" 2>&1 && operation=reinstall
          codegraph_log '━━━━━━━━━━ 来源｜Node.js / npm ━━━━━━━━━━'
          codegraph_log "📥 来源：Homebrew 官方 node 公式；动作：$operation；包版本和下载地址由 Homebrew 解析"
          jobs_brew_via_route codegraph_run_logged "$JOBS_HOMEBREW_BIN" "$operation" node || codegraph_stop 'Homebrew Node.js 安装或修复失败'
          node_prefix="$("$JOBS_HOMEBREW_BIN" --prefix node 2>> "$CODEGRAPH_LOG_FILE")" || codegraph_stop '无法读取 node 安装前缀'
          [[ "$node_prefix" == /* && -d "$node_prefix" ]] || codegraph_stop 'node 返回了无效安装前缀'
          CODEGRAPH_NODE_BIN="$node_prefix/bin/node"
          export PATH="$node_prefix/bin:$PATH"
          rehash
          if ! codegraph_node_ok "$CODEGRAPH_NODE_BIN" || ! codegraph_node_npm_ok "$CODEGRAPH_NODE_BIN"; then
            codegraph_stop 'Node/npm 安装后复检失败；停止，不反复安装'
          fi
          codegraph_log '✔ Node/npm 安装后健康检查通过。'
        }
        # 官方 npm 包写入用户独立前缀，保留其它全局安装且不修改 npm 配置。
        # 仅解析公网出口地区，不输出或保存 IP。
        jobs_download_region() {
          local trace code=0
          JOBS_ROUTE_REGION="${JOBS_DOWNLOAD_REGION:-}"
          if [ -z "$JOBS_ROUTE_REGION" ]; then
            trace="$(curl -q -fsS --proto '=https' --connect-timeout 2 --max-time 3 --max-filesize 4096 \
              https://www.cloudflare.com/cdn-cgi/trace 2>/dev/null)" || code=$?
            [ "$code" -lt 128 ] || return "$code"
            if [ "$code" -eq 0 ]; then
              JOBS_ROUTE_REGION="$(printf '%s\n' "$trace" | LC_ALL=C awk '/^loc=/{n++; if ($0 ~ /^loc=[A-Z][A-Z]$/) c=substr($0,5)} END{if (n==1) print c}')"
            fi
          fi
          case "$JOBS_ROUTE_REGION" in
            CN|cn) JOBS_ROUTE_REGION=CN ;;
            XX|T1|'') JOBS_ROUTE_REGION=unknown ;;
            [A-Z][A-Z]|overseas|OVERSEAS) JOBS_ROUTE_REGION=overseas ;;
            *) JOBS_ROUTE_REGION=unknown ;;
          esac
        }
        # 只查询公网出口地区。包索引做小流量传输探测，失败不重放安装命令。
        jobs_package_source() {
          local official="$1" mirror="$2" probe="$3" region
          local origin rate best=0 code
          JOBS_PACKAGE_SOURCE=''
          command -v curl >/dev/null 2>&1 || return 0
          jobs_download_region || return $?
          region="$JOBS_ROUTE_REGION"
          case "$region" in CN) set -- "$mirror" "$official" ;; *) set -- "$official" ;; esac
          for origin in "$@"; do
            code=0
            rate="$( { curl -q -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 2 --max-time 4 \
              --max-filesize 1048576 --speed-limit 32768 --speed-time 3 \
              --write-out '\n%{http_code} %{size_download} %{speed_download} %{time_starttransfer}\n' \
              "$origin/$probe" 2>/dev/null || printf '\nFAILED %s\n' "$?"; } | LC_ALL=C awk '
                /"name"[[:space:]]*:/ || /<a [^>]*href=.*(whl|tar\.gz)/ || /^v[0-9]+\.[0-9]+\.[0-9]+/ {valid=1}
                END{if ($1=="FAILED") exit $2; if (valid && $1==200 && $2>0 && $3>0) print int(($2<16384 && $4<1) ? 65536 : $3)}')" || code=$?
            [ "$code" -lt 128 ] || return "$code"
            [ "$code" -eq 0 ] || continue
            case "$rate" in ''|*[!0-9]*) continue ;; esac
            if [ "$rate" -gt "$best" ]; then best="$rate"; JOBS_PACKAGE_SOURCE="$origin"; fi
            if [ "$rate" -ge 32768 ]; then break; fi
          done
          if [ -n "$JOBS_PACKAGE_SOURCE" ] && [ -t 2 ] && [ -z "${NO_COLOR+x}" ] && [ "${TERM:-dumb}" != dumb ] &&
             [ "${PLAIN_OUTPUT:-0}" != 1 ] && [ "${IS_SOURCETREE_RUNTIME:-0}" != 1 ] &&
             ! env | LC_ALL=C grep -iE '^(SOURCETREE|SOURCE_TREE)' >/dev/null; then
            printf '下载出口 %s · \033[34;4m%s\033[0m\n' "$region" "$JOBS_PACKAGE_SOURCE" >&2
          else
            printf '下载出口 %s · %s\n' "$region" "${JOBS_PACKAGE_SOURCE:-未取得有效样本，沿用原配置}" >&2
          fi
        }
        # 显式源、认证和离线设置留给包管理器处理。当前进程只传递已验证的公开源。
        jobs_npm_source() {
          local package="$1" npm_cli="${2:-npm}" settings
          JOBS_PACKAGE_SOURCE=''
          [ -z "${npm_config_registry+x}${NPM_CONFIG_REGISTRY+x}${YARN_NPM_REGISTRY_SERVER+x}${COREPACK_NPM_REGISTRY+x}${NPM_TOKEN+x}${NODE_AUTH_TOKEN+x}" ] || return 0
          [ ! -f .yarnrc.yml ] && [ ! -f .yarnrc ] || return 0
          settings="$("$npm_cli" config list 2>/dev/null)" || return 0
          if printf '%s\n' "$settings" | LC_ALL=C grep -Ei '^[^;]*(registry|_auth|token|offline|proxy)[[:space:]]*=' >/dev/null; then return 0; fi
          jobs_package_source https://registry.npmjs.org https://registry.npmmirror.com "$package/latest"
        }
        codegraph_install_cli() {
          [[ ! -L "$CODEGRAPH_PREFIX" ]] || codegraph_stop "CodeGraph 安装前缀是符号链接：$CODEGRAPH_PREFIX"
          codegraph_log '━━━━━━━━━━ 来源｜CodeGraph ━━━━━━━━━━'
          codegraph_log '📦 包：@colbymchenry/codegraph@latest（官方 scoped npm 包）'
          jobs_npm_source '@colbymchenry%2fcodegraph' "$CODEGRAPH_NPM_BIN" || return $?
          local -a registry_args=()
          CODEGRAPH_NPM_REGISTRY="$JOBS_PACKAGE_SOURCE"
          [[ -z "$CODEGRAPH_NPM_REGISTRY" ]] || registry_args=(--registry "$CODEGRAPH_NPM_REGISTRY/")
          codegraph_log "📥 Registry：${CODEGRAPH_NPM_REGISTRY:-沿用 npm 配置}；目标：$CODEGRAPH_PREFIX"
          codegraph_run_logged "$CODEGRAPH_NPM_BIN" ping "${registry_args[@]}" --fetch-retries=1 --fetch-timeout=30000 || codegraph_stop 'npm Registry 不可用，未开始安装 CodeGraph'
          codegraph_run_logged "$CODEGRAPH_NPM_BIN" install --global --prefix "$CODEGRAPH_PREFIX" "${registry_args[@]}" --include=optional --engine-strict --fetch-retries=1 --fetch-timeout=60000 '@colbymchenry/codegraph@latest' || codegraph_stop 'CodeGraph 官方 npm 包安装失败'
          CODEGRAPH_BIN="$CODEGRAPH_PREFIX/bin/codegraph"
          export PATH="$CODEGRAPH_PREFIX/bin:$PATH"
          rehash
          codegraph_candidate_ok "$CODEGRAPH_BIN" || codegraph_stop 'CodeGraph 安装后版本或 CLI 接口复检失败；停止，不反复安装'
          codegraph_log "✔ CodeGraph 安装后健康检查通过：$CODEGRAPH_BIN"
        }
        # 已有健康 CLI 只用于更新地图；缺失时才进入经确认的完整安装链。
        codegraph_ensure_cli() {
          if codegraph_find_cli || codegraph_with_node_runtime codegraph_find_cli; then
            if [[ -n "$CODEGRAPH_NODE_BIN" ]]; then
              codegraph_log "ℹ CodeGraph 使用已安装的 Node.js：$CODEGRAPH_NODE_BIN"
            fi
            codegraph_log "✔ 复用健康 CodeGraph：$CODEGRAPH_BIN"
            return 0
          fi
          codegraph_confirm_installation
          codegraph_check_installation_tools
          codegraph_ensure_homebrew
          codegraph_ensure_node_npm
          if codegraph_find_cli; then
            codegraph_log "✔ 复用健康 CodeGraph：$CODEGRAPH_BIN"
          else
            codegraph_install_cli
          fi
        }
        # 仅在更新结果通过校验后向终端展示分层状态。
        codegraph_render_status_json() {
          local formatted_status=""
          formatted_status="$(/usr/bin/plutil -p - <<< "$CODEGRAPH_STATUS_JSON" 2>> "$CODEGRAPH_LOG_FILE")" || codegraph_stop 'CodeGraph 状态 JSON 格式化失败'
          codegraph_console_line '━━━━━━━━━━ 代码地图状态（格式化显示）━━━━━━━━━━'
          print -r -- "$formatted_status"
        }
        # 原始 JSON 和 stderr 直接落盘，保留校验失败时的诊断信息。
        codegraph_read_status() {
          local log_heading="$1" command_result=0
          CODEGRAPH_STATUS_JSON="$("$CODEGRAPH_BIN" status --json "$CODEGRAPH_TARGET_DIRECTORY" 2>> "$CODEGRAPH_LOG_FILE")"
          command_result=$?
          (( command_result == 0 )) || codegraph_stop 'CodeGraph 状态读取失败' "$command_result"
          codegraph_log_raw "━━━━━━━━━━ $log_heading ━━━━━━━━━━" && codegraph_log_raw "$CODEGRAPH_STATUS_JSON" || codegraph_stop 'CodeGraph 状态 JSON 无法写入日志'
        }
        # 将绝对路径编码成 SQLite file URI，仅用于稳定 WAL 数据库的静态校验。
        codegraph_immutable_database_uri() {
          local source_path="$1" encoded_path="" character="" byte_value="" index=1
          local LC_ALL=C
          while (( index <= ${#source_path} )); do
            character="${source_path[index]}"
            case "$character" in
              [A-Za-z0-9/._~-]) encoded_path+="$character" ;;
              *)
                printf -v byte_value '%02X' "'$character"
                encoded_path+="%$byte_value"
                ;;
            esac
            (( index++ ))
          done
          print -r -- "file://$encoded_path?immutable=1"
        }
        # 没有事务 sidecar 时，WAL 头会让普通 SQLite 只读连接尝试创建共享内存文件。
        codegraph_is_checkpointed_wal_database() {
          local database_path="$1" header_versions="" read_version="" write_version=""
          header_versions="$(LC_ALL=C /usr/bin/od -An -t u1 -j 18 -N 2 "$database_path" 2>> "$CODEGRAPH_LOG_FILE")" || return 1
          read -r read_version write_version <<< "$header_versions"
          [[ "$read_version" == 2 && "$write_version" == 2 ]]
        }
        # 只读检查精确目标数据库，避免 CLI 对残缺数据库向上回退并打开父项目。
        codegraph_require_target_schema() {
          local database_path="$CODEGRAPH_TARGET_DIRECTORY/.codegraph/codegraph.db" schema_result="" immutable_uri="" quick_check=""
          [[ -f "$database_path" ]] || codegraph_stop '目标地图数据库尚未生成，未读取可能属于父项目的状态'
          if ! schema_result="$(/usr/bin/sqlite3 -batch -readonly -init /dev/null "$database_path" "SELECT 1 FROM sqlite_master WHERE type='table' AND name='nodes' LIMIT 1;" 2>> "$CODEGRAPH_LOG_FILE")"; then
            if [[ -e "$database_path-wal" || -e "$database_path-shm" || -e "$database_path-journal" ]]; then
              codegraph_stop '目标地图数据库存在 WAL/journal sidecar，可能仍在写入，请稍后重试'
            fi
            codegraph_is_checkpointed_wal_database "$database_path" || codegraph_stop '目标地图数据库无法只读校验，请先排查数据库损坏或锁定问题'
            immutable_uri="$(codegraph_immutable_database_uri "$database_path")" || codegraph_stop '无法生成目标地图数据库的只读校验 URI'
            quick_check="$(/usr/bin/sqlite3 -batch -readonly -init /dev/null "$immutable_uri" 'PRAGMA quick_check;' 2>> "$CODEGRAPH_LOG_FILE")" || codegraph_stop '目标地图数据库 immutable 静态校验失败，请先排查数据库损坏'
            [[ "$quick_check" == ok ]] || codegraph_stop '目标地图数据库完整性校验失败，保留原文件且不访问父项目地图'
            schema_result="$(/usr/bin/sqlite3 -batch -readonly -init /dev/null "$immutable_uri" "SELECT 1 FROM sqlite_master WHERE type='table' AND name='nodes' LIMIT 1;" 2>> "$CODEGRAPH_LOG_FILE")" || codegraph_stop '目标地图数据库 immutable 静态校验失败，请先排查数据库损坏'
            codegraph_log 'ℹ 目标地图数据库为无 sidecar 的 WAL 文件，已用 immutable 静态只读校验。'
          fi
          [[ "$schema_result" == 1 ]] || codegraph_stop '目标数据库缺少 CodeGraph nodes 表，保留原文件且不访问父项目地图'
        }
        # 用系统 JSON 解析器读取必需字段，缺失或格式错误就停止。
        codegraph_status_field() {
          /usr/bin/plutil -extract "$1" raw -o - - <<< "$CODEGRAPH_STATUS_JSON" 2>/dev/null
        }
        # 检查项目身份、输出位置和是否已有重建在进行。
        codegraph_validate_target_status() {
          local initialized="" project_path="" index_path=""
          initialized="$(codegraph_status_field initialized)" || codegraph_stop 'JSON 缺少 initialized 字段'
          project_path="$(codegraph_status_field projectPath)" || codegraph_stop 'JSON 缺少 projectPath 字段'
          index_path="$(codegraph_status_field indexPath)" || codegraph_stop 'JSON 缺少 indexPath 字段'
          [[ "$initialized" == true && "$project_path" == "$CODEGRAPH_TARGET_DIRECTORY" && "$index_path" == "$CODEGRAPH_TARGET_DIRECTORY/.codegraph" ]] || codegraph_stop '地图项目身份或输出位置不匹配，未继续处理其它目录'
          if [[ "$(codegraph_status_field rebuildInProgress)" == true ]]; then
            codegraph_stop '目标地图正在重建，请稍后重试'
          fi
        }
        # 核验没有待处理任务；文件解析告警单独显示覆盖范围。
        codegraph_validate_updated_status() {
          local last_indexed="" index_state="" field="" count="" parse_errors=""
          codegraph_validate_target_status
          last_indexed="$(codegraph_status_field lastIndexed)" || codegraph_stop 'JSON 缺少索引时间'
          index_state="$(codegraph_status_field index.state)" || codegraph_stop 'JSON 缺少索引完整状态'
          [[ -n "$last_indexed" && "$last_indexed" != null ]] || codegraph_stop '地图索引尚未生成有效的索引时间'
          if [[ "$(codegraph_status_field index.reindexRecommended)" == true ]]; then
            codegraph_stop '地图仍由旧版引擎生成，重建结果未通过核验'
          fi
          for field in pendingChanges.added pendingChanges.modified pendingChanges.removed index.pendingRefs; do
            count="$(codegraph_status_field "$field")" || codegraph_stop "JSON 缺少索引核验字段：$field"
            [[ "$count" == 0 ]] || codegraph_stop "地图仍存在待处理变更或引用：$field=$count"
          done
          if count="$(codegraph_status_field index.filesNeedingReindex)"; then
            [[ "$count" == 0 ]] || codegraph_stop "地图仍有 $count 个文件待重新索引"
          fi
          parse_errors="$(codegraph_status_field index.filesWithParseErrors)" || parse_errors=0
          [[ "$parse_errors" == <-> ]] || codegraph_stop 'JSON 索引解析错误计数无效'
          [[ "$index_state" == complete ]] || codegraph_stop "地图索引未完成（状态：$index_state；文件解析告警：$parse_errors）"
          if [[ "$parse_errors" != 0 ]]; then
            codegraph_log "⚠ 仍有 $parse_errors 个文件无法解析，地图覆盖不完整。可在目标目录运行 codegraph files --json 查看文件与错误。"
          fi
        }
        # 按目标状态执行首次建图、增量同步或 CLI 原生全量重建。
        codegraph_update_target_map() {
          local command_result=0 map_action=sync index_state=""
          if [[ -f "$CODEGRAPH_TARGET_DIRECTORY/.codegraph/codegraph.db" ]]; then
            codegraph_require_target_schema
            codegraph_read_status '更新前项目身份校验原始 JSON'
            codegraph_validate_target_status
            index_state="$(codegraph_status_field index.state)"
            if [[ "$(codegraph_status_field index.reindexRecommended)" == true ]]; then
              map_action=index
              codegraph_log 'ℹ 检测到旧版引擎索引，将使用当前 CodeGraph 全量重建。'
            elif [[ "$index_state" == partial || "$index_state" == failed || "$index_state" == indexing ]]; then
              map_action=index
              codegraph_log "ℹ 检测到未完成的索引（$index_state），将使用当前 CodeGraph 全量重建。"
            fi
            codegraph_run_logged "$CODEGRAPH_BIN" "$map_action" "$CODEGRAPH_TARGET_DIRECTORY" < /dev/null || command_result=$?
          else
            codegraph_run_logged "$CODEGRAPH_BIN" init --yes "$CODEGRAPH_TARGET_DIRECTORY" || command_result=$?
          fi
          (( command_result == 0 )) || codegraph_stop '代码地图命令执行失败' "$command_result"
          codegraph_require_target_schema
          codegraph_read_status 'CodeGraph 状态原始 JSON'
          codegraph_validate_updated_status
          codegraph_render_status_json
          codegraph_log "✔ 代码地图更新完成：$CODEGRAPH_TARGET_DIRECTORY/.codegraph；日志：$CODEGRAPH_LOG_FILE"
        }
        # 先确认再准备环境，只有依赖健康才允许写入目标地图。
        main() {
          show_script_intro_and_wait # 首先展示用途与影响并等待回车。
          codegraph_initialize_runtime # 确认后建立独立日志和进程内环境。
          codegraph_check_target # 固定目标并拒绝跨目录地图引用。
          codegraph_ensure_cli # 复用健康 CLI 或经确认安装缺失依赖。
          codegraph_report_toolchain_health # 每次只读体检完整链，必需运行层失败即停止。
          codegraph_update_target_map # 仅更新当前目标地图并核验结果。
        }
        """# + "\n" + codeGraphHomebrewCommand() + "\nmain \"$@\""
    }

    // 为 Terminal 的交互命令提供 Homebrew 安装路径选择。
    func codeGraphHomebrewCommand() -> String {
        #"""
        # >>> Jobs Homebrew install choice >>>
        # 输出安装诊断，避免混入返回的命令路径。
        # >>> Jobs Homebrew regional downloads >>>
        # 仅在已决定下载时查出口。响应只取地区码，不记录 IP。
        jobs_brew_region() {
          local region="" trace=""
          trace="$(/usr/bin/curl -q -fsS --proto '=https' --connect-timeout 2 --max-time 3 --max-filesize 4096 \
            https://www.cloudflare.com/cdn-cgi/trace 2>/dev/null)" || trace=""
          region="$(printf '%s\n' "$trace" | LC_ALL=C /usr/bin/awk '/^loc=/{n++; if ($0 ~ /^loc=[A-Z][A-Z]$/) code=substr($0,5)} END{if (n==1) print code}')"
          case "$region" in XX|T1|'') printf '%s\n' unknown ;; *) printf '%s\n' "$region" ;; esac
        }

        # 保留用户环境和 brew.env 中的源、认证、代理与空值，不转发凭据。
        jobs_brew_pinned() {
          local prefix="$1" cfg base="${XDG_CONFIG_HOME:-${HOMEBREW_XDG_CONFIG_HOME:-}}"
          local keys='HOMEBREW_(API_DOMAIN|BOTTLE_DOMAIN|ARTIFACT_DOMAIN(_NO_FALLBACK)?|BREW_GIT_REMOTE|CORE_GIT_REMOTE|NO_INSTALL_FROM_API|CURLRC|CURL_PATH|CURL_SPEED_(TIME|LIMIT)|DOCKER_REGISTRY_(BASIC_AUTH_)?TOKEN|GITHUB_PACKAGES_AUTH)'
          [ -z "${HOMEBREW_API_DOMAIN+x}\
        ${HOMEBREW_BOTTLE_DOMAIN+x}\
        ${HOMEBREW_ARTIFACT_DOMAIN+x}\
        ${HOMEBREW_ARTIFACT_DOMAIN_NO_FALLBACK+x}\
        ${HOMEBREW_CURLRC+x}\
        ${HOMEBREW_CURL_PATH+x}\
        ${HOMEBREW_DOCKER_REGISTRY_TOKEN+x}\
        ${HOMEBREW_DOCKER_REGISTRY_BASIC_AUTH_TOKEN+x}\
        ${HOMEBREW_GITHUB_PACKAGES_AUTH+x}\
        ${HOMEBREW_BREW_GIT_REMOTE+x}\
        ${HOMEBREW_CORE_GIT_REMOTE+x}\
        ${HOMEBREW_NO_INSTALL_FROM_API+x}\
        ${HOMEBREW_CURL_SPEED_TIME+x}\
        ${HOMEBREW_CURL_SPEED_LIMIT+x}" ] || return 0
          if [ -n "$base" ]; then base="$base/homebrew"; else base="$HOME/.homebrew"; fi
          for cfg in /etc/homebrew/brew.env "$prefix/etc/homebrew/brew.env" "$base/brew.env"; do
            [ -e "$cfg" ] || continue
            [ -r "$cfg" ] || return 0
            /usr/bin/grep -Eiq "^[[:space:]]*(export[[:space:]]+)?($keys|(http|https|all|no)_proxy)[[:space:]]*(=|$)" "$cfg" && return 0
          done
          return 1
        }

        # 只采信完整的首段与文件类型。探测样本不写入 Homebrew 缓存。
        jobs_brew_sample() {
          local url="$1" family="$2" sample="$3" stats magic
          shift 3
          case "$url" in
            https://ghcr.io/v2/homebrew/core/*) set -- -H 'Authorization: Bearer QQ==' ;;
            *) set -- ;;
          esac
          stats="$(/usr/bin/curl -q -fsSL --proto '=https' --proto-redir '=https' "--$family" "$@" \
            --connect-timeout 2 --max-time 4 --range 0-65535 --max-filesize 65536 \
            -D "$sample.headers" -o "$sample" -w '%{http_code} %{size_download} %{speed_download}' "$url" 2>/dev/null)" || return 1
          case "$stats" in '206 65536 '*) ;; *) return 1 ;; esac
          LC_ALL=C /usr/bin/grep -Eiq '^content-range:[[:space:]]*bytes 0-65535/[0-9]+[[:space:]]*$' "$sample.headers" || return 1
          magic="$(/usr/bin/od -An -tx1 -N2 "$sample" | /usr/bin/tr -d '[:space:]')"
          case "$url/$magic" in *.json/7b*|*.json/5b*|*.tar.gz/1f8b|*/blobs/sha256:*/1f8b) ;; *) return 1 ;; esac
          stats="${stats##* }"
          printf '%s\n' "${stats%%.*}"
        }

        # 从当前 brew 解析的实际包名和摘要构造等价探测。未识别时仅验证 API。
        jobs_brew_object() {
          local binary="$1" action="$2" item="" filename="" tag="" blob="" cached
          local cache="${HOMEBREW_CACHE:-$HOME/Library/Caches/Homebrew}"
          shift 2
          for cached in "$cache"/api/internal/packages.*.jws.json; do
            [ -f "$cached" ] || continue
            cached="${cached##*/}"
            case "$cached" in *[!a-zA-Z0-9._-]*) continue ;; esac
            mirror_path="api/internal/$cached"
            direct="https://formulae.brew.sh/$mirror_path"
            break
          done
          case "$action" in install|upgrade|reinstall|fetch) ;; *) return 0 ;; esac
          for item in "$@"; do
            case "$item" in --cask|--build-from-source|-s) return 0 ;; -*) item=""; continue ;; *) break ;; esac
          done
          if [ -z "$item" ] && [ "$action" = upgrade ]; then
            item="$("$binary" outdated --formula --quiet 2>/dev/null | /usr/bin/sed -n '1p')" || return 0
          fi
          item="${item#homebrew/core/}"
          case "$item" in ''|-*|*[!a-zA-Z0-9_.@-]*) return 0 ;; esac
          filename="$("$binary" --cache --formula "$item" 2>/dev/null)" || return 0
          filename="${filename##*/}"
          case "$filename" in *[!a-zA-Z0-9_.@-]*) return 0 ;; *--"$item"--*.bottle*.tar.gz) ;; *) return 0 ;; esac
          filename="${filename#*--}"
          tag="${filename%.bottle*}"
          tag="${tag##*.}"
          [ -x /usr/bin/jq ] || return 0
          blob="$("$binary" info --formula --json=v2 "$item" 2>/dev/null | /usr/bin/jq -er --arg tag "$tag" --arg name "$item" '
            .formulae[0] | select(.tap=="homebrew/core" and .name==$name) | .bottle.stable.files[$tag] |
            select(.sha256 | test("^[a-f0-9]{64}$")) | select(.url==("https://ghcr.io/v2/homebrew/core/"+($name | gsub("@";"/"))+"/blobs/sha256:"+ .sha256)) | .url' 2>/dev/null)" || return 0
          direct="$blob"
          mirror_path="${item//@/%40}-${filename#*--}"
        }

        # 同一组 IPv4/IPv6 并行试取。仅明确大陆出口时探测境内镜像，重试也遵守地区限制。
        jobs_brew_routes() (
          [ -z "${ZSH_VERSION:-}" ] || setopt LOCAL_OPTIONS NO_NOMATCH
          local IFS=" " url=""
          local binary="$1" prefix region group groups root family work speed best=0 pid pids="" n=0
          local mirror_path=api/formula.jws.json direct=https://formulae.brew.sh/api/formula.jws.json
          local tuna=https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles ustc=https://mirrors.ustc.edu.cn/homebrew-bottles
          export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ANALYTICS=1 HOMEBREW_API_AUTO_UPDATE_SECS=86400
          prefix="$("$binary" --prefix 2>/dev/null)" || return 1
          case "$prefix" in /*) ;; *) return 1 ;; esac
          if jobs_brew_pinned "$prefix"; then printf '%s\n' pinned; return 0; fi
          for url in "$@"; do
            case "$url" in
              "$binary"|homebrew/core/*|homebrew/cask/*) ;;
              */*|--dry-run|--help) printf '%s\n' pinned; return 0 ;;
            esac
          done
          region="${JOBS_DOWNLOAD_REGION:-$(jobs_brew_region)}"
          groups=direct
          case "$region" in
            CN|cn)
              groups="mirror direct"
              [ -z "${JOBS_BREW_AVOID:-}" ] && [ "${JOBS_BREW_RETRY_ROUND:-1}" = 1 ] || groups=all ;;
          esac
          jobs_brew_object "$@" || return 1
          work="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/jobs-brew-probe.XXXXXXXX")" || return 1
          trap '/bin/rm -f -- "$work"/probe*; /bin/rmdir "$work" 2>/dev/null || :' EXIT
          trap 'exit 130' INT
          trap 'exit 143' TERM
          printf 'Homebrew 出口 %s，探测 %s\n' "$region" "$mirror_path" >&2
          : > "$work/probe0.ok" || return 1
          for group in $(printf '%s\n' "$groups"); do
            pids=""
            for root in official "$tuna" "$ustc"; do
              case "$group/$root" in direct/https:*|mirror/official) continue ;; esac
              [ "$groups" = direct ] || [ "$root" != "${JOBS_BREW_AVOID:-}" ] || continue
              url="$root/$mirror_path"
              [ "$root" != official ] || url="$direct"
              for family in ipv4 ipv6; do
                n=$((n+1))
                (
                  speed="$(jobs_brew_sample "$url" "$family" "$work/probe$n")" || exit 0
                  case "$speed" in ''|*[!0-9]*|0) exit 0 ;; esac
                  printf '%s %s %s\n' "$speed" "$root" "$family" > "$work/probe$n.ok"
                ) &
                pids="$pids $!"
              done
            done
            for pid in $(printf '%s\n' "$pids"); do wait "$pid" || :; done
            best="$(/usr/bin/awk '($1>m){m=$1} END{printf "%.0f",m+0}' "$work"/probe*.ok 2>/dev/null)" || best=0
            [ "$best" -lt 131072 ] || break
            [ "$group" != mirror ] || printf 'Homebrew 首选线路不可用或低于 128 KiB/s，检测备用源。\n' >&2
          done
          [ "$best" -gt 0 ] || return 1
          LC_ALL=C /usr/bin/sort -nr "$work"/probe*.ok
        )
        # 下载配置仅在这次调用有效。原执行器留在当前 Shell，保留停止标记和安装归属。
        jobs_brew_via_route() {
          local jobs_routes="" jobs_family="" jobs_source="" jobs_bps="" jobs_rc="" jobs_result=0
          local jobs_round="${JOBS_BREW_RETRY_ROUND:-1}" jobs_limit=32768 jobs_seconds=25
          local -a jobs_invocation
          jobs_invocation=("$@")
          while [ "$#" -gt 0 ]; do
            case "${1##*/}" in brew) break ;; esac
            shift
          done
          case "${2:-}" in
            update|upgrade|install|fetch|reinstall)
              jobs_routes="$(jobs_brew_routes "$@")" || {
                jobs_result=$?
                case "$jobs_result" in 129|130|143) return "$jobs_result" ;; esac
                printf '%s\n' 'Homebrew 未取得有效样本，沿用原下载配置。' >&2
              }
              ;;
          esac
          if [ -z "$jobs_routes" ] || [ "$jobs_routes" = pinned ]; then
            "${jobs_invocation[@]}"
            return $?
          fi
          case "$jobs_round" in ''|*[!0-9]*) jobs_round=1 ;; esac
          if [ "$jobs_round" -ge 3 ] && [ "$((jobs_round%3))" -eq 0 ]; then
            printf '%s\n' 'Homebrew 本轮使用原下载路径和默认速度限制。' >&2
            "${jobs_invocation[@]}"
            return $?
          fi
          if [ "$jobs_round" -gt 1 ]; then
            jobs_limit=8192
            jobs_seconds=45
            case "$jobs_routes" in *$'\n'*) jobs_routes="${jobs_routes#*$'\n'}" ;; esac
          fi
          IFS=' ' read -r jobs_bps jobs_source jobs_family <<< "${jobs_routes%%$'\n'*}"
          case "$jobs_source" in
            https://mirrors.*)
              local -x HOMEBREW_API_DOMAIN="$jobs_source/api"
              case " $* " in *' --cask '*|*' update '*) ;; *) local -x HOMEBREW_BOTTLE_DOMAIN="$jobs_source" ;; esac
              ;;
          esac
          printf 'Homebrew %s → %s (%s, %s KiB/s)\n' "$2" "$jobs_source" "$jobs_family" "$((jobs_bps/1024))" >&2
          jobs_rc="$(/usr/bin/mktemp "${TMPDIR:-/tmp}/jobs-brew-curl.XXXXXXXX")" || return 1
          if ! printf '%s\n' "--$jobs_family" '--connect-timeout 10' "--speed-time $jobs_seconds" "--speed-limit $jobs_limit" > "$jobs_rc"; then
            /bin/rm -f -- "$jobs_rc"
            return 1
          fi
          local -x HOMEBREW_CURLRC="$jobs_rc"
          "${jobs_invocation[@]}" || jobs_result=$?
          /bin/rm -f -- "$jobs_rc"
          return "$jobs_result"
        }
        # 镜像安装器只在与独立官方内容逐字节一致后交给原安装路径。
        jobs_brew_installer() (
          local download_status=0 dir official=https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh region
          dir="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/jobs-installer.XXXXXXXX")" || return 1
          trap '/bin/rm -f -- "$dir/main" "$dir/mirror"; /bin/rmdir "$dir" 2>/dev/null || :' EXIT
          trap 'exit 130' INT
          trap 'exit 143' TERM
          region="${JOBS_DOWNLOAD_REGION:-$(jobs_brew_region)}"
          set -- -q -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 5 --max-time 15 --speed-limit 8192 --speed-time 6
          [ "$region" != cn ] || region=CN
          if [ "$region" != CN ]; then
            /usr/bin/curl "$@" "$official" -o "$dir/main" || {
              download_status=$?
              case "$download_status" in 129|130|143) return "$download_status" ;; esac
              /bin/rm -f -- "$dir/main"
            }
            if [ "$download_status" -eq 0 ] && [ ! -s "$dir/main" ]; then
              printf '%s\n' 'Homebrew 官方安装器响应为空，内容校验失败，未执行安装。' >&2
              return 65
            fi
          fi
          if [ ! -s "$dir/main" ]; then
            if [ "$region" = CN ]; then
              /usr/bin/curl "$@" https://mirrors.ustc.edu.cn/misc/brew-install.sh -o "$dir/mirror" || {
                download_status=$?
                case "$download_status" in 129|130|143) return "$download_status" ;; esac
                /bin/rm -f -- "$dir/mirror"
              }
            fi
            /usr/bin/curl "$@" -H 'Accept: application/vnd.github.raw+json' 'https://api.github.com/repos/Homebrew/install/contents/install.sh?ref=HEAD' -o "$dir/main" || {
              download_status=$?
              case "$download_status" in 129|130|143) return "$download_status" ;; esac
              /usr/bin/curl "$@" "$official" -o "$dir/main" || return $?
            }
            if [ -s "$dir/mirror" ] && /usr/bin/cmp -s "$dir/main" "$dir/mirror"; then
              /bin/mv "$dir/mirror" "$dir/main" || return 1
              printf '%s\n' 'Homebrew 中科大安装器已通过官方内容核对。' >&2
            fi
          fi
          if [ "$(/usr/bin/head -1 "$dir/main")" != '#!/bin/bash' ] || ! /bin/bash -n "$dir/main"; then
            printf '%s\n' 'Homebrew 官方安装器内容校验失败，未执行安装。' >&2
            return 65
          fi
          /bin/cat "$dir/main"
        )
        # <<< Jobs Homebrew regional downloads <<<
        jobs_brew_note() {
          codegraph_log "ℹ $*" >&2
        }
        # 验证候选能够执行；共享安装只读不代表未安装。
        jobs_brew_candidate_ok() {
          local candidate="$1" prefix
          [[ -n "$candidate" && -x "$candidate" ]] || return 1
          HOMEBREW_NO_AUTO_UPDATE=1 "$candidate" --version >/dev/null 2>&1 || return 1
          prefix="$("$candidate" --prefix 2>/dev/null)" || return 1
          [[ "$prefix" == /* && -d "$prefix" ]]
        }
        # 发现既有健康安装，不以目录可写性决定是否重新安装。
        jobs_brew_find() {
          local candidate
          local -a candidates
          candidates=("${JOBS_HOMEBREW_BIN:-}" "$(command -v brew 2>/dev/null)" /opt/homebrew/bin/brew /usr/local/bin/brew
            "${JOBS_HOMEBREW_INSTALL_PREFIX:-$HOME/.local/homebrew}/bin/brew" "$HOME/.homebrew/bin/brew")
          for candidate in "${candidates[@]}"; do
            if jobs_brew_candidate_ok "$candidate"; then
              print -r -- "$candidate"
              return 0
            fi
          done
          return 1
        }
        # 计算官方系统目录；实际支持范围和授权交由官方安装器处理。
        jobs_brew_system_prefix() {
          case "$(/usr/bin/uname -m)" in
            arm64) print -r -- /opt/homebrew ;;
            *) print -r -- /usr/local ;;
          esac
        }
        # 缺失时强提示选择安装路径；YES 只表示选择系统目录，不验证密码或权限。
        jobs_brew_choose_installation() {
          local answer="" system_prefix="$(jobs_brew_system_prefix)"
          if [[ ! -t 0 || ! -t 2 || "${IS_SOURCETREE_RUNTIME:-0}" == 1 ]]; then
            jobs_brew_note "缺少 Homebrew，需要人工选择安装路径；请在可交互终端重新运行，未执行安装。"
            return 1
          fi
          print -u2 -r -- "⚠ Homebrew 尚未就绪，必须先选择安装路径："
          print -u2 -r -- "1、输入精确大写 YES：选择系统标准目录 $system_prefix（Apple Silicon：/opt/homebrew；Intel：/usr/local）。"
          print -u2 -r -- "   这表示你准备向系统目录安装；官方安装器可能随后要求管理员密码，并自行验证权限。"
          print -u2 -r -- "2、其它输入或直接回车：选择用户目录 ${JOBS_HOMEBREW_INSTALL_PREFIX:-$HOME/.local/homebrew}，不使用 sudo；有管理员权限也可选此路径。"
          print -u2 -r -- "本步骤只选择路径，不收集或验证密码；选定路径失败就停止，不自动切换。按 Ctrl+C 取消整个任务。"
          print -u2 -n -r -- "➤ 安装路径选择："
          if ! IFS= read -r answer; then
            jobs_brew_note "输入已取消或结束，停止安装。"
            return 1
          fi
          if [[ "$answer" == YES ]]; then
            typeset -g JOBS_HOMEBREW_INSTALL_MODE=system
            jobs_brew_note "已选择系统安装目录：$system_prefix"
          else
            typeset -g JOBS_HOMEBREW_INSTALL_MODE=user
            jobs_brew_note "已选择用户安装目录：${JOBS_HOMEBREW_INSTALL_PREFIX:-$HOME/.local/homebrew}"
          fi
        }
        # 将官方系统安装器下载到临时文件后执行，失败不自动改装到用户目录。
        jobs_brew_install_system() {
          local installer system_prefix="$(jobs_brew_system_prefix)" installer_result=0
          command -v curl >/dev/null 2>&1 || { jobs_brew_note "缺少 curl，无法获取官方安装器。"; return 1; }
          installer="$(mktemp "${TMPDIR:-/tmp}/jobs-homebrew-install.XXXXXX")" || return 1
          if jobs_brew_installer > "$installer" || {
            installer_result=$?
            case "$installer_result" in 65|129|130|143) /bin/rm -f -- "$installer"; return "$installer_result" ;; esac
            installer_result=0
            curl -q -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 10 --max-time 30 --speed-limit 8192 --speed-time 6 https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh -o "$installer"
          }; then
            codegraph_run_logged /bin/bash "$installer" || installer_result=$?
          else
            installer_result=1
          fi
          rm -- "$installer"
          if (( installer_result != 0 )); then
            jobs_brew_note "系统目录安装失败（退出码 $installer_result）；停止，不自动切换安装路径。"
            return 1
          fi
          typeset -g JOBS_HOMEBREW_BIN="$system_prefix/bin/brew"
          jobs_brew_candidate_ok "$JOBS_HOMEBREW_BIN" || { jobs_brew_note "官方安装器结束后未找到健康 Homebrew：$JOBS_HOMEBREW_BIN"; return 1; }
        }
        # 克隆官方稳定版本到用户目录；不覆盖非空目录，不调用 sudo。
        jobs_brew_install_user() {
          local prefix="${JOBS_HOMEBREW_INSTALL_PREFIX:-$HOME/.local/homebrew}" stage release_tag git_bin
          [[ "$prefix" == /* && "$prefix" != / && "$prefix" != *[[:space:]:]* ]] || {
            jobs_brew_note "Homebrew 用户前缀须为不含空白或冒号的绝对目录：$prefix"
            return 1
          }
          if [[ -L "$prefix" || ( -e "$prefix" && ! -d "$prefix" ) || ( -d "$prefix" && -n "$(ls -A "$prefix" 2>/dev/null)" ) ]]; then
            jobs_brew_note "用户安装目标非空或不是普通目录，不覆盖：$prefix"
            return 1
          fi
          git_bin="$(command -v git 2>/dev/null)"
          [[ -n "$git_bin" ]] && "$git_bin" --version >/dev/null 2>&1 || { jobs_brew_note "用户目录安装需要可用 Git；请先准备 Git / Command Line Tools。"; return 1; }
          command -v curl >/dev/null 2>&1 || { jobs_brew_note "缺少 curl，无法获取官方稳定版本。"; return 1; }
          export HOMEBREW_NO_SUDO=1
          mkdir -p "${prefix:h}" || return 1
          stage="$(mktemp -d "${prefix:h}/.jobs-homebrew.XXXXXX")" || return 1
          if ! curl -fsSL --connect-timeout 10 --max-time 60 https://api.github.com/repos/Homebrew/brew/releases/latest -o "$stage/release.json"; then
            rm -r -- "$stage"
            jobs_brew_note "获取官方稳定版本失败，停止安装。"
            return 1
          fi
          release_tag="$(sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([0-9][0-9.]*\)".*/\1/p' "$stage/release.json" | head -n 1)"
          if [[ ! "$release_tag" =~ '^[0-9]+\.[0-9]+\.[0-9]+$' ]] ||
             ! GIT_TERMINAL_PROMPT=0 codegraph_run_logged "$git_bin" -c http.lowSpeedLimit=1 -c http.lowSpeedTime=60 clone --depth 1 --branch "$release_tag" --single-branch https://github.com/Homebrew/brew.git "$stage/brew" ||
             ! "$git_bin" -C "$stage/brew" checkout -b stable ||
             ! "$git_bin" -C "$stage/brew" config remote.origin.fetch '+refs/heads/*:refs/remotes/origin/*' ||
             ! mkdir -p "$stage/brew/Cellar" "$stage/brew/Caskroom" "$stage/brew/etc" "$stage/brew/var"; then
            rm -r -- "$stage"
            jobs_brew_note "Homebrew 用户目录初始化失败，停止安装。"
            return 1
          fi
          # 空目录也只在下载成功后移除，避免提前改动用户的目标目录。
          if [[ -d "$prefix" ]] && ! rmdir -- "$prefix"; then
            rm -r -- "$stage"
            return 1
          fi
          if ! mv "$stage/brew" "$prefix"; then
            rm -r -- "$stage"
            return 1
          fi
          rm -r -- "$stage"
          typeset -g JOBS_HOMEBREW_BIN="$prefix/bin/brew"
          jobs_brew_candidate_ok "$JOBS_HOMEBREW_BIN" || { jobs_brew_note "用户目录安装后复检失败：$prefix"; return 1; }
        }
        # 仅激活当前子进程，不持久化用户 Shell 或其它全局配置。
        jobs_brew_activate() {
          local brew_env
          brew_env="$("$JOBS_HOMEBREW_BIN" shellenv)" || return 1
          eval "$brew_env" || return 1
          typeset -g JOBS_HOMEBREW_PREFIX="$("$JOBS_HOMEBREW_BIN" --prefix)"
          [[ "$JOBS_HOMEBREW_PREFIX" == /* && -d "$JOBS_HOMEBREW_PREFIX" ]] || return 1
          export PATH="$JOBS_HOMEBREW_PREFIX/bin:$JOBS_HOMEBREW_PREFIX/sbin:$PATH"
          rehash
          HOMEBREW_NO_AUTO_UPDATE=1 "$JOBS_HOMEBREW_BIN" config >/dev/null || return 1
        }
        # <<< Jobs Homebrew install choice <<<
        """#
    }

    func gitEmptyCommitPushCommand() -> String {
        #"""
        git_empty_commit_push() {
          local git_bin=""
          local inside_work_tree=""
          local repository_root=""
          local current_branch=""
          local upstream=""
          local push_remote=""
          local remote_count="0"
          local index_status="0"
          local commit_hash=""

          local title="${JOBS_CONTEXT_MENU_TITLE:-${JOBS_TERMINAL_BUSINESS_SCRIPT_NAME}｜创建并推送空提交}"
          unset JOBS_CONTEXT_MENU_TITLE
          if [[ -t 1 && -n "${TERM:-}" && "$TERM" != dumb && -z "${NO_COLOR+x}" && "${PLAIN_OUTPUT:-0}" != 1 ]]; then
            printf '\033[1;31m%s\033[0m\n' "$title"
          else
            print -r -- "$title"
          fi
          printf '\n▶ 正在检查当前文件夹是否由 Git 管理：%s\n' "$PWD"
          git_bin="$(command -v git 2>/dev/null || true)"
          if [[ -z "$git_bin" ]] || ! "$git_bin" --version >/dev/null 2>&1; then
            printf '✖ 未找到可用的 Git，已停止。\n'
            return 1
          fi
          printf '✔ Git 可用：'
          "$git_bin" --version

          inside_work_tree="$("$git_bin" rev-parse --is-inside-work-tree 2>/dev/null || true)"
          if [[ "$inside_work_tree" != "true" ]]; then
            printf '✖ 当前文件夹不在 Git 工作树内，不会创建 Commit：%s\n' "$PWD"
            return 1
          fi

          repository_root="$("$git_bin" rev-parse --show-toplevel 2>/dev/null || true)"
          current_branch="$("$git_bin" symbolic-ref --quiet --short HEAD 2>/dev/null || true)"
          if [[ -z "$repository_root" ]]; then
            printf '✖ 无法读取 Git 仓库根目录，已停止。\n'
            return 1
          fi
          if [[ -z "$current_branch" ]]; then
            printf '✖ 当前处于 detached HEAD，不会创建或推送空白 Commit。\n'
            return 1
          fi
          printf '✔ Git 仓库：%s\n' "$repository_root"
          printf '✔ 当前分支：%s\n' "$current_branch"

          "$git_bin" diff --cached --quiet --
          index_status=$?
          if (( index_status == 1 )); then
            printf '✖ 暂存区存在待提交内容。为保证这次是纯空白 Commit，已停止。\n'
            return 1
          fi
          if (( index_status != 0 )); then
            printf '✖ 无法校验 Git 暂存区，已停止。\n'
            return "$index_status"
          fi
          printf '✔ 暂存区为空，不会带入文件改动。\n'

          upstream="$("$git_bin" rev-parse --abbrev-ref --symbolic-full-name '@{upstream}' 2>/dev/null || true)"
          if [[ -z "$upstream" ]]; then
            if "$git_bin" remote get-url origin >/dev/null 2>&1; then
              push_remote="origin"
            else
              remote_count="$("$git_bin" remote 2>/dev/null | /usr/bin/awk 'NF { count += 1 } END { print count + 0 }')"
              if [[ "$remote_count" == "1" ]]; then
                push_remote="$("$git_bin" remote 2>/dev/null | /usr/bin/head -n 1)"
              else
                printf '✖ 当前分支没有上游，且无法唯一确定推送远程，已停止。\n'
                "$git_bin" remote -v
                return 1
              fi
            fi
          fi

          printf '\n▶ 正在创建不包含文件变更的空白 Commit...\n'
          if ! "$git_bin" commit --allow-empty -m 'chore: empty commit'; then
            printf '✖ 空白 Commit 创建失败，未执行 Push。\n'
            return 1
          fi
          commit_hash="$("$git_bin" rev-parse --short HEAD 2>/dev/null || true)"

          printf '\n▶ 正在推送空白 Commit...\n'
          if [[ -n "$upstream" ]]; then
            if ! "$git_bin" push; then
              printf '✖ Push 失败；空白 Commit 已保留在本地：%s\n' "$commit_hash"
              return 1
            fi
          else
            if ! "$git_bin" push -u "$push_remote" "$current_branch"; then
              printf '✖ Push 失败；空白 Commit 已保留在本地：%s\n' "$commit_hash"
              return 1
            fi
          fi

          printf '\n✔ 空白 Commit 已推送：%s\n' "$commit_hash"
        }
        git_empty_commit_push
        """#
    }

    func activateTerminalWhenAvailable() {
        for attempt in 1...20 {
            if let runningApplication = terminalRunningApplication() {
                let didActivate = runningApplication.activate(options: [.activateAllWindows])
                writeLog("terminal activate attempt=\(attempt), success=\(didActivate)")
                return
            }
            Thread.sleep(forTimeInterval: 0.1)
        }
        writeLog("terminal activate skipped, running app not found")
    }
}
