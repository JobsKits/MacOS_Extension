//
//  ProjectMenuAction.swift
//  JobsProjectTools
//
//  Created by Jobs on 2026年10月24日，星期六.
//

import Foundation
import Darwin

/// IDE 保留一级入口；Git 动作按声明顺序进入同一个子菜单。
enum ProjectMenuAction: String, CaseIterable {
    case androidStudio = "android_studio_opener"
    case vscode = "vscode_opener"
    case xcode = "xcode_opener"
    case gitSourcetree = "git-sourcetree"
    case gitPull = "git-pull"
    case gitAdd = "git-add"
    case gitAddCommit = "git-add-commit"
    case gitAddCommitPush = "git-add-commit-push"
    case gitCommitPush = "git_empty_commit_push"
    case gitPush = "git-push"
    case gitAddToParent = "git-add-to-parent"
    case gitRollback = "git-rollback"
    case gitRemote = "git_remote"
    case gitRemoteCopy = "git_remote_copier"
    case gitProxy = "git-proxy-configure"

    var requiresSelectedRoot: Bool {
        return self == .gitPush || self == .gitAddToParent
    }

    var isGitAction: Bool {
        switch self {
        /// 共用 Git 子菜单。
        case .gitSourcetree, .gitPull, .gitAdd, .gitAddCommit, .gitAddCommitPush,
             .gitCommitPush, .gitPush, .gitAddToParent, .gitRollback, .gitRemote, .gitRemoteCopy, .gitProxy:
            return true
        /// IDE 入口保留一级菜单。
        default:
            return false
        }
    }

    /// 打开、复制在没有远端时也可能写入 origin，和暂存、提交一样锁定点击时的仓库。
    var requiresRepositoryIdentity: Bool {
        switch self {
        /// 写操作必须绑定用户点击时的工作树。
        case .gitAdd, .gitAddCommit, .gitAddCommitPush, .gitCommitPush, .gitPush, .gitAddToParent,
             .gitRemote, .gitRemoteCopy:
            return true
        /// 其它入口沿用各自的检查。
        default:
            return false
        }
    }

    var title: String {
        switch self {
        /// Android Studio 项目入口。
        case .androidStudio:
            return "🧭 用 Android Studio 打开项目"
        /// VSCode 普通非 iOS 目录入口。
        case .vscode:
            return "📝 用 VSCode 打开项目"
        /// iOS Xcode 项目入口。
        case .xcode:
            return "🛠️ 用 Xcode 打开项目"
        /// 旧配置兼容标识，不再生成菜单。
        case .gitSourcetree:
            return "🌳 用 Sourcetree 打开"
        /// 拉取当前仓库。
        case .gitPull:
            return "⬇️ 拉取 Git 到最新"
        case .gitAdd:
            return "➕ 仅add"
        case .gitAddCommit:
            return "📝 add+commit"
        case .gitAddCommitPush:
            return "🚀 add+commit+push"
        case .gitCommitPush:
            return "📤 commit+push"
        /// 仅推送选中的工作树根目录。
        case .gitPush:
            return "⏫ 仅push"
        /// 将选中仓库登记为父仓的子模块。
        case .gitAddToParent:
            return "🪆 加入父仓库"
        /// 提交回退。
        case .gitRollback:
            return "⏪ Git 提交回退"
        /// 打开远程地址。
        case .gitRemote:
            return "🌐 打开 Git 远程地址"
        /// 复制远程地址。
        case .gitRemoteCopy:
            return "🔗 复制 Git 远程地址"
        /// 配置 Git 代理。
        case .gitProxy:
            return "📡 配置 Git 动态代理"
        }
    }

    static func visible(at url: URL, enabled: Set<Self>) -> [Self] {
        guard url.isFileURL,
              let values = try? url.resourceValues(forKeys: [.isDirectoryKey]),
              let isDirectory = values.isDirectory else {
            return []
        }
        let isXcode = isDirectory && XcodeProjectDetector.canOpen(url)
        let canOpenAndroid = isDirectory && IDEProjectDirectory.canOpenInAndroidStudio(url)
        let canOpenVSCode = isDirectory && IDEProjectDirectory.canOpenInVSCode(url)
        let validator = GitRepositoryValidator()
        let root = validator.workingDirectory(at: url)
        let target = root.flatMap { validator.pushTarget(at: $0) }
        return allCases.filter { action in
            guard enabled.contains(action) else {
                return false
            }
            switch action {
            /// Android Studio 项目入口。
            case .androidStudio:
                return canOpenAndroid
            /// VSCode 普通非 iOS 目录入口。
            case .vscode:
                return canOpenVSCode
            /// iOS Xcode 项目入口。
            case .xcode:
                return isXcode
            /// 用户已移除此入口，旧配置也不能重新显示或派发。
            case .gitSourcetree:
                return false
            /// Git 菜单沿用独立的工作树门禁。
            case .gitPull, .gitProxy:
                return root != nil
            /// 可以从普通子目录定位所属工作树。
            case .gitAdd, .gitAddCommit, .gitAddCommitPush, .gitCommitPush, .gitRemote, .gitRemoteCopy:
                return target != nil
            /// 只接受目标文件夹本身的工作树。
            case .gitPush, .gitAddToParent:
                return target != nil && root?.path == url.standardizedFileURL.resolvingSymlinksInPath().path
            /// 回退额外核对实际 Git 元数据。
            case .gitRollback:
                return GitRollbackMenuContext().isWorkingDirectory(at: url)
            }
        }
    }
}

