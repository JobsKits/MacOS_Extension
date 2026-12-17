//
//  MermaidTarget.swift
//  JobsMermaidExporterShared
//
//  Created by Jobs on 2026年12月13日，星期日.
//

import Darwin
import Foundation

enum MermaidTarget: Equatable {
    case desktop
    case documents([URL])

    static func selection(_ files: [URL]?) -> Self? {
        guard let files,
              !files.isEmpty,
              files.allSatisfy(isMarkdownDocument) else {
            return nil
        }
        return .documents(files)
    }

    static func background(_ url: URL?) -> Self? {
        // Finder 的桌面空白菜单可能没有 targetedURL。普通目录必须精确匹配桌面。
        guard let url else {
            return .desktop
        }
        guard url.isFileURL else {
            return nil
        }
        var desktops = FileManager.default.urls(for: .desktopDirectory,
                                                 in: .userDomainMask)
        if let home = accountHome() {
            desktops.append(home.appendingPathComponent("Desktop",
                                                        isDirectory: true))
        }
        let match = desktops.contains {
            $0.standardizedFileURL.path == url.standardizedFileURL.path ||
                $0.resolvingSymlinksInPath().path == url.resolvingSymlinksInPath().path
        }
        return match ? .desktop : nil
    }

    private static func isMarkdownDocument(_ url: URL) -> Bool {
        guard url.isFileURL,
              url.pathExtension.lowercased() == "md",
              !url.path.contains("\0") else {
            return false
        }
        var metadata = stat()
        return lstat(url.path,
                     &metadata) == 0 &&
            metadata.st_mode & mode_t(S_IFMT) == mode_t(S_IFREG)
    }

    // 沙盒中的用户目录可能指向容器，目录服务提供系统桌面的实际父目录。
    private static func accountHome() -> URL? {
        var account = passwd()
        var result: UnsafeMutablePointer<passwd>?
        let capacity = max(16_384,
                           Int(sysconf(_SC_GETPW_R_SIZE_MAX)))
        var buffer = [CChar](repeating: 0,
                             count: capacity)
        return buffer.withUnsafeMutableBufferPointer { storage in
            guard getpwuid_r(getuid(),
                             &account,
                             storage.baseAddress,
                             storage.count,
                             &result) == 0,
                  let home = result?.pointee.pw_dir else {
                return nil
            }
            return URL(fileURLWithPath: String(cString: home),
                       isDirectory: true)
        }
    }

    var arguments: [String] {
        switch self {
        case .desktop:
            return []
        case .documents(let files):
            return files.map(\.path)
        }
    }

    func requestURL(id: UUID = UUID()) -> URL? {
        var request = URLComponents()
        request.scheme = "jobsmermaidexporter"
        request.host = arguments.isEmpty ? "desktop" : "documents"
        request.path = "/" + id.uuidString
        if !arguments.isEmpty {
            request.queryItems = arguments.map { path in
                URLQueryItem(name: "path",
                             value: path)
            }
        }
        return request.url
    }

    static func parse(_ url: URL) -> (id: UUID, target: Self)? {
        guard let request = URLComponents(url: url,
                                          resolvingAgainstBaseURL: false),
              request.scheme == "jobsmermaidexporter",
              request.user == nil,
              request.password == nil,
              request.port == nil,
              request.fragment == nil,
              let id = UUID(uuidString: String(request.path.dropFirst())) else {
            return nil
        }
        if request.host == "desktop",
           request.query == nil {
            return (id, .desktop)
        }
        guard request.host == "documents",
              let items = request.queryItems else {
            return nil
        }
        var files: [URL] = []
        for item in items {
            guard item.name == "path",
                  let path = item.value,
                  path.hasPrefix("/"),
                  !path.contains("\0") else {
                return nil
            }
            files.append(URL(fileURLWithPath: path))
        }
        guard let selection = selection(files) else {
            return nil
        }
        return (id, selection)
    }
}
