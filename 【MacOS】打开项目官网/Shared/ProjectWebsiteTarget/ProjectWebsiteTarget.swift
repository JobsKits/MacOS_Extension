//
//  ProjectWebsiteTarget.swift
//  JobsProjectWebsite
//
//  Created by Jobs on 2026年12月28日，星期一.
//

import Darwin
import Foundation
import FinderSync

struct ProjectWebsiteTarget: Equatable {
    struct Homepage: Equatable {
        let file: URL
        let device: dev_t
        let inode: ino_t
    }

    private static let directories = [".官网", "官网"]
    let kind: FIMenuKind
    let folder: URL
    private let device: dev_t
    private let inode: ino_t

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
        /// 侧边栏和目录空白处不沿用内容区的选中项。
        case .contextualMenuForSidebar, .contextualMenuForContainer:
            source = target
        /// 工具栏等入口没有明确的文件夹。
        default:
            return nil
        }
        guard let folder = Self.folderURL(source),
              kind != .contextualMenuForContainer || !Self.isDesktop(folder) else {
            return nil
        }
        // 右键只看直属目录，空目录也显示菜单。点击后才检查首页。
        guard let info = Self.directoryInfo(folder),
              Self.directories.contains(where: { Self.directoryInfo(folder.appendingPathComponent($0)) != nil }) else {
            return nil
        }
        self.kind = kind
        self.folder = folder
        device = info.st_dev
        inode = info.st_ino
    }

    private static func directoryInfo(_ url: URL) -> stat? {
        var info = stat()
        guard lstat(url.path,
                    &info) == 0,
              info.st_mode & S_IFMT == S_IFDIR else {
            return nil
        }
        return info
    }

    func homepage() -> Homepage? {
        guard let root = Self.directoryInfo(folder),
              root.st_dev == device,
              root.st_ino == inode else {
            return nil
        }
        for name in Self.directories {
            let directory = folder.appendingPathComponent(name,
                                                          isDirectory: true)
            guard Self.directoryInfo(directory) != nil else {
                continue
            }
            let file = directory.appendingPathComponent("index.html",
                                                        isDirectory: false)
            var info = stat()
            guard lstat(file.path,
                        &info) == 0,
                  info.st_mode & S_IFMT == S_IFREG,
                  (try? file.resourceValues(forKeys: [.isAliasFileKey]).isAliasFile) == false else {
                continue
            }
            return Homepage(file: file,
                            device: info.st_dev,
                            inode: info.st_ino)
        }
        return nil
    }

    // 只传文件夹身份，宿主自行查找首页，不接收任意文件名或网址。
    func requestURL(id: UUID = UUID()) -> URL? {
        var parts = URLComponents()
        parts.scheme = "jobsprojectwebsite"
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

    static func parse(_ url: URL) -> (id: UUID, target: ProjectWebsiteTarget)? {
        guard let parts = URLComponents(url: url,
                                        resolvingAgainstBaseURL: false),
              parts.scheme == "jobsprojectwebsite",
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

    private static func isDesktop(_ folder: URL) -> Bool {
        // FinderSync 沙盒的主目录可能指向容器，另查当前账户的实际桌面。
        var desktops = FileManager.default.urls(for: .desktopDirectory,
                                                 in: .userDomainMask)
        if let home = NSHomeDirectoryForUser(NSUserName()) {
            desktops.append(URL(fileURLWithPath: home,
                                isDirectory: true).appendingPathComponent("Desktop",
                                                                         isDirectory: true))
        }
        return desktops.contains { $0.standardizedFileURL.path == folder.standardizedFileURL.path }
    }
}
