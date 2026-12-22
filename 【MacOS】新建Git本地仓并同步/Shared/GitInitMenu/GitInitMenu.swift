//
//  GitInitMenu.swift
//  JobsGitInitializerFinderSync
//
//  Created by Jobs on 2026年12月21日，星期一.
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
        let item = menu.addItem(withTitle: GitInitTarget.menuTitle,
                                action: action,
                                keyEquivalent: "")
        item.target = target
        item.tag = tag
        return menu
    }
}

extension NSWorkspace.OpenConfiguration {
    static func forGitInitTerminal() -> NSWorkspace.OpenConfiguration {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.addsToRecentItems = false
        configuration.allowsRunningApplicationSubstitution = false
        return configuration
    }

    static func forGitInitHost() -> NSWorkspace.OpenConfiguration {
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
        alert.messageText = "无法新建Git本地仓并同步"
        alert.informativeText = details
        alert.alertStyle = .warning
        alert.addButton(withTitle: "好")
        return alert
    }
}
