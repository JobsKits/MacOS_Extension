//
//  GitRepositoryValidator.swift
//  JobsProjectTools
//
//  Created by Jobs on 2026年10月24日，星期六.
//

import Darwin
import Foundation

/// 目录和 Git 元数据任一被替换后，旧的菜单请求都应失效。
struct GitPushTarget: Equatable {
    let folder: URL
    let identity: String
    let repository: String

    var fingerprint: String {
        return identity + "/" + repository
    }
}

/// Finder 同步回调只读检查元数据，兼容子目录、子模块和 linked worktree。
struct GitRepositoryValidator {
    private let fileManager = FileManager.default

    func isWorkingDirectory(at url: URL) -> Bool {
        return workingDirectory(at: url) != nil
    }

    /// 仅 push 不向上查找，父仓库及 .git 内部目录不能让子目录通过。
    func pushTarget(at url: URL) -> GitPushTarget? {
        guard url.isFileURL,
              url.host.map({ $0.isEmpty || $0.lowercased() == "localhost" }) ?? true,
              !url.path.contains("\0"),
              let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey, .isAliasFileKey, .isPackageKey]),
              values.isDirectory == true,
              values.isSymbolicLink != true,
              values.isAliasFile != true,
              values.isPackage != true else {
            return nil
        }
        let folder = url.standardizedFileURL.resolvingSymlinksInPath()
        guard folder.path != "/",
              !folder.pathComponents.contains(where: { $0.lowercased() == ".git" }),
              let identity = directoryIdentity(folder),
              let directories = gitDirectories(folder.appendingPathComponent(".git"),
                                               relativeTo: folder,
                                               forPush: true),
              let metadata = directoryIdentity(directories.git),
              let common = directoryIdentity(directories.common) else {
            return nil
        }
        return GitPushTarget(folder: folder,
                             identity: identity,
                             repository: metadata + "/" + common)
    }

    private func directoryIdentity(_ url: URL) -> String? {
        var info = stat()
        guard lstat(url.path,
                    &info) == 0,
              info.st_mode & S_IFMT == S_IFDIR else {
            return nil
        }
        return "\(info.st_dev):\(info.st_ino)"
    }

    /// 返回最近的有效工作树，避免从子目录打开时选中外层仓库。
    func workingDirectory(at url: URL) -> URL? {
        guard url.isFileURL,
              let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey, .isAliasFileKey, .isPackageKey]),
              values.isDirectory == true,
              values.isSymbolicLink != true,
              values.isAliasFile != true,
              values.isPackage != true else {
            return nil
        }
        var current = url.standardizedFileURL.resolvingSymlinksInPath()
        while true {
            // Git 元数据目录本身不属于工作树；损坏的内层仓库也不能借外层仓库通过。
            guard current.lastPathComponent != ".git" else {
                return nil
            }
            let marker = current.appendingPathComponent(".git")
            if (try? fileManager.attributesOfItem(atPath: marker.path)) != nil {
                return gitDirectories(marker,
                                      relativeTo: current) != nil ? current : nil
            }
            guard !isBareRepositoryMetadata(current) else {
                return nil
            }
            guard current.path != "/" else {
                return nil
            }
            current.deleteLastPathComponent()
        }
    }

    private func isBareRepositoryMetadata(_ directory: URL) -> Bool {
        guard ordinaryDirectory(directory.appendingPathComponent("objects")),
              ordinaryDirectory(directory.appendingPathComponent("refs")),
              let head = smallText(directory.appendingPathComponent("HEAD")), validHead(head),
              let config = smallText(directory.appendingPathComponent("config")) else {
            return false
        }
        return bareConfiguration(config,
                                 allowBooleanAliases: false)
    }

    private func bareConfiguration(
        _ config: String,
        allowBooleanAliases: Bool
    ) -> Bool {
        var isCoreSection = false
        for line in config.components(separatedBy: .newlines) {
            let value = line.trimmingCharacters(in: .whitespaces).lowercased()
            if value.hasPrefix("[") {
                isCoreSection = value == "[core]"
            } else if isCoreSection {
                let pair = value.split(separator: "=", maxSplits: 1).map {
                    $0.trimmingCharacters(in: .whitespaces)
                }
                guard pair.first == "bare" else {
                    continue
                }
                if allowBooleanAliases && (pair.count == 1 || ["yes", "on", "1"].contains(pair[1])) {
                    return true
                }
                if pair.count == 2 && pair[1] == "true" {
                    return true
                }
            }
        }
        return false
    }

    private func gitDirectories(
        _ marker: URL,
        relativeTo root: URL,
        forPush: Bool = false
    ) -> (git: URL, common: URL)? {
        guard let values = try? marker.resourceValues(forKeys: [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey]),
              values.isSymbolicLink != true else {
            return nil
        }
        let gitDirectory: URL
        if values.isDirectory == true {
            gitDirectory = marker
        } else {
            guard values.isRegularFile == true,
                  let text = smallText(marker),
                  text.hasPrefix(forPush ? "gitdir: " : "gitdir:"),
                  let resolved = pathURL(String(text.dropFirst(7)), relativeTo: root) else {
                return nil
            }
            gitDirectory = resolved
        }
        guard ordinaryDirectory(gitDirectory),
              let head = smallText(gitDirectory.appendingPathComponent("HEAD")),
              validHead(head),
              !forPush || !head.hasPrefix("ref: ") || isPushReference(head) else {
            return nil
        }
        let commonMarker = gitDirectory.appendingPathComponent("commondir")
        let commonDirectory: URL
        if fileManager.fileExists(atPath: commonMarker.path)
            || (forPush && (try? fileManager.attributesOfItem(atPath: commonMarker.path)) != nil) {
            guard let text = smallText(commonMarker),
                  let resolved = pathURL(text, relativeTo: gitDirectory) else {
                return nil
            }
            commonDirectory = resolved
        } else {
            commonDirectory = gitDirectory
        }
        guard ordinaryDirectory(commonDirectory),
              ordinaryDirectory(commonDirectory.appendingPathComponent("objects")),
              ordinaryDirectory(commonDirectory.appendingPathComponent("refs")),
              let config = smallText(commonDirectory.appendingPathComponent("config")) else {
            return nil
        }
        // 允许从裸仓库创建的独立 worktree，但不允许把裸仓库自身当工作树推送。
        if forPush && (config.isEmpty || (gitDirectory == commonDirectory
            && bareConfiguration(config,
                                 allowBooleanAliases: true))) {
            return nil
        }
        return (gitDirectory, commonDirectory)
    }

    private func isPushReference(_ head: String) -> Bool {
        let reference = head.dropFirst(5)
        return !reference.hasSuffix("/")
            && !reference.contains("..")
            && !reference.contains(where: { $0.isWhitespace })
    }

    private func ordinaryDirectory(_ url: URL) -> Bool {
        guard let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]) else {
            return false
        }
        return values.isDirectory == true && values.isSymbolicLink != true
    }

    private func smallText(_ url: URL) -> String? {
        guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]),
              values.isRegularFile == true,
              values.isSymbolicLink != true,
              (values.fileSize ?? 65_537) <= 65_536,
              let text = try? String(contentsOf: url, encoding: .utf8),
              !text.contains("\0") else {
            return nil
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func pathURL(_ text: String, relativeTo directory: URL) -> URL? {
        let path = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !path.isEmpty, !path.contains("\n"), !path.contains("\r"), !path.contains("\0") else {
            return nil
        }
        return (path.hasPrefix("/") ? URL(fileURLWithPath: path, isDirectory: true)
                : directory.appendingPathComponent(path, isDirectory: true)).standardizedFileURL
    }

    private func validHead(_ text: String) -> Bool {
        if text.hasPrefix("ref: refs/") {
            return text.count > 10 && !text.contains("\n") && !text.contains("\r")
        }
        return [40, 64].contains(text.count) && text.utf8.allSatisfy {
            (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0)
        }
    }
}
