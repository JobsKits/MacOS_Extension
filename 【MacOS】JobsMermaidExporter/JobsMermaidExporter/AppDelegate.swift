//
//  AppDelegate.swift
//  JobsMermaidExporter
//
//  Created by Jobs on 2026年12月13日，星期日.
//

import AppKit

final class AppDelegate: NSObject,
    NSApplicationDelegate {
    private var handled = Set<UUID>()
    private var pending = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        scheduleExit()
    }

    func application(
        _ application: NSApplication,
        open urls: [URL]
    ) {
        for url in urls {
            guard let request = MermaidTarget.parse(url) else {
                showFailure("所选文件已变化或请求无效，请重新右键。")
                continue
            }
            guard handled.insert(request.id).inserted else {
                continue
            }
            pending += 1
            MermaidTerminal.open(request.target) { error in
                if let error {
                    self.showFailure(error.localizedDescription)
                }
                self.pending -= 1
                self.scheduleExit()
            }
        }
        scheduleExit()
    }

    private func scheduleExit() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            if self.pending == 0 {
                NSApp.terminate(nil)
            }
        }
    }

    private func showFailure(_ details: String) {
        let alert = NSAlert()
        alert.messageText = "无法导出 Mermaid 图"
        alert.informativeText = details
        alert.runModal()
    }
}
