//
//  MermaidTerminal.swift
//  JobsMermaidExporter
//
//  Created by Jobs on 2026年12月13日，星期日.
//

import AppKit

enum MermaidTerminal {
    static let scriptName = "【MacOS】导出Mermaid图.command"

    @MainActor
    static func open(
        _ target: MermaidTarget,
        completion: @escaping (Error?) -> Void
    ) {
        do {
            guard let resources = Bundle.main.resourceURL else {
                throw CocoaError(.fileNoSuchFile)
            }
            let script = resources.appendingPathComponent(scriptName)
                .appendingPathComponent(scriptName)
            let carrier = try prepare(script: script,
                                      arguments: target.arguments)
            let terminal = URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app",
                               isDirectory: true)
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.addsToRecentItems = false
            configuration.allowsRunningApplicationSubstitution = false
            NSWorkspace.shared.open([carrier],
                                    withApplicationAt: terminal,
                                    configuration: configuration) { _, error in
                if error != nil {
                    try? FileManager.default.removeItem(at: carrier.deletingLastPathComponent())
                }
                DispatchQueue.main.async {
                    completion(error)
                }
            }
        } catch {
            completion(error)
        }
    }

    // Terminal 只打开随机命名的本地文件，不将文件名拼入交互式命令行。
    static func prepare(
        script: URL,
        arguments: [String],
        root: URL = FileManager.default.temporaryDirectory
    ) throws -> URL {
        let manager = FileManager.default
        guard manager.isReadableFile(atPath: script.path),
              manager.isReadableFile(atPath: script.deletingLastPathComponent().appendingPathComponent("export.cjs").path) else {
            throw NSError(domain: "JobsMermaidExporter",
                          code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "导出脚本缺失，请重新安装「导出 Mermaid 图」。"])
        }
        let directory = root.appendingPathComponent("JobsMermaid-" + UUID().uuidString,
                                                    isDirectory: true)
        try manager.createDirectory(at: directory,
                                    withIntermediateDirectories: false,
                                    attributes: [.posixPermissions: 0o700])
        let carrier = directory.appendingPathComponent("Mermaid.command")
        let command = ([script.path] + arguments).map(quote)
            .joined(separator: " ")
        let body = """
        #!/bin/zsh -f
        /bin/rm -f -- "$0"
        /bin/rmdir -- "${0:h}"
        export JOBS_CONTEXT_MENU_TITLE='🧜 导出 Mermaid 图'
        exec /bin/zsh \(command)
        """ + "\n"
        do {
            try body.write(to: carrier,
                           atomically: true,
                           encoding: .utf8)
            try manager.setAttributes([.posixPermissions: 0o700],
                                      ofItemAtPath: carrier.path)
            return carrier
        } catch {
            try? manager.removeItem(at: directory)
            throw error
        }
    }

    private static func quote(_ value: String) -> String {
        return "'" + value.replacingOccurrences(of: "'",
                                                with: "'\\''") + "'"
    }
}
