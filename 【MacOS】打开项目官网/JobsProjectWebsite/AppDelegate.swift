//
//  AppDelegate.swift
//  JobsProjectWebsite
//
//  Created by Jobs on 2026年12月28日，星期一.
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
            guard let request = ProjectWebsiteTarget.parse(url),
                  received.insert(request.id).inserted,
                  let homepage = request.target.homepage() else {
                continue
            }
            pending += 1
            chooseWebsite(for: request.target,
                          homepage: homepage)
        }
        scheduleExit()
    }

    private func chooseWebsite(
        for target: ProjectWebsiteTarget,
        homepage: ProjectWebsiteTarget.Homepage
    ) {
        NSApp.activate(ignoringOtherApps: true)
        let choice = NSAlert.websiteChoice(for: homepage.file).runModal()
        guard target.homepage() == homepage else {
            finish()
            return
        }
        switch choice {
        case .alertFirstButtonReturn:
            openInBrowser(homepage.file)
        case .alertSecondButtonReturn:
            Task { @MainActor in
                do {
                    let page = try await ProjectWebsiteResolver.resolve(target.folder)
                    guard target.homepage() == homepage else {
                        finish()
                        return
                    }
                    openInBrowser(page)
                } catch {
                    if target.homepage() == homepage {
                        NSAlert.make(details: error.localizedDescription).runModal()
                    }
                    finish()
                }
            }
        default:
            finish()
        }
    }

    private func openInBrowser(_ url: URL) {
        // HTML 文稿可能关联到编辑器，两个入口都交给系统默认的 HTTPS 浏览器。
        guard let reference = URL(string: "https://github.com/"),
              let browser = NSWorkspace.shared.urlForApplication(toOpen: reference) else {
            NSAlert.make(details: "请在系统设置中选择默认网页浏览器。").runModal()
            finish()
            return
        }
        NSWorkspace.shared.open([url],
                                withApplicationAt: browser,
                                configuration: .forProjectWebsiteDocument()) { _, error in
            DispatchQueue.main.async {
                if let error {
                    NSAlert.make(details: error.localizedDescription).runModal()
                }
                self.finish()
            }
        }
    }

    private func finish() {
        pending -= 1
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
