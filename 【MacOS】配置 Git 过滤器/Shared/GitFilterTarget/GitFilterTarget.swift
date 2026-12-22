//
//  GitFilterTarget.swift
//  JobsGitFilter
//
//  Created by Jobs on 2026年12月21日，星期一.
//

import Darwin
import Foundation
import FinderSync

struct GitFilterTarget: Equatable {

    let kind: FIMenuKind
    let folder: URL
    private let device: dev_t
    private let inode: ino_t

    static let menuTitle = "🧰 配置 Git 过滤器"

    var identity: String {
        return "\(device):\(inode)"
    }

    init?(
        kind: FIMenuKind,
        selection: [URL]?,
        target: URL?
    ) {
        let source: URL?
        switch kind {
        /// 右键选中项只认单个文件夹，不能误用它的父目录。
        case .contextualMenuForItems:
            guard selection?.count == 1 else {
                return nil
            }
            source = selection?.first
        /// 侧边栏只处理实际点中的文件夹。
        case .contextualMenuForSidebar:
            source = target
        /// 空白处和工具栏不提供配置。
        default:
            return nil
        }

        // 允许仓库根和普通目录，由终端按所选目录本层判断是否启用驱动。
        guard let folder = Self.folderURL(source),
              folder.path != "/",
              !folder.pathComponents.contains(where: { $0.lowercased() == ".git" }) else {
            return nil
        }
        var info = stat()
        guard lstat(folder.path,
                    &info) == 0,
              info.st_mode & S_IFMT == S_IFDIR else {
            return nil
        }
        self.kind = kind
        self.folder = folder
        device = info.st_dev
        inode = info.st_ino
    }

    // FinderSync 只传目录和身份，宿主重新检查同一目录。
    func requestURL(id: UUID = UUID()) -> URL? {
        var parts = URLComponents()
        parts.scheme = "jobsgitfilter"
        parts.host = "open"
        parts.path = "/" + id.uuidString
        parts.queryItems = [
            URLQueryItem(name: "folder",
                         value: folder.path),
            URLQueryItem(name: "device",
                         value: String(device)),
            URLQueryItem(name: "inode",
                         value: String(inode))
        ]
        return parts.url
    }

    static func parse(_ url: URL) -> (id: UUID, target: Self)? {
        guard let parts = URLComponents(url: url,
                                        resolvingAgainstBaseURL: false),
              parts.scheme == "jobsgitfilter",
              parts.host == "open",
              parts.user == nil,
              parts.password == nil,
              parts.port == nil,
              parts.fragment == nil,
              let id = UUID(uuidString: String(parts.path.dropFirst())),
              parts.path == "/" + id.uuidString,
              let items = parts.queryItems,
              items.map(\.name) == ["folder", "device", "inode"],
              let path = items[0].value,
              path.hasPrefix("/"),
              !path.hasPrefix("//"),
              !path.contains("\0"),
              !path.split(separator: "/").contains(where: { $0 == "." || $0 == ".." }),
              let device = items[1].value.flatMap(dev_t.init),
              let inode = items[2].value.flatMap(ino_t.init) else {
            return nil
        }
        let folder = URL(fileURLWithPath: path,
                         isDirectory: true)
        guard let current = Self(kind: .contextualMenuForItems,
                                 selection: [folder],
                                 target: nil),
              current.folder.path == path,
              current.device == device,
              current.inode == inode else {
            return nil
        }
        return (id, current)
    }

    private static func folderURL(_ input: URL?) -> URL? {
        guard var url = input,
              url.isFileURL,
              url.host.map({ $0.isEmpty || $0.lowercased() == "localhost" }) ?? true,
              !url.path.contains("\0") else {
            return nil
        }
        url.removeAllCachedResourceValues()
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isSymbolicLinkKey, .isAliasFileKey, .isPackageKey]
        guard var values = try? url.resourceValues(forKeys: keys) else {
            return nil
        }
        #if !JOBS_ORDERED_FINDER_MENU
        // 联合菜单已解析过替身，独立扩展在这里解析。
        if values.isAliasFile == true && values.isSymbolicLink != true {
            guard let resolved = try? URL(resolvingAliasFileAt: url,
                                          options: [.withoutUI, .withoutMounting]),
                  resolved.isFileURL,
                  let resolvedValues = try? resolved.resourceValues(forKeys: keys) else {
                return nil
            }
            url = resolved
            values = resolvedValues
        }
        #endif
        guard values.isDirectory == true,
              values.isPackage != true,
              values.isSymbolicLink != true else {
            return nil
        }
        return url
    }
}
