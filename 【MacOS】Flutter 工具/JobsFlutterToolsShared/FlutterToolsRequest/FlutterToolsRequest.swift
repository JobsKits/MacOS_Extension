//
//  FlutterToolsRequest.swift
//  JobsFlutterToolsShared
//
//  Created by Jobs on 2026年10月22日，星期四.
//

import Foundation

enum FlutterToolsAction: String, CaseIterable {
    case projectSetup = "project-setup"
    case run
    case pubGet = "pub-get"
    case androidDependencies = "android-dependencies"
    case podsDependencies = "pods-dependencies"
    case spmDependencies = "spm-dependencies"
    case ohosDependencies = "ohos-dependencies"
    case nativeDependencies = "native-dependencies"
    case flutterPrecache = "flutter-precache"
    case webDependencies = "web-dependencies"
    case upgradeDependencies = "upgrade-dependencies"
    case upgradePub = "upgrade-pub"
    case upgradeAndroid = "upgrade-android"
    case upgradeIOS = "upgrade-ios"
    case upgradeMacOS = "upgrade-macos"
    case upgradeHarmony = "upgrade-harmony"
    case upgradeWeb = "upgrade-web"
    case upgradeLinux = "upgrade-linux"
    case upgradeWindows = "upgrade-windows"
    case upgradeNative = "upgrade-native"
    case exportAllDependencies = "export-all-dependencies"
    case importAllDependencies = "import-all-dependencies"
    case extract
    case exportPrivateDependencies = "export-private-dependencies"
    case importPrivateDependencies = "import-private-dependencies"
    case importDependencies = "import-dependencies"
    case exportGradleDependencies = "export-gradle-dependencies"
    case importGradleDependencies = "import-gradle-dependencies"
    case exportPodsDependencies = "export-pods-dependencies"
    case importPodsDependencies = "import-pods-dependencies"
    case exportSpmDependencies = "export-spm-dependencies"
    case importSpmDependencies = "import-spm-dependencies"
    case exportOhosDependencies = "export-ohos-dependencies"
    case importOhosDependencies = "import-ohos-dependencies"
    case exportNativeDependencies = "export-native-dependencies"
    case importNativeDependencies = "import-native-dependencies"
    case exportPrecacheDependencies = "export-precache-dependencies"
    case importPrecacheDependencies = "import-precache-dependencies"
    case exportWebDependencies = "export-web-dependencies"
    case importWebDependencies = "import-web-dependencies"
    case sdkVersion = "sdk-version"
    case sdkManage = "sdk-manage"
    case harmonySdkManage = "ohos-sdk-manage"
    case javaManage = "java-manage"
    case gradleDownload = "gradle-download"
    case package
    case codegen
    case packageIOS = "package-ios"
    case packageAndroid = "package-android"
    case packageHarmony = "package-ohos"
    case nativeDoctor = "native-doctor"
    case androidDoctor = "android-doctor"
    case iosDoctor = "ios-doctor"
    case webDoctor = "web-doctor"
    case macosDoctor = "macos-doctor"
    case windowsDoctor = "windows-doctor"
    case linuxDoctor = "linux-doctor"
    case harmonyDoctor = "harmony-doctor"
    case cleanBuildArtifacts = "clean-build-artifacts"
    case maintenance
    case maintainGlobal = "maint-global"
    case maintainClean = "maint-clean"
    case maintainIOS = "maint-ios"
    case maintainAndroid = "maint-android"
    case maintainHarmony = "maint-ohos"
    case maintainWeb = "maint-web"
    case maintainMacOS = "maint-macos"
    case maintainWindows = "maint-windows"
    case maintainLinux = "maint-linux"
    case maintainCleanGet = "maint-clean-get"
    case maintainGet = "maint-get"
    case maintainUpgrade = "maint-upgrade"
    case maintainRepair = "maint-repair"
    case maintainPub = "maint-pub"
    case maintainGradle = "maint-gradle"
    case maintainSDK = "maint-sdk"
    case repairNamespace = "repair-namespace"
    case repairAndroid = "repair-android"
    case repairImports = "repair-imports"
    case repairPackageImports = "repair-package-imports"

