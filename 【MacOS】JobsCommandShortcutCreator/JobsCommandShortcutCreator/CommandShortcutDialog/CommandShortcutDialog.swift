//
//  CommandShortcutDialog.swift
//  JobsCommandShortcutCreator
//
//  Created by Jobs on 2026年11月13日，星期五.
//

import AppKit
import UniformTypeIdentifiers

struct CommandShortcutDialog {

    private static let scriptIcon = NSWorkspace.shared.icon(for: UTType(filenameExtension: "command") ?? .shellScript)

    func ask(directory: URL, name: String, error: String?) -> String? {
        CommandShortcutLocalization.applyAppearance()
        CommandShortcutInterface.installEditingMenu()
        NSApp.activate(ignoringOtherApps: true)

        let field = NSTextField.make(frame: NSRect(x: 0, y: 0, width: 460, height: 26))
            .byStringValue(name)
        let alert = NSAlert.make()
            .byMessageText(CommandShortcutLocalization.text("title"))
            .byInformativeText((error ?? CommandShortcutLocalization.text("prompt")) + "\n\n" + directory.deletingLastPathComponent().path)
            .byAlertStyle(error == nil ? .informational : .warning)
            .byIcon(Self.scriptIcon)
            .byAccessoryView(field)
            .byAddButton(CommandShortcutLocalization.text("create"))
            .byAddButton(CommandShortcutLocalization.text("cancel"))
        alert.window.byInitialFirstResponder(field).byMakeFirstResponder(field)
        field.bySelectText(nil)

        let response = alert.runModal()
        return response == .alertFirstButtonReturn ? field.stringValue : nil
    }
}
