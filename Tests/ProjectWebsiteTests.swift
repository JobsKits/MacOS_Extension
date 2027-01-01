//
//  ProjectWebsiteTests.swift
//  MacOS@Extension
//
//  Created by Jobs on 2026年12月28日，星期一.
//

#if os(OSX)
import AppKit
#endif
import FinderSync
import Foundation

#if JOBS_ORDERED_FINDER_MENU
// 为联合菜单提供当前选中项，不连接真实 Finder 或调用菜单动作。
private var selectedFolders: [URL]?
private var targetedFolder: URL?
let orderedFinderProviderBundle = Bundle.main

func orderedFinderSelection() -> [URL]? {
    return selectedFolders
}

func orderedFinderTarget() -> URL? {
    return targetedFolder
}
#endif

@main
struct ProjectWebsiteTests {
    private static let manager = FileManager.default
    private static var checks = 0

    private static func expect(
        _ condition: Bool,
        _ description: String
    ) throws {
        guard condition else {
            throw NSError(domain: "ProjectWebsiteTests",
                          code: 1,
                          userInfo: [NSLocalizedDescriptionKey: description])
        }
        checks += 1
    }

    private static func directory(_ url: URL) throws {
        try manager.createDirectory(at: url,
                                    withIntermediateDirectories: true)
    }

