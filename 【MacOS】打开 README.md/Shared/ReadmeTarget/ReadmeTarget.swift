//
//  ReadmeTarget.swift
//  JobsReadmeOpener
//
//  Created by Jobs on 2026年12月15日，星期二.
//

import Darwin
import Foundation
import FinderSync

struct ReadmeTarget: Equatable {
    let kind: FIMenuKind
    let file: URL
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
        // 只拼接一个固定文件名。lstat 拒绝同名目录、符号链接和设备文件。
        let candidate = folder.appendingPathComponent("README.md",
                                                       isDirectory: false)
        var info = stat()
        guard lstat(candidate.path,
                    &info) == 0,
              info.st_mode & S_IFMT == S_IFREG,
              (try? candidate.resourceValues(forKeys: [.isAliasFileKey]).isAliasFile) == false else {
            return nil
        }
        self.kind = kind
        file = candidate
        device = info.st_dev
        inode = info.st_ino
    }

    // FinderSync 只传目录和文件身份，宿主重新拼接固定文件名。
    func requestURL(id: UUID = UUID()) -> URL? {
        var parts = URLComponents()
        parts.scheme = "jobsreadmeopener"
        parts.host = "open"
        parts.path = "/" + id.uuidString
        parts.queryItems = [
            URLQueryItem(name: "folder",
                         value: file.deletingLastPathComponent().path),
            URLQueryItem(name: "device",
                         value: String(device)),
            URLQueryItem(name: "inode",
                         value: String(inode))
        ]
        return parts.url
    }

    static func parse(_ url: URL) -> (id: UUID, file: URL)? {
        guard let parts = URLComponents(url: url,
                                        resolvingAgainstBaseURL: false),
              parts.scheme == "jobsreadmeopener",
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
              current.file.deletingLastPathComponent().path == path,
              current.device == device,
              current.inode == inode else {
            return nil
        }
        return (id, current.file)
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
