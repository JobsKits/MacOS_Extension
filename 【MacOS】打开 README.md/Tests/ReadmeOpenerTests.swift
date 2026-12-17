//
//  ReadmeOpenerTests.swift
//  JobsReadmeOpener
//
//  Created by Jobs on 2026年12月15日，星期二.
//

#if os(OSX)
import AppKit
#endif
import FinderSync

// 记录宿主收到的请求。扩展若退回直接打开文件，测试编译即失败。
enum NSWorkspace {
    typealias OpenConfiguration = AppKit.NSWorkspace.OpenConfiguration

    struct Recorder {
        func open(
            _ urls: [URL],
            withApplicationAt app: URL,
            configuration: OpenConfiguration,
            completionHandler: @escaping (NSRunningApplication?, Error?) -> Void
        ) {
            precondition(!configuration.allowsRunningApplicationSubstitution)
            precondition(!configuration.addsToRecentItems && !configuration.activates)
            opened.append((urls, app))
            completionHandler(nil, nil)
        }
    }

    static let shared = Recorder()
    static var opened: [(urls: [URL], app: URL)] = []
}

#if JOBS_ORDERED_FINDER_MENU
var orderedFinderProviderBundle: Bundle!
private var selection: [URL]?
private var target: URL?

func orderedFinderSelection() -> [URL]? {
    return selection
}

func orderedFinderTarget() -> URL? {
    return target
}
#endif

@main
enum ReadmeOpenerTests {
    static let files = FileManager.default
    static var checks = 0

    static func expect(
        _ result: Bool,
        _ message: String
    ) {
        precondition(result, message)
        checks += 1
    }

