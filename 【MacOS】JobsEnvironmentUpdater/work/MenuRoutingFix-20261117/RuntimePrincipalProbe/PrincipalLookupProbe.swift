//
//  PrincipalLookupProbe.swift
//  JobsEnvironmentUpdaterFinderSync
//
//  Created by Jobs on 2026年11月17日，星期二.
//

import AppKit
import FinderSync
import ObjectiveC

@main
struct PrincipalLookupProbe {
    static func main() throws {
        let infoPath = "/Applications/Jobs自定义右键菜单.app/Contents/Applications/JobsEnvironmentUpdater.app/Contents/PlugIns/JobsEnvironmentUpdaterFinderSync.appex/Contents/Info.plist"
        let infoData = try Data(contentsOf: URL(fileURLWithPath: infoPath))
        let info = try PropertyListSerialization.propertyList(from: infoData, format: nil) as! [String: Any]
        let principal = (info["NSExtension"] as! [String: Any])["NSExtensionPrincipalClass"] as! String
        print("principalFromInstalledInfo=\(principal)")
        let names = [principal, "FinderSync", "FIFinderSync", "NSMenu"]
        for name in names {
            if let discovered = NSClassFromString(name) {
                let superclass = class_getSuperclass(discovered).map { NSStringFromClass($0) } ?? "nil"
                print("lookup \(name): found=\(NSStringFromClass(discovered)) superclass=\(superclass)")
            } else {
                print("lookup \(name): nil")
            }
        }
    }
}
