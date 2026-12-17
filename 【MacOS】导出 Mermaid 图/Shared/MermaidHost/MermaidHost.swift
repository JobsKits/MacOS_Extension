//
//  MermaidHost.swift
//  JobsMermaidExporterFinderSync
//
//  Created by Jobs on 2026年12月13日，星期日.
//

import Foundation

enum MermaidHost {
    static func applicationURL(forExtension plugin: URL) -> URL? {
        let app = plugin.deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        guard plugin.isFileURL,
              plugin.lastPathComponent == "JobsMermaidExporterFinderSync.appex",
              let host = Bundle(url: app),
              host.bundleIdentifier == "com.jobs.mermaidexporter",
              host.executableURL?.lastPathComponent == "JobsMermaidExporter",
              host.builtInPlugInsURL?.appendingPathComponent(plugin.lastPathComponent)
                .standardizedFileURL.path == plugin.standardizedFileURL.path else {
            return nil
        }
        return app
    }

    static func isCoordinated(_ plugin: URL) -> Bool {
        guard let app = applicationURL(forExtension: plugin) else {
            return false
        }
        let applications = app.deletingLastPathComponent()
        let container = applications.deletingLastPathComponent()
            .deletingLastPathComponent()
        // 旧版协调器没有 Mermaid 提供者，单独安装时保留本扩展的菜单。
        guard applications.lastPathComponent == "Applications",
              Bundle(url: container)?.bundleIdentifier == "com.jobs.finderextensions.manager",
              let coordinator = Bundle(url: applications.appendingPathComponent("JobsOrderedFinderMenu.app")),
              coordinator.bundleIdentifier == "com.jobs.finderextensions.orderedmenu" else {
            return false
        }
        return coordinator.object(forInfoDictionaryKey: "JobsSupportsMermaidExport") as? Bool == true
    }
}