    var title: String {
        switch self {
        case .projectSetup:
            return "🚀 一键配置 Flutter 项目"
        case .run:
            return "▶️ 从终端运行 Flutter 项目"
        case .pubGet:
            return "📥 拉取 Flutter Pub 依赖"
        case .androidDependencies:
            return "🤖 拉取 Android 原生依赖"
        case .podsDependencies:
            return "🥥 拉取 CocoaPods 依赖"
        case .spmDependencies:
            return "🧬 拉取 Swift Package 依赖"
        case .ohosDependencies:
            return "🕊️ 拉取 OpenHarmony 依赖"
        case .nativeDependencies:
            return "🧱 准备原生库与构建依赖（组合操作）"
        case .flutterPrecache:
            return "🗃️ 下载Flutter平台资源"
        case .webDependencies:
            return "🌐 拉取 Web 工程依赖"
        case .upgradeDependencies:
            return "🔄 升级全部适用依赖"
        case .upgradePub:
            return "📦 升级 Flutter Pub 依赖"
        case .upgradeAndroid:
            return "🤖 升级 Android 依赖"
        case .upgradeIOS:
            return "🍏 升级 iOS 依赖"
        case .upgradeMacOS:
            return "🍎 升级 macOS 依赖"
        case .upgradeHarmony:
            return "🕊️ 升级 OpenHarmony 依赖"
        case .upgradeWeb:
            return "🌐 升级 Web / JavaScript 依赖"
        case .upgradeLinux:
            return "🐧 升级 Linux 依赖"
        case .upgradeWindows:
            return "🪟 升级 Windows 依赖"
        case .upgradeNative:
            return "🧱 升级原生清单依赖"
        case .exportAllDependencies:
            return "🧳 一键提取 Flutter 依赖"
        case .importAllDependencies:
            return "📥 一键导入 Flutter 依赖"
        case .exportPrivateDependencies:
            return "🔐 提取Flutter项目工程私库依赖"
        case .importPrivateDependencies:
            return "📥 导入Flutter项目工程私库依赖"
        case .extract:
            return "🧩 提取 Flutter Pub 依赖"
        case .importDependencies:
            return "📤 导入 Flutter Pub 依赖"
        case .exportGradleDependencies:
            return "🧩 提取 Gradle 分发与依赖缓存"
        case .importGradleDependencies:
            return "📤 导入 Gradle 分发与依赖缓存"
        case .exportPodsDependencies:
            return "🧩 提取 CocoaPods 依赖"
        case .importPodsDependencies:
            return "📤 导入 CocoaPods 依赖"
        case .exportSpmDependencies:
            return "🧩 提取 Swift Package 依赖"
        case .importSpmDependencies:
            return "📤 导入 Swift Package 依赖"
        case .exportOhosDependencies:
            return "🧩 提取 OpenHarmony 依赖"
        case .importOhosDependencies:
            return "📤 导入 OpenHarmony 依赖"
        case .exportNativeDependencies:
            return "🧩 提取 原生构建缓存"
        case .importNativeDependencies:
            return "📤 导入 原生构建缓存"
        case .exportPrecacheDependencies:
            return "🧩 提取 Flutter 平台资源"
        case .importPrecacheDependencies:
            return "📤 导入 Flutter 平台资源"
        case .exportWebDependencies:
            return "🧩 提取 Web 依赖"
        case .importWebDependencies:
            return "📤 导入 Web 依赖"
        case .sdkVersion:
            return "🔎 查看当前Flutter项目工程的SDK版本"
        case .sdkManage:
            return "🔀 安装/切换Flutter SDK"
        case .harmonySdkManage:
            return "🕊️ 安装/切换Flutter@OpenHarmony SDK"
        case .javaManage:
            return "☕ 安装/切换Java SDK"
        case .gradleDownload:
            return "📚 下载Gradled分发与构建插件"
        case .package:
            return "📦 Flutter打包"
        case .packageIOS:
            return "🍏 iOS"
        case .packageAndroid:
            return "🤖 Android"
        case .packageHarmony:
            return "📦 打包鸿蒙（HAP + APP）"
        case .codegen:
            return "⚙️ Flutter自动化生产代码"
        case .nativeDoctor:
            return "🧑‍⚕️ 原生Flutter项目体检"
        case .androidDoctor:
            return "🤖 Android Flutter 环境体检"
        case .iosDoctor:
            return "🍏 iOS Flutter 环境体检"
        case .webDoctor:
            return "🌐 Web Flutter 环境体检"
        case .macosDoctor:
            return "💻 macOS Flutter 环境体检"
        case .windowsDoctor:
            return "🪟 Windows Flutter 环境体检"
        case .linuxDoctor:
            return "🐧 Linux Flutter 环境体检"
        case .harmonyDoctor:
            return "💓 OpenHarmony Flutter 环境体检"
        case .cleanBuildArtifacts:
            return "🗑️ 清理当前 Flutter 项目构建产物"
        case .maintenance:
            return "♻️ 依赖与缓存维护"
        case .maintainGlobal:
            return "🗑️ 清空全局缓存（flutter pub cache clean）"
        case .maintainClean:
            return "🧹 清理构建产物（flutter clean）"
        case .maintainIOS:
            return "🍏 清理 iOS 构建产物"
        case .maintainAndroid:
            return "🤖 清理 Android 构建产物"
        case .maintainHarmony:
            return "🕊️ 清理鸿蒙构建产物"
        case .maintainWeb:
            return "🌐 清理 Web 构建产物"
        case .maintainMacOS:
            return "💻 清理 macOS 构建产物"
        case .maintainWindows:
            return "🪟 清理 Windows 构建产物"
        case .maintainLinux:
            return "🐧 清理 Linux 构建产物"
        case .maintainCleanGet:
            return "♻️ 清理构建产物后拉取依赖（flutter clean → flutter pub get）"
        case .maintainGet:
            return "📥 刷新依赖（flutter pub get）"
        case .maintainUpgrade:
            return "⬆️ 升级项目依赖（pub upgrade --major-versions）"
        case .maintainRepair:
            return "🛠️ 修复全局缓存（flutter pub cache repair）"
        case .maintainPub:
            return "📦 清理 Pub 共享下载缓存（多个项目共用的下载包）"
        case .maintainGradle:
            return "🧱 清理 Gradle 共享缓存（多个项目共用的构建依赖）"
        case .maintainSDK:
            return "🧰 清理 FVM SDK 共享缓存（同版本项目共用，含 Dart SDK）"
        case .repairNamespace:
            return "🏷️ 修复 Flutter 插件 namespace"
        case .repairAndroid:
            return "🩹 修复 Android SDK / platforms 缺失"
        case .repairImports:
            return "🈶 修复 Flutter 项目中文路径"
        case .repairPackageImports:
            return "🔤 修复 Dart 相对 import 为 package 引用"
        }
    }

