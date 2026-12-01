//
//  SendToFactories.swift
//  JobsSendTo
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import AppKit
import FinderSync

extension NSView {

    @discardableResult
    func byWidth(_ value: CGFloat) -> Self {
        widthAnchor.constraint(equalToConstant: value).isActive = true
        return self
    }
}

extension NSMenu {

    static func make(title: String = "") -> NSMenu {
        let menu = NSMenu(title: title)
        menu.autoenablesItems = false
        return menu
    }

    @discardableResult
    func byAddItem(_ item: NSMenuItem) -> Self {
        addItem(item)
        return self
    }

    @discardableResult
    func byInsertItem(_ item: NSMenuItem, at index: Int) -> Self {
        insertItem(item, at: index)
        return self
    }
}

extension NSMenuItem {

    static func make(title: String,
                     action: Selector? = nil,
                     target: AnyObject? = nil,
                     keyEquivalent: String = "",
                     enabled: Bool = true) -> NSMenuItem {
        let item = NSMenuItem(title: title,
                              action: action,
                              keyEquivalent: keyEquivalent)
        item.target = target
        item.isEnabled = enabled
        return item
    }

    @discardableResult
    func bySubmenu(_ value: NSMenu) -> Self {
        submenu = value
        return self
    }

    @discardableResult
    func byTag(_ value: Int) -> Self {
        tag = value
        return self
    }
}

extension NSWorkspace.OpenConfiguration {

    static func make() -> NSWorkspace.OpenConfiguration {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.promptsUserIfNeeded = false
        configuration.addsToRecentItems = false
        configuration.allowsRunningApplicationSubstitution = false
        return configuration
    }
}

extension NSWorkspace {

    @discardableResult
    func byOpenURLs(_ urls: [URL],
                    withApplicationAt applicationURL: URL,
                    configuration: NSWorkspace.OpenConfiguration,
                    completionHandler: @escaping (NSRunningApplication?, Error?) -> Void) -> Self {
        open(urls,
             withApplicationAt: applicationURL,
             configuration: configuration,
             completionHandler: completionHandler)
        return self
    }
}

extension FIFinderSyncController {

    @discardableResult
    func byDirectoryURLs(_ urls: Set<URL>) -> Self {
        directoryURLs = urls
        return self
    }
}

extension NSApplication {

    @discardableResult
    func byDelegate(_ value: NSApplicationDelegate) -> Self {
        delegate = value
        return self
    }

    @discardableResult
    func byMainMenu(_ value: NSMenu) -> Self {
        mainMenu = value
        return self
    }
}

extension NSWindow {

    @discardableResult
    func byInitialFirstResponder(_ value: NSView) -> Self {
        initialFirstResponder = value
        return self
    }

    @discardableResult
    func byMakeFirstResponder(_ value: NSResponder) -> Self {
        makeFirstResponder(value)
        return self
    }
}

extension NSAlert {

    static func make() -> NSAlert {
        return NSAlert()
    }

    @discardableResult
    func byIcon(_ value: NSImage?) -> Self {
        icon = value
        return self
    }

    @discardableResult
    func byMessageText(_ value: String) -> Self {
        messageText = value
        return self
    }

    @discardableResult
    func byInformativeText(_ value: String) -> Self {
        informativeText = value
        return self
    }

    @discardableResult
    func byAlertStyle(_ value: NSAlert.Style) -> Self {
        alertStyle = value
        return self
    }

    @discardableResult
    func byAccessoryView(_ value: NSView) -> Self {
        accessoryView = value
        return self
    }

    @discardableResult
    func byAddButton(_ title: String) -> Self {
        addButton(withTitle: title)
        return self
    }
}

extension NSTextField {

    static func make(labelWithString value: String) -> NSTextField {
        return NSTextField(labelWithString: value)
    }

    static func make(frame: NSRect) -> NSTextField {
        return NSTextField(frame: frame)
    }

    @discardableResult
    func byStringValue(_ value: String) -> Self {
        stringValue = value
        return self
    }

    @discardableResult
    func bySelectText(_ sender: Any?) -> Self {
        selectText(sender)
        return self
    }

    @discardableResult
    func byWrapping(_ value: Bool) -> Self {
        cell?.wraps = value
        cell?.isScrollable = false
        maximumNumberOfLines = 0
        isSelectable = true
        return self
    }
}

extension NSScrollView {

    static func make(document: NSTextField, frame: NSRect) -> NSScrollView {
        let width = frame.width - 20
        let height = document.cell?.cellSize(forBounds: NSRect(x: 0, y: 0, width: width, height: 100000)).height ?? frame.height
        document.frame = NSRect(x: 0, y: 0, width: width, height: max(frame.height, height))
        let scroll = NSScrollView(frame: frame)
        scroll.documentView = document
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        return scroll
    }
}

extension NSAppearance {

    static func make(named name: NSAppearance.Name) -> NSAppearance? {
        return NSAppearance(named: name)
    }
}

extension NSApplication {

    @discardableResult
    func byAppearance(_ value: NSAppearance?) -> Self {
        appearance = value
        return self
    }
}

extension NSPopUpButton {

    static func make(frame: NSRect, pullsDown: Bool = false) -> NSPopUpButton {
        return NSPopUpButton(frame: frame, pullsDown: pullsDown)
    }

    @discardableResult
    func byItems(_ titles: [String]) -> Self {
        addItems(withTitles: titles)
        return self
    }

    @discardableResult
    func bySelectedIndex(_ index: Int) -> Self {
        selectItem(at: index)
        return self
    }

    @discardableResult
    func byTarget(_ value: AnyObject) -> Self {
        target = value
        return self
    }

    @discardableResult
    func byAction(_ value: Selector) -> Self {
        action = value
        return self
    }

    @discardableResult
    func byAccessibilityLabel(_ value: String) -> Self {
        setAccessibilityLabel(value)
        return self
    }
}

extension NSStackView {

    static func make(views: [NSView]) -> NSStackView {
        return NSStackView(views: views)
    }

    @discardableResult
    func byOrientation(_ value: NSUserInterfaceLayoutOrientation) -> Self {
        orientation = value
        return self
    }

    @discardableResult
    func byDistribution(_ value: NSStackView.Distribution) -> Self {
        distribution = value
        return self
    }

    @discardableResult
    func bySpacing(_ value: CGFloat) -> Self {
        spacing = value
        return self
    }

    @discardableResult
    func byAlignment(_ value: NSLayoutConstraint.Attribute) -> Self {
        alignment = value
        return self
    }

    @discardableResult
    func byFrame(_ value: NSRect) -> Self {
        frame = value
        return self
    }
}
