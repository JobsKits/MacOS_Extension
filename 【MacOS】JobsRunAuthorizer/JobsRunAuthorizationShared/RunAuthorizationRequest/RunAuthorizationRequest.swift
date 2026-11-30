//
//  RunAuthorizationRequest.swift
//  JobsRunAuthorizationShared
//
//  Created by Jobs on 2026年10月22日，星期四.
//

import Foundation

/// 路径通过 URL 数据传递，宿主收到后再次检查文件类型。
enum RunAuthorizationRequest {
    static let menuTitle = "➕ 添加执行权限（chmod +x）"
    static let scheme = "jobsrunauthorizer"

    static func url(for fileURL: URL, menuTitle: String? = nil) -> URL? {
        guard RunAuthorizationValidator().isRegularFile(at: fileURL) else {
            return nil
        }
        var components = URLComponents()
        components.scheme = scheme
        components.host = "authorize"
        var items = [URLQueryItem(name: "path", value: fileURL.standardizedFileURL.path)]
        if let menuTitle {
            items.append(URLQueryItem(name: "menuTitle", value: menuTitle))
        }
        components.queryItems = items
        return components.url
    }

    static func fileURL(from requestURL: URL) -> URL? {
        guard let components = URLComponents(url: requestURL, resolvingAgainstBaseURL: false),
              components.scheme?.lowercased() == scheme,
              components.host == "authorize",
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
        return URL(fileURLWithPath: path, isDirectory: false).standardizedFileURL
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
