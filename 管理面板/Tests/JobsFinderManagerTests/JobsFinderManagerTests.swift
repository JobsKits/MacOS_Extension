//
//  JobsFinderManagerTests.swift
//  JobsFinderManagerTests
//
//  Created by Jobs on 2026年12月21日，星期一.
//

import AppKit
import XCTest
@testable import JobsFinderManager

final class JobsFinderManagerTests: XCTestCase {
    func testProjectResourcesAndManager() throws {
        let directory = try XCTUnwrap(ProcessInfo.processInfo.environment["JOBS_FINDER_PROJECT_DIR"])
        let project = URL(fileURLWithPath: directory, isDirectory: true)
        let worker = try XCTUnwrap(FinderManagerProject.manager(in: project.deletingLastPathComponent()))
        XCTAssertEqual(worker.lastPathComponent, "【MacOS】ManageFinderExtensions.zsh")
        XCTAssertNotNil(Bundle.main.url(forResource: "JobsFinderManager", withExtension: "icns"))
        XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "CFBundleIconFile") as? String, "JobsFinderManager.icns")
    }

    func testRelocationAndIncompleteCopies() throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent("临时目录 & " + UUID().uuidString)
        defer {
            try? files.removeItem(at: root)
        }
        let worker = root.appendingPathComponent(FinderManagerProject.worker)
        let panel = root.appendingPathComponent("管理面板/SelectFinderExtensionFeatures.swift")
        for file in [worker, panel] {
            try files.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        }
        try Data().write(to: panel)
        XCTAssertNil(FinderManagerProject.manager(in: root))
        try files.createSymbolicLink(at: worker, withDestinationURL: panel)
        XCTAssertNil(FinderManagerProject.manager(in: root))
        try files.removeItem(at: worker)
        try Data().write(to: worker)
        XCTAssertEqual(FinderManagerProject.manager(in: root)?.path, worker.resolvingSymlinksInPath().path)
    }

    @MainActor
    func testFullPanelWithoutStartingAWorker() throws {
        let project = try XCTUnwrap(ProcessInfo.processInfo.environment["JOBS_FINDER_PROJECT_DIR"])
        XCTAssertTrue(project.hasPrefix("/"))
        let worker = try XCTUnwrap(FinderManagerProject.locateManager())
        let controller = try FeatureSelectionController.parseArguments(["--manager", worker.path])
        controller.buildWindow(screenSize: NSSize(width: 1440, height: 900))
        let window = try XCTUnwrap(NSApp.windows.first { $0.delegate === controller })
        defer {
            window.orderOut(nil)
        }
        var buttons: [NSButton] = []
        func collect(_ view: NSView) {
            if let button = view as? NSButton {
                buttons.append(button)
            }
            view.subviews.forEach(collect)
        }
        collect(try XCTUnwrap(window.contentView))
        func controls(_ selector: String) -> [NSButton] {
            return buttons.filter { $0.action == NSSelectorFromString(selector) }
        }
        let editors = controls("toggleRowEditing:")
        XCTAssertEqual(editors.count, FeatureGroup.all.count)
        XCTAssertTrue(editors.allSatisfy { $0.image != nil })
        XCTAssertEqual(controls("moveOne:").count, 2 * FeatureOption.all.count)
        XCTAssertEqual(controls("installLocationChanged").first?.state, .on)
        XCTAssertEqual(controls("cleanupBuildProductsChanged").first?.state, .on)
        XCTAssertEqual(controls("installClicked").first?.isEnabled, false)
        XCTAssertEqual(controls("cleanupNowClicked").first?.isEnabled, false)
        let privacy = try XCTUnwrap(controls("openPrivacySettingsClicked").first)
        XCTAssertTrue(privacy.toolTip?.contains(Bundle.main.bundleURL.lastPathComponent) == true)
        let edit = try XCTUnwrap(editors.first { $0.identifier?.rawValue == "general" })
        let originalIcon = try XCTUnwrap(edit.image)
        let originalWidth = edit.frame.width
        edit.performClick(nil)
        XCTAssertNotNil(edit.image)
        XCTAssertFalse(edit.image === originalIcon)
        XCTAssertEqual(edit.imagePosition, .imageLeading)
        XCTAssertEqual(edit.frame.width, originalWidth)
        let visible = controls("moveOne:").filter { !$0.isHidden }
        XCTAssertEqual(visible.filter { !$0.isEnabled }.count, 2)
        XCTAssertGreaterThan(visible.count, 4)
        edit.performClick(nil)
        XCTAssertTrue(edit.image === originalIcon)
        XCTAssertEqual(edit.frame.width, originalWidth)
    }
}
