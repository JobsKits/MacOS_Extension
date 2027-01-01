//
//  ProjectWebsiteNetworkTests.swift
//  JobsProjectWebsite
//
//  Created by Jobs on 2026年12月28日，星期一.
//

import Foundation

// 测试请求全部由本地协议接管，不访问实际站点。
private final class WebsiteProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool {
        return true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        return request
    }

    override func startLoading() {
        precondition(request.httpMethod == "GET")
        let url = request.url!
        if url.lastPathComponent == "timeout" {
            client?.urlProtocol(self,
                                didFailWithError: URLError(.timedOut))
            return
        }
        let status = Int(url.lastPathComponent) ?? 200
        let mimeType = url.lastPathComponent == "not-html" ? "application/json" : "text/html; charset=utf-8"
        let response = HTTPURLResponse(url: url,
                                       statusCode: status,
                                       httpVersion: "HTTP/1.1",
                                       headerFields: ["Content-Type": mimeType])!
        client?.urlProtocol(self,
                            didReceive: response,
                            cacheStoragePolicy: .notAllowed)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

@main
struct ProjectWebsiteNetworkTests {
    static func main() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder,
                                                withIntermediateDirectories: false)
        defer {
            try? FileManager.default.removeItem(at: folder)
        }
        let script = folder.appendingPathComponent("probe.zsh")
        try "sleep 10\n".write(to: script,
                               atomically: true,
                               encoding: .utf8)
        let start = Date()
        do {
            _ = try ProjectWebsiteResolver.address(for: folder,
                                                   script: script,
                                                   resolveOnly: true,
                                                   timeout: 0.25)
            preconditionFailure("超时须提示重试")
        } catch {
            precondition(error.localizedDescription.contains("超时") && Date().timeIntervalSince(start) < 3)
        }
        try "exit 4\n".write(to: script,
                             atomically: true,
                             encoding: .utf8)
        do {
            _ = try ProjectWebsiteResolver.address(for: folder,
                                                   script: script,
                                                   resolveOnly: true)
            preconditionFailure("工作树读取错误须与网络故障区分")
        } catch {
            precondition(error.localizedDescription.contains("文件夹访问权限"))
        }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [WebsiteProtocol.self]
        let session = URLSession(configuration: configuration)
        defer {
            session.invalidateAndCancel()
        }
        let cases = [
            ("200", false, true),
            ("404", false, false),
            ("302", false, false),
            ("not-html", false, false),
            ("timeout", true, false),
            ("timeout", true, true),
            ("503", true, true),
            ("503", true, false)
        ]
        for (path, shouldRetry, shouldOpen) in cases {
            let page = URL(string: "https://example.github.io/Project/\(path)")!
            var retries = 0
            do {
                try await ProjectWebsiteResolver.check(page,
                                                       session: session) {
                    retries += 1
                    return shouldOpen
                }
                precondition(shouldOpen)
            } catch {
                precondition(!shouldOpen && error.localizedDescription.contains(page.absoluteString))
                if let status = Int(path) {
                    precondition(error.localizedDescription.contains("HTTP \(status)"))
                }
            }
            precondition(retries == (shouldRetry ? 1 : 0))
        }
        print("PASS: \(cases.count) project website response checks, 2 local error checks")
    }
}
