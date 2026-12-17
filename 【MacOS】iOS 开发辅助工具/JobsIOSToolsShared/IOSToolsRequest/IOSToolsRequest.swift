//
//  IOSToolsRequest.swift
//  JobsIOSToolsShared
//
//  Created by Jobs on 2026年10月23日，星期五.
//

import Foundation

enum IOSToolsAction: String, CaseIterable {
    case podInstall = "ios-pod-install"
    case podUpdate = "ios-pod-update"
    case cleanBuildArtifacts = "ios-clean-build-artifacts"
    case createSimulator = "ios-create-simulator"
    case runProject = "ios-run-project"
    case packageProject = "ios-package-project"
    case disableSandbox = "ios-disable-sandbox"
    case installCocoapods = "ios-install-cocoapods"
    case sourceGithub = "ios-pods-source-github"
    case extractPods = "ios-extract-pods"
    case dependencies = "ios-xcode-dependencies"
    case repoUpdate = "ios-pod-repo-update"
    case podBuildCheck = "ios-pod-build-check"
    case codeSnippets = "ios-code-snippets"
    case unlockPIF = "ios-pif-unlock"

    var title: String {
        switch self {
        case .disableSandbox:
            return "🚫 禁用 Xcode 脚本沙盒"
        case .installCocoapods:
            return "🍫 安装 CocoaPods"
        case .sourceGithub:
            return "🛰️ CocoaPods 源：CDN → GitHub"
        case .extractPods:
            return "🗂️ 提取项目中所有 Pod 相关文件"
        case .podInstall:
            return "➕ Pod Install"
        case .podUpdate:
            return "⬆️ Pod Update"
        case .dependencies:
            return "🕸️ 查询 Xcode 工程依赖关系"
        case .repoUpdate:
            return "🔄 更新 CocoaPods 本地仓库"
        case .podBuildCheck:
            return "✅ 自检当前本地 Pod 能否编译"
        /// 安装或升级当前用户 Xcode 的 Jobs 代码片段。
        case .codeSnippets:
            return "✂️ 安装 / 升级 JobsCodeSnippets"
        case .cleanBuildArtifacts:
            return "🧽 清理 iOS/Xcode 构建产物"
        case .createSimulator:
            return "🍎 新建 iOS 模拟器"
        case .runProject:
            return "▶️ 从终端运行 iOS 项目"
        case .packageProject:
            return "📦 打包 iOS 项目"
        /// 恢复卡住的 Xcode GUI 构建服务。
        case .unlockPIF:
            return "🔓 PIF解锁"
        }
    }

    static func compatibleAction(for identifier: String) -> IOSToolsAction? {
        // 旧清理入口与现有产物清理重叠，保留旧链接和已保存选择。
        if identifier == "ios-clean-cache" {
            return .cleanBuildArtifacts
        }
        return IOSToolsAction(rawValue: identifier)
    }
}

enum IOSToolsRequest {
    static let scheme = "jobsiostools"

    static func url(for projectURL: URL, action: IOSToolsAction, menuTitle: String? = nil) -> URL? {
        guard projectURL.isFileURL else {
            return nil
        }
        var components = URLComponents()
        components.scheme = scheme
        components.host = action.rawValue
        var items = [URLQueryItem(name: "path", value: projectURL.standardizedFileURL.path)]
        if let menuTitle {
            items.append(URLQueryItem(name: "menuTitle", value: menuTitle))
        }
        components.queryItems = items
        return components.url
    }

    static func action(from requestURL: URL) -> IOSToolsAction? {
        guard projectURL(from: requestURL) != nil, let host = requestURL.host else {
            return nil
        }
        return IOSToolsAction.compatibleAction(for: host)
    }

    static func projectURL(from requestURL: URL) -> URL? {
        guard let c = URLComponents(url: requestURL, resolvingAgainstBaseURL: false),
              c.scheme?.lowercased() == scheme, let host = c.host, IOSToolsAction.compatibleAction(for: host) != nil,
              c.user == nil, c.password == nil, c.port == nil, c.path.isEmpty, c.fragment == nil,
              let items = c.queryItems, (items.count == 1 || menuTitle(from: items) != nil), items[0].name == "path",
              let path = items[0].value, path.hasPrefix("/"), !path.utf8.contains(0) else {
            return nil
        }
        return URL(fileURLWithPath: path, isDirectory: true).standardizedFileURL
    }

    static func menuTitle(from requestURL: URL) -> String? {
        guard let items = URLComponents(url: requestURL, resolvingAgainstBaseURL: false)?.queryItems else {
            return nil
        }
        return menuTitle(from: items)
    }

    private static func menuTitle(from items: [URLQueryItem]) -> String? {
        guard items.count == 2,
              items[1].name == "menuTitle",
              let title = items[1].value,
              !title.isEmpty,
              title.utf8.count <= 1024,
              !title.unicodeScalars.contains(where: { scalar in
                  let category = scalar.properties.generalCategory
                  return category == .control || category == .lineSeparator || category == .paragraphSeparator
              }) else {
            return nil
        }
        return title
    }
}
