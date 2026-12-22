//
//  AppDelegate.swift
//  JobsFrontendTools
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var idleExit: DispatchWorkItem?
    private var devEcoRequestsInFlight = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        scheduleExit()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard urls.count == 1, let url = urls.first, let request = FrontendRequest(url: url), request.isAllowed else {
            scheduleExit()
            return
        }
        idleExit?.cancel()
        if request.action == .openDevEco {
            openInDevEco(request.directory)
            return
        }
        do {
            try launch(request)
        } catch {
            let alert = NSAlert(error: error)
            alert.runModal()
        }
        scheduleExit()
    }

    private func openInDevEco(_ directory: URL) {
        let workspace = NSWorkspace.shared
        guard let appURL = workspace.urlForApplication(withBundleIdentifier: "com.huawei.devecostudio.ds") else {
            NSApp.activate(ignoringOtherApps: true)
            let alert = NSAlert()
            alert.messageText = "找不到 DevEco Studio"
            alert.informativeText = "安装 DevEco Studio 后，再从 Finder 右键打开该工程。"
            alert.runModal()
            scheduleExit()
            return
        }

        devEcoRequestsInFlight += 1
        workspace.open([directory], withApplicationAt: appURL, configuration: NSWorkspace.OpenConfiguration()) { _, error in
            DispatchQueue.main.async {
                self.devEcoRequestsInFlight -= 1
                if let error {
                    NSApp.activate(ignoringOtherApps: true)
                    let alert = NSAlert(error: error)
                    alert.runModal()
                }
                self.scheduleExit()
            }
        }
    }

    private func launch(_ request: FrontendRequest) throws {
        guard let tools = Bundle.main.resourceURL?.appendingPathComponent("Support",
                                                                         isDirectory: true),
              let script = FrontendRequest.worker(in: tools) else {
            throw NSError(domain: "JobsFrontendTools", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "找不到开发工具脚本，请重新安装。"])
        }
        if request.action == .setup {
            let window = Process()
            window.executableURL = tools.appendingPathComponent("JobsRNSetup")
            window.arguments = request.setupArguments(tools: tools)
            try window.run()
            return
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
        guard devEcoRequestsInFlight == 0 else {
            return
        }
        let work = DispatchWorkItem {
            NSApp.terminate(nil)
        }
        idleExit = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: work)
    }
}
