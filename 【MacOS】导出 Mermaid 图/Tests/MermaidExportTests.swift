//
//  MermaidExportTests.swift
//  JobsMermaidExporterTests
//
//  Created by Jobs on 2026年12月13日，星期日.
//

import AppKit
import FinderSync

// 只替换联合菜单的上下文来源，不登记扩展，也不向 Terminal 派发操作。
let orderedFinderProviderBundle = Bundle.main
private var container: URL?
private var selection: [URL]?

func orderedFinderTarget() -> URL? {
    return container
}

func orderedFinderSelection() -> [URL]? {
    return selection
}

@main
enum MermaidExportTests {
    @MainActor
    static func main() throws {
        let manager = FileManager.default
        let directory = manager.temporaryDirectory.appendingPathComponent("Mermaid 测试 ' " + UUID().uuidString)
        try manager.createDirectory(at: directory,
                                    withIntermediateDirectories: false)
        defer {
            try? manager.removeItem(at: directory)
        }
        let first = directory.appendingPathComponent("a * '$&+#? % #.MD")
        let second = directory.appendingPathComponent("b\n$(touch injected).md")
        let text = directory.appendingPathComponent("not-MD.txt")
        let folder = directory.appendingPathComponent("folder.md")
        try manager.createDirectory(at: folder,
                                    withIntermediateDirectories: false)
        for file in [first, second, text] {
            try Data().write(to: file)
        }

        let provider = FinderSync()
        let title = ["🧜 导出 Mermaid 图"]
        container = manager.urls(for: .desktopDirectory,
                                 in: .userDomainMask).first
        precondition(provider.menu(for: .contextualMenuForContainer)?.items.map(\.title) == title)
        container = directory.appendingPathComponent("Desktop")
        precondition(provider.menu(for: .contextualMenuForContainer) == nil)
        precondition(provider.menu(for: .contextualMenuForSidebar) == nil)
        for urls in [[], [text], [folder], [first, text]] {
            selection = urls
            precondition(provider.menu(for: .contextualMenuForItems) == nil)
        }
        for urls in [[first], [first, second]] {
            selection = urls
            precondition(provider.menu(for: .contextualMenuForItems)?.items.map(\.title) == title)
        }

        let script = directory.appendingPathComponent(MermaidTerminal.scriptName)
        try Data().write(to: directory.appendingPathComponent("export.cjs"))
        let probe = """
        printf '%s\\n' "$#"
        for source in "$@"; do printf '%s\\0' "$source"; done
        """
        try Data(probe.utf8).write(to: script)
        for target in [MermaidTarget.desktop, .documents([first, second])] {
            let uuid = UUID()
            let request = target.requestURL(id: uuid)!
            let decoded = MermaidTarget.parse(request)!
            precondition(decoded.id == uuid && decoded.target == target)
            let carrier = try MermaidTerminal.prepare(script: script,
                                                      arguments: decoded.target.arguments,
                                                      root: directory)
            let process = Process()
            let pipe = Pipe()
            process.currentDirectoryURL = directory
            process.executableURL = carrier
            process.standardOutput = pipe
            try process.run()
            process.waitUntilExit()
            let args = target.arguments
            let expected = "\(args.count)\n" + args.map { $0 + "\0" }.joined()
            precondition(process.terminationStatus == 0)
            precondition(pipe.fileHandleForReading.readDataToEndOfFile() == Data(expected.utf8))
            precondition(!manager.fileExists(atPath: carrier.deletingLastPathComponent().path))
            precondition(!manager.fileExists(atPath: directory.appendingPathComponent("injected").path))
        }
        let stale = MermaidTarget.documents([first, second]).requestURL()!
        try manager.removeItem(at: second)
        precondition(MermaidTarget.parse(stale) == nil)
        precondition(MermaidTarget.parse(URL(string: "jobsmermaidexporter://documents/\(UUID())?path=relative.md")!) == nil)
        print("Mermaid menu, request validation, argument boundaries and cleanup passed")
    }
}
