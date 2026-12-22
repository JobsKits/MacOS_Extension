//
//  BuildArtifactProjectTests.swift
//  JobsTerminalShared
//
//  Created by Jobs on 2026年12月21日，星期一.
//

import Foundation

// 只测试 Finder 识别和 --detect，脚本不进入清理流程。
@main
struct BuildArtifactProjectTests {
    static func main() throws {
        let scripts = CommandLine.arguments.dropFirst()
        precondition(!scripts.isEmpty,
                     "请传入待验证的 CleanBuildArtifacts.zsh 路径")
        let fm = FileManager.default
        let root = fm.temporaryDirectory.resolvingSymlinksInPath()
            .appendingPathComponent("Jobs Gradle 中文 " + UUID().uuidString)
        try fm.createDirectory(at: root,
                               withIntermediateDirectories: true)
        defer {
            try? fm.removeItem(at: root)
        }
        let validator = DependencyProjectValidator()
        var checks = 0

        func verify(
            _ name: String,
            _ contents: String,
            android: Bool,
            manifest: Bool = false,
            linked: Bool = false
        ) throws {
            let project = root.appendingPathComponent(name)
            try fm.createDirectory(at: project,
                                   withIntermediateDirectories: true)
            try contents.write(to: project.appendingPathComponent("build.gradle.kts"),
                               atomically: true,
                               encoding: .utf8)
            if manifest {
                let src = project.appendingPathComponent("src")
                let files = linked ? root.appendingPathComponent("outside") : src
                try fm.createDirectory(at: files.appendingPathComponent("main"),
                                       withIntermediateDirectories: true)
                try Data().write(to: files.appendingPathComponent("main/AndroidManifest.xml"))
                if linked {
                    try fm.createSymbolicLink(at: src,
                                              withDestinationURL: files)
                }
            }
            let expected: BuildArtifactProjectKind? = android ? .android : nil
            precondition(validator.buildArtifactProjectKind(at: project) == expected,
                         name)
            checks += 1
            for script in scripts {
                let process = Process()
                let output = Pipe()
                process.executableURL = URL(fileURLWithPath: "/bin/zsh")
                process.arguments = ["-f", script, project.path, "--detect", "--android-openharmony"]
                process.standardOutput = output
                process.standardError = FileHandle.nullDevice
                process.standardInput = FileHandle.nullDevice
                try process.run()
                let result = output.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                precondition(process.terminationStatus == (android ? 0 : 1),
                             "\(name) \(script)")
                precondition(result == Data((android ? "Android\n" : "").utf8),
                             name)
                checks += 1
            }
        }

        try verify("plugin",
                   "plugins { id(\"com.android.application\") }",
                   android: true)
        try verify("groovy",
                   "apply plugin: 'com.android.library'",
                   android: true)
        try verify("kotlin",
                   "apply(plugin = \"com.android.dynamic-feature\")",
                   android: true)
        try verify("url",
                   "val url = \"https://example.org\"; plugins { id 'com.android.test' }",
                   android: true)
        try verify("comment",
                   "/* id 'com.android.application' */ // id 'com.android.library'",
                   android: false)
        try verify("message",
                   "println(\"com.android.application\")",
                   android: false)
        try verify("example",
                   "println(\"id 'com.android.application'\")",
                   android: false)
        try verify("suffix",
                   "plugins { id(\"com.android.library.example\") }",
                   android: false)
        try verify("plain",
                   "",
                   android: false)
        try verify("manifest",
                   "",
                   android: true,
                   manifest: true)
        try verify("linked",
                   "",
                   android: false,
                   manifest: true,
                   linked: true)
        print("BuildArtifactProjectTests passed (\(checks) checks)")
    }
}