    static func main() throws {
        let workspace = manager.temporaryDirectory.resolvingSymlinksInPath()
            .appendingPathComponent("ProjectWebsite-" + UUID().uuidString,
                                    isDirectory: true)
        try directory(workspace)
        defer {
            try? manager.removeItem(at: workspace)
        }

        let folder = workspace.appendingPathComponent("项目 & ' % #?+",
                                                      isDirectory: true)
        let visible = folder.appendingPathComponent("官网")
        let hidden = folder.appendingPathComponent(".官网")
        let homepage = visible.appendingPathComponent("index.html")
        let hiddenHomepage = hidden.appendingPathComponent("index.html")
        let data = Data("<html></html>".utf8)

        func target(
            _ selection: [URL],
            _ kind: FIMenuKind = .contextualMenuForItems,
            _ destination: URL? = nil
        ) -> ProjectWebsiteTarget? {
            return ProjectWebsiteTarget(kind: kind,
                                        selection: selection,
                                        target: destination)
        }

        try directory(folder.appendingPathComponent("docs/官网"))
        try expect(target([folder]) == nil,
                   "不搜索下级目录")
        try data.write(to: visible)
        try expect(target([folder]) == nil,
                   "同名普通文件不能触发菜单")
        try manager.removeItem(at: visible)
        try manager.createSymbolicLink(at: visible,
                                       withDestinationURL: folder)
        try expect(target([folder]) == nil,
                   "官网目录不能是符号链接")
        try manager.removeItem(at: visible)
        try directory(visible)
        try expect(target([folder]) != nil && target([folder])?.homepage() == nil,
                   "空的官网目录也显示，尚无可打开的首页")
        try expect(target([folder, visible]) == nil,
                   "多选时隐藏")
        try expect(target([visible], .contextualMenuForItems, folder) == nil,
                   "不回退到父目录")
        try expect(target([visible], .contextualMenuForSidebar, folder)?.folder == folder,
                   "侧边栏以目标目录为准")
        try expect(target([visible], .contextualMenuForContainer, folder)?.folder == folder,
                   "空白处以目标目录为准")
        try expect(target([folder], .toolbarItemMenu, folder) == nil,
                   "不在工具栏显示")
        let package = workspace.appendingPathComponent("Test.app")
        try directory(package.appendingPathComponent("官网"))
        try expect(target([package]) == nil,
                   "应用包不能作为目标")
        let symlink = workspace.appendingPathComponent("链接")
        try manager.createSymbolicLink(at: symlink,
                                       withDestinationURL: folder)
        try expect(target([symlink]) == nil,
                   "根目录符号链接不能作为目标")
        #if JOBS_ORDERED_FINDER_MENU
        let provider = FinderSync()
        selectedFolders = [folder]
        let menu = provider.menu(for: .contextualMenuForItems)
        try expect(menu?.items.map(\.title) == ["🏠 打开项目官网"],
                   "联合菜单调用实际 FinderSync 生成唯一入口")
        try expect(menu?.items.first?.target === provider && menu?.items.first?.action != nil,
                   "菜单由当前扩展处理")
        selectedFolders = [visible]
        targetedFolder = folder
        try expect(provider.menu(for: .contextualMenuForItems) == nil,
                   "联合菜单选中项不回退到父目录")
        try expect(provider.menu(for: .contextualMenuForContainer) != nil,
                   "联合菜单支持目标目录空白处")
        #else
        let alias = workspace.appendingPathComponent("替身")
        let bookmark = try folder.bookmarkData(options: .suitableForBookmarkFile,
                                               includingResourceValuesForKeys: nil,
                                               relativeTo: nil)
        try URL.writeBookmarkData(bookmark,
                                  to: alias)
        try expect(target([alias])?.folder.resolvingSymlinksInPath().path == folder.resolvingSymlinksInPath().path,
                   "独立菜单解析 Finder 替身 \(String(describing: target([alias])?.folder)) 目标 \(folder)")
        #endif

        guard let request = target([folder]),
              let launch = request.requestURL() else {
            throw CocoaError(.fileReadUnknown)
        }
        try expect(ProjectWebsiteTarget.parse(launch)?.target == request,
                   "中文与特殊字符路径往返")
        var parts = URLComponents(url: launch,
                                  resolvingAgainstBaseURL: false)
        parts?.queryItems?.append(URLQueryItem(name: "site",
                                               value: "https://example.invalid/"))
        try expect(parts?.url.flatMap(ProjectWebsiteTarget.parse) == nil,
                   "拒绝附加网址参数")
        parts = URLComponents(url: launch,
                              resolvingAgainstBaseURL: false)
        parts?.scheme = "unexpected"
        try expect(parts?.url.flatMap(ProjectWebsiteTarget.parse) == nil,
                   "拒绝错误协议")

        try directory(homepage)
        try expect(request.homepage() == nil,
                   "同名目录不能作为首页")
        try manager.removeItem(at: homepage)
        try data.write(to: homepage)
        try expect(request.homepage()?.file.path == homepage.path,
                   "非 Git 目录可以使用普通首页")
        try directory(hidden)
        try expect(request.homepage()?.file.path == homepage.path,
                   "隐藏目录为空时使用普通首页")
        try manager.createSymbolicLink(at: hiddenHomepage,
                                       withDestinationURL: homepage)
        try expect(request.homepage()?.file.path == homepage.path,
                   "跳过符号链接首页")
        try manager.removeItem(at: hiddenHomepage)
        try data.write(to: hiddenHomepage)
        try expect(request.homepage()?.file.path == hiddenHomepage.path,
                   "隐藏目录首页优先")
        let original = request.homepage()
        try manager.moveItem(at: hiddenHomepage,
                             to: hidden.appendingPathComponent("moved"))
        try data.write(to: hiddenHomepage)
        try expect(request.homepage() != original,
                   "原路径替换首页后文件身份变化")
        try manager.removeItem(at: visible)
        try expect(target([folder])?.homepage()?.file.path == hiddenHomepage.path,
                   "仅有隐藏目录时仍可使用")
        try manager.removeItem(at: hiddenHomepage)
        try expect(target([folder]) != nil && target([folder])?.homepage() == nil,
                   "空的隐藏目录也显示")
        try manager.removeItem(at: hidden)
        try expect(ProjectWebsiteTarget.parse(launch) == nil,
                   "菜单打开后移走官网目录时旧请求失效")
        try manager.moveItem(at: folder,
                             to: workspace.appendingPathComponent("旧项目"))
        try directory(visible)
        try data.write(to: homepage)
        try expect(request.homepage() == nil && ProjectWebsiteTarget.parse(launch) == nil,
                   "更换项目后旧请求失效")

        let prompt = NSAlert.websiteChoice(for: homepage)
        let warning = NSAlert.make(details: "官网不可用")
        if CommandLine.arguments.contains("--require-icon") {
            try expect(NSImage(named: "ProjectWebsite")?.isValid == true,
                       "宿主资源必须包含有效的官网图标")
        }
        for alert in [prompt, warning] {
            if let bundled = NSImage(named: "ProjectWebsite") {
                try expect(alert.icon === bundled,
                           "选择和错误提示都优先显示随包的官网图标")
            } else {
                try expect(alert.icon?.accessibilityDescription == "项目官网",
                           "资源缺失时显示系统地球图标")
            }
        }
        try expect(warning.alertStyle == .warning && warning.buttons.map(\.title) == ["好"],
                   "错误提示保留警告样式和确认按钮")
        try expect(prompt.buttons.map(\.title) == ["本地官网", "远程官网", "取消"],
                   "按本地、远程和取消顺序展示")
        try expect(prompt.buttons.first?.keyEquivalent == "\r" && prompt.buttons.last?.keyEquivalent == "\u{1B}",
                   "回车默认本地，Esc 取消")
        print("ProjectWebsiteTests: \(checks) passed")
    }
}
