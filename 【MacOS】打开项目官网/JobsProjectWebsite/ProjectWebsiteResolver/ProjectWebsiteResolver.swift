//
//  ProjectWebsiteResolver.swift
//  JobsProjectWebsite
//
//  Created by Jobs on 2026年12月28日，星期一.
//

import Darwin
import Foundation

final class ProjectWebsiteResolver: NSObject,
    URLSessionTaskDelegate {
    struct Failure: LocalizedError {
        let message: String

        var errorDescription: String? {
            return message
        }
    }

    static func resolve(_ folder: URL) async throws -> URL {
        guard let script = Bundle.main.url(forResource: "【MacOS】ResolveProjectWebsite",
                                           withExtension: "zsh") else {
            throw Failure(message: "缺少官网地址检查脚本，请重新安装「打开项目官网」。")
        }
        guard let page = try address(for: folder,
                                     script: script,
                                     resolveOnly: true) else {
            throw Failure(message: "无法确定「\(folder.lastPathComponent)」对应的 GitHub Pages 地址。请核对 GitHub 远端和当前文件夹 README.md 中的官网链接。")
        }

        // 先按系统网络设置访问。只在连接失败或服务暂时不可用时，复查同一地址。
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        configuration.timeoutIntervalForResource = 10
        let session = URLSession(configuration: configuration)
        defer {
            session.invalidateAndCancel()
        }
        try await check(page,
                        session: session) {
            return try address(for: folder,
                               script: script,
                               resolveOnly: false) == page
        }
        return page
    }

    // 与浏览器一样发 GET，只读取响应头。拒绝跳转，避免打开登录页或无关站点。
    static func check(
        _ page: URL,
        session: URLSession,
        retry: () throws -> Bool
    ) async throws {
        let request = URLRequest(url: page,
                                 cachePolicy: .reloadIgnoringLocalCacheData,
                                 timeoutInterval: 8)
        let response: URLResponse
        do {
            let (bytes, headers) = try await session.bytes(for: request,
                                                           delegate: ProjectWebsiteResolver())
            bytes.task.cancel()
            response = headers
        } catch {
            if try retry() {
                return
            }
            throw Failure(message: "无法连接官网。\n\(page.absoluteString)\n\(error.localizedDescription)")
        }
        guard let http = response as? HTTPURLResponse,
              http.url == page else {
            throw Failure(message: "官网响应地址不匹配，已停止打开。\n\(page.absoluteString)")
        }
        if http.statusCode == 200, http.mimeType?.lowercased() == "text/html" {
            return
        }
        if [408, 429, 500, 502, 503, 504].contains(http.statusCode), try retry() {
            return
        }
        let reason: String
        switch http.statusCode {
        case 404:
            reason = "未找到官网首页，请核对部署路径。"
        case 300..<400:
            reason = "官网地址发生跳转，请核对最终地址。"
        case 200:
            reason = "返回的内容不是 HTML 首页。"
        default:
            reason = "站点暂时无法提供首页。"
        }
        throw Failure(message: "\(reason)（HTTP \(http.statusCode)）\n\(page.absoluteString)")
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping @Sendable (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }

    static func address(
        for folder: URL,
        script: URL,
        resolveOnly: Bool,
        timeout: TimeInterval = 15
    ) throws -> URL? {
        let output = Pipe()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-f", script.path, folder.path] + (resolveOnly ? ["--resolve-only"] : [])
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        // 首次访问「文稿」时系统可能正在等待用户决定。不能让配套应用无限等待 Git。
        let finished = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in
            finished.signal()
        }
        try process.run()
        if finished.wait(timeout: .now() + timeout) == .timedOut {
            let pid = process.processIdentifier
            if process.isRunning, pid > 1, getpgid(pid) == pid {
                // 仅结束本次独立进程组中的地址检查和它启动的只读子进程。
                kill(-pid,
                     SIGTERM)
            } else if process.isRunning {
                process.terminate()
            }
            throw Failure(message: "读取「\(folder.lastPathComponent)」超时。请先处理系统的文件夹访问提示，再重试。")
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        if process.terminationStatus == 4 {
            throw Failure(message: "无法读取「\(folder.lastPathComponent)」的 Git 仓库。请检查文件夹访问权限及工作树状态。")
        }
        guard process.terminationStatus == 0,
              let address = String(data: data,
                                   encoding: .utf8)?.trimmingCharacters(in: .newlines),
              let page = URL(string: address),
              page.scheme == "https",
              page.host?.lowercased().hasSuffix(".github.io") == true,
              page.user == nil,
              page.password == nil,
              page.port == nil,
              page.query == nil,
              page.fragment == nil else {
            return nil
        }
        return page
    }
}