enum ProjectMenuConfiguration {
    static var fileURL: URL? {
        return configurationURL(realHomePath: accountHomeDirectory())
    }

    /// Finder 沙盒会重定向 Foundation 的 Home；配置始终使用系统账户的真实目录。
    static func accountHomeDirectory() -> String? {
        var bufferSize = max(16_384, Int(sysconf(_SC_GETPW_R_SIZE_MAX)))
        while bufferSize <= 1_048_576 {
            var account = passwd()
            var result: UnsafeMutablePointer<passwd>?
            var buffer = [CChar](repeating: 0, count: bufferSize)
            let lookup = buffer.withUnsafeMutableBufferPointer { storage -> (status: Int32, home: String?) in
                let status = getpwuid_r(getuid(), &account, storage.baseAddress, storage.count, &result)
                guard status == 0, let home = result?.pointee.pw_dir else {
                    return (status, nil)
                }
                return (status, String(cString: home))
            }
            if lookup.status == 0 {
                return lookup.home
            }
            guard lookup.status == ERANGE else {
                return nil
            }
            bufferSize *= 2
        }
        return nil
    }

    /// 单独计算配置地址，便于验证容器别名不会改变用户配置的位置。
    static func configurationURL(realHomePath: String?) -> URL? {
        guard let realHomePath, realHomePath.hasPrefix("/"), !realHomePath.contains("\0") else {
            return nil
        }
        return URL(fileURLWithPath: realHomePath, isDirectory: true)
            .appendingPathComponent("Library/Application Support/JobsProjectTools/EnabledFeatures.txt")
    }

    static func enabledFeatures() -> Set<ProjectMenuAction> {
        return enabledFeatures(at: fileURL)
    }

    /// 配置缺失或不可读时保持关闭，诊断仅记录路径与读取错误。
    static func enabledFeatures(at configurationURL: URL?) -> Set<ProjectMenuAction> {
        guard let configurationURL else {
            NSLog("JobsProjectTools configuration: cannot resolve account Home directory.")
            return []
        }
        do {
            let text = try String(contentsOf: configurationURL, encoding: .utf8)
            return Set(text.split { character in
                character == "," || character.isWhitespace
            }.compactMap { value in
                ProjectMenuAction(rawValue: String(value))
            })
        } catch {
            NSLog("JobsProjectTools configuration read failed at %@: %@", configurationURL.path, error.localizedDescription)
            return []
        }
    }
}

struct ProjectMenuRequest {
    let action: ProjectMenuAction
    let fileURL: URL
    let pushTarget: GitPushTarget?

    var url: URL? {
        guard fileURL.isFileURL, fileURL.path.hasPrefix("/") else {
            return nil
        }
        var components = URLComponents()
        components.scheme = "jobsprojecttools"
        components.host = "perform"
        components.queryItems = [URLQueryItem(name: "action", value: action.rawValue),
                                 URLQueryItem(name: "path", value: fileURL.path)]
        if action.requiresRepositoryIdentity {
            guard let pushTarget else {
                return nil
            }
            components.queryItems?.append(URLQueryItem(name: "identity",
                                                       value: pushTarget.fingerprint))
        }
        return components.url
    }

    init(action: ProjectMenuAction, fileURL: URL) {
        self.action = action
        self.fileURL = fileURL
        let validator = GitRepositoryValidator()
        if action.requiresSelectedRoot {
            pushTarget = validator.pushTarget(at: fileURL)
        } else if action.requiresRepositoryIdentity,
                  let root = validator.workingDirectory(at: fileURL) {
            pushTarget = validator.pushTarget(at: root)
        } else {
            pushTarget = nil
        }
    }

    init?(url: URL) {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.scheme == "jobsprojecttools", components.host == "perform",
              components.user == nil, components.password == nil, components.port == nil,
              components.path.isEmpty, components.fragment == nil,
              let items = components.queryItems,
              items.filter({ $0.name == "action" }).count == 1,
              items.filter({ $0.name == "path" }).count == 1,
              let rawAction = items.first(where: { $0.name == "action" })?.value,
              let action = ProjectMenuAction(rawValue: rawAction),
              items.count == (action.requiresRepositoryIdentity ? 3 : 2),
              let path = items.first(where: { $0.name == "path" })?.value,
              path.hasPrefix("/"), !path.contains("\0") else {
            return nil
        }
        self.init(action: action,
                  fileURL: URL(fileURLWithPath: path).standardizedFileURL)
        if action.requiresRepositoryIdentity {
            guard let pushTarget,
                  items.first(where: { $0.name == "identity" })?.value == pushTarget.fingerprint else {
                return nil
            }
        }
    }
}
