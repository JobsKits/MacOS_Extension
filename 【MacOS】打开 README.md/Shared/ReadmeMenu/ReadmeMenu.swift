//
//  ReadmeMenu.swift
//  JobsReadmeOpenerFinderSync
//
//  Created by Jobs on 2026年12月15日，星期二.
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
        let item = menu.addItem(withTitle: "📖 打开 README.md",
                                action: action,
                                keyEquivalent: "")
        item.target = target
        item.tag = tag
        return menu
    }
}

extension NSWorkspace.OpenConfiguration {
    static func forReadmeDocument() -> NSWorkspace.OpenConfiguration {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.promptsUserIfNeeded = true
        return configuration
    }

    static func forReadmeHost() -> NSWorkspace.OpenConfiguration {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.allowsRunningApplicationSubstitution = false
        configuration.addsToRecentItems = false
        configuration.activates = false
        return configuration
    }
}

extension NSAlert {
    static func make(details: String) -> NSAlert {
        let alert = NSAlert()
        alert.messageText = "无法打开 README.md"
        alert.informativeText = details
        alert.alertStyle = .warning
        alert.addButton(withTitle: "好")
        return alert
    }
}
