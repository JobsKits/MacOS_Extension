//
//  AppDelegate.swift
//  JobsReadmeOpener
//
//  Created by Jobs on 2026年12月15日，星期二.
//

#if os(OSX)
import AppKit
#endif

final class AppDelegate: NSObject,
    NSApplicationDelegate {
    private var received = Set<UUID>()
    private var pending = 0
    private var exitTask: DispatchWorkItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        scheduleExit()
    }

    func application(
        _ application: NSApplication,
        open urls: [URL]
    ) {
        exitTask?.cancel()
        for url in urls {
            guard let request = ReadmeTarget.parse(url) else {
                NSAlert.make(details: "目标已变化或无法访问，请重新右键文件夹。").runModal()
                continue
            }
            guard received.insert(request.id).inserted else {
                continue
            }
            pending += 1
            NSWorkspace.shared.open(request.file,
                                    configuration: .forReadmeDocument()) { _, error in
                DispatchQueue.main.async {
                    if let error {
                        NSAlert.make(details: error.localizedDescription).runModal()
                    }
                    self.pending -= 1
                    self.scheduleExit()
                }
            }
        }
        scheduleExit()
    }

    private func scheduleExit() {
        exitTask?.cancel()
        guard pending == 0 else {
            return
        }
        // 启动通知和 URL 事件到达顺序不固定，等待本轮所有打开请求结束。
        let task = DispatchWorkItem {
            NSApp.terminate(nil)
        }
        exitTask = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 1,
                                      execute: task)
    }
}
