//
//  AppDelegate.swift
//  JobsFrontendTools
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var idleExit: DispatchWorkItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        scheduleExit()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard urls.count == 1, let url = urls.first, let request = FrontendRequest(url: url), request.isAllowed else {
            scheduleExit()
            return
        }
        idleExit?.cancel()
        do {
            try launch(request)
        } catch {
            let alert = NSAlert(error: error)
            alert.runModal()
        }
        scheduleExit()
    }

    private func launch(_ request: FrontendRequest) throws {
        guard let script = Bundle.main.url(forResource: "JobsFrontendTools", withExtension: "sh", subdirectory: "Support") else {
            throw NSError(domain: "JobsFrontendTools", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "找不到开发工具脚本，请重新安装。"])
        }
        let command = request.terminalCommand(script: script)

        let scriptSource = """
        on run argv
            tell application "Terminal"
                activate
                do script (item 1 of argv)
            end tell
        end run
        """
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", scriptSource, command]
        process.standardError = output
        process.standardOutput = output
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw NSError(domain: "JobsFrontendTools", code: Int(process.terminationStatus),
                          userInfo: [NSLocalizedDescriptionKey: "无法打开 Terminal。\n" + String(decoding: data, as: UTF8.self)])
        }
    }

    private func scheduleExit() {
        idleExit?.cancel()
        let work = DispatchWorkItem {
            NSApp.terminate(nil)
        }
        idleExit = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: work)
    }
}
