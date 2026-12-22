//
//  LanguageProjectTests.swift
//  JobsLanguageTools
//
//  Created by Jobs on 2026年12月21日，星期一.
//

import AppKit
import FinderSync
import Foundation

// 使用排序扩展中相同的编译分支。夹具只替代 Finder 提供的选择集，不登记扩展。
var orderedFinderProviderBundle: Bundle {
    return .main
}

private var selection: [URL] = []

func orderedFinderSelection() -> [URL]? {
    return selection
}

@main
struct LanguageProjectTests {
    static func main() throws {
        _ = NSApplication.shared
        let fm = FileManager.default
        let root = fm.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        defer {
            try? fm.removeItem(at: root)
        }
        var count = 0
        func check(
            _ condition: Bool,
            _ label: String
        ) {
            precondition(condition, label)
            count += 1
        }

        @discardableResult
        func fixture(
            _ markers: [String: String],
            _ expected: [String]
        ) throws -> URL {
            let path = root.appendingPathComponent("工程 ' $() & +#% " + UUID().uuidString + "\n")
            for (name, text) in markers {
                let file = path.appendingPathComponent(name)
                try fm.createDirectory(at: file.deletingLastPathComponent(),
                                       withIntermediateDirectories: true)
                try text.write(to: file, atomically: true, encoding: .utf8)
            }
            let actual = LanguageProject.detect(at: path).map { $0.name }
            check(actual == expected, "Expected \(expected), got \(actual) for \(markers.keys)")
            return path
        }

        let rust = try fixture(["Cargo.toml": "[workspace]\n", "src/main.rs": ""], ["rust"])
        try fixture(["main.rs": "", "main.py": "", "app.c": "", "lib/foo.rb": ""], [])
        try fixture(["go.mod": "module hello"], ["go"])
        try fixture(["pom.xml": ""], ["java"])
        try fixture(["build.gradle.kts": "plugins { java }"], ["java"])
        try fixture(["build.gradle": "apply plugin: 'application'"], ["java"])
        try fixture(["build.gradle": "plugins { id 'java-library' }"], ["java"])
        try fixture(["build.gradle": "", "src/main/java/Main.java": ""], ["java"])
        try fixture(["build.gradle": "// id 'java'\n/* id 'application' */"], [])
        try fixture(["build.gradle": "println \"id 'java'\""], [])
        try fixture(["build.gradle.kts": "val url = \"https://example.org\"; plugins { java }"], ["java"])
        try fixture(["build.gradle": "id 'com.android.application'", "src/main/java/Main.java": ""], [])
        try fixture(["build.gradle": "plugins { java }", "src/main/AndroidManifest.xml": ""], [])
        try fixture(["build.gradle": "plugins { id 'kotlin' }"], [])
        for marker in ["Gemfile", "Rakefile"] {
            try fixture([marker: ""], ["ruby"])
        }
        for marker in ["pyproject.toml", "setup.py", "requirements.txt", "Pipfile"] {
            try fixture([marker: ""], ["python"])
        }
        try fixture(["CMakeLists.txt": "project(example LANGUAGES\n C CXX)"], ["cpp", "c"])
        try fixture(["CMakeLists.txt": "project(example CXX)"], ["cpp"])
        try fixture(["CMakeLists.txt": "#[=[\nproject(Foo LANGUAGES CXX)\nmain.c\n]=]\nproject(Bar DESCRIPTION C LANGUAGES NONE)"], [])
        try fixture(["CMakeLists.txt": "project(\"lib#1\" LANGUAGES C)"], ["c"])
        try fixture(["CMakeLists.txt": "project(c)\nenable_language(CXX)"], ["cpp"])
        try fixture(["CMakeLists.txt": "enable_language(C)\n# project(ignored CXX)"], ["c"])
        try fixture(["CMakeLists.txt": "project(example NONE)\n# hidden.cpp", "nested/main.c": ""], [])
        try fixture(["CMakeLists.txt": "add_executable(foo main.cc)"], ["cpp"])
        try fixture(["CMakeLists.txt": "", "src/main.c": "", "main.cxx": ""], ["cpp", "c"])
        try fixture(["CMakeLists.txt": "project(example)", "src/example.cpp": ""], ["cpp"])
        let mixed = try fixture(["Cargo.toml": "", "go.mod": "", "Gemfile": "", "setup.py": "",
                                 "pom.xml": "", "CMakeLists.txt": "project(app C CXX)"],
                                ["rust", "java", "go", "cpp", "c", "ruby", "python"])
        let ordinary = try fixture(["foo.txt": ""], [])
        let marker = rust.appendingPathComponent("Cargo.toml")
        try fm.createSymbolicLink(at: ordinary.appendingPathComponent("Cargo.toml"),
                                  withDestinationURL: marker)
        for url in [ordinary, marker, rust.appendingPathComponent("src"), root] {
            check(LanguageProject.detect(at: url).isEmpty, "Reject unrelated path or symlink marker")
        }
        let module = FinderSync()
        for urls in [[URL](), [marker], [rust, mixed], [ordinary]] {
            selection = urls
            check(module.menu(for: .contextualMenuForItems) == nil, "Reject invalid selection")
        }
        selection = [rust]
        check(module.menu(for: .contextualMenuForContainer) == nil, "No background menus")
        let config = root.appendingPathComponent("features.conf")
        let enabled = ["language-rust-test", "language-go-vet"]
        try enabled.joined(separator: ",").write(to: config, atomically: true, encoding: .utf8)
        let ids = LanguageConfiguration.enabled(at: config)
        check(ids == Set(enabled), "Read exact actions")
        check(module.makeMenu(directory: ordinary, enabled: ids) == nil, "No unrelated groups")
        check(module.makeMenu(directory: mixed, enabled: []) == nil, "No uninstalled actions")
        let partial = module.makeMenu(directory: mixed, enabled: ids)!
        check(partial.items.count == 2, "Only enabled languages")
        check(partial.items.allSatisfy { $0.action == nil && $0.submenu?.items.count == 1 }, "Submenus only")
        for value in ["", "language-rust", "language-java-clippy", "language-go-vet,language-go-vet",
                      "language-go-vet,", "language-go-vet,frontend-web-run", String(repeating: " ", count: 8193)] {
            try value.write(to: config, atomically: true, encoding: .utf8)
            check(LanguageConfiguration.enabled(at: config).isEmpty, "Fail closed on invalid or empty config")
        }
        var all = [String]()
        for project in LanguageProject.all {
            for action in project.actions {
                let request = LanguageRequest(project: project,
                                              action: action,
                                              directory: mixed)
                all.append(request.identifier)
                let decoded = LanguageRequest(url: request.url!)
                check(decoded?.identifier == request.identifier, "Action URL round trip")
                check(decoded?.directory.path == mixed.path, "Special characters and newline round trip")
                let instruction = request.terminalCommand(script: root.appendingPathComponent("脚本 ' $ &"))
                check(!instruction.contains(mixed.path) && instruction.contains("'\(project.name)-\(action.id)'"),
                      "No untrusted path text in Terminal command")
            }
        }
        let menu = module.makeMenu(directory: mixed, enabled: Set(all))!
        check(menu.items.count == 7 && Set(all).count == 52, "Coverage of all seven groups")
        check(menu.items.flatMap { $0.submenu?.items ?? [] }.compactMap { $0.identifier?.rawValue } == all,
              "Ordered Finder identifiers match management actions")
        let order = root.appendingPathComponent("feature-order.conf")
        let stored = ["language-go-vet", "language-rust-check", "file-create", "language-rust-test",
                      "language-rust-check", "language-rust-unused"]
        try stored.joined(separator: "\n").write(to: order, atomically: true, encoding: .utf8)
        let ranks = LanguageConfiguration.ranks(at: order)
        check(ranks.count == 3 && ranks["language-rust-check"] == 1, "Read known IDs once")
        let reordered = module.makeMenu(directory: mixed,
                                        enabled: Set(all),
                                        ranks: ranks)!
        let rustIDs = reordered.items.first!.submenu!.items.map { $0.identifier!.rawValue }
        check(rustIDs.prefix(4) == ["language-rust-check", "language-rust-test",
                                    "language-rust-doctor", "language-rust-fetch"],
              "Preserve language groups and append unranked options in stable order")
        let goID = reordered.items[2].submenu!.items.first!.identifier?.rawValue
        check(goID == "language-go-vet", "Apply each saved group independently")
        try String(repeating: "x", count: 65_537).write(to: order, atomically: true, encoding: .utf8)
        check(LanguageConfiguration.ranks(at: order).isEmpty, "Reject oversized preferences")
        for text in ["jobslanguagetools://rust/do?project=/",
                     "jobslanguagetools://ruby/run?project=x",
                     "jobslanguagetools://python/test?project=/&project=/",
                     "jobslanguagetools://c/clippy?project=/",
                     "jobslanguagetools://rust/build?project=/%00"] {
            check(LanguageRequest(url: URL(string: text)!) == nil, "Reject malformed URL")
        }
        try fm.removeItem(at: marker)
        check(module.makeMenu(directory: rust, enabled: ids) == nil, "Revalidate missing Cargo manifest")
        print("LanguageProjectTests passed (\(count) checks)")
    }
}
