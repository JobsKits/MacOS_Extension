//
//  FrontendProjectTests.swift
//  JobsFrontendTools
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import Foundation

@main
struct FrontendProjectTests {
    static func main() throws {
        let files = FileManager.default
        let directory = files.temporaryDirectory.appendingPathComponent("Jobs 前端测试 " + UUID().uuidString)
        try files.createDirectory(at: directory, withIntermediateDirectories: false)
        defer {
            try? files.removeItem(at: directory)
        }

        func fixture(_ name: String, _ paths: [String: String]) throws -> URL {
            let root = directory.appendingPathComponent(name, isDirectory: true)
            try files.createDirectory(at: root, withIntermediateDirectories: true)
            for (name, text) in paths {
                let url = root.appendingPathComponent(name)
                try files.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try text.write(to: url, atomically: true, encoding: .utf8)
            }
            return root
        }

        let rnManifest = #"{"name":"demo","devDependencies":{"expo":"58","vite":"7"}}"#
        let rn = try fixture("RN 空格' & % +", ["package.json": rnManifest, "index.html": ""])
        precondition(FrontendProject.detect(at: rn) == .rn)
        let uniapp = try fixture("uniapp", ["package.json": rnManifest, "src/manifest.json": "{}", "src/pages.json": "{}"])
        precondition(FrontendProject.detect(at: uniapp) == .uniapp)
        let harmony = try fixture("鸿蒙 仓颉 & % +", ["build-profile.json5": "{}", "oh-package.json5": "{}"])
        precondition(FrontendProject.detect(at: harmony) == .harmony)
        let android = try fixture("Android", ["settings.gradle.kts": "include(\":mobile\")", "mobile/src/main/AndroidManifest.xml": ""])
        precondition(FrontendProject.detect(at: android) == .android)
        let androidPlugin = try fixture("Android library", ["build.gradle": "plugins { id 'com.android.library' }"])
        precondition(FrontendProject.detect(at: androidPlugin) == .android)
        let web = try fixture("Web", ["vite.config.mts": "export default {}"])
        precondition(FrontendProject.detect(at: web) == .web)
        let flutter = try fixture("Flutter", ["pubspec.yaml": "name: demo\nflutter:\n", "package.json": rnManifest])
        precondition(FrontendProject.detect(at: flutter) == nil)
        let pureDart = try fixture("普通 Dart", ["pubspec.yaml": "name: demo\n"])
        precondition(FrontendProject.detect(at: pureDart) == nil)
        let backend = try fixture("Node backend", ["package.json": #"{"name":"react-native","scripts":{"start":"node app.js"},"dependencies":{"express":"4","webpack":"5"}}"#])
        precondition(FrontendProject.detect(at: backend) == nil)
        let plainGradle = try fixture("Plain Gradle", ["build.gradle": "plugins { id 'java-library' }"])
        precondition(FrontendProject.detect(at: plainGradle) == nil)
        let backup = try fixture("Gradle backup",
                                 ["settings.gradle": "include ':core'",
                                  "build.gradle.bak": "plugins { id 'com.android.library' }",
                                  "build.gradle": "plugins { id 'com.android.applicationExtra' }"])
        precondition(FrontendProject.detect(at: backup) == nil)
        let comments = try fixture("Gradle comments",
                                   ["settings.gradle.kts": "// id(\"com.android.application\")\n/* id(\"com.android.library\") */",
                                    "node_modules/src/main/AndroidManifest.xml": ""])
        precondition(FrontendProject.detect(at: comments) == nil)
        let emptySettings = try fixture("Empty Gradle settings",
                                       ["settings.gradle": "",
                                        "app/src/main/AndroidManifest.xml": ""])
        precondition(FrontendProject.detect(at: emptySettings) == .android)
        let linkedSource = try fixture("Linked src",
                                       [:])
        try files.createSymbolicLink(at: linkedSource.appendingPathComponent("src"),
                                     withDestinationURL: uniapp.appendingPathComponent("src"))
        precondition(FrontendProject.detect(at: linkedSource) == nil)
        let linkedMain = try fixture("Linked main",
                                     ["build.gradle": "plugins {}",
                                      "app/src/local": ""])
        try files.createSymbolicLink(at: linkedMain.appendingPathComponent("app/src/main"),
                                     withDestinationURL: android.appendingPathComponent("mobile/src/main"))
        precondition(FrontendProject.detect(at: linkedMain) == nil)
        let mixed = try fixture("Mixed dependencies",
                                ["package.json": #"{"dependencies":{"vue":"3"},"devDependencies":{"expo":"1"},"optionalDependencies":{"@dcloudio/uni-app":"2"}}"#])
        precondition(FrontendProject.detect(at: mixed) == .uniapp)
        let inlineFlutter = try fixture("Inline Flutter",
                                        ["pubspec.yaml": "flutter: {}",
                                         "index.html": ""])
        precondition(FrontendProject.detect(at: inlineFlutter) == nil)

        let request = FrontendRequest(project: .rn, action: .run, directory: rn)
        let support = try fixture("App/Contents/Resources/Support",
                                  ["JobsFrontendTools.sh": "old"])
        let oldWorker = support.appendingPathComponent("JobsFrontendTools.sh")
        precondition(FrontendRequest.worker(in: support) == oldWorker)
        let wrapped = "【MacOS】JobsFrontendTools.sh"
        let nested = try fixture("App/Contents/Resources/Support/" + wrapped,
                                 [wrapped: "current"])
        precondition(FrontendRequest.worker(in: support) == nested.appendingPathComponent(wrapped))
        precondition(FrontendRequest.worker(in: rn) == nil)
        let decoded = request.url.flatMap(FrontendRequest.init(url:))
        precondition(decoded?.directory.path == rn.path && decoded?.action == .run && decoded?.project == .rn)
        let setup = FrontendRequest(project: .rn,
                                    action: .setup,
                                    directory: rn)
        let decodedSetup = setup.url.flatMap(FrontendRequest.init(url:))
        precondition(decodedSetup?.action == .setup && decodedSetup?.project == .rn)
        precondition(decodedSetup?.setupArguments(tools: directory) == [
            "--project", rn.path, "--tools", directory.path, "--rn"
        ])
        for project in FrontendProject.allCases where project != .rn {
            let invalidSetup = FrontendRequest(project: project,
                                               action: .setup,
                                               directory: rn)
            precondition(invalidSetup.url.flatMap(FrontendRequest.init(url:)) == nil)
        }
        let invalid = URL(string: "jobsfrontendtools://rn/run?project=a&project=b")!
        precondition(FrontendRequest(url: invalid) == nil)
        let openHarmony = FrontendRequest(project: .harmony, action: .openDevEco, directory: harmony)
        let decodedOpen = openHarmony.url.flatMap(FrontendRequest.init(url:))
        precondition(decodedOpen?.directory.path == harmony.path && decodedOpen?.action == .openDevEco)
        let openOther = FrontendRequest(project: .rn, action: .openDevEco, directory: rn)
        precondition(openOther.url.flatMap(FrontendRequest.init(url:)) == nil)
        let terminalWorker = directory.appendingPathComponent("回执 ' & %.sh")
        try #"""
        printf '%s\0' "$JOBS_CONTEXT_MENU_TITLE" "$1" "$2" "$3"
        """#.write(to: terminalWorker, atomically: true, encoding: .utf8)
        for action in [FrontendAction.run, .configure] {
            let terminalRequest = FrontendRequest(project: .rn, action: action, directory: rn)
            let process = Process()
            let output = Pipe()
            process.executableURL = URL(fileURLWithPath: "/bin/zsh")
            process.arguments = ["-fc", terminalRequest.terminalCommand(script: terminalWorker)]
            process.standardOutput = output
            try process.run()
            let receipt = output.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            precondition(process.terminationStatus == 0)
            precondition(receipt == Data([action.title, "rn", action.rawValue, rn.path, ""].joined(separator: "\0").utf8))
        }
        let config = directory.appendingPathComponent("config")
        precondition(FrontendConfiguration.enabledActions(for: .rn, at: config).isEmpty)
        try "frontend-rn-configure,frontend-web-configure".write(to: config,
                                                                atomically: true,
                                                                encoding: .utf8)
        precondition(FrontendConfiguration.enabledActions(for: .rn, at: config) == [.setup, .configure])
        precondition(FrontendConfiguration.enabledActions(for: .web, at: config) == [.configure])
        try "frontend-rn-setup".write(to: config,
                                      atomically: true,
                                      encoding: .utf8)
        precondition(FrontendConfiguration.enabledActions(for: .rn, at: config).isEmpty)
        try "frontend-rn,frontend-web-build,frontend-web-run".write(to: config, atomically: true, encoding: .utf8)
        precondition(FrontendConfiguration.enabledActions(for: .rn, at: config) == FrontendAction.available(for: .rn))
        precondition(FrontendConfiguration.enabledActions(for: .web, at: config) == [.run, .build])
        precondition(FrontendConfiguration.enabledActions(for: .android, at: config).isEmpty)
        try "frontend-rn,frontend-rn-run".write(to: config, atomically: true, encoding: .utf8)
        precondition(FrontendConfiguration.enabledActions(for: .rn, at: config).isEmpty)
        try "frontend-rn-invalid".write(to: config, atomically: true, encoding: .utf8)
        precondition(FrontendConfiguration.enabledActions(for: .rn, at: config).isEmpty)
        try "frontend-harmony-open-deveco,frontend-rn-run".write(to: config, atomically: true, encoding: .utf8)
        precondition(FrontendConfiguration.enabledActions(for: .harmony, at: config) == [.openDevEco])
        precondition(FrontendConfiguration.enabledActions(for: .rn, at: config) == [.run])
        try "frontend-harmony,frontend-web-run".write(to: config, atomically: true, encoding: .utf8)
        precondition(FrontendConfiguration.enabledActions(for: .harmony, at: config).contains(.openDevEco))
        try "frontend-harmony-run".write(to: config, atomically: true, encoding: .utf8)
        precondition(FrontendConfiguration.enabledActions(for: .harmony, at: config) == [.run])
        try "frontend-rn-open-deveco,frontend-harmony-run".write(to: config, atomically: true, encoding: .utf8)
        precondition(FrontendConfiguration.enabledActions(for: .harmony, at: config).isEmpty)
        let all = FrontendProject.allCases.flatMap { project in
            FrontendAction.installable(for: project).map { $0.identifier(for: project) }
        }.joined(separator: ",")
        precondition(all.utf8.count > 1024)
        try all.write(to: config, atomically: true, encoding: .utf8)
        precondition(FrontendProject.allCases.allSatisfy {
            FrontendConfiguration.enabledActions(for: $0, at: config) == FrontendAction.available(for: $0)
        })
        print("FrontendProjectTests: project detection, actions and terminal title passed")
    }
}