    static func main() throws {
        let root = files.temporaryDirectory.resolvingSymlinksInPath()
            .appendingPathComponent(UUID().uuidString,
                                    isDirectory: true)
        let folder = root.appendingPathComponent("中文 [项目] #100% & a'b",
                                                 isDirectory: true)
        let child = folder.appendingPathComponent("子目录",
                                                  isDirectory: true)
        let readme = folder.appendingPathComponent("README.md")
        let nested = child.appendingPathComponent("README.md")
        try files.createDirectory(at: child,
                                  withIntermediateDirectories: true)
        defer {
            try? files.removeItem(at: root)
        }

        func selected(_ urls: [URL]?) -> ReadmeTarget? {
            return ReadmeTarget(kind: .contextualMenuForItems,
                                selection: urls,
                                target: child)
        }

        try Data().write(to: nested)
        try Data().write(to: root.appendingPathComponent("README.md"))
        try Data().write(to: folder.appendingPathComponent("README.txt"))
        expect(selected([folder]) == nil, "不向上查找、不递归、不匹配其它后缀")
        expect(!files.fileExists(atPath: readme.path), "缺少文件时不创建")
        try files.createDirectory(at: readme,
                                  withIntermediateDirectories: false)
        expect(selected([folder]) == nil, "同名目录不可打开")
        try files.removeItem(at: readme)
        try files.createSymbolicLink(at: readme,
                                     withDestinationURL: nested)
        expect(selected([folder]) == nil, "不经链接进入子目录")
        try files.removeItem(at: readme)
        let bookmark = try nested.bookmarkData(options: .suitableForBookmarkFile)
        try URL.writeBookmarkData(bookmark,
                                  to: readme)
        expect(selected([folder]) == nil, "拒绝同名文档替身")
        try files.removeItem(at: readme)
        try Data().write(to: readme)

        let request = selected([folder])
        expect(request?.file.path == readme.path, "直接定位带特殊字符路径下的文档")
        let identifier = UUID()
        let message = request!.requestURL(id: identifier)!
        let parsed = ReadmeTarget.parse(message)
        expect(!message.isFileURL && parsed?.id == identifier, "跨进程传递独立请求")
        expect(parsed?.file == readme, "宿主按目录重新定位直属文档")
        expect(ReadmeTarget.parse(readme) == nil, "不能直接传入任意文件")
        expect(ReadmeTarget.parse(URL(string: message.absoluteString + "&folder=/tmp")!) == nil,
               "拒绝重复目录")
        var changed = URLComponents(url: message,
                                    resolvingAgainstBaseURL: false)!
        changed.host = "other"
        expect(ReadmeTarget.parse(changed.url!) == nil, "拒绝其它操作")
        changed.host = "open"
        changed.queryItems![0].value = child.path
        expect(ReadmeTarget.parse(changed.url!) == nil, "不能换成另一层的同名文件")
        changed.queryItems![0].value = child.path + "/.."
        expect(ReadmeTarget.parse(changed.url!) == nil, "拒绝父级跳转")
        changed.queryItems![0].value = folder.path
        changed.queryItems![1].value = "0"
        expect(ReadmeTarget.parse(changed.url!) == nil, "拒绝错误设备号")
        expect(FinderSync.applicationURL(forExtension: folder) == nil, "拒绝无关宿主")
        expect(selected([folder, child]) == nil, "多选隐藏")
        expect(selected(nil) == nil && selected([]) == nil, "无选择不回退到背景")
        expect(selected([readme]) == nil, "普通文件不使用所在目录")
        var remote = URLComponents(url: child,
                                   resolvingAgainstBaseURL: false)!
        remote.host = "remote"
        expect(selected([remote.url!]) == nil, "拒绝远程 URL 主机")
        for kind in [FIMenuKind.contextualMenuForSidebar, .contextualMenuForContainer] {
            let menuTarget = ReadmeTarget(kind: kind,
                                          selection: [child],
                                          target: folder)
            expect(menuTarget?.file.path == readme.path, "侧边栏与背景采用右键目标")
            expect(ReadmeTarget(kind: kind,
                                selection: [folder],
                                target: nil) == nil, "缺少真实目标时不回退")
        }
        expect(ReadmeTarget(kind: .toolbarItemMenu,
                            selection: [folder],
                            target: folder) == nil, "工具栏隐藏")

        #if JOBS_ORDERED_FINDER_MENU
        _ = NSApplication.shared
        let app = root.appendingPathComponent("JobsReadmeOpener.app",
                                               isDirectory: true)
        let plugin = app.appendingPathComponent("Contents/PlugIns/JobsReadmeOpenerFinderSync.appex",
                                                isDirectory: true)
        try files.createDirectory(at: plugin.appendingPathComponent("Contents"),
                                  withIntermediateDirectories: true)
        try files.createDirectory(at: app.appendingPathComponent("Contents/MacOS"),
                                  withIntermediateDirectories: true)
        let executable = app.appendingPathComponent("Contents/MacOS/JobsReadmeOpener")
        try Data().write(to: executable)
        let hostInfo = ["CFBundleIdentifier": "com.jobs.readmeopener",
                        "CFBundleExecutable": "JobsReadmeOpener"]
        try PropertyListEncoder().encode(hostInfo)
            .write(to: app.appendingPathComponent("Contents/Info.plist"))
        try PropertyListEncoder().encode(["CFBundleIdentifier": "com.jobs.readmeopener.findersync"])
            .write(to: plugin.appendingPathComponent("Contents/Info.plist"))
        orderedFinderProviderBundle = Bundle(url: plugin)!
        expect(FinderSync.applicationURL(forExtension: plugin)?.path == app.path, "按实际插件位置查找宿主")
        let provider = FinderSync()
        selection = [child, folder]
        target = child
        expect(provider.menu(for: .contextualMenuForItems) == nil, "多选无菜单")
        for kind in [FIMenuKind.contextualMenuForItems, .contextualMenuForContainer, .contextualMenuForSidebar] {
            selection = kind == .contextualMenuForItems ? [folder] : [child]
            target = kind == .contextualMenuForItems ? child : folder
            let menu = provider.menu(for: kind)
            expect(menu?.items.map(\.title) == ["📖 打开 README.md"], "标题和条目数量")
            let item = menu!.items[0].copy() as! NSMenuItem
            let count = NSWorkspace.opened.count
            _ = provider.perform(item.action!, with: item)
            expect(NSWorkspace.opened.count == count + 1, "菜单只派发一次")
            let call = NSWorkspace.opened.last!
            expect(call.app.path == app.path && call.urls.count == 1, "联合菜单精确唤起功能宿主")
            expect(ReadmeTarget.parse(call.urls[0])?.file.path == readme.path, "请求只打开直属文档")
        }
        #else
        let alias = root.appendingPathComponent("文件夹替身")
        let folderBookmark = try folder.bookmarkData(options: .suitableForBookmarkFile)
        try URL.writeBookmarkData(folderBookmark,
                                  to: alias)
        let aliasRequest = selected([alias])
        expect(aliasRequest?.file.resolvingSymlinksInPath() == readme.resolvingSymlinksInPath(),
               "文件夹替身指向同一文档，兼容系统临时目录的 /private 前缀")
        expect(aliasRequest == selected([alias]), "点击时重复解析同一个替身")
        expect(!FinderSync.isCoordinated(root), "独立安装保留菜单")
        try checkCoordinator(in: root, supported: false)
        try checkCoordinator(in: root, supported: true)
        #endif

        try files.moveItem(at: readme,
                           to: folder.appendingPathComponent("previous.md"))
        expect(selected([folder]) == nil, "菜单展开后移走文档")
        expect(ReadmeTarget.parse(message) == nil, "宿主拒绝已移走的文件")
        try files.createSymbolicLink(at: readme,
                                     withDestinationURL: nested)
        expect(ReadmeTarget.parse(message) == nil, "宿主拒绝替换为符号链接")
        try files.removeItem(at: readme)
        try Data().write(to: readme)
        expect(selected([folder]) != request, "同路径替换文件后旧请求失效")
        expect(ReadmeTarget.parse(message) == nil, "宿主拒绝已替换的文件")
        print("PASS · JobsReadmeOpener · \(checks) 项断言")
    }

    #if !JOBS_ORDERED_FINDER_MENU
    static func checkCoordinator(
        in root: URL,
        supported: Bool
    ) throws {
        let container = root.appendingPathComponent(supported ? "新.app" : "旧.app")
        let applications = container.appendingPathComponent("Contents/Applications")
        let coordinator = applications.appendingPathComponent("JobsOrderedFinderMenu.app/Contents")
        let plugin = applications.appendingPathComponent("JobsReadmeOpener.app/Contents/PlugIns/JobsReadmeOpenerFinderSync.appex")
        try files.createDirectory(at: coordinator,
                                  withIntermediateDirectories: true)
        try files.createDirectory(at: plugin,
                                  withIntermediateDirectories: true)
        let manager = ["CFBundleIdentifier": "com.jobs.finderextensions.manager"]
        var info: [String: Any] = ["CFBundleIdentifier": "com.jobs.finderextensions.orderedmenu",
                                   "JobsOrderedFinderMenuVersion": 1]
        if supported {
            info["JobsSupportsReadmeOpener"] = true
        }
        try PropertyListEncoder().encode(manager)
            .write(to: container.appendingPathComponent("Contents/Info.plist"))
        try PropertyListSerialization.data(fromPropertyList: info,
                                           format: .xml,
                                           options: 0)
            .write(to: coordinator.appendingPathComponent("Info.plist"))
        expect(FinderSync.isCoordinated(plugin) == supported, "只有支持本功能的新版协调器才接管菜单")
    }
    #endif
}
