//
//  ProjectWebsiteMenu.swift
//  JobsProjectWebsiteFinderSync
//
//  Created by Jobs on 2026年12月28日，星期一.
//

#if os(OSX)
import AppKit
#endif
import FinderSync

extension FIFinderSyncController {
    @discardableResult
    func byDirectoryURLs(_ urls: Set<URL>) -> Self {
        directoryURLs = urls
        return self
    }
}

extension NSMenu {
    static func make(
        target: AnyObject,
        action: Selector,
        tag: Int
    ) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        let item = menu.addItem(withTitle: "🏠 打开项目官网",
                                action: action,
                                keyEquivalent: "")
        item.target = target
        item.tag = tag
        return menu
    }
}

extension NSWorkspace.OpenConfiguration {
    static func forProjectWebsiteDocument() -> NSWorkspace.OpenConfiguration {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.promptsUserIfNeeded = true
        return configuration
    }

    static func forProjectWebsiteHost() -> NSWorkspace.OpenConfiguration {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.allowsRunningApplicationSubstitution = false
        configuration.addsToRecentItems = false
        configuration.activates = false
        return configuration
    }
}

extension NSAlert {
    private static func projectWebsiteAlert(style: NSAlert.Style) -> NSAlert {
        let alert = NSAlert()
        alert.alertStyle = style
        alert.icon = NSImage(named: "ProjectWebsite")
            ?? NSImage(systemSymbolName: "globe",
                       accessibilityDescription: "项目官网")
        return alert
    }

    static func websiteChoice(for file: URL) -> NSAlert {
        let alert = projectWebsiteAlert(style: .informational)
        alert.messageText = "打开项目官网"
        alert.informativeText = "本地首页为 \(file.path)\n选择远程官网时，将先检查 GitHub Pages 是否可用。"
        alert.addButton(withTitle: "本地官网").keyEquivalent = "\r"
        alert.addButton(withTitle: "远程官网")
        alert.addButton(withTitle: "取消").keyEquivalent = "\u{1B}"
        return alert
    }

    static func make(details: String) -> NSAlert {
        let alert = projectWebsiteAlert(style: .warning)
        alert.messageText = "无法打开项目官网"
        alert.informativeText = details
        alert.addButton(withTitle: "好")
        return alert
    }
}
