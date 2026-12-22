//
//  DesktopMenuRequest.swift
//  JobsDesktopToolsShared
//
//  Created by Jobs on 2026年10月26日，星期一.
//

import Foundation

/// URL 只表达动作和固定选项，不携带项目路径、命令或任意菜单文本。
struct DesktopMenuRequest {

    let action: DesktopMenuAction
    let showsHiddenFiles: Bool?
    let projectLanguage: String?

    init(
        action: DesktopMenuAction,
        showsHiddenFiles: Bool? = nil,
        projectLanguage: String? = nil
    ) {
        self.action = action
        self.showsHiddenFiles = showsHiddenFiles
        self.projectLanguage = projectLanguage
    }

    var menuTitle: String {
        if let projectLanguage, let title = action.projectTitle(language: projectLanguage) {
            return title
        }
        return action.title
    }

    var url: URL? {
        if let projectLanguage {
            guard showsHiddenFiles == nil, action.projectTitle(language: projectLanguage) != nil else {
                return nil
            }
            return URL(string: "jobsdesktoptools://perform/\(action.rawValue)?project=\(projectLanguage)")
        }
        if action == .hiddenFiles {
            guard let showsHiddenFiles else {
                return nil
            }
            return URL(string: "jobsdesktoptools://perform/\(action.rawValue)?show=\(showsHiddenFiles ? "1" : "0")")
        }
        guard showsHiddenFiles == nil else {
            return nil
        }
        return URL(string: "jobsdesktoptools://perform/\(action.rawValue)")
    }

    init?(url: URL) {
        if let query = url.query, query.hasPrefix("project=") {
            let language = String(query.dropFirst("project=".count))
            guard let action = DesktopMenuAction(rawValue: url.lastPathComponent) else {
                return nil
            }
            self.init(action: action,
                      projectLanguage: language)
            guard self.url?.absoluteString == url.absoluteString else {
                return nil
            }
            return
        }
        for candidate in DesktopMenuAction.allCases {
            let states: [Bool?] = candidate == .hiddenFiles ? [true, false] : [nil]
            for state in states {
                let request = DesktopMenuRequest(action: candidate, showsHiddenFiles: state)
                if request.url?.absoluteString == url.absoluteString {
                    self = request
                    return
                }
            }
        }
        return nil
    }
}
