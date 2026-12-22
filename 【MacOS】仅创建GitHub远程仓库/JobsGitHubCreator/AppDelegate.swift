//
//  AppDelegate.swift
//  JobsGitHubCreator
//
//  Created by Jobs on 2026年12月21日，星期一.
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
            guard let request = GitHubCreateTarget.parse(url) else {
                NSAlert.make(details: "目标已变化或无法访问，请重新右键文件夹。").runModal()
                continue
            }
            guard received.insert(request.id).inserted else {
                continue
            }
            do {
                try launch(request.target)
            } catch {
                NSAlert.make(details: error.localizedDescription).runModal()
            }
        }
        scheduleExit()
    }

    private func launch(_ target: GitHubCreateTarget) throws {
        guard let resource = Bundle.main.url(forResource: "CreateGitHubRepository",
                                              withExtension: "zsh"),
              let terminal = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") else {
            NSAlert.make(details: "未找到终端或随包脚本，请检查安装。").runModal()
            return
        }
        let request = try GitHubCreateTerminal(target: target,
                                          resource: resource)
        pending += 1
        NSWorkspace.shared.open([request.launcher],
                                withApplicationAt: terminal,
                                configuration: .forGitHubCreateTerminal()) { _, error in
            DispatchQueue.main.async {
                if let error {
                    request.cleanup()
                    NSAlert.make(details: error.localizedDescription).runModal()
                }
                self.pending -= 1
                self.scheduleExit()
            }
        }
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
