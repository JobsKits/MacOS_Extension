//
//  EnvironmentUpdateRequest.swift
//  JobsEnvironmentUpdaterShared
//
//  Created by Jobs on 2026年11月17日，星期二.
//

import Foundation

struct EnvironmentUpdateRequest {

    let identifier: UUID
    let menuTitle: String?

    init(identifier: UUID = UUID(), menuTitle: String? = nil) {
        self.identifier = identifier
        self.menuTitle = menuTitle
    }

    init?(url: URL) {
        guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.scheme == "jobsenvironmentupdater",
              parts.host == "update",
              parts.path.isEmpty,
              parts.user == nil,
              parts.password == nil,
              parts.port == nil,
              parts.fragment == nil,
              let items = parts.queryItems,
              (items.count == 1 || Self.menuTitle(from: items) != nil),
              items[0].name == "id",
              let value = items[0].value,
              let identifier = UUID(uuidString: value) else {
            return nil
        }
        self.identifier = identifier
        self.menuTitle = Self.menuTitle(from: items)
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

    var url: URL? {
        var parts = URLComponents()
        parts.scheme = "jobsenvironmentupdater"
        parts.host = "update"
        var items = [URLQueryItem(name: "id", value: identifier.uuidString)]
        if let menuTitle {
            items.append(URLQueryItem(name: "menuTitle", value: menuTitle))
        }
        parts.queryItems = items
        return parts.url
    }
}