    static let dependencyFetch: [Self] = [
        .pubGet, .androidDependencies, .podsDependencies,
        .spmDependencies, .ohosDependencies, .webDependencies
    ]
    static let dependencyUpgrades: [Self] = [
        .upgradeDependencies, .upgradePub, .upgradeAndroid, .upgradeIOS, .upgradeMacOS,
        .upgradeHarmony, .upgradeWeb, .upgradeLinux, .upgradeWindows, .upgradeNative
    ]
    static let dependencyExports: [Self] = [
        .exportAllDependencies, .extract, .exportPrivateDependencies, .exportGradleDependencies, .exportPodsDependencies,
        .exportSpmDependencies, .exportOhosDependencies, .exportNativeDependencies,
        .exportPrecacheDependencies, .exportWebDependencies
    ]
    static let dependencyImports: [Self] = [
        .importAllDependencies, .importDependencies, .importPrivateDependencies, .importGradleDependencies, .importPodsDependencies,
        .importSpmDependencies, .importOhosDependencies, .importNativeDependencies,
        .importPrecacheDependencies, .importWebDependencies
    ]
    static let environments: [Self] = [.sdkManage, .harmonySdkManage, .javaManage]
    static let resources: [Self] = [.gradleDownload, .flutterPrecache, .nativeDependencies]
    static let dependencyArchives: [Self] = dependencyExports + dependencyImports
    static let dependencyPreparation: [Self] = [.androidDependencies, .podsDependencies, .spmDependencies, .ohosDependencies, .nativeDependencies, .flutterPrecache, .webDependencies]
    static let development: [Self] = [.projectSetup, .run, .codegen]
    static let packaging: [Self] = [.packageIOS, .packageAndroid, .packageHarmony]
    static let doctors: [Self] = [.sdkVersion, .nativeDoctor, .harmonyDoctor, .androidDoctor, .iosDoctor, .webDoctor, .macosDoctor, .windowsDoctor, .linuxDoctor]
    static let repairs: [Self] = [.repairAndroid, .repairImports, .repairNamespace, .repairPackageImports]
    static let cleaning: [Self] = [
        .maintainGlobal, .maintainClean, .maintainIOS, .maintainAndroid,
        .maintainHarmony, .maintainWeb, .maintainMacOS, .maintainWindows, .maintainLinux,
        .maintainCleanGet, .maintainGet, .maintainUpgrade, .maintainRepair,
        .maintainPub, .maintainGradle, .maintainSDK
    ]

