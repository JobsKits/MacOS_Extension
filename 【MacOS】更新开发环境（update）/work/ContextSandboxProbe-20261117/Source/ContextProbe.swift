//
//  ContextProbe.swift
//  EnvironmentUpdateContextProbe
//
//  Created by Jobs on 2026年11月17日，星期二.
//

import Foundation
import Darwin

@main
struct ContextProbe {
    // 只读查询当前账户目录和生产桌面匹配逻辑，不枚举桌面内容。
    static func main() throws {
        let target = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ""
        let targetURL = target.isEmpty ? nil : URL(fileURLWithPath: target, isDirectory: true)
        let record: [String: Any] = [
            "pid": getpid(),
            "bundleIdentifier": Bundle.main.bundleIdentifier ?? "",
            "homeFromEnvironment": ProcessInfo.processInfo.environment["HOME"] ?? "",
            "homeFromNSHomeDirectory": NSHomeDirectory(),
            "homeFromFoundationAPI": FileManager.default.homeDirectoryForCurrentUser.path,
            "homeFromNSHomeDirectoryForUser": NSHomeDirectoryForUser(NSUserName()) ?? "",
            "homeFromGetPwUID": passwordDirectory(),
            "foundationDesktopURLs": FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).map(\.path),
            "productionDesktopURLs": EnvironmentUpdateContext.desktopURLs.map(\.path),
            "target": target,
            "productionCandidate": EnvironmentUpdateContext.candidateURL(isContainer: true, targetedURL: targetURL, selectedURLs: nil)?.path ?? "",
            "containerID": ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] ?? ""
        ]
        let data = try JSONSerialization.data(withJSONObject: record, options: [.prettyPrinted, .sortedKeys])
        FileHandle.standardOutput.write(data)
        FileHandle.standardOutput.write(Data("\n".utf8))
    }

    // 独立读取目录服务返回的 pw_dir，与生产实现作同源对照。
    static func passwordDirectory() -> String {
        var account = passwd()
        var result: UnsafeMutablePointer<passwd>?
        var buffer = [CChar](repeating: 0, count: 1_048_576)
        return buffer.withUnsafeMutableBufferPointer { storage in
            let status = getpwuid_r(getuid(), &account, storage.baseAddress, storage.count, &result)
            guard status == 0, let home = result?.pointee.pw_dir else {
                return "lookup-error:\(status)"
            }
            return String(cString: home)
        }
    }
}
