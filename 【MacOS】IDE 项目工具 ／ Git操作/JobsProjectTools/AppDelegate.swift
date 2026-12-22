//
//  AppDelegate.swift
//  JobsProjectTools
//
//  Created by Jobs on 2026年10月24日，星期六.
//

import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var pendingOperations = 0
    private var didFinishLaunching = false
    private var idleGeneration = 0
    private var recentRequests: [String: Date] = [:]

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSLog("JobsProjectTools host registering URL handler")
        NSAppleEventManager.shared().setEventHandler(self,
            andSelector: #selector(handleOpenURL(_:withReplyEvent:)),
            forEventClass: AEEventClass(kInternetEventClass), andEventID: AEEventID(kAEGetURL))
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        didFinishLaunching = true
        scheduleExit()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls { handle(url) }
    }

    @objc private func handleOpenURL(_ event: NSAppleEventDescriptor, withReplyEvent reply: NSAppleEventDescriptor) {
        if let value = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue,
           let url = URL(string: value) { handle(url) }
    }

    private func handle(_ url: URL) {
        guard let request = ProjectMenuRequest(url: url),
              ProjectMenuAction.visible(at: request.fileURL, enabled: ProjectMenuConfiguration.enabledFeatures()).contains(request.action) else {
            Self.showFailure("当前菜单功能已关闭，或项目位置 / 类型已改变，请重新右键。")
            scheduleExit()
            return
        }
        // macOS 可通过两条 URL 回调交付同一次点击；写操作只派发一次。
        let now = Date()
        recentRequests = recentRequests.filter { now.timeIntervalSince($0.value) < 1 }
        let key = request.url?.absoluteString ?? url.absoluteString
        guard recentRequests[key] == nil else {
            return
        }
        recentRequests[key] = now
        NSLog("JobsProjectTools host dispatch action=%@", request.action.rawValue)
        pendingOperations += 1
        idleGeneration += 1
        do {
            switch request.action {
            case .androidStudio, .vscode, .xcode:
                try IDEProjectOpener().open(request.action, at: request.fileURL) { self.finish() }
            case .gitSourcetree:
                try SourcetreeProjectOpener().open(at: request.fileURL) {
                    self.finish()
                }
            case .gitPull:
                launchInBackground {
                    try GitPullTerminalLauncher().launch(projectURL: request.fileURL, menuTitle: request.action.title)
                }
            case .gitPush:
                guard let target = request.pushTarget else {
                    throw CocoaError(.fileReadUnknown)
                }
                try launchPush(target)
            case .gitRollback:
                launchInBackground {
                    try GitRollbackTerminalLauncher().launch(projectURL: request.fileURL, menuTitle: request.action.title)
                }
            case .gitProxy:
                launchInBackground {
                    try GitProxyTerminalLauncher().launch(menuTitle: request.action.title)
                }
            case .gitEmptyCommitPush:
                launchInBackground {
                    _ = try TerminalOpener().openTerminal(from: request.fileURL, action: .gitEmptyCommitPush)
                }
            case .gitRemote:
                launchInBackground {
                    try GitRemoteBrowserOpener().open(from: request.fileURL)
                }
            case .gitRemoteCopy:
                let remote = try GitRemoteResolver().remoteURLString(from: request.fileURL)
                NSPasteboard.general.clearContents()
                guard NSPasteboard.general.setString(remote, forType: .string) else {
                    throw NSError(domain: "JobsProjectTools", code: 3,
                                  userInfo: [NSLocalizedDescriptionKey: "写入剪贴板失败。"])
                }
                finish()
            }
        } catch {
            Self.showFailure(error.localizedDescription)
            finish()
        }
    }

    private func launchPush(_ target: GitPushTarget) throws {
        guard let resource = Bundle.main.url(forResource: "PushGitRepository",
                                             withExtension: "zsh"),
              let terminal = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") else {
            throw NSError(domain: "JobsProjectTools",
                          code: 5,
                          userInfo: [NSLocalizedDescriptionKey: "未找到终端或随包推送脚本，请检查安装。"])
        }
        let request = try GitPushTerminal(target: target,
                                          resource: resource)
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.addsToRecentItems = false
        configuration.allowsRunningApplicationSubstitution = false
        NSWorkspace.shared.open([request.launcher],
                                withApplicationAt: terminal,
                                configuration: configuration) { _, error in
            DispatchQueue.main.async {
                if let error {
                    request.cleanup()
                    Self.showFailure(error.localizedDescription)
                }
                self.finish()
            }
        }
    }

    private func launchInBackground(_ operation: @escaping () throws -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            var failure: String?
            do {
                try operation()
            } catch {
                failure = error.localizedDescription
            }
            let message = failure
            DispatchQueue.main.async {
                if let message {
                    Self.showFailure(message)
                }
                self.finish()
            }
        }
    }

    private func finish() {
        pendingOperations -= 1
        scheduleExit()
    }

    private func scheduleExit() {
        guard didFinishLaunching, pendingOperations == 0 else { return }
        idleGeneration += 1
        let generation = idleGeneration
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            guard self.pendingOperations == 0, generation == self.idleGeneration else { return }
            NSApp.terminate(nil)
        }
    }

    static func showFailure(_ message: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "项目工具操作失败"
        alert.informativeText = message
        alert.addButton(withTitle: "好")
        alert.runModal()
    }
}
