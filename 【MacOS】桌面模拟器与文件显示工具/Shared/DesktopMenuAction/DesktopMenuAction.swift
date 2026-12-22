//
//  DesktopMenuAction.swift
//  JobsDesktopToolsShared
//
//  Created by Jobs on 2026年10月26日，星期一.
//

import Foundation

/// 声明顺序就是桌面顺序；过滤未启用的叶子不会重新排列剩余项。
enum DesktopMenuAction: String, CaseIterable {
    case createIOS = "ios-simulator-create"
    case createAndroid = "android-simulator-create"
    case createHarmony = "harmony-simulator-create"
    case repairAndroid = "android-simulator-repair"
    case repairHarmony = "harmony-simulator-repair"
    case hiddenFiles = "hidden-files-toggle"

    var title: String {
        switch self {
        /// 使用 iOS 模拟器新建动作。
        case .createIOS:
            return "🍎 新建 iOS 模拟器"
        /// 使用 Android 模拟器新建动作。
        case .createAndroid:
            return "📱 新建 Android 模拟器"
        /// 使用 Harmony 模拟器新建动作。
        case .createHarmony:
            return "🌈 新建 Harmony 模拟器"
        /// 检测和修复现有 Android 模拟器。
        case .repairAndroid:
            return "🩺 Android 模拟器检测与修复"
        /// 检测和修复现有 Harmony 模拟器。
        case .repairHarmony:
            return "🧰 Harmony 模拟器检测与修复"
        /// 显示或隐藏当前用户的隐藏文件。
        case .hiddenFiles:
            return "👁️ 显示文件"
        }
    }

    // 项目按平台排列，桌面保留原有名称和顺序。
    private static let projectTitles: [String: (create: String, repair: String)] = [
        "zh-Hans": ("新建%@模拟器", "%@模拟器检测与修复"),
        "zh-Hant": ("新增%@模擬器", "%@模擬器檢測與修復"),
        "bo": ("%@ ལད་ཟློས་ཆས་གསར་སྐྲུན།", "%@ ལད་ཟློས་ཆས་བརྟག་བཤེར་དང་ཉམས་གསོ།"),
        "en": ("Create %@ simulator", "Check and repair %@ simulator"),
        "ja": ("%@シミュレータを作成", "%@シミュレータを診断・修復"),
        "fr": ("Créer un simulateur %@", "Vérifier et réparer le simulateur %@"),
        "es": ("Crear simulador de %@", "Comprobar y reparar el simulador de %@"),
        "de": ("%@-Simulator erstellen", "%@-Simulator prüfen und reparieren"),
        "ru": ("Создать симулятор %@", "Проверить и исправить симулятор %@"),
        "ko": ("%@ 시뮬레이터 생성", "%@ 시뮬레이터 진단 및 복구")
    ]

    static var projectLanguage: String {
        let defaults = UserDefaults(suiteName: "com.jobs.finderextensions.managementpanel.preferences")
        if let choice = defaults?.string(forKey: "language"), projectTitles[choice] != nil {
            return choice
        }
        let languages = ["en"] + projectTitles.keys.filter { language in
            return language != "en"
        }
        return Bundle.preferredLocalizations(from: languages,
                                             forPreferences: Locale.preferredLanguages).first ?? "en"
    }

    func projectTitle(language: String) -> String? {
        guard let titles = Self.projectTitles[language] else {
            return nil
        }
        let harmony = language == "zh-Hans" ? "鸿蒙" : (language == "zh-Hant" ? "鴻蒙" : "HarmonyOS")
        switch self {
        case .createIOS:
            return "🍎 " + String(format: titles.create, "iOS")
        case .createAndroid:
            return "📱 " + String(format: titles.create, "Android")
        case .repairAndroid:
            return "🩺 " + String(format: titles.repair, "Android")
        case .createHarmony:
            return "🌈 " + String(format: titles.create, harmony)
        case .repairHarmony:
            return "🧰 " + String(format: titles.repair, harmony)
        case .hiddenFiles:
            return nil
        }
    }

    static func visible(enabled: Set<DesktopMenuAction>, isDesktop: Bool, allowsHiddenFiles: Bool) -> [DesktopMenuAction] {
        return allCases.filter { action in
            return enabled.contains(action) && (action == .hiddenFiles ? allowsHiddenFiles : isDesktop)
        }
    }
}