    // 维护命令共用原安装开关，既有配置和旧版 URL 继续生效。
    var installationFeature: Self {
        if self == .maintainClean {
            return .cleanBuildArtifacts
        }
        return Self.cleaning.contains(self) ? .maintenance : self
    }
}

enum FlutterToolsRequest {
    static let scheme = "jobsfluttertools"

    static func url(for projectURL: URL, action: FlutterToolsAction, menuTitle: String? = nil) -> URL? {
        guard projectURL.isFileURL else {
            return nil
        }
        var components = URLComponents()
        components.scheme = scheme
        components.host = action.rawValue
        components.queryItems = [URLQueryItem(name: "path", value: projectURL.standardizedFileURL.path)]
        if let menuTitle, let title = validatedTitle(menuTitle) {
            components.queryItems?.append(URLQueryItem(name: "title", value: title))
        }
        return components.url
    }

    static func menuTitle(from requestURL: URL) -> String? {
        if let action = action(from: requestURL), FlutterToolsAction.cleaning.contains(action) {
            return action.title
        }
        let items = URLComponents(url: requestURL, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return validatedTitle(items.first(where: { $0.name == "title" })?.value)
    }

    private static func validatedTitle(_ title: String?) -> String? {
        guard let title, !title.isEmpty, title.utf8.count <= 1024,
              title.rangeOfCharacter(from: .controlCharacters.union(.newlines)) == nil else {
            return nil
        }
        return title
    }

    static func action(from requestURL: URL) -> FlutterToolsAction? {
        guard projectURL(from: requestURL) != nil, let host = requestURL.host else {
            return nil
        }
        return FlutterToolsAction(rawValue: host)
    }

    static func projectURL(from requestURL: URL) -> URL? {
        guard let c = URLComponents(url: requestURL, resolvingAgainstBaseURL: false),
              c.scheme?.lowercased() == scheme, let host = c.host, FlutterToolsAction(rawValue: host) != nil,
              c.user == nil, c.password == nil, c.port == nil, c.path.isEmpty, c.fragment == nil,
              let items = c.queryItems, (1...2).contains(items.count), items[0].name == "path",
              items.count == 1 || (items[1].name == "title" && validatedTitle(items[1].value) != nil),
              let path = items[0].value, path.hasPrefix("/"), !path.utf8.contains(0) else {
            return nil
        }
        return URL(fileURLWithPath: path).standardizedFileURL
    }
}
