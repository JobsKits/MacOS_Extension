//
//  GitRollbackRequest.swift
//  JobsGitRollbackShared
//
//  Created by Jobs on 2026年10月26日，星期一.
//

import Foundation

/// Finder 与宿主只交换 URL 数据，不把文件夹路径拼进 Shell 源码。
enum GitRollbackRequest {
    static let scheme = "jobsgitrollback"

    static func url(for projectURL: URL, menuTitle: String? = nil) -> URL? {
        guard projectURL.isFileURL else {
            return nil
        }
        var components = URLComponents()
        components.scheme = scheme
        components.host = "rollback"
        var items = [URLQueryItem(name: "path", value: projectURL.standardizedFileURL.path)]
        if let menuTitle {
            items.append(URLQueryItem(name: "menuTitle", value: menuTitle))
        }
        components.queryItems = items
        return components.url
    }

    static func projectURL(from requestURL: URL) -> URL? {
        guard let components = URLComponents(url: requestURL, resolvingAgainstBaseURL: false),
              components.scheme?.lowercased() == scheme,
              components.host == "rollback",
              components.user == nil,
              components.password == nil,
              components.port == nil,
              components.path.isEmpty,
              components.fragment == nil,
              let items = components.queryItems,
              (items.count == 1 || menuTitle(from: items) != nil),
              items[0].name == "path",
              let path = items[0].value,
              path.hasPrefix("/"),
              !path.utf8.contains(0) else {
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
