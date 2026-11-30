//
//  IPAResignRequest.swift
//  JobsIPAResignShared
//
//  Created by Jobs on 2026年10月23日，星期五.
//

import Foundation

/// 路径通过 URL 数据传递，宿主收到后再次检查文件类型。
enum IPAResignRequest {
    static let scheme = "jobsiparesigner"

    static func url(for fileURL: URL, menuTitle: String? = nil) -> URL? {
        guard IPAResignValidator().isRegularFile(at: fileURL) else {
            return nil
        }
        var components = URLComponents()
        components.scheme = scheme
        components.host = "resign"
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
              components.host == "resign",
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
        let fileURL = URL(fileURLWithPath: path, isDirectory: false).standardizedFileURL
        guard IPAResignValidator().isRegularFile(at: fileURL) else {
            return nil
        }
        return fileURL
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
