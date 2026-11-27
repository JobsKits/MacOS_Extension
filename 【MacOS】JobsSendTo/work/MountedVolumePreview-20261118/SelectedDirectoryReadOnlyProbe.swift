//
//  SelectedDirectoryReadOnlyProbe.swift
//  JobsSendToReadOnlyVerification
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import Foundation

@main
enum SelectedDirectoryReadOnlyProbe {
    static func main() throws {
        guard CommandLine.arguments.count == 4 else {
            throw SendToCoreError.rejected("需要卷根、卷内目录和源目录三个只读校验参数。")
        }
        let rootURL = URL(fileURLWithPath: CommandLine.arguments[1]).standardizedFileURL
        let folderURL = URL(fileURLWithPath: CommandLine.arguments[2]).standardizedFileURL
        let sourceURL = URL(fileURLWithPath: CommandLine.arguments[3]).standardizedFileURL
        guard let root = try SendToCore.volumes().first(where: { $0.url == rootURL }) else {
            throw SendToCoreError.rejected("原卷不属于当前严格可写候选；未执行任何复制。")
        }
        let target = try SendToCore.selectedDirectory(root: root, folder: folderURL)
        let sources = try SendToCore.snapshotSources([sourceURL])
        let result: [String: Any] = [
            "sourceCount": sources.count,
            "sourceIsDirectory": sources.first?.kind == .directory,
            "selectedDirectoryAnchored": target.url == folderURL && target.rootURL == root.url && target.rootIdentity == root.identity,
            "selectedDirectoryWritable": FileManager.default.isWritableFile(atPath: target.url.path),
            "canCopy": SendToCore.canCopy(sources: sources, destination: target),
            "fileContentRead": false,
            "taskCreated": false,
            "targetFileCreated": false,
            "copyOrResumeCalled": false,
            "networkMountCalled": false,
            "actualGUISelectionVerified": false
        ]
        let output = try JSONSerialization.data(withJSONObject: result, options: [.sortedKeys, .prettyPrinted])
        print(String(decoding: output, as: UTF8.self))
    }
}
