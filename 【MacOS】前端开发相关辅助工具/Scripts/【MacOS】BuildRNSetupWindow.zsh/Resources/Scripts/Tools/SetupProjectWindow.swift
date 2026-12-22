//
//  SetupProjectWindow.swift
//  JobsFlutterTools
//
//  Created by Jobs on 2026年10月28日，星期三.
//

import AppKit
import QuartzCore
import WebKit
import Darwin

struct SetupEvent: Decodable {
    let id: String
    let parent: String?
    let title: String
    let state: String
    let message: String?
    let version: String?

    init(id: String, parent: String?, title: String, state: String, message: String?, version: String? = nil) {
        self.id = id
        self.parent = parent
        self.title = title
        self.state = state
        self.message = message
        self.version = version
    }
}

private struct SetupVersion: Decodable {
    let version: String
    let build: String
}

enum SetupProjectKind: String {
    case flutter = "Flutter"
    case reactNative = "RN"

    var platforms: [(String, String)] {
        return [
            ("android", "Android"),
            ("ios", "iOS"),
            ("macos", "MacOS"),
            ("web", "Web"),
            ("ohos", "HarmonyOS"),
            ("windows", "WindowsOS")
        ]
    }

    var defaultTargets: Set<String> {
        return self == .flutter ? ["android", "ios", "macos", "web"] : []
    }

    var emptySelectionHint: String {
        return self == .reactNative ? "不选平台时仅配置 Node.js、包管理器和 JS 依赖。" : "不选平台时仅配置 Flutter SDK。"
    }

    func command(
        tools: URL,
        project: String
    ) -> [String] {
        switch self {
        case .flutter:
            return [tools.appendingPathComponent("SetupFlutterProject.zsh").path, "--project", project]
        case .reactNative:
            // 内嵌终端资源仍在 Support，业务脚本兼容新包装和旧版平铺目录。
            let name = "【MacOS】JobsFrontendTools.sh"
            let nested = tools.appendingPathComponent(name).appendingPathComponent(name)
            let legacy = tools.appendingPathComponent("JobsFrontendTools.sh")
            let script = (try? nested.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true ? nested : legacy
            return [script.path, "rn", "setup", project]
        }
    }

    // Expo 托管工程可能还没有原生目录。仅允许列入计划，由配置脚本核实并提示。
    func reactNativeManifest(in project: String) -> [String: Any] {
        guard self == .reactNative else {
            return [:]
        }
        let manifest = URL(fileURLWithPath: project).appendingPathComponent("package.json")
        guard let info = try? manifest.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey]),
              info.isRegularFile == true, info.isSymbolicLink != true,
              let data = try? Data(contentsOf: manifest),
              let package = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return [:]
        }
        return package
    }

    func uninitializedPlatforms(package: [String: Any]) -> Set<String> {
        guard self == .reactNative else {
            return ["ohos", "windows"]
        }
        var possible: Set<String> = ["macos", "web", "ohos", "windows"]
        let groups = ["dependencies", "devDependencies", "peerDependencies", "optionalDependencies"]
        let usesExpo = groups.contains { (package[$0] as? [String: Any])?["expo"] != nil }
        let scripts = package["scripts"] as? [String: Any]
        if usesExpo || scripts?["ios"] is String {
            possible.insert("ios")
        }
        if usesExpo || scripts?["android"] is String {
            possible.insert("android")
        }
        return possible
    }
}

private final class SetupHorizontalSplit: NSSplitView {
    var terminalHidden = false
    override var dividerThickness: CGFloat {
        return terminalHidden ? 0 : 14
    }
    var didDragDivider: (() -> Void)?

    override func drawDivider(in rect: NSRect) {
        guard !terminalHidden else {
            return
        }
        NSColor.windowBackgroundColor.setFill()
        rect.fill()
        NSColor.secondaryLabelColor.setFill()
        NSBezierPath(roundedRect: NSRect(x: rect.midX - 24, y: rect.midY - 2, width: 48, height: 4), xRadius: 2, yRadius: 2).fill()
    }

    override func mouseDown(with event: NSEvent) {
        guard !terminalHidden else {
            return
        }
        let previousHeight = subviews.first?.frame.height
        super.mouseDown(with: event)
        if previousHeight != subviews.first?.frame.height {
            didDragDivider?()
        }
    }
}

// 背景单独承载材质，切换主题时保留流程、终端和当前焦点。
private final class SetupGlassBackdrop: NSVisualEffectView {

    let panel: NSView

    override init(frame frameRect: NSRect) {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.style = .regular
            glass.cornerRadius = 16
            panel = glass
        } else {
            panel = Self.frostedPanel()
        }
        #else
        panel = Self.frostedPanel()
        #endif
        super.init(frame: frameRect)
        material = .sidebar
        state = .active
        blendingMode = .behindWindow
        panel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(panel)
        setAccessibilityElement(false)
    }

    required init?(coder: NSCoder) {
        return nil
    }

    private static func frostedPanel() -> NSView {
        let panel = NSVisualEffectView()
        panel.material = .popover
        panel.blendingMode = .withinWindow
        panel.wantsLayer = true
        panel.layer?.cornerRadius = 16
        panel.layer?.masksToBounds = true
        return panel
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        return nil
    }
}

// 主题初次继承 Finder 管理面板；本窗口的选择单独保存。
private struct SetupPreferences {
    let defaults: UserDefaults
    static let languages = ["system", "zh-Hans", "zh-Hant", "bo", "en", "ja", "fr", "es", "de", "ru", "ko"]
    static let languageNames = ["", "🇨🇳 简体中文", "🇨🇳 繁體中文", "🇨🇳 བོད་ཡིག", "🇬🇧 English", "🇯🇵 日本語", "🇫🇷 Français", "🇪🇸 Español", "🇩🇪 Deutsch", "🇷🇺 Русский", "🇰🇷 한국어"]

    static let themeKey = "flutterProjectSetupTheme"
    var themeStorageKey = SetupPreferences.themeKey

    var theme: String {
        let stored = defaults.string(forKey: themeStorageKey) ?? defaults.string(forKey: "theme")
        switch stored {
        case let theme? where ["light", "dark", "liquidGlass"].contains(theme):
            return theme
        default:
            return "system"
        }
    }

    var language: String {
        let preference = defaults.string(forKey: "language") ?? "system"
        if preference != "system", Self.languages.contains(preference) { return preference }
        let preferred = UserDefaults.standard.persistentDomain(forName: UserDefaults.globalDomain)?["AppleLanguages"] as? [String] ?? Locale.preferredLanguages
        for identifier in preferred {
            let parts = identifier.lowercased().replacingOccurrences(of: "_", with: "-").split(separator: "-")
            if parts.first == "zh" {
                if parts.contains("hant") { return "zh-Hant" }
                if parts.contains("hans") { return "zh-Hans" }
                return parts.contains(where: { ["tw", "hk", "mo"].contains($0) }) ? "zh-Hant" : "zh-Hans"
            }
            if let base = parts.first, Self.languages.dropFirst().contains(String(base)) {
                return String(base)
            }
        }
        return "en"
    }

    // Each row follows the declared language order, excluding the system option.
    private static let strings: [String: [String]] = {
        let entries = """
项目配置|專案設定|རྣམ་གྲངས་སྒྲིག་འགོད།|Project setup|プロジェクト設定|Configuration du projet|Configuración del proyecto|Projekteinrichtung|Настройка проекта|프로젝트 설정
平台|平台|སྟེགས་བུ།|Platforms|プラットフォーム|Plateformes|Plataformas|Plattformen|Платформы|플랫폼
不选平台时仅配置 Node.js、包管理器和 JS 依赖。|未選平台時只設定 Node.js、套件管理器與 JS 相依套件。|སྟེགས་བུ་མ་བདམས་ན Node.js དང་ཐུམ་དོ་དམ་དང་ JS རྟེན་ཆས་ཁོ་ན་སྒྲིག|Without a platform, only Node.js, the package manager and JS dependencies are set up.|未選択の場合は Node.js、パッケージマネージャー、JS 依存関係のみ設定します。|Sans plateforme, seuls Node.js, le gestionnaire et les dépendances JS sont configurés.|Sin plataforma, solo se configuran Node.js, el gestor y las dependencias JS.|Ohne Plattform werden nur Node.js, Paketmanager und JS-Abhängigkeiten eingerichtet.|Без платформы настраиваются только Node.js, менеджер пакетов и зависимости JS.|선택하지 않으면 Node.js, 패키지 관리자, JS 의존성만 설정합니다.
包管理器|套件管理器|ཐུམ་དོ་དམ།|Package manager|パッケージ管理|Gestionnaire de paquets|Gestor de paquetes|Paketmanager|Менеджер пакетов|패키지 관리자
JS 依赖|JS 相依套件|JS རྟེན་ཆས།|JS dependencies|JS 依存関係|Dépendances JS|Dependencias JS|JS-Abhängigkeiten|Зависимости JS|JS 의존성
选择需要配置的平台（多选）|選擇需要設定的平台（多選）|སྟེགས་བུ་འདེམས། (མང་པོ་)|Choose platforms (multiple)|設定する対象を選択（複数可）|Choisir les plateformes|Elegir plataformas (varias)|Plattformen auswählen|Выберите платформы|설정할 플랫폼 선택 (복수 선택)
全选可选平台|全選可選平台|འདེམས་ཆོག་པའི་སྟེགས་བུ་ཚང་མ་འདེམས།|Select all available platforms|選択可能なすべての対象を選択|Sélectionner toutes les plateformes disponibles|Seleccionar todas las plataformas disponibles|Alle verfügbaren Plattformen auswählen|Выбрать все доступные платформы|선택 가능한 플랫폼 모두 선택
取消所有可选平台的勾选|取消所有可選平台的勾選|འདེམས་ཆོག་པའི་སྟེགས་བུ་ཚང་མའི་འདེམས་པ་འདོར།|Deselect all available platforms|選択可能なすべての対象を解除|Désélectionner toutes les plateformes disponibles|Deseleccionar todas las plataformas disponibles|Alle verfügbaren Plattformen abwählen|Снять выбор со всех доступных платформ|선택 가능한 플랫폼 모두 선택 해제
等待终端输入|等待終端輸入|མཐའ་སྣེའི་ནང་འཇུག་ལ་སྒུག་བཞིན།|Waiting for terminal input|ターミナルでの入力待ち|Saisie attendue dans le terminal|Esperando entrada en el terminal|Eingabe im Terminal erforderlich|Ожидание ввода в терминале|터미널 입력 대기 중
全部完成|全部完成|ཚང་མ་གྲུབ།|All done|すべて完了|Terminé|Completado|Abgeschlossen|Выполнено|모두 완료
部分完成|部分完成|ཁ་ཤས་གྲུབ།|Partly done|一部完了|Partiel|Parcial|Teilerfolg|Частично|일부 완료
未完成|未完成|མ་གྲུབ།|Incomplete|未完了|Incomplet|Incompleto|Unvollständig|Не выполнено|미완료
已取消|已取消|བཏོན་ཟིན།|Cancelled|キャンセル済み|Annulé|Cancelado|Abgebrochen|Отменено|취소됨
不选平台时仅配置 Flutter SDK。|未選平台時只設定 Flutter SDK。|སྟེགས་བུ་མ་བདམས་ན Flutter SDK ཁོ་ན་སྒྲིག་འགོད་བྱེད།|Leave all platforms unchecked to set up only the Flutter SDK.|未選択の場合は Flutter SDK のみ設定します。|Sans plateforme, seul le SDK Flutter sera configuré.|Sin plataformas, solo se configurará el SDK de Flutter.|Ohne Plattform wird nur das Flutter SDK eingerichtet.|Без выбора платформ настраивается только Flutter SDK.|플랫폼을 선택하지 않으면 Flutter SDK만 설정합니다.
恢复窗口|還原視窗|སྒེའུ་ཁུང་སླར་གསོ།|Restore window|ウインドウを復元|Restaurer la fenêtre|Restaurar ventana|Fenster wiederherstellen|Восстановить окно|창 복원
开始配置|開始設定|སྒྲིག་འགོད་འགོ་ཚུགས།|Start setup|設定を開始|Configurer|Iniciar configuración|Einrichtung starten|Начать настройку|설정 시작
缺少平台目录|缺少平台目錄|སྟེགས་བུའི་དཀར་ཆག་མེད།|Platform folder missing|フォルダがありません|Dossier absent|Falta la carpeta|Plattformordner fehlt|Нет папки платформы|플랫폼 폴더 없음
待初始化|待初始化|འགོ་འཛུགས་དགོས།|Needs initialization|初期化が必要|À initialiser|Por inicializar|Initialisierung nötig|Нужна инициализация|초기화 필요
主题|主題|བརྗོད་གཞི།|Theme|テーマ|Thème|Tema|Design|Оформление|테마
语言|語言|སྐད་ཡིག|Language|言語|Langue|Idioma|Sprache|Язык|언어
跟随系统|跟隨系統|མ་ལག་དང་མཐུན་པ།|System|システム|Système|Sistema|System|Системный|시스템
白天|白天|ཁ་མདོག་སྐྱ་བོ།|Light|ライト|Clair|Claro|Hell|Светлая|라이트
黑夜|黑夜|ཁ་མདོག་ནག་པོ།|Dark|ダーク|Sombre|Oscuro|Dunkel|Тёмная|다크
液态玻璃|液態玻璃|གཤེར་གཟུགས་ཤེལ།|Liquid Glass|リキッドグラス|Verre liquide|Vidrio líquido|Flüssigglas|Жидкое стекло|리퀴드 글래스
构建|建置|བཟོ་སྐྲུན།|Build|ビルド|Build|Compilación|Build|Сборка|빌드
等待|等待|སྒུག་བཞིན།|Waiting|待機中|En attente|En espera|Ausstehend|Ожидание|대기
等待中|等待中|གདམ་ག་སྒུག་བཞིན།|Awaiting input|入力待ち|Saisie attendue|Esperando entrada|Warte auf Eingabe|Ждём ввода|입력 대기 중
工程待适配，已跳过鸿蒙构建|專案待適配，已略過鴻蒙建置|ལས་གཞི་མི་མཐུན་པས་ HarmonyOS སྐྲུན་རྒྱུ་བསྐྱུར།|Project needs a compatible SDK. HarmonyOS build skipped|プロジェクトの要件を満たさないため HarmonyOS ビルドをスキップしました|SDK incompatible avec le projet. Compilation HarmonyOS ignorée|El proyecto requiere un SDK compatible. Se omitió la compilación de HarmonyOS|Projekt benötigt kompatibles SDK. HarmonyOS-Build übersprungen|Проекту нужен совместимый SDK. Сборка HarmonyOS пропущена|프로젝트에 호환 SDK 필요. HarmonyOS 빌드 건너뜀
耗时：|耗時：|དུས་ཡུན། |Elapsed: |経過：|Durée : |Duración: |Dauer: |Время: |소요 시간: 
进行中|進行中|ལག་བསྟར་བཞིན།|Running|実行中|En cours|En curso|Läuft|В процессе|진행 중
成功|成功|ལེགས་གྲུབ།|Succeeded|成功|Réussi|Correcto|Erfolgreich|Успех|성공
失败|失敗|བསྒྲུབ་མ་ཐུབ།|Failed|失敗|Échec|Error|Fehlgeschlagen|Ошибка|실패
待处理|待處理|ཐག་གཅོད་བྱ་རྒྱུ།|Needs action|要対応|À traiter|Pendiente|Aktion nötig|Нужно действие|조치 필요
需用户处理|需使用者處理|བེད་སྤྱོད་པས་ཐག་གཅོད་དགོས།|Needs attention|対応が必要|Action requise|Requiere atención|Aktion nötig|Нужно действие|조치 필요
公共|公共|སྤྱི་སྤྱོད།|Shared|共通|Commun|Común|Gemeinsam|Общие|공통
隐藏终端|隱藏終端|མཐའ་སྣེ་སྦེད།|Hide terminal|ターミナルを隠す|Masquer le terminal|Ocultar terminal|Terminal ausblenden|Скрыть терминал|터미널 숨기기
显示终端|顯示終端|མཐའ་སྣེ་སྟོན།|Show terminal|ターミナルを表示|Afficher le terminal|Mostrar terminal|Terminal einblenden|Показать терминал|터미널 표시
打开日志|打開日誌|ཉིན་ཐོ་ཁ་ཕྱེ།|Open logs|ログを開く|Ouvrir les journaux|Abrir registros|Protokolle öffnen|Открыть журнал|로그 열기
暂停任务|暫停任務|ལས་ཀ་མཚམས་འཇོག|Pause task|タスクを一時停止|Suspendre la tâche|Pausar tarea|Aufgabe pausieren|Приостановить задачу|작업 일시 정지
继续执行|繼續執行|མུ་མཐུད་དུ་ལག་བསྟར།|Resume task|タスクを再開|Reprendre la tâche|Reanudar tarea|Aufgabe fortsetzen|Продолжить задачу|작업 재개
已暂停|已暫停|མཚམས་བཞག་ཡོད།|Paused|一時停止中|En pause|En pausa|Pausiert|Приостановлено|일시 정지됨
显示绝对路径|顯示絕對路徑|ལམ་བུ་ཆ་ཚང་སྟོན།|Show absolute path|絶対パスを表示|Afficher le chemin absolu|Mostrar ruta absoluta|Absoluten Pfad anzeigen|Показать полный путь|절대 경로 표시
显示项目名|顯示專案名稱|རྣམ་གྲངས་མིང་སྟོན།|Show project name|プロジェクト名を表示|Afficher le nom du projet|Mostrar nombre del proyecto|Projektnamen anzeigen|Показать имя проекта|프로젝트 이름 표시
关闭配置窗口？|關閉設定視窗？|སྒྲིག་འགོད་སྒེའུ་ཁུང་སྒོ་རྒྱག་གམ།|Close the setup window?|設定ウインドウを閉じますか？|Fermer la fenêtre de configuration ?|¿Cerrar la ventana de configuración?|Einrichtungsfenster schließen?|Закрыть окно настройки?|설정 창을 닫을까요?
最小化到任务栏并后台任务|最小化到工作列並在背景執行|སྒེའུ་ཁུང་ཆུང་དུ་བཏང་ནས་རྒྱབ་ཏུ་མུ་མཐུད།|Minimize and run in the background|最小化してバックグラウンドで続行|Réduire et continuer en arrière-plan|Minimizar y seguir en segundo plano|Minimieren und im Hintergrund fortfahren|Свернуть и продолжить в фоне|최소화하고 백그라운드에서 계속
完全关闭界面并结束任务|完全關閉介面並結束任務|སྒེའུ་ཁུང་སྒོ་རྒྱག་ནས་ལས་ཀ་མཇུག་སྒྲིལ།|Close the window and end the task|ウインドウを閉じてタスクを終了|Fermer la fenêtre et arrêter la tâche|Cerrar la ventana y finalizar la tarea|Fenster schließen und Aufgabe beenden|Закрыть окно и завершить задачу|창을 닫고 작업 종료
终端|終端|མཐའ་སྣེ།|Terminal|ターミナル|Terminal|Terminal|Terminal|Терминал|터미널
平台工具链|平台工具鏈|སྟེགས་བུའི་ལག་ཆ།|Platform tools|プラットフォームツール|Outils de plateforme|Herramientas de plataforma|Plattformwerkzeuge|Инструменты платформы|플랫폼 도구
Gradle 分发|Gradle 散發|Gradle འགྲེམ་སྤེལ།|Gradle distribution|Gradle 配布|Distribution Gradle|Distribución de Gradle|Gradle-Distribution|Дистрибутив Gradle|Gradle 배포
依赖与插件|相依套件與外掛|བརྟེན་ཆས་དང་ཁ་སྣོན།|Dependencies|依存関係|Dépendances|Dependencias|Abhängigkeiten|Зависимости|종속 항목
退出码|結束代碼|ཕྱིར་འབུད་ཨང་།|Exit code|終了コード|Code de sortie|Código de salida|Exitcode|Код выхода|종료 코드
正在取消任务|正在取消任務|ལས་ཀ་ཕྱིར་འཐེན་བཞིན།|Cancelling task|中止処理中|Annulation en cours|Cancelando la tarea|Abbruch läuft|Отмена задачи|작업 취소 중
配置已结束|設定已結束|སྒྲིག་འགོད་རྫོགས།|Setup ended|設定終了|Configuration terminée|Configuración finalizada|Einrichtung beendet|Настройка завершена|설정 종료
版本|版本|པར་གཞི།|Version|バージョン|Version|Versión|Version|Версия|버전
无法读取进度，请查看终端。|無法讀取進度，請查看終端。|འཕེལ་རིམ་ཀློག་མ་ཐུབ། མཐའ་སྣེར་ལྟོས།|Progress unavailable. Check the terminal.|進捗を取得できません。ターミナルを確認してください。|Progression indisponible. Consultez le terminal.|Progreso no disponible. Consulta el terminal.|Fortschritt nicht verfügbar. Siehe Terminal.|Ход выполнения недоступен. См. терминал.|진행 정보를 읽을 수 없습니다. 터미널을 확인하세요.
要求|要求|དགོས་ཚད།|Requires|要件|Requis|Requiere|Benötigt|Требуется|요구 사항
未声明|未宣告|བཀོད་མེད།|Unspecified|指定なし|Non spécifié|Sin especificar|Keine Angabe|Не задано|미지정
下一步|下一步|གོམ་པ་རྗེས་མ།|Next step|次の手順|Étape suivante|Siguiente paso|Nächster Schritt|Следующий шаг|다음 단계
处理指引|處理指引|ལག་ལེན་ལམ་སྟོན།|What to do|対処方法|Marche à suivre|Qué hacer|Nächste Schritte|Что делать|해결 방법
SDK 版本不兼容|SDK 版本不相容|SDK པར་གཞི་མི་མཐུན།|Incompatible SDK version|SDK バージョンが非対応|Version du SDK incompatible|Versión del SDK incompatible|Inkompatible SDK-Version|Несовместимая версия SDK|SDK 버전 호환 안 됨
选择兼容 SDK|選擇相容 SDK|མཐུན་པའི་ SDK འདེམས།|Choose a compatible SDK|互換 SDK を選択|Choisir un SDK compatible|Elegir un SDK compatible|Kompatibles SDK wählen|Выбрать совместимый SDK|호환 SDK 선택
无匹配时的操作|無符合版本時的操作|མཐུན་པའི་པར་གཞི་མེད་སྐབས་ཀྱི་གདམ་ག|Options when no release matches|該当する版がない場合の操作|Options si aucune version ne convient|Opciones si no hay versiones compatibles|Optionen ohne passenden Release|Действия при отсутствии подходящей версии|일치하는 버전이 없을 때의 선택
暂无兼容正式版|暫無相容正式版|གནས་སྐབས་མཐུན་པའི་དངོས་གཞིའི་པར་གཞི་མེད།|No compatible stable release|互換性のある正式版はありません|Aucune version stable compatible|No hay una versión estable compatible|Kein kompatibler stabiler Release|Нет совместимой стабильной версии|호환되는 정식 버전 없음
在终端按回车安装并复检鸿蒙支持的最高 Flutter 正式版，也可重新查询。|在終端機按 Enter 安裝並複檢鴻蒙支援的最高 Flutter 正式版，也可重新查詢。|མཐའ་སྣེར་ Enter མནན་ནས་ HarmonyOS ལ་འཚམ་པའི་ Flutter དངོས་གཞིའི་པར་གཞི་གསར་ཤོས་སྒྲིག་འཇུག་དང་བསྐྱར་ཞིབ་བྱེད་དུ་འཇུག ཡང་ན་ཡང་བསྐྱར་འཚོལ།|In the terminal, press Enter to install and verify the latest stable Flutter SDK for HarmonyOS, or search again.|端末で Enter を押すと HarmonyOS 対応の最新の Flutter 正式版をインストールして再確認します。再検索もできます。|Dans le terminal, appuyez sur Entrée pour installer et vérifier la dernière version stable de Flutter pour HarmonyOS, ou relancez la recherche.|En el terminal, pulsa Intro para instalar y verificar la última versión estable de Flutter para HarmonyOS o repite la búsqueda.|Im Terminal die Eingabetaste drücken, um das neueste stabile Flutter-SDK für HarmonyOS zu installieren und zu prüfen, oder erneut suchen.|Нажмите Enter в терминале для установки и проверки последней стабильной версии Flutter для HarmonyOS или повторите поиск.|터미널에서 Enter를 눌러 HarmonyOS용 최신 Flutter 정식 버전을 설치하고 다시 검사하거나 다시 검색하세요.
安装推荐 SDK|安裝推薦 SDK|འོས་སྦྱོར་གྱི་ SDK སྒྲིག་འཇུག|Install recommended SDK|推奨 SDK のインストール|Installer le SDK recommandé|Instalar el SDK recomendado|Empfohlenes SDK installieren|Установка рекомендуемого SDK|권장 SDK 설치
鸿蒙 SDK 已就绪|鴻蒙 SDK 已就緒|HarmonyOS SDK གྲ་སྒྲིག་ཟིན།|HarmonyOS SDK ready|HarmonyOS SDK の準備完了|SDK HarmonyOS prêt|SDK de HarmonyOS listo|HarmonyOS-SDK bereit|SDK HarmonyOS готов|HarmonyOS SDK 준비 완료
项目版本要求未满足|未符合專案版本要求|རྣམ་གྲངས་ཀྱི་པར་གཞིའི་དགོས་མཁོ་མི་སྐོང་།|Project version requirements unmet|プロジェクトのバージョン要件を満たしていません|Exigences de version du projet non satisfaites|No se cumplen los requisitos de versión del proyecto|Versionsanforderungen des Projekts nicht erfüllt|Требования проекта к версиям не выполнены|프로젝트 버전 요구 사항 미충족
项目兼容性|專案相容性|རྣམ་གྲངས་ཀྱི་མཐུན་ཚད།|Compatibility|プロジェクトの互換性|Compatibilité|Compatibilidad|Kompatibilität|Совместимость|프로젝트 호환성
适配仓库发布兼容正式版后，可重新配置 HarmonyOS。|適配倉庫發佈相容正式版後，可重新設定 HarmonyOS。|མཐུན་པའི་དངོས་གཞིའི་པར་གཞི་སྤེལ་རྗེས་ HarmonyOS ཡང་བསྐྱར་སྒྲིག་ཆོག|Run HarmonyOS setup again when the SDK repository publishes a compatible stable release.|対応 SDK のリポジトリで互換性のある正式版が公開されたら、HarmonyOS の設定を再実行してください。|Relancez la configuration de HarmonyOS quand le dépôt du SDK publiera une version stable compatible.|Vuelve a configurar HarmonyOS cuando el repositorio del SDK publique una versión estable compatible.|HarmonyOS erneut einrichten, sobald das SDK-Repository einen kompatiblen stabilen Release veröffentlicht.|Повторите настройку HarmonyOS, когда в репозитории SDK появится совместимая стабильная версия.|SDK 저장소에 호환되는 정식 버전이 올라오면 HarmonyOS 설정을 다시 실행하세요.
兼容版本查询|相容版本查詢|མཐུན་པའི་པར་གཞི་འཚོལ།|Compatible releases|互換バージョンの検索|Versions compatibles|Versiones compatibles|Kompatible Versionen|Совместимые версии|호환 버전 조회
选择安装版本|選擇安裝版本|སྒྲིག་འཇུག་གི་པར་གཞི་འདེམས།|Select a version to install|インストールする版を選択|Choisir la version à installer|Seleccionar versión para instalar|Version zum Installieren wählen|Выбрать версию для установки|설치할 버전 선택
安装兼容 SDK|安裝相容 SDK|མཐུན་པའི་ SDK སྒྲིག་འཇུག|Install compatible SDK|互換 SDK のインストール|Installer le SDK compatible|Instalar el SDK compatible|Kompatibles SDK installieren|Установить совместимый SDK|호환 SDK 설치
在终端列表中用方向键选版本，回车安装，Esc 取消。|在終端列表中用方向鍵選版本，按 Enter 安裝，Esc 取消。|མཐའ་སྣེའི་ཐོ་ནས་མདའ་རྟགས་ཀྱིས་པར་གཞི་འདེམས། Enter སྒྲིག་འཇུག དང་ Esc ཕྱིར་འཐེན།|Choose a version in the terminal with the arrow keys. Press Enter to install or Esc to cancel.|端末の一覧で矢印キーで選び、Enter でインストール、Esc でキャンセルします。|Dans le terminal, choisissez une version avec les flèches. Entrée pour installer, Échap pour annuler.|Elige una versión con las flechas. Pulsa Intro para instalar o Esc para cancelar.|Im Terminal mit den Pfeiltasten wählen. Eingabetaste zum Installieren, Esc zum Abbrechen.|Выберите версию стрелками в терминале. Enter — установить, Esc — отменить.|터미널 목록에서 방향키로 선택하세요. Enter는 설치, Esc는 취소입니다.
在终端按回车查询。用方向键选版本，回车安装；安装后自动复检。|在終端按 Enter 查詢。用方向鍵選版本，按 Enter 安裝；安裝後自動複檢。|མཐའ་སྣེར་ Enter མནན་ནས་འཚོལ། མདའ་རྟགས་ཀྱིས་པར་གཞི་འདེམས་ནས་ Enter མནན་ཏེ་སྒྲིག་འཇུག་བྱོས། དེ་ནས་རང་འགུལ་ཁྱད་ཆོས་ཞིབ་བཤེར་བྱེད།|Press Enter in the terminal to search. Choose a version with the arrow keys and press Enter to install. Setup checks it automatically.|端末で Enter を押して検索します。矢印キーで選び、Enter でインストールすると、自動で再検証します。|Appuyez sur Entrée dans le terminal pour rechercher. Choisissez une version avec les flèches et validez avec Entrée. La vérification reprend automatiquement.|Pulsa Intro en la terminal para buscar. Elige una versión con las flechas y pulsa Intro para instalarla. Se comprobará automáticamente.|Im Terminal mit der Eingabetaste suchen. Mit den Pfeiltasten eine Version wählen und mit der Eingabetaste installieren. Danach wird sie automatisch geprüft.|Нажмите Enter в терминале для поиска. Выберите версию стрелками и нажмите Enter для установки. Затем она будет проверена автоматически.|터미널에서 Enter를 눌러 검색하세요. 방향키로 버전을 선택하고 Enter로 설치하면 자동으로 다시 검사합니다.
重新检查时，配置工具会筛选兼容的鸿蒙正式版。|重新檢查時，設定工具會篩選相容的鴻蒙正式版。|བསྐྱར་ཞིབ་བྱེད་སྐབས་སྒྲིག་ཆས་ཀྱིས་མཐུན་པའི་ HarmonyOS པར་གཞི་བརྟན་པོ་འཚོལ།|Run the check again to search for compatible stable HarmonyOS releases.|再確認すると、互換性のある HarmonyOS 安定版が検索されます。|Relancez la vérification pour rechercher les versions stables de HarmonyOS compatibles.|Repite la comprobación para buscar versiones estables compatibles de HarmonyOS.|Die Prüfung erneut starten, um kompatible stabile HarmonyOS-Versionen zu suchen.|Повторите проверку для поиска совместимых стабильных версий HarmonyOS.|다시 검사하면 호환되는 HarmonyOS 안정 버전을 검색합니다.
此步骤没有提供具体原因。|此步驟未提供具體原因。|རྒྱུ་མཚན་ཞིབ་ཕྲ་བཀོད་མེད།|This step did not report a specific cause.|このステップに詳細な理由はありません。|Cette étape n’a pas précisé la cause.|Este paso no indicó una causa concreta.|Dieser Schritt hat keine konkrete Ursache gemeldet.|Шаг не сообщил точную причину.|이 단계에서 구체적인 원인을 보고하지 않았습니다.
在 DevEco Studio 的终端运行 hdc -v。若找不到命令，请在 SDK Manager 检查 Toolchains。要连接设备，再运行 hdc list targets，并在设备上确认调试授权。|在 DevEco Studio 終端執行 hdc -v。若找不到指令，請在 SDK Manager 檢查 Toolchains。連接裝置時執行 hdc list targets，並在裝置上確認偵錯授權。|DevEco Studio ནང་ hdc -v སྒུལ། མ་རྙེད་ན SDK Manager ནང་ Toolchains ཞིབ་བཤེར་བྱོས། སྒྲིག་ཆས་མཐུད་སྐབས hdc list targets སྒུལ་ནས་ཆོག་མཆན་གནོན།|Run hdc -v in the DevEco Studio terminal. If the command is missing, check Toolchains in SDK Manager. To connect a device, run hdc list targets and approve debugging on the device.|DevEco Studio の端末で hdc -v を実行します。見つからない場合は SDK Manager の Toolchains を確認します。実機では hdc list targets を実行し、デバッグを許可してください。|Exécutez hdc -v dans le terminal de DevEco Studio. Si la commande est introuvable, vérifiez Toolchains dans SDK Manager. Pour connecter un appareil, exécutez hdc list targets et autorisez le débogage sur l’appareil.|Ejecute hdc -v en el terminal de DevEco Studio. Si no está disponible, revise Toolchains en SDK Manager. Para conectar un dispositivo, ejecute hdc list targets y autorice la depuración en él.|Im DevEco-Studio-Terminal hdc -v ausführen. Fehlt der Befehl, Toolchains im SDK Manager prüfen. Zum Verbinden hdc list targets ausführen und Debugging am Gerät erlauben.|В терминале DevEco Studio выполните hdc -v. Если команды нет, проверьте Toolchains в SDK Manager. Для подключения выполните hdc list targets и разрешите отладку на устройстве.|DevEco Studio 터미널에서 hdc -v를 실행하세요. 명령이 없으면 SDK Manager의 Toolchains를 확인하세요. 기기를 연결하려면 hdc list targets를 실행하고 기기에서 디버깅을 허용하세요.
打开 Xcode 完成首次组件安装并查看许可提示，再重试这个 Apple 平台。|開啟 Xcode 安裝首次啟動元件並查看授權提示，再重試此 Apple 平台。|Xcode ཁ་ཕྱེ་ནས་ལྷུ་ལག་སྒྲིག་འཇུག་དང་ཆོག་མཆན་བཤེར།|Open Xcode, finish installing its first-launch components and review the license prompt, then retry the Apple target.|Xcode で初回コンポーネントとライセンスを確認してから再試行します。|Ouvrez Xcode, terminez l’installation initiale et consultez la licence avant de réessayer.|Abra Xcode, termine la instalación inicial y revise la licencia antes de reintentar.|In Xcode Erstinstallation abschließen und Lizenz prüfen, dann das Apple-Ziel erneut versuchen.|В Xcode завершите начальную установку и ознакомьтесь с лицензией, затем повторите попытку.|Xcode에서 최초 구성 요소 설치와 라이선스 확인을 마친 뒤 다시 시도하세요.
查看终端列出的插件，核对支持鸿蒙的版本或联邦实现。更新项目依赖后再配置鸿蒙。|查看終端列出的外掛，核對支援鴻蒙的版本或聯邦實作。更新依賴後再設定鴻蒙。|མཐའ་སྣེའི་ཁ་སྣོན་ཐོ་གཞུང་ལས HarmonyOS འདེགས་སྐྱོར་གྱི་པར་གཞི་བཤེར།|Check the plugins listed in the terminal for a HarmonyOS release or federated implementation. Update the project dependencies and retry HarmonyOS.|端末に表示されたプラグインの HarmonyOS 対応版や連携実装を調べ、依存関係を更新して再試行してください。|Vérifiez la version HarmonyOS ou l’implémentation fédérée des plugins listés dans le terminal. Mettez à jour les dépendances et réessayez.|Revise si los plugins indicados tienen versión para HarmonyOS o implementación federada. Actualice las dependencias y reintente.|Bei den aufgeführten Plugins nach einer HarmonyOS-Version oder föderierten Implementierung suchen. Abhängigkeiten anpassen und erneut versuchen.|Проверьте у перечисленных плагинов версию для HarmonyOS или федеративную реализацию. Обновите зависимости и повторите попытку.|표시된 플러그인의 HarmonyOS 버전이나 연합 구현을 확인하세요. 의존성을 갱신한 뒤 다시 시도하세요.
打开日志，找到此步骤的最后一条工具输出，核对提示中的组件、路径或权限。|開啟日誌，找到此步驟的最後一筆工具輸出，核對提示中的元件、路徑或權限。|ཟིན་ཐོ་ཁ་ཕྱེ་ནས་ལྷུ་ལག་དང་ལམ་བུ། ཆོག་མཆན་ཞིབ་བཤེར་བྱོས།|Open the logs and find the last tool message for this step. Check the component, path or permission it names.|ログでこのステップの最後の出力を探し、該当するコンポーネント、パス、権限を確認してください。|Ouvrez le journal et vérifiez le composant, le chemin ou le droit cité dans le dernier message de cette étape.|Abra el registro y revise el componente, la ruta o el permiso indicado en el último mensaje de este paso.|Im Protokoll die letzte Meldung dieses Schritts suchen und Komponente, Pfad oder Berechtigung prüfen.|Откройте журнал и найдите последнее сообщение шага. Проверьте указанные компонент, путь или права.|로그에서 이 단계의 마지막 출력을 찾아 표시된 구성 요소, 경로 또는 권한을 확인하세요.
本轮已结束。需要复检时，重新打开一键配置并勾选这个平台。|本輪已結束。如需複查，重新開啟一鍵設定並勾選此平台。|ཐེངས་འདི་རྫོགས། ཡང་བཤེར་དགོས་ན་སྒྲིག་འགོད་ཁ་ཕྱེ་ནས་སྟེགས་བུ་འདི་འདེམས།|This session has ended. To check again, reopen setup and select this platform.|セッションは終了しました。再確認するには設定を開き、このプラットフォームを選んでください。|Cette session est terminée. Pour vérifier à nouveau, rouvrez la configuration et choisissez cette plateforme.|La sesión ha terminado. Para comprobar de nuevo, abra la configuración y seleccione esta plataforma.|Diese Sitzung ist beendet. Zur erneuten Prüfung die Einrichtung öffnen und diese Plattform auswählen.|Сеанс завершён. Для повторной проверки откройте настройку и выберите эту платформу.|세션이 끝났습니다. 다시 확인하려면 설정을 열고 이 플랫폼을 선택하세요.
若下方终端正在等待输入，请回到终端按提示继续。|若下方終端正在等待輸入，請回到終端依提示繼續。|མཐའ་སྣེས་ནང་འཇུག་སྒུག་ན། མཐའ་སྣེར་ལོག་ནས་གསལ་བརྡ་ལྟར་མུ་མཐུད།|If the terminal below is waiting for input, return to it and follow its prompt.|下の端末が入力を待っている場合は、端末に戻り表示に従ってください。|Si le terminal attend une saisie, revenez-y et suivez l’invite.|Si el terminal espera una respuesta, vuelva a él y siga las indicaciones.|Wartet das Terminal unten auf eine Eingabe, dorthin zurückkehren und der Aufforderung folgen.|Если терминал ждёт ввода, вернитесь в него и следуйте подсказке.|아래 터미널이 입력을 기다리는 경우 터미널로 돌아가 안내를 따르세요.
"""
        let rows = entries.split(separator: "\n").map { $0.components(separatedBy: "|") }
        return Dictionary(uniqueKeysWithValues: rows.map { ($0[0], $0) })
    }()

    func text(_ key: String) -> String {
        guard let row = Self.strings[key],
              let index = Self.languages.dropFirst().firstIndex(of: language),
              row.indices.contains(index - 1) else { return key }
        return row[index - 1]
    }
}

// 平台和阶段共用同一条单调时间轴，终端交还控制权时扣除等待时长。
private struct SetupProgramTime {
    private var pausedAt: TimeInterval?
    private var excluded: TimeInterval = 0

    private(set) var waiting = false
    private(set) var suspended = false

    var paused: Bool {
        pausedAt != nil
    }

    var now: TimeInterval {
        (pausedAt ?? ProcessInfo.processInfo.systemUptime) - excluded
    }

    mutating func setWaiting(_ waiting: Bool) {
        self.waiting = waiting
        updateClock()
    }

    mutating func setSuspended(_ suspended: Bool) {
        self.suspended = suspended
        updateClock()
    }

    // 终端等待与用户暂停可以重叠，只有两者都结束才恢复计时。
    private mutating func updateClock() {
        let shouldPause = waiting || suspended
        guard shouldPause != paused else {
            return
        }
        let uptime = ProcessInfo.processInfo.systemUptime
        if let pausedAt {
            excluded += uptime - pausedAt
        }
        pausedAt = shouldPause ? uptime : nil
    }
}

private struct SetupClock {
    let start: TimeInterval
    var end: TimeInterval?

    func elapsed(
        at now: TimeInterval,
        compact: Bool = false
    ) -> String {
        let seconds = max(0, Int((end ?? now) - start))
        if compact {
            if seconds < 60 {
                return String(seconds)
            }
            if seconds < 3600 {
                return String(format: "%d:%02d", seconds / 60, seconds % 60)
            }
        }
        return String(format: compact ? "%d:%02d:%02d" : "%02d:%02d:%02d",
                      seconds / 3600,
                      seconds / 60 % 60,
                      seconds % 60)
    }

    static func record(
        _ state: String,
        in clocks: inout [String: SetupClock],
        for id: String,
        at now: TimeInterval
    ) {
        if state == "running", clocks[id]?.end != nil || clocks[id] == nil {
            clocks[id] = SetupClock(start: now)
        } else if ["succeeded", "attention", "failed"].contains(state), clocks[id]?.end == nil {
            clocks[id]?.end = now
        }
    }
}

// 新的阶段明细向下延伸，滚动视口的原点与阶段轨道保持在顶部。
private final class SetupPhaseStack: NSStackView {
    override var isFlipped: Bool { true }
}

// 每个平台独立绘制一段进度线，标题与明细列使用相同的可用宽度。
private final class SetupPlatformRow: NSView {
    static let headerHeight: CGFloat = 64
    static let stageInset: CGFloat = 118
    let name = NSTextField(labelWithString: "")
    let elapsed = NSTextField(labelWithString: "")
    private let track = NSLayoutGuide()
    private let firstHalfColumn = NSLayoutGuide()
    private var occupiedWidth: NSLayoutConstraint?
    private var halfWidth: NSLayoutConstraint?
    let headings = NSStackView()
    let route = SetupRoute()
    let details = NSStackView()
    let separator = NSBox()
    var keys = [String]()
    lazy var height = heightAnchor.constraint(equalToConstant: Self.headerHeight)

    override var isFlipped: Bool {
        true
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        name.font = .boldSystemFont(ofSize: 17)
        name.lineBreakMode = .byTruncatingTail
        name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        elapsed.font = .monospacedDigitSystemFont(ofSize: 11,
                                                 weight: .medium)
        elapsed.textColor = .secondaryLabelColor
        elapsed.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        addLayoutGuide(track)
        addLayoutGuide(firstHalfColumn)
        // 宽窗口先收紧首列左侧的空白，列数很少时再留白到行尾。
        let preferredInset = track.leadingAnchor.constraint(equalTo: leadingAnchor,
                                                            constant: Self.stageInset)
        preferredInset.priority = .defaultHigh
        let preferredEnd = track.trailingAnchor.constraint(equalTo: trailingAnchor)
        preferredEnd.priority = NSLayoutConstraint.Priority(900)
        separator.boxType = .separator
        for stack in [headings, details] {
            stack.orientation = .horizontal
            stack.distribution = .fillEqually
            stack.spacing = 0
        }
        details.alignment = .top
        for view in [name, elapsed, headings, route, details, separator] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            height,
            separator.topAnchor.constraint(equalTo: topAnchor),
            separator.leadingAnchor.constraint(equalTo: leadingAnchor),
            separator.trailingAnchor.constraint(equalTo: trailingAnchor),
            name.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            name.widthAnchor.constraint(equalToConstant: Self.stageInset - 10),
            name.centerYAnchor.constraint(equalTo: headings.centerYAnchor),
            elapsed.leadingAnchor.constraint(equalTo: name.leadingAnchor),
            elapsed.trailingAnchor.constraint(equalTo: name.trailingAnchor),
            elapsed.centerYAnchor.constraint(equalTo: route.centerYAnchor),
            preferredInset,
            preferredEnd,
            track.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor),
            track.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor),
            track.topAnchor.constraint(equalTo: topAnchor),
            track.bottomAnchor.constraint(equalTo: bottomAnchor),
            firstHalfColumn.leadingAnchor.constraint(equalTo: track.leadingAnchor),
            firstHalfColumn.trailingAnchor.constraint(lessThanOrEqualTo: leadingAnchor,
                                                      constant: 202),
            firstHalfColumn.topAnchor.constraint(equalTo: track.topAnchor),
            firstHalfColumn.bottomAnchor.constraint(equalTo: track.bottomAnchor),
            headings.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            headings.heightAnchor.constraint(equalToConstant: 20),
            headings.leadingAnchor.constraint(equalTo: track.leadingAnchor),
            route.leadingAnchor.constraint(equalTo: headings.leadingAnchor),
            route.trailingAnchor.constraint(equalTo: headings.trailingAnchor),
            route.topAnchor.constraint(equalTo: headings.bottomAnchor),
            route.heightAnchor.constraint(equalToConstant: 32),
            details.leadingAnchor.constraint(equalTo: headings.leadingAnchor),
            details.trailingAnchor.constraint(equalTo: headings.trailingAnchor),
            details.topAnchor.constraint(equalTo: route.bottomAnchor),
            details.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6)
        ])
    }

    required init?(coder: NSCoder) {
        return nil
    }

    // 同序号节点共用列宽，短行只占前几列，不补空节点。
    func alignStages(to columnCount: Int) {
        let columns = CGFloat(max(1, columnCount))
        if halfWidth?.multiplier != 0.5 / columns {
            halfWidth?.isActive = false
            halfWidth = firstHalfColumn.widthAnchor.constraint(equalTo: track.widthAnchor,
                                                               multiplier: 0.5 / columns)
            halfWidth?.isActive = true
        }
        let fraction = CGFloat(keys.count) / columns
        if occupiedWidth?.multiplier != fraction {
            occupiedWidth?.isActive = false
            occupiedWidth = headings.widthAnchor.constraint(equalTo: track.widthAnchor,
                                                           multiplier: fraction)
            occupiedWidth?.isActive = true
        }
        route.stationColumns = details.arrangedSubviews
    }

    func attach(
        _ title: NSTextField,
        scroll: NSScrollView,
        at index: Int
    ) {
        if title.superview != nil {
            title.removeFromSuperview()
            scroll.removeFromSuperview()
        }
        headings.insertArrangedSubview(title, at: index)
        details.insertArrangedSubview(scroll, at: index)
        scroll.heightAnchor.constraint(equalTo: details.heightAnchor).isActive = true
    }
}

// 内层只消耗本列的滚动。没有可滚动明细时，把事件交给平台列表。
private final class SetupDetailScrollView: NSScrollView {
    override func tile() {
        super.tile()
        // 常驻滚动条会占用单侧宽度，另一侧留出等量空间，使明细仍对准圆点。
        let frame = contentView.frame
        let offset = bounds.midX - frame.midX
        guard abs(offset) >= 0.5, frame.width > 2 * abs(offset) else {
            return
        }
        contentView.frame = frame.insetBy(dx: abs(offset), dy: 0)
            .offsetBy(dx: offset, dy: 0)
    }

    override func setFrameSize(_ newSize: NSSize) {
        let visible = documentVisibleRect
        let atBottom = visible.minY > 0 && visible.maxY >= (documentView?.bounds.maxY ?? 0) - 1
        super.setFrameSize(newSize)
        // 追加平台会压缩原行的明细视口，正在查看末项时保留该项。
        if atBottom, let document = documentView {
            let bottom = max(0, document.bounds.maxY - contentView.bounds.height)
            contentView.scroll(to: NSPoint(x: 0, y: bottom))
        }
    }

    override func scrollWheel(with event: NSEvent) {
        if let documentView, documentView.bounds.height > contentView.bounds.height + 1 {
            super.scrollWheel(with: event)
        } else {
            nextResponder?.scrollWheel(with: event)
        }
    }
}

private enum SetupProgress {
    static let inputRequired = NSColor(name: nil) { appearance in
        if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
            return .systemYellow
        }
        return NSColor(srgbRed: 0.55,
                       green: 0.38,
                       blue: 0.0,
                       alpha: 1)
    }

    // 浅色背景下加强小号状态文字的对比度，深色跟随系统色。
    static let green = NSColor(name: nil) { appearance in
        if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
            return .systemGreen
        }
        return NSColor(srgbRed: 0.02,
                       green: 0.47,
                       blue: 0.20,
                       alpha: 1)
    }

    static let completed = NSColor(name: nil) { appearance in
        if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
            return .systemBlue
        }
        return NSColor(srgbRed: 0.01,
                       green: 0.37,
                       blue: 0.80,
                       alpha: 1)
    }

    static func color(for state: String) -> NSColor {
        switch state {
        case "running":
            return green
        case "succeeded":
            return completed
        case "failed":
            return .systemRed
        case "attention":
            return .systemOrange
        default:
            return .secondaryLabelColor
        }
    }
}

private enum SetupPulse {
    static func rings(at time: TimeInterval, innerRadius: CGFloat, outerRadius: CGFloat) -> [(radius: CGFloat, alpha: CGFloat, width: CGFloat)] {
        let cycle = time / 1.8
        let phase = CGFloat(cycle - floor(cycle))
        return (0..<3).map { index in
            let progress = (CGFloat(index) + phase) / 3
            let radius = innerRadius + (outerRadius - innerRadius) * progress
            return (radius, 0.62 * (1 - progress), 1.4 - progress)
        }
    }

    static func draw(at center: NSPoint, time: TimeInterval, innerRadius: CGFloat, outerRadius: CGFloat, color: NSColor) {
        for ring in rings(at: time, innerRadius: innerRadius, outerRadius: outerRadius) {
            let bounds = NSRect(x: center.x - ring.radius, y: center.y - ring.radius,
                                width: ring.radius * 2, height: ring.radius * 2)
            let path = NSBezierPath(ovalIn: bounds)
            path.lineWidth = ring.width
            color.withAlphaComponent(ring.alpha).setStroke()
            path.stroke()
        }
    }
}

// 子步骤的运行波纹围绕状态文字首个符号绘制，整行仍由 AppKit 排版及朗读。
private final class SetupPulseStatus: NSTextField {
    var dots = 0 {
        didSet {
            if oldValue != dots {
                needsDisplay = true
            }
        }
    }
    var pulseTime: TimeInterval? {
        didSet { if pulseTime != oldValue { needsDisplay = true } }
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard dots > 0 || pulseTime != nil, let cell, let first = stringValue.first, let font else {
            return
        }
        let rect = cell.drawingRect(forBounds: bounds)
        let attributes: [NSAttributedString.Key: Any] = [.font: font]
        let text = NSAttributedString(string: stringValue,
                                      attributes: attributes)
        let textWidth = text.size().width
        let textStart = max(rect.minX, rect.midX - textWidth / 2)
        // 装饰点单独绘制，不改变状态文字的起点。
        if dots > 0 {
            let dot = "." as NSString
            let size = dot.size(withAttributes: attributes)
            let x = ceil(textStart + textWidth) + 1
            if x + size.width * 5 <= rect.maxX {
                let suffix = String(repeating: ".", count: dots) as NSString
                suffix.draw(at: NSPoint(x: x, y: rect.midY - size.height / 2),
                            withAttributes: [.font: font, .foregroundColor: textColor ?? .labelColor])
            }
        }
        guard let time = pulseTime else {
            return
        }
        let markerWidth = (String(first) as NSString).size(withAttributes: attributes).width
        // 长标题被截断后，波纹按实际可见文字的起点定位。
        let available = rect.width - alignmentRectInsets.left - alignmentRectInsets.right
        var x = textStart + markerWidth / 2
        if textWidth > available, available > 0 {
            let line = CTLineCreateWithAttributedString(text)
            let token = CTLineCreateWithAttributedString(NSAttributedString(string: "…",
                                                                            attributes: attributes))
            if let clipped = CTLineCreateTruncatedLine(line, available, .end, token) {
                x = rect.midX + (markerWidth - CTLineGetTypographicBounds(clipped, nil, nil, nil)) / 2
            }
        }
        SetupPulse.draw(at: NSPoint(x: x,
                                    y: rect.midY),
                        time: time,
                        innerRadius: 3.5,
                        outerRadius: 6.2,
                        color: SetupProgress.green)
    }
}

private final class SetupRoute: NSView {
    var pulseTime: TimeInterval? {
        didSet { if pulseTime != oldValue { needsDisplay = true } }
    }
    var stationColumns: [NSView] = []

    func stationCenterX(at index: Int) -> CGFloat {
        if stationColumns.indices.contains(index) {
            let column = stationColumns[index]
            return convert(column.bounds, from: column).midX
        }
        return bounds.minX + bounds.width * (CGFloat(index) + 0.5) / CGFloat(max(1, stops.count))
    }

    var stationCenterY: CGFloat {
        bounds.midY
    }

    var stops: [(name: String, state: String)] = [] {
        didSet { needsDisplay = true }
    }

    // 每一段表示进入右侧节点。左侧结束后，尚未领取的下一步仍是虚线。
    func connector(to index: Int) -> NSBezierPath {
        let segment = NSBezierPath()
        segment.move(to: NSPoint(x: stationCenterX(at: index - 1) + 8, y: stationCenterY))
        segment.line(to: NSPoint(x: stationCenterX(at: index) - 8, y: stationCenterY))
        segment.lineWidth = 2
        if stops[index].state == "pending" {
            segment.setLineDash([6, 4],
                                count: 2,
                                phase: 0)
        }
        return segment
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard !stops.isEmpty else { return }
        let centerY = stationCenterY
        for (index, stop) in stops.enumerated() {
            let center = NSPoint(x: stationCenterX(at: index), y: centerY)
            let color = SetupProgress.color(for: stop.state)
            if index + 1 < stops.count {
                let entered = stops[index + 1].state != "pending"
                let inactive = NSColor.labelColor.withAlphaComponent(0.32)
                (entered && stop.state == "succeeded" ? color : inactive).setStroke()
                connector(to: index + 1).stroke()
            }
            if stop.state == "running", let pulseTime {
                SetupPulse.draw(at: center, time: pulseTime, innerRadius: 8, outerRadius: 14, color: color)
            }
            let radius: CGFloat = stop.state == "running" ? 7 : 5
            let dot = NSBezierPath(ovalIn: NSRect(x: center.x - radius, y: centerY - radius, width: radius * 2, height: radius * 2))
            color.setStroke()
            color.setFill()
            if stop.state == "pending" {
                dot.lineWidth = 2
                dot.stroke()
            } else {
                dot.fill()
            }
        }
    }
}

// 数量与箭头各留独立空间，展开前后按钮外框保持一致。
private final class SetupPlatformButton: NSButton {
    var count = 0
    // 只有共用此窗口的 RN 面板保留折叠箭头。
    var disclosureExpanded: Bool?

    private var disclosureWidth: CGFloat {
        return disclosureExpanded == nil ? 0 : 27
    }

    override var intrinsicContentSize: NSSize {
        let width = (title as NSString).size(withAttributes: [.font: captionFont]).width
        return NSSize(width: ceil(width) + 55 + disclosureWidth,
                      height: 30)
    }

    private let captionFont = NSFont.systemFont(ofSize: 13,
                                                weight: .medium)

    override func draw(_ dirtyRect: NSRect) {
        let background = NSBezierPath(roundedRect: bounds,
                                      xRadius: 8,
                                      yRadius: 8)
        NSColor.labelColor.withAlphaComponent(isHighlighted ? 0.14 : 0.07).setFill()
        background.fill()
        let badge = NSRect(x: bounds.maxX - 34 - disclosureWidth,
                           y: bounds.midY - 9,
                           width: 22,
                           height: 18)
        NSColor.controlAccentColor.withAlphaComponent(0.15).setFill()
        NSBezierPath(roundedRect: badge,
                     xRadius: 9,
                     yRadius: 9).fill()
        let caption = title as NSString
        let textColor: NSColor = isEnabled ? .labelColor : .secondaryLabelColor
        let style: [NSAttributedString.Key: Any] = [.font: captionFont, .foregroundColor: textColor]
        caption.draw(at: NSPoint(x: 12,
                                 y: bounds.midY - caption.size(withAttributes: style).height / 2),
                     withAttributes: style)
        let number = String(count) as NSString
        let numberStyle: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 11,
                                                    weight: .semibold),
            .foregroundColor: NSColor.labelColor
        ]
        let size = number.size(withAttributes: numberStyle)
        number.draw(at: NSPoint(x: badge.midX - size.width / 2,
                                y: badge.midY - size.height / 2),
                    withAttributes: numberStyle)
        guard let expanded = disclosureExpanded else {
            return
        }
        let symbolName = expanded ? "arrowtriangle.down.fill" : "arrowtriangle.right.fill"
        let configuration = NSImage.SymbolConfiguration(pointSize: 10,
                                                         weight: .semibold)
            .applying(.init(paletteColors: [.labelColor]))
        if let arrow = NSImage(systemSymbolName: symbolName,
                               accessibilityDescription: nil)?.withSymbolConfiguration(configuration) {
            let origin = NSPoint(x: bounds.maxX - 19 - arrow.size.width / 2,
                                 y: bounds.midY - arrow.size.height / 2)
            arrow.draw(in: NSRect(origin: origin,
                                  size: arrow.size),
                       from: .zero,
                       operation: .sourceOver,
                       fraction: 0.8,
                       respectFlipped: true,
                       hints: nil)
        }
    }
}

private enum SetupOutcome: String {
    case complete = "全部完成"
    case partial = "部分完成"
    case incomplete = "未完成"
    case cancelled = "已取消"

    var color: NSColor {
        switch self {
        case .complete:
            return SetupProgress.green
        case .partial:
            return .systemOrange
        case .incomplete:
            return .systemRed
        case .cancelled:
            return .secondaryLabelColor
        }
    }

    // 退出码为零也可能有平台待处理。公共 SDK 仅在空选时算作独立目标。
    static func resolve(
        targets: [String],
        states: [String: String],
        code: Int,
        cancelled: Bool
    ) -> Self {
        if cancelled || code == 130 {
            return .cancelled
        }
        let goals = targets.isEmpty ? ["common"] : targets
        let successes = goals.filter { states[$0] == "succeeded" }.count
        if successes == 0 {
            return .incomplete
        }
        if successes == goals.count && code == 0 {
            return .complete
        }
        return .partial
    }
}

// 沿用原生按钮的键盘和辅助功能，结束后在圆内保留用时与结果。
private final class SetupPowerButton: NSButton {
    var outcome: SetupOutcome? {
        didSet { needsDisplay = true }
    }
    var elapsedText = "" {
        didSet {
            if elapsedText != oldValue {
                setAccessibilityValue(elapsedText.isEmpty ? nil : elapsedText)
                needsDisplay = true
            }
        }
    }
    var suspended = false {
        didSet { needsDisplay = true }
    }
    var running = false {
        didSet {
            needsDisplay = true
        }
    }

    // 只旋转独立的外圈图层，保留按钮的圆形命中区域和固定布局。
    private let comet = CALayer()

    var cometIsRotating: Bool {
        return comet.animation(forKey: "orbit") != nil
    }

    func setCometRunning(_ active: Bool) {
        guard active != cometIsRotating else {
            return
        }
        guard active, let layer else {
            comet.removeAnimation(forKey: "orbit")
            comet.removeFromSuperlayer()
            return
        }
        if comet.sublayers == nil {
            prepareComet()
        }
        layer.addSublayer(comet)
        let orbit = CABasicAnimation(keyPath: "transform.rotation.z")
        orbit.fromValue = 0
        // NSButton 的图层坐标向下，正角度沿屏幕顺时针旋转。
        orbit.toValue = 2 * Double.pi
        orbit.duration = 1.65
        orbit.timingFunction = CAMediaTimingFunction(name: .linear)
        orbit.repeatCount = .infinity
        comet.add(orbit,
                  forKey: "orbit")
    }

    private func prepareComet() {
        let center = CGPoint(x: bounds.midX,
                             y: bounds.midY)
        let radius = face.width / 2 + 3
        comet.frame = bounds
        // 沿圆弧逐渐收窄尾迹，头部沿切线向前，避免均匀圆环看不出方向。
        let path = CGMutablePath()
        for side: CGFloat in [1, -1] {
            for index in 0...96 {
                let t = side > 0 ? CGFloat(index) / 96 : 1 - CGFloat(index) / 96
                let angle = (t - 1) * .pi * 0.76
                let r = radius + side * (0.25 + 1.45 * t)
                let point = CGPoint(x: center.x + r * sin(angle),
                                    y: center.y - r * cos(angle))
                if path.isEmpty {
                    path.move(to: point)
                } else {
                    path.addLine(to: point)
                }
            }
        }
        path.closeSubpath()
        let mask = CAShapeLayer()
        mask.frame = comet.bounds
        mask.path = path
        let tail = CAGradientLayer()
        tail.frame = comet.bounds
        tail.startPoint = CGPoint(x: 0.17,
                                  y: 0.85)
        tail.endPoint = CGPoint(x: 0.5,
                                y: 0.02)
        let blue = NSColor.systemBlue
        tail.colors = [blue.withAlphaComponent(0).cgColor, blue.cgColor, NSColor.systemCyan.cgColor]
        tail.locations = [0, 0.78, 1]
        tail.mask = mask
        comet.addSublayer(tail)

        let head = CALayer()
        head.frame = CGRect(x: center.x - 2.5,
                            y: center.y - radius - 2.5,
                            width: 5,
                            height: 5)
        head.cornerRadius = 2.5
        head.backgroundColor = NSColor.white.cgColor
        head.borderColor = NSColor.systemCyan.cgColor
        head.borderWidth = 0.9
        head.shadowColor = blue.cgColor
        head.shadowOpacity = 1
        head.shadowRadius = 2
        head.shadowOffset = .zero
        comet.addSublayer(head)
    }

    private var face: NSRect {
        let diameter = min(bounds.width, bounds.height) - 12
        return NSRect(x: bounds.midX - diameter / 2,
                      y: bounds.midY - diameter / 2,
                      width: diameter,
                      height: diameter)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        return NSBezierPath(ovalIn: face).contains(local) ? super.hitTest(point) : nil
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    private func drawLine(
        _ text: NSString,
        in rect: NSRect,
        offset: CGFloat,
        size: CGFloat,
        color: NSColor
    ) {
        let font = NSFont.monospacedDigitSystemFont(ofSize: size,
                                                   weight: .semibold)
        let width = text.size(withAttributes: [.font: font]).width
        let scale = min(1, rect.width * (outcome == nil ? 0.76 : 0.70) / max(1, width))
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: floor(font.pointSize * scale),
                                                   weight: .semibold),
            .foregroundColor: color
        ]
        let extent = text.size(withAttributes: attributes)
        text.draw(at: NSPoint(x: rect.midX - extent.width / 2,
                              y: rect.midY + (isFlipped ? offset : -offset) - extent.height / 2),
                  withAttributes: attributes)
    }

    override func draw(_ dirtyRect: NSRect) {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let pressed = isHighlighted && isEnabled
        let rect = pressed ? face.insetBy(dx: 2, dy: 2) : face
        let diameter = rect.width
        let rim = NSBezierPath(ovalIn: rect)
        let top = NSColor(white: dark ? 0.34 : 0.99, alpha: 1)
        let bottom = NSColor(white: dark ? 0.16 : 0.85, alpha: 1)
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowBlurRadius = pressed ? 2 : 4
        shadow.shadowOffset = NSSize(width: 0, height: -1)
        shadow.shadowColor = NSColor.black.withAlphaComponent(dark ? 0.46 : 0.23)
        shadow.set()
        bottom.setFill()
        rim.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSGradient(starting: top, ending: bottom)?.draw(in: rim, angle: pressed ? 90 : -90)
        let border = diameter * 0.072
        let inset = NSBezierPath(ovalIn: rect.insetBy(dx: border, dy: border))
        NSColor.white.withAlphaComponent(dark ? 0.10 : 0.48).setStroke()
        inset.lineWidth = 1
        inset.stroke()

        if let outcome {
            drawLine(elapsedText as NSString,
                     in: rect,
                     offset: -11,
                     size: 30,
                     color: .controlAccentColor)
            drawLine(title as NSString,
                     in: rect,
                     offset: 16,
                     size: 14,
                     color: outcome.color)
            return
        }
        if running && !suspended {
            drawLine(elapsedText as NSString,
                     in: rect,
                     offset: 0,
                     size: 36,
                     color: .controlAccentColor)
            return
        }
        if running {
            let icon = NSImage(systemSymbolName: "play.fill",
                               accessibilityDescription: title)
            let image = icon?.withSymbolConfiguration(.init(paletteColors: [.controlAccentColor]))
            let inset = diameter * 0.30
            image?.draw(in: rect.insetBy(dx: inset,
                                         dy: inset))
            return
        }

        let ink = NSColor.labelColor
        ink.withAlphaComponent(isEnabled ? 0.86 : 0.34).setStroke()
        let symbol = NSBezierPath()
        let center = NSPoint(x: rect.midX, y: rect.midY)
        let radius = diameter * 0.16
        let up: CGFloat = isFlipped ? -1 : 1
        symbol.lineWidth = diameter * 0.041
        symbol.appendArc(withCenter: center,
                         radius: radius,
                         startAngle: up * 132,
                         endAngle: up * 408,
                         clockwise: isFlipped)
        symbol.move(to: NSPoint(x: center.x, y: center.y - up * radius * 0.04))
        symbol.line(to: NSPoint(x: center.x, y: center.y + up * radius * 1.18))
        symbol.stroke()
    }
}

// 自绘底色避免系统强调色覆盖“后台”和“结束”的区别，仍由 NSButton 处理键盘与读屏。
private final class SetupCloseButton: NSButton {
    var fill: NSColor = .controlAccentColor

    override func draw(_ dirtyRect: NSRect) {
        let background = NSBezierPath(roundedRect: bounds,
                                      xRadius: 9,
                                      yRadius: 9)
        let color = isHighlighted ? fill.shadow(withLevel: 0.18) ?? fill : fill
        color.setFill()
        background.fill()
        let text = attributedTitle
        let size = text.size()
        text.draw(at: NSPoint(x: bounds.midX - size.width / 2,
                              y: bounds.midY - size.height / 2))
    }
}

private final class SetupTerminalView: WKWebView {

    var appearanceChanged: (() -> Void)?
    var selectionPasteboard: NSPasteboard = .general

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        appearanceChanged?()
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.type == .keyDown,
              event.modifierFlags.intersection([.command, .option, .control, .shift]) == .command,
              let responder = window?.firstResponder as? NSView,
              responder === self || responder.isDescendant(of: self) else {
            return super.performKeyEquivalent(with: event)
        }
        // xterm 的选区属于终端缓冲区，WebKit 的 DOM 选区不包含这些文字。
        let key = event.charactersIgnoringModifiers?.lowercased()
        if key == "a" {
            evaluateJavaScript("term.selectAll()")
            return true
        }
        if key == "c" {
            evaluateJavaScript("term.getSelection()") { [weak self] result, _ in
                guard let pasteboard = self?.selectionPasteboard,
                      let text = result as? String,
                      !text.isEmpty else {
                    return
                }
                pasteboard.clearContents()
                pasteboard.setString(text,
                                     forType: .string)
            }
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

final class SetupProjectWindow: NSObject, NSApplicationDelegate, NSWindowDelegate, WKScriptMessageHandler, WKNavigationDelegate, NSSplitViewDelegate {
    private let project: String
    private var projectName: String { URL(fileURLWithPath: project).lastPathComponent }
    private let tools: URL
    private let session: URL
    private let toolVersion: SetupVersion
    private let preferences: SetupPreferences
    private let kind: SetupProjectKind
    private var platforms: [(String, String)] {
        return kind.platforms
    }
    private let picker = NSStackView()
    private let toggle = SetupPlatformButton()
    private let start = SetupPowerButton()
    private let projectButton = NSButton()
    private lazy var projectHeight = projectButton.heightAnchor.constraint(equalToConstant: 30)
    private var showsProjectPath = false
    private var closeSheet: NSPanel?
    private let themes = NSPopUpButton()
    private let languages = NSPopUpButton()
    private let logs = NSButton()
    private let terminalToggle = NSButton()
    private let inputPrompt = NSButton()
    private lazy var inputPromptHeight = inputPrompt.heightAnchor.constraint(equalToConstant: 0)
    private let terminalPane = NSView()
    private var manualStageHeight: CGFloat?
    private var targetButtons: [String: NSButton] = [:]
    private var availableTargets: Set<String> = []
    private var existingTargets: Set<String> = []
    private var targetOrder: [String] = []
    private var platformRows: [String: SetupPlatformRow] = [:]
    private let routeList = SetupPhaseStack()
    private var milestoneScroll: NSScrollView!
    private var activeTarget: String?
    private var programTime = SetupProgramTime()
    private var harmonyReceipt: SetupEvent?
    private var phaseClocks: [String: SetupClock] = [:]
    private var targetClocks: [String: SetupClock] = [:]
    private var stageOrder: [String] = []

    private var targetStates: [String: String] = [:]
    private var displayedEvents: [String: SetupEvent] = [:]
    private var shownVersions: [String: String] = [:]
    private var terminalReady = false
    private var terminalSize = (cols: 100, rows: 30)
    private var sessionClock: SetupClock?
    private var finalCode = 0
    private var finalError: String?
    private var localeObserver: NSObjectProtocol?
    private var glassBackdrop: SetupGlassBackdrop!
    private var window: NSWindow!
    private var web: WKWebView!
    private var split: SetupHorizontalSplit!
    private var summary: NSTextField!
    private var heading: NSTextField!
    private let detailRowHeight: CGFloat = 22
    private let detailSpacing: CGFloat = 4
    private var columns: [String: NSStackView] = [:]
    private var phaseTitles: [String: NSTextField] = [:]
    private var attentionButtons: [String: NSButton] = [:]
    private struct Guidance {
        let subject: String
        let detail: String
        let advice: String
        let followUp: String?
    }
    private var guidancePopover: NSPopover?
    private var guidanceID: String?
    private var summaryEventID: String?
    private var statusRows: [String: NSStackView] = [:]
    private var statusLabels: [String: NSTextField] = [:]
    private var states: [String: String] = [:]
    private var master: Int32 = -1
    private var child: pid_t = 0
    private var reader: DispatchSourceRead?
    private var rawLog: FileHandle!
    private var eventsTimer: Timer?
    private var motionObserver: NSObjectProtocol?
    private var stoppedProcessGroup = false
    private var cancellationRequested = false
    private var reduceMotionEnabled: () -> Bool = { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    private var animationTimer: Timer?
    private var dotCount = 0
    private var eventsOffset: UInt64 = 0
    private var eventsBuffer = Data()
    private var finished = false
    private var requestedClose = false
    private var phases: [(String, String)] = []
    private var rowColumns: [String: String] = [:]
    private var backgroundItem: NSStatusItem?
    private var claimedTargets: [String] = []
    private var lastRequest = 0
    private var pendingRequest: Int?
    private var queueClosed = false

    init(
        project: String,
        tools: URL,
        kind: SetupProjectKind = .flutter,
        defaults: UserDefaults = UserDefaults(suiteName: "com.jobs.finderextensions.managementpanel.preferences")!
    ) throws {
        self.kind = kind
        preferences = SetupPreferences(defaults: defaults,
                                       themeStorageKey: kind == .reactNative ? "rnProjectSetupTheme" : SetupPreferences.themeKey)
        self.project = project
        self.tools = tools
        let prefix = "Jobs\(kind.rawValue)Setup"
        let versionData = try Data(contentsOf: tools.appendingPathComponent("SetupVersion.json"))
        toolVersion = try JSONDecoder().decode(SetupVersion.self, from: versionData)
        guard toolVersion.version.range(of: #"^[0-9]+\.[0-9]+\.[0-9]+$"#, options: .regularExpression) != nil,
              toolVersion.build.range(of: #"^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$"#, options: .regularExpression) != nil else {
            throw NSError(domain: prefix, code: 3, userInfo: [NSLocalizedDescriptionKey: "随包SetupVersion.json版本格式无效，请重新取得完整工具包。"])
        }
        var template = Array(FileManager.default.temporaryDirectory.appendingPathComponent(prefix + "-XXXXXX").path.utf8CString)
        guard let path = mkdtemp(&template) else {
            throw NSError(domain: prefix, code: 1, userInfo: [NSLocalizedDescriptionKey: "无法创建私有会话目录。"])
        }
        session = URL(fileURLWithPath: String(cString: path), isDirectory: true)
        super.init()
        let log = session.appendingPathComponent("terminal.raw.log")
        guard FileManager.default.createFile(atPath: log.path, contents: nil, attributes: [.posixPermissions: 0o600]) else {
            throw NSError(domain: prefix, code: 2, userInfo: [NSLocalizedDescriptionKey: "无法创建终端日志。"])
        }
        rawLog = try FileHandle(forWritingTo: log)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildWindow()
        NSApp.applicationIconImage = NSWorkspace.shared.icon(forFile: project)
        NSApp.activate(ignoringOtherApps: true)
        eventsTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            self?.readEvents()
            self?.refreshClocks()
        }
        motionObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.refreshRunningAnimation()
            self?.refreshGlassAppearance()
        }
        localeObserver = NotificationCenter.default.addObserver(forName: NSLocale.currentLocaleDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.applyPreferences()
        }
    }

    private var hasStarted: Bool {
        return sessionClock != nil
    }

    private var selectedTargets: [String] {
        platforms.compactMap { id, _ in
            targetButtons[id]?.state == .on && availableTargets.contains(id) ? id : nil
        }
    }

    private func hasPlatformDirectory(
        _ id: String,
        roots: [String: String]
    ) -> Bool {
        var base = URL(fileURLWithPath: project)
        if ["macos", "windows", "ohos"].contains(id), let path = roots[id] {
            guard path == "Platforms/" + id else {
                return false
            }
            for part in ["Platforms", id] {
                base.appendPathComponent(part)
                guard let info = try? base.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
                      info.isDirectory == true, info.isSymbolicLink != true else {
                    return false
                }
            }
        }
        let names = kind == .reactNative && id == "ohos" ? ["ohos", "harmony"] : [id]
        return names.contains { name in
            let path = base.appendingPathComponent(name)
            let info = try? path.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
            return info?.isDirectory == true && info?.isSymbolicLink != true
        }
    }

    private func stateSymbol(_ state: String) -> String {
        let symbols = ["pending": "○", "running": "◉", "succeeded": "✓", "failed": "✕", "attention": "!"]
        return symbols[state] ?? "○"
    }

    private func statusName(_ state: String) -> String {
        let names = ["pending": "等待", "running": "进行中", "succeeded": "成功", "failed": "失败", "attention": "需用户处理"]
        return preferences.text(names[state] ?? "等待")
    }

    private func platformPicker() -> NSView {
        picker.orientation = .vertical
        picker.alignment = .leading
        picker.spacing = 3
        picker.setClippingResistancePriority(.defaultLow, for: .horizontal)
        let package = kind.reactNativeManifest(in: project)
        let roots = package["jobsRNPlatforms"] as? [String: String] ?? [:]
        let uninitialized = kind.uninitializedPlatforms(package: package)
        let defaults = kind.defaultTargets
        for (id, name) in platforms {
            let exists = hasPlatformDirectory(id, roots: roots)
                || (kind == .reactNative && id == "web")
            if exists {
                existingTargets.insert(id)
                availableTargets.insert(id)
            } else if uninitialized.contains(id) {
                let location = URL(fileURLWithPath: project).appendingPathComponent(id).path
                var info = stat()
                if lstat(location, &info) != 0 && errno == ENOENT {
                    availableTargets.insert(id)
                }
            }
            let box = NSButton(checkboxWithTitle: name, target: self, action: #selector(selectionChanged))
            box.cell?.lineBreakMode = .byTruncatingTail
            box.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            box.isEnabled = availableTargets.contains(id)
            box.state = box.isEnabled && defaults.contains(id) ? .on : .off
            targetButtons[id] = box
            picker.addArrangedSubview(box)
            box.widthAnchor.constraint(lessThanOrEqualTo: picker.widthAnchor).isActive = true
        }
        toggle.target = self
        toggle.action = kind == .flutter ? #selector(togglePlatformSelection) : #selector(toggleRNPicker)
        start.target = self
        start.action = #selector(startSelection)
        toggle.isBordered = false
        start.isBordered = false
        start.wantsLayer = true
        start.setButtonType(.momentaryChange)
        let choices = NSStackView(views: [toggle, picker])
        choices.orientation = .vertical
        choices.alignment = .leading
        choices.spacing = 6
        choices.setClippingResistancePriority(.defaultLow, for: .horizontal)
        let controls = NSView()
        for view in [choices, projectButton, start] {
            view.translatesAutoresizingMaskIntoConstraints = false
            controls.addSubview(view)
        }
        // 按平台数量保留整行，避免勾选变化挪动项目名、圆键和终端。
        NSLayoutConstraint.activate([
            controls.heightAnchor.constraint(equalToConstant: 33 + CGFloat(platforms.count) * 19),
            choices.leadingAnchor.constraint(equalTo: controls.leadingAnchor),
            choices.topAnchor.constraint(equalTo: controls.topAnchor),
            choices.widthAnchor.constraint(lessThanOrEqualTo: controls.widthAnchor,
                                           multiplier: 0.35),
            toggle.widthAnchor.constraint(lessThanOrEqualTo: choices.widthAnchor),
            picker.widthAnchor.constraint(lessThanOrEqualTo: choices.widthAnchor),
            projectButton.centerXAnchor.constraint(equalTo: controls.centerXAnchor),
            projectButton.centerYAnchor.constraint(equalTo: controls.centerYAnchor),
            projectButton.leadingAnchor.constraint(greaterThanOrEqualTo: choices.trailingAnchor,
                                                   constant: 12),
            projectButton.trailingAnchor.constraint(lessThanOrEqualTo: start.leadingAnchor,
                                                    constant: -12),
            projectHeight,
            start.centerXAnchor.constraint(equalTo: controls.trailingAnchor,
                                           constant: -150),
            start.centerYAnchor.constraint(equalTo: controls.centerYAnchor),
            start.heightAnchor.constraint(equalToConstant: 128),
            start.widthAnchor.constraint(equalTo: start.heightAnchor)
        ])
        return controls
    }

    @objc private func toggleProjectPath() {
        showsProjectPath.toggle()
        refreshProjectButton()
    }

    private func refreshProjectButton() {
        let action = preferences.text(showsProjectPath ? "显示项目名" : "显示绝对路径")
        projectHeight.constant = showsProjectPath ? 96 : 30
        projectButton.cell?.wraps = showsProjectPath
        projectButton.cell?.lineBreakMode = showsProjectPath ? .byCharWrapping : .byTruncatingMiddle
        projectButton.title = showsProjectPath ? project : projectName
        projectButton.toolTip = action + "\n" + project
        projectButton.setAccessibilityHelp(action)
    }

    @objc private func toggleRNPicker() {
        picker.isHidden.toggle()
        refreshControls()
    }

    private var nextSelectionState: NSControl.StateValue? {
        let editable = targetButtons.values.filter(\.isEnabled)
        guard !editable.isEmpty else {
            return nil
        }
        return editable.allSatisfy { $0.state == .on } ? .off : .on
    }

    @objc private func togglePlatformSelection() {
        guard let state = nextSelectionState else {
            return
        }
        // 一次提交整组选择，避免中间状态触发预览或改写队列。
        for box in targetButtons.values where box.isEnabled {
            box.state = state
        }
        selectionChanged()
    }

    @objc private func selectionChanged() {
        if hasStarted {
            let selected = selectedTargets
            targetOrder.removeAll { !selected.contains($0) && !claimedTargets.contains($0) }
            for target in selected where !targetOrder.contains(target) {
                targetOrder.append(target)
            }
        }
        if !hasStarted && !selectedTargets.isEmpty && (milestoneScroll.isHidden || platformRows["common"] != nil) {
            expandForProgress()
        }
        showStages(for: plannedTargets,
                   revealAddition: true)
        refreshControls()
        refreshSummary()
        if child > 0 {
            focusTerminal()
        }
    }

    // 进度线和实际分派共用同一份顺序。鸿蒙的适配 SDK 与公共 Flutter SDK 相互独立。
    private var plannedTargets: [String] {
        var plan = claimedTargets
        plan += (hasStarted ? targetOrder : selectedTargets).filter { !claimedTargets.contains($0) }
        if plan.isEmpty {
            return ["common"]
        }
        if !plan.contains("common"),
           let first = plan.firstIndex(where: { kind == .reactNative || $0 != "ohos" }) {
            plan.insert("common", at: first)
        }
        return plan
    }

    // 只在脚本请求下一项时交付平台。主线程串行处理勾选和领取，避免已取消的目标被旧快照启动。
    private func answerNextRequest() {
        guard let number = pendingRequest, !programTime.suspended,
              !finished, !requestedClose, !cancellationRequested, !queueClosed else {
            return
        }
        let target = plannedTargets.first { !claimedTargets.contains($0) } ?? "done"
        let response = session.appendingPathComponent("next-\(number)")
        do {
            try (target + "\n").write(to: response,
                                      atomically: true,
                                      encoding: .utf8)
        } catch {
            summary.stringValue = error.localizedDescription
            cancelTask()
            return
        }
        pendingRequest = nil
        lastRequest = number
        if target == "done" {
            queueClosed = true
        } else {
            claimedTargets.append(target)
        }
        refreshControls()
    }

    private func refreshControls() {
        for (id, name) in platforms {
            let missing = existingTargets.contains(id) ? "" : " · " + preferences.text(availableTargets.contains(id) ? "待初始化" : "缺少平台目录")
            targetButtons[id]?.title = name + missing
            targetButtons[id]?.toolTip = name + missing
            targetButtons[id]?.isEnabled = availableTargets.contains(id) && !claimedTargets.contains(id) &&
                !finished && !queueClosed && !cancellationRequested
        }
        toggle.title = preferences.text("选择需要配置的平台（多选）")
        toggle.count = selectedTargets.count
        toggle.setAccessibilityLabel("\(toggle.title) (\(toggle.count))")
        if kind == .flutter {
            let next = nextSelectionState
            toggle.isEnabled = next != nil
            toggle.toolTip = next.map { preferences.text($0 == .on ? "全选可选平台" : "取消所有可选平台的勾选") }
            toggle.setAccessibilityHelp(toggle.toolTip)
        } else {
            toggle.disclosureExpanded = !picker.isHidden
            toggle.setAccessibilityExpanded(!picker.isHidden)
        }
        toggle.needsDisplay = true
        start.suspended = programTime.suspended
        start.running = hasStarted && !finished
        start.isEnabled = !finished && !cancellationRequested &&
            (hasStarted ? child > 0 : terminalReady)
        let action = start.suspended ? "继续执行" : "暂停任务"
        start.title = preferences.text(start.outcome?.rawValue ?? (start.running ? action : "开始配置"))
        start.toolTip = start.title
        start.setAccessibilityLabel(start.title)
        refreshInputPrompt()
        refreshClocks()
    }

    private func refreshClocks() {
        let now = programTime.now
        if !start.suspended, let sessionClock {
            start.elapsedText = sessionClock.elapsed(at: now,
                                                     compact: true)
        } else {
            start.elapsedText = ""
        }
        let prefix = preferences.text("耗时：")
        for (id, row) in platformRows {
            let caption = prefix + (targetClocks[id]?.elapsed(at: now) ?? "—")
            if row.elapsed.stringValue != caption {
                row.elapsed.stringValue = caption
                row.elapsed.toolTip = caption
            }
            let color: NSColor = targetStates[id] == "succeeded" ? SetupProgress.green : .labelColor
            if row.name.textColor != color {
                row.name.textColor = color
            }
        }
        for (id, name) in platforms where targetOrder.contains(id) {
            let state = targetStates[id] ?? "pending"
            let time = targetClocks[id]?.elapsed(at: now) ?? "—"
            let title = [name, activityName(state), time].joined(separator: " · ")
            if targetButtons[id]?.title != title {
                targetButtons[id]?.title = title
                targetButtons[id]?.toolTip = title
            }
        }
        for id in stageOrder where states[id] == "running" { renderStatus(id) }
    }

    private func expandForProgress() {
        let size = window.contentView?.bounds.size ?? .zero
        guard size.height < 650, manualStageHeight == nil, let screen = window.screen else {
            return
        }
        let area = screen.visibleFrame
        let height = min(760, area.height - 64)
        guard height > size.height else {
            return
        }
        let top = window.frame.maxY
        window.setContentSize(NSSize(width: size.width, height: height))
        window.setFrameTopLeftPoint(NSPoint(x: window.frame.minX,
                                            y: max(top, area.minY + window.frame.height)))
    }

    @objc private func startSelection() {
        if hasStarted {
            setTaskSuspended(!programTime.suspended)
            return
        }
        guard terminalReady, !finished else { return }
        targetOrder = selectedTargets
        sessionClock = SetupClock(start: programTime.now)
        window.minSize = NSSize(width: 800, height: 560)
        expandForProgress()
        showStages(for: plannedTargets)
        if kind == .reactNative {
            picker.isHidden = false
        }
        do {
            try startPTY(cols: terminalSize.cols, rows: terminalSize.rows)
            focusTerminal()
        } catch { finish(code: 1, error: error.localizedDescription) }
        refreshControls()
        refreshRunningAnimation()
        refreshSummary()
        fitMilestonesToContent()
    }

    @objc private func preferenceChanged(_ sender: NSPopUpButton) {
        let value = sender.selectedItem?.representedObject as? String ?? "system"
        preferences.defaults.set(value, forKey: sender === languages ? "language" : preferences.themeStorageKey)
        applyPreferences()
    }

    private func fillMenu(_ menu: NSPopUpButton, _ choices: [(String, String)], _ value: String) {
        menu.removeAllItems()
        for (id, title) in choices {
            menu.addItem(withTitle: title)
            menu.lastItem?.representedObject = id
        }
        menu.selectItem(at: choices.firstIndex(where: { $0.0 == value }) ?? 0)
    }

    private func applyPreferences() {
        let text = preferences.text
        let theme = preferences.theme
        window.appearance = theme == "dark" ? NSAppearance(named: .darkAqua) : theme == "light" ? NSAppearance(named: .aqua) : nil
        refreshGlassAppearance()
        heading.stringValue = kind.rawValue + " " + text("项目配置")
        window.title = heading.stringValue
        updateBackgroundLabel()
        logs.toolTip = "v\(toolVersion.version) · \(text("构建")) \(toolVersion.build)"
        fillMenu(themes, [("system", "◐ " + text("跟随系统")), ("light", "☀ " + text("白天")), ("dark", "☾ " + text("黑夜")), ("liquidGlass", text("液态玻璃"))], theme)
        let languageChoices = zip(SetupPreferences.languages, SetupPreferences.languageNames).map { ($0.0, $0.0 == "system" ? "🌐 " + text("跟随系统") : $0.1) }
        fillMenu(languages, languageChoices, preferences.defaults.string(forKey: "language") ?? "system")
        for (menu, key) in [(themes, "主题"), (languages, "语言")] {
            menu.toolTip = text(key)
            menu.setAccessibilityLabel(text(key))
            menu.target = self
            menu.action = #selector(preferenceChanged(_:))
        }
        // Re-label existing nodes in place; replaying events would change the current phase.
        refreshStageTitles()
        refreshRoutes()
        for id in stageOrder { renderStatus(id) }
        refreshSummary()
        refreshProjectButton()
        logs.title = text("打开日志")
        refreshTerminalToggle()
        refreshControls()
        applyTerminalAppearance()
    }

    private func refreshGlassAppearance(
        reduceTransparency: Bool = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
    ) {
        let glass = preferences.theme == "liquidGlass" && !reduceTransparency
        glassBackdrop.isHidden = !glass
        window.isOpaque = !glass
        window.backgroundColor = glass ? .clear : .windowBackgroundColor
        milestoneScroll.drawsBackground = !glass
        milestoneScroll.contentView.drawsBackground = !glass
    }

    private func applyTerminalAppearance() {
        guard terminalReady else { return }
        let dark = window.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        web.evaluateJavaScript("window.useDarkTerminal(\(dark))")
    }

    private func finishMessage() -> String {
        if let detail = finalError { return detail }
        if finalCode == 0,
           targetStates["ohos"] == "attention",
           harmonyReceipt?.title == "鸿蒙 SDK 已就绪" {
            return preferences.text("鸿蒙 SDK 已就绪") + " · " + preferences.text("工程待适配，已跳过鸿蒙构建")
        }
        if kind == .flutter, finalCode == 65, targetStates["ohos"] == "attention" {
            if harmonyReceipt?.title == "暂无兼容正式版" {
                return "HarmonyOS · " + preferences.text("暂无兼容正式版")
            }
            return "HarmonyOS · " + preferences.text("SDK 版本不兼容")
        }
        return "\(preferences.text("配置已结束")) · \(preferences.text("退出码")) \(finalCode)"
    }

    private func stages(
        for target: String,
        in plan: [String]
    ) -> [(String, String)] {
        if kind == .reactNative {
            switch target {
            case "common":
                return [("common/node", "Node.js"), ("common/manager", "包管理器"), ("common/packages", "JS 依赖")]
            case "android":
                return [("android/java", "Java SDK"), ("android/platforms", "Android SDK"), ("android/gradle", "Gradle")]
            case "ios", "macos":
                let sdk = target == "ios" ? "Xcode · iOS SDK" : "Xcode · macOS SDK"
                return [(target + "/xcode", sdk), (target + "/pods", "CocoaPods")]
            case "web":
                return [("web/web", "React Native Web"), ("web/dom", "React DOM")]
            case "ohos":
                return [("ohos/rnoh", "RNOH"), ("ohos/platforms", "DevEco / CLT"), ("ohos/ohpm", "OHPM / Hvigor")]
            case "windows":
                return [("windows/rnw", "React Native Windows"), ("windows/toolchain", "Visual Studio · C++")]
            default:
                return []
            }
        }
        let steps: [(String, String)]
        switch target {
        case "common":
            steps = [("flutter", "Flutter SDK")]
        case "ios", "macos":
            let name = target == "ios" ? "iOS" : "macOS"
            let both = plan.contains("ios") && plan.contains("macos")
            var apple = [("platforms", "Xcode · \(name) SDK"),
                         ("pub.flutter", both ? "\(name) Pub" : "Flutter Pub")]
            let path = URL(fileURLWithPath: project).appendingPathComponent(target)
                .appendingPathComponent("Podfile")
            if FileManager.default.fileExists(atPath: path.path) {
                apple.append(("pub.pods", both ? "\(name) Pods" : "CocoaPods"))
            }
            let packages = plan.count > 2 ? "SwiftPM" : "Swift Package Manager"
            apple.append(("pub.spm", both ? "\(name) SwiftPM" : packages))
            steps = apple
        case "android":
            steps = [("java", "Java SDK"), ("platforms", "Android SDK"),
                     ("gradle", "Gradle 分发"), ("pub", "依赖与插件")]
        case "ohos":
            steps = [("flutter", "HarmonyOS SDK"), ("platforms", "DevEco / CLT"), ("pub", "OHPM / Hvigor")]
        case "windows":
            steps = [("platforms", "Windows · CMake"), ("pub", "Flutter Pub"), ("toolchain", "Visual Studio · C++")]
        case "web":
            steps = [("platforms", "Web SDK"), ("pub", "Web · Pub / JS")]
        default:
            return []
        }
        return steps.map { (target + "/" + $0.0, $0.1) }
    }

    private var gridColumnCount: Int {
        return platformRows.values.map { $0.keys.count }.max() ?? 1
    }

    private func refreshStageTitles() {
        let width = (milestoneScroll.contentSize.width - SetupPlatformRow.stageInset) / CGFloat(gridColumnCount)
        let font = NSFont.boldSystemFont(ofSize: width < 136 ? 12 : 13)
        for (id, name) in phases {
            guard let title = phaseTitles[id] else {
                continue
            }
            let fullName = preferences.text(name)
            let compact = name == "Swift Package Manager" && width < 168
            title.font = font
            title.stringValue = compact ? "SwiftPM" : fullName
            title.toolTip = fullName
        }
        platformRows["common"]?.name.stringValue = preferences.text("公共")
    }

    private func refreshRoutes() {
        for row in platformRows.values {
            row.route.stops = row.keys.map { key in
                (name: phaseTitles[key]?.stringValue ?? "", state: states[key] ?? "pending")
            }
        }
    }

    // Flutter 单个公共节点并入首个常规平台。RN 的公共工具和依赖独占一行。
    private func showStages(
        for plan: [String],
        revealAddition: Bool = false
    ) {
        let previous = phases
        phases = plan.flatMap { stages(for: $0, in: plan) }
        let keys = Set(phases.map { $0.0 })
        for (id, _) in previous where !keys.contains(id) {
            phaseTitles.removeValue(forKey: id)?.removeFromSuperview()
            columns.removeValue(forKey: id)?.enclosingScrollView?.removeFromSuperview()
            removeRows(in: id)
        }
        let first = kind == .flutter ? plan.first { $0 != "common" && $0 != "ohos" } : nil
        let targets = plan.filter { $0 != "common" || first == nil }
        var added: SetupPlatformRow?
        for (index, target) in targets.enumerated() {
            let row: SetupPlatformRow
            if let existing = platformRows[target] {
                row = existing
            } else {
                row = SetupPlatformRow()
                row.name.stringValue = platforms.first { $0.0 == target }?.1 ?? preferences.text("公共")
                platformRows[target] = row
                added = row
            }
            if !routeList.arrangedSubviews.indices.contains(index) || routeList.arrangedSubviews[index] !== row {
                row.removeFromSuperview()
                routeList.insertArrangedSubview(row, at: index)
                row.widthAnchor.constraint(equalTo: routeList.widthAnchor).isActive = true
            }
            row.separator.isHidden = index == 0
            let stages = phases.filter { id, _ in
                id.hasPrefix(target + "/") || (target == first && id.hasPrefix("common/"))
            }
            row.keys = stages.map { $0.0 }
            for (position, stage) in stages.enumerated() {
                let (id, name) = stage
                if let title = phaseTitles[id], let scroll = columns[id]?.enclosingScrollView {
                    if !row.headings.arrangedSubviews.contains(title) {
                        row.attach(title,
                                   scroll: scroll,
                                   at: position)
                    }
                } else {
                    insertStage(id,
                                title: name,
                                in: row,
                                at: position)
                }
            }
        }
        for id in platformRows.keys where !targets.contains(id) {
            platformRows.removeValue(forKey: id)?.removeFromSuperview()
        }
        let columnCount = gridColumnCount
        for row in platformRows.values {
            row.alignStages(to: columnCount)
        }
        refreshStageTitles()
        refreshRoutes()
        fitMilestonesToContent()
        if revealAddition, let added {
            reveal(added)
        }
    }

    private func reveal(_ row: SetupPlatformRow) {
        window.contentView?.layoutSubtreeIfNeeded()
        var area = row.bounds
        area.size.height = min(area.height, milestoneScroll.contentView.bounds.height)
        row.scrollToVisible(area)
    }

    private func removeRows(in column: String) {
        let removed = stageOrder.filter { rowColumns[$0] == column }
        for key in removed {
            if guidanceID == key {
                guidancePopover?.close()
                guidanceID = nil
            }
            if summaryEventID == key {
                summaryEventID = nil
            }
            attentionButtons[key] = nil
            statusRows[key] = nil
            statusLabels[key] = nil
            states[key] = nil
            phaseClocks[key] = nil
            displayedEvents[key] = nil
            shownVersions[key] = nil
            rowColumns[key] = nil
        }
        stageOrder.removeAll { rowColumns[$0] == nil }
    }

    private func insertStage(
        _ id: String,
        title name: String,
        in row: SetupPlatformRow,
        at index: Int
    ) {
        let title = NSTextField(labelWithString: preferences.text(name))
        title.alignment = .center
        title.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        title.lineBreakMode = .byTruncatingTail
        title.allowsDefaultTighteningForTruncation = true
        phaseTitles[id] = title
        let column = SetupPhaseStack()
        column.orientation = .vertical
        column.alignment = .centerX
        column.edgeInsets = NSEdgeInsets(top: 0,
                                         left: 4,
                                         bottom: 0,
                                         right: 4)
        column.spacing = detailSpacing
        column.detachesHiddenViews = true
        column.distribution = .fill
        column.setHuggingPriority(.required, for: .vertical)
        column.translatesAutoresizingMaskIntoConstraints = false

        // 耗时与子步骤共用本列的滚动位置，标题和站点留在视口外。
        let details = SetupDetailScrollView()
        details.drawsBackground = false
        details.hasVerticalScroller = true
        details.autohidesScrollers = true
        details.verticalScrollElasticity = .none
        details.horizontalScrollElasticity = .none
        details.documentView = column
        row.attach(title,
                   scroll: details,
                   at: index)
        column.widthAnchor.constraint(equalTo: details.contentView.widthAnchor).isActive = true
        columns[id] = column
        let pending = SetupEvent(id: id.components(separatedBy: "/").last ?? id,
                                 parent: nil,
                                 title: name,
                                 state: "pending",
                                 message: nil)
        renderEvent(pending,
                    key: id,
                    column: id)
    }

    private func buildWindow() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1040, height: 510), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.minSize = NSSize(width: 800, height: 480)
        window.delegate = self
        let content = NSView()
        window.contentView = content
        glassBackdrop = SetupGlassBackdrop(frame: .zero)
        glassBackdrop.isHidden = true
        glassBackdrop.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(glassBackdrop)
        heading = NSTextField(labelWithString: "")
        heading.font = .boldSystemFont(ofSize: 24)
        let spacer = NSView()
        let header = NSStackView(views: [heading, spacer, themes, languages])
        header.spacing = 12
        header.distribution = .fill
        header.orientation = .horizontal
        header.alignment = .centerY
        header.setClippingResistancePriority(.defaultLow, for: .horizontal)
        header.heightAnchor.constraint(equalToConstant: 32).isActive = true
        heading.lineBreakMode = .byTruncatingTail
        heading.setContentCompressionResistancePriority(.defaultLow,
                                                       for: .horizontal)
        for menu in [themes, languages] {
            menu.widthAnchor.constraint(equalToConstant: 144).isActive = true
            menu.heightAnchor.constraint(equalToConstant: 26).isActive = true
        }
        projectButton.target = self
        projectButton.action = #selector(toggleProjectPath)
        projectButton.isBordered = false
        projectButton.imagePosition = .imageLeading
        projectButton.image = NSImage(systemSymbolName: "folder.fill",
                                      accessibilityDescription: nil)
        projectButton.contentTintColor = .systemBlue
        projectButton.font = .systemFont(ofSize: 16,
                                         weight: .medium)
        projectButton.setContentCompressionResistancePriority(.defaultLow,
                                                              for: .horizontal)
        summary = NSTextField(labelWithString: "")
        summary.lineBreakMode = .byTruncatingTail
        summary.maximumNumberOfLines = 1
        summary.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        summary.font = .systemFont(ofSize: 12)
        summary.textColor = .secondaryLabelColor
        let selector = platformPicker()
        milestoneScroll = NSScrollView()
        milestoneScroll.hasHorizontalScroller = false
        milestoneScroll.hasVerticalScroller = true
        milestoneScroll.verticalScrollElasticity = .none
        milestoneScroll.horizontalScrollElasticity = .none
        milestoneScroll.autohidesScrollers = true
        milestoneScroll.borderType = .noBorder
        milestoneScroll.backgroundColor = .controlBackgroundColor
        milestoneScroll.wantsLayer = true
        milestoneScroll.layer?.cornerRadius = 8
        routeList.orientation = .vertical
        routeList.spacing = 0
        routeList.alignment = .leading
        routeList.translatesAutoresizingMaskIntoConstraints = false
        milestoneScroll.documentView = routeList
        routeList.widthAnchor.constraint(equalTo: milestoneScroll.contentView.widthAnchor).isActive = true
        let config = WKWebViewConfiguration()
        config.userContentController.add(self, name: "pty")
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        let terminal = SetupTerminalView(frame: .zero, configuration: config)
        terminal.appearanceChanged = { [weak self] in self?.applyTerminalAppearance() }
        web = terminal
        web.navigationDelegate = self
        web.loadFileURL(tools.appendingPathComponent("SetupGUIAssets/terminal.html"), allowingReadAccessTo: tools.appendingPathComponent("SetupGUIAssets", isDirectory: true))
        logs.target = self
        logs.action = #selector(openLogs)
        split = SetupHorizontalSplit()
        split.isVertical = false
        split.dividerStyle = .thick
        split.delegate = self
        split.didDragDivider = { [weak self] in
            guard let self, self.showsProgress else {
                return
            }
            self.manualStageHeight = self.split.subviews[0].frame.height
        }
        split.toolTip = "上下拖动此分隔条，调整任务线与终端高度；终端内容仍可独立滚动。"
        let stagePane = NSView()
        inputPrompt.target = self
        inputPrompt.action = #selector(toggleTerminal)
        inputPrompt.isBordered = false
        inputPrompt.isHidden = true
        inputPrompt.translatesAutoresizingMaskIntoConstraints = false
        stagePane.addSubview(inputPrompt)
        stagePane.addSubview(milestoneScroll)
        milestoneScroll.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            inputPromptHeight,
            inputPrompt.topAnchor.constraint(equalTo: stagePane.topAnchor),
            inputPrompt.centerXAnchor.constraint(equalTo: stagePane.centerXAnchor),
            inputPrompt.widthAnchor.constraint(lessThanOrEqualTo: stagePane.widthAnchor),
            milestoneScroll.topAnchor.constraint(equalTo: inputPrompt.bottomAnchor),
            milestoneScroll.bottomAnchor.constraint(equalTo: stagePane.bottomAnchor),
            milestoneScroll.leadingAnchor.constraint(equalTo: stagePane.leadingAnchor),
            milestoneScroll.trailingAnchor.constraint(equalTo: stagePane.trailingAnchor)
        ])
        split.addArrangedSubview(stagePane)
        web.autoresizingMask = [.width, .height]
        terminalPane.addSubview(web)
        split.addArrangedSubview(terminalPane)
        terminalToggle.target = self
        terminalToggle.action = #selector(toggleTerminal)
        let footer = NSStackView(views: [summary, NSView(), terminalToggle, logs])
        footer.orientation = .horizontal
        footer.spacing = 12
        for view in [header, selector, split!, footer] {
            view.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(view)
            view.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16).isActive = true
            view.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16).isActive = true
        }
        NSLayoutConstraint.activate([
            glassBackdrop.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            glassBackdrop.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            glassBackdrop.topAnchor.constraint(equalTo: content.topAnchor),
            glassBackdrop.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            glassBackdrop.panel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 6),
            glassBackdrop.panel.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -6),
            glassBackdrop.panel.topAnchor.constraint(equalTo: content.topAnchor, constant: 6),
            glassBackdrop.panel.bottomAnchor.constraint(equalTo: terminalPane.topAnchor, constant: -6),
            header.topAnchor.constraint(equalTo: content.topAnchor, constant: 16),
            selector.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 8),
            split.topAnchor.constraint(equalTo: selector.bottomAnchor, constant: 12),
            split.bottomAnchor.constraint(equalTo: footer.topAnchor, constant: -12),
            footer.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -12)
        ])
        if !selectedTargets.isEmpty {
            expandForProgress()
        }
        showStages(for: plannedTargets)
        applyPreferences()
        content.layoutSubtreeIfNeeded()
        split.adjustSubviews()
        fitMilestonesToContent()
        window.center()
        window.makeKeyAndOrderFront(nil)
    }

    // 自述确认可能早于第一个阶段。提示固定在进度区内，不随平台或明细滚出视口。
    private var needsTerminalInput: Bool {
        return split.terminalHidden && hasStarted && programTime.waiting &&
            !programTime.suspended && !finished && !cancellationRequested
    }

    private func refreshInputPrompt() {
        let show = needsTerminalInput
        inputPrompt.isHidden = !show
        let height: CGFloat = show ? 30 : 0
        if inputPromptHeight.constant != height {
            inputPromptHeight.constant = height
            sizePlatformRows()
        }
        guard show else {
            return
        }
        let platform = platforms.first { $0.0 == activeTarget }?.1
        let caption = [platform, preferences.text("等待终端输入"), preferences.text("显示终端")]
            .compactMap { $0 }
            .joined(separator: " · ")
        inputPrompt.attributedTitle = NSAttributedString(string: caption,
                                                         attributes: [
                                                            .font: NSFont.systemFont(ofSize: 13, weight: .semibold),
                                                            .foregroundColor: SetupProgress.inputRequired
                                                         ])
        inputPrompt.setAccessibilityLabel(caption)
    }

    private func refreshTerminalToggle() {
        let title = preferences.text(split.terminalHidden ? "显示终端" : "隐藏终端")
        terminalToggle.title = title
        terminalToggle.setAccessibilityLabel(title)
        split.toolTip = split.terminalHidden ? nil : preferences.text("平台") + " ↕ " + preferences.text("终端")
    }

    private func focusTerminal() {
        guard !split.terminalHidden, terminalReady, !programTime.suspended else {
            return
        }
        window.makeFirstResponder(web)
        web.evaluateJavaScript("window.focusPTY()")
    }

    @objc private func toggleTerminal() {
        let hiding = !split.terminalHidden
        if hiding {
            window.makeFirstResponder(nil)
            // 只收起外层容器，保留 WebKit 上次的有效尺寸，避免隐藏期间 xterm 被压成一行。
            web.autoresizingMask = []
            web.isHidden = true
        }
        split.terminalHidden = hiding
        refreshInputPrompt()
        refreshClocks()
        fitMilestonesToContent()
        if hiding {
            split.setPosition(split.bounds.height, ofDividerAt: 0)
        } else {
            window.contentView?.layoutSubtreeIfNeeded()
            web.frame = terminalPane.bounds
            web.autoresizingMask = [.width, .height]
            web.isHidden = false
            web.evaluateJavaScript("window.fitPTY(); term.refresh(0, term.rows - 1)")
            focusTerminal()
        }
        split.needsDisplay = true
        refreshTerminalToggle()
    }

    private var showsProgress: Bool {
        return hasStarted || split.terminalHidden || !selectedTargets.isEmpty
    }

    private var maximumStageHeight: CGFloat {
        if split.terminalHidden {
            return split.bounds.height
        }
        let terminalMinimum: CGFloat = hasStarted ? 180 : 108
        return max(SetupPlatformRow.headerHeight, split.bounds.height - split.dividerThickness - terminalMinimum)
    }

    func splitView(
        _ splitView: NSSplitView,
        constrainMinCoordinate proposedMinimumPosition: CGFloat,
        ofSubviewAt dividerIndex: Int
    ) -> CGFloat {
        return showsProgress ? SetupPlatformRow.headerHeight : 0
    }

    func splitView(
        _ splitView: NSSplitView,
        constrainMaxCoordinate proposedMaximumPosition: CGFloat,
        ofSubviewAt dividerIndex: Int
    ) -> CGFloat {
        return maximumStageHeight
    }

    func splitView(
        _ splitView: NSSplitView,
        canCollapseSubview subview: NSView
    ) -> Bool {
        return split.terminalHidden && subview === terminalPane
    }

    func splitView(
        _ splitView: NSSplitView,
        shouldAdjustSizeOfSubview view: NSView
    ) -> Bool {
        return split.terminalHidden ? view !== terminalPane : view === terminalPane
    }

    func windowDidResize(_ notification: Notification) {
        guard milestoneScroll != nil else {
            return
        }
        refreshStageTitles()
        fitMilestonesToContent()
    }

    func splitViewDidResizeSubviews(_ notification: Notification) {
        guard let split, let milestones = split.subviews.first else {
            return
        }
        if split.terminalHidden {
            if abs(milestones.frame.height - split.bounds.height) > 0.5 {
                split.setPosition(split.bounds.height, ofDividerAt: 0)
            }
        } else {
            if milestones.frame.height > maximumStageHeight {
                split.setPosition(maximumStageHeight, ofDividerAt: 0)
            }
            if terminalReady {
                web.evaluateJavaScript("window.fitPTY()")
            }
        }
        sizePlatformRows()
    }

    // 每行先展示最多四条明细，增高视口后优先把空间分给仍有隐藏步骤的平台。
    @discardableResult
    private func sizePlatformRows() -> CGFloat {
        let header = SetupPlatformRow.headerHeight
        let stride = detailRowHeight + detailSpacing
        let rows = routeList.arrangedSubviews.compactMap { $0 as? SetupPlatformRow }
        let heights = rows.map { row in
            row.keys.compactMap { columns[$0]?.fittingSize.height }.max() ?? 0
        }
        let limit = 4 * stride - detailSpacing
        let natural = heights.reduce(0) { $0 + header + min(limit, $1) }
        let available = max(0, (split.subviews.first?.frame.height ?? 0) - inputPromptHeight.constant)
        let capacity = max(detailRowHeight, floor((available - header + detailSpacing) / stride) * stride - detailSpacing)
        var extra = max(0, available - natural)
        var remaining = heights.filter { $0 > limit }.count
        for (row, content) in zip(rows, heights) {
            var height = min(limit, content)
            if content > limit {
                let more = min(content - limit, floor(extra / CGFloat(remaining) / stride) * stride)
                height += more
                extra -= more
                remaining -= 1
            }
            row.height.constant = header + min(capacity, height)
        }
        return natural
    }

    private func fitMilestonesToContent() {
        milestoneScroll.isHidden = !showsProgress
        let height = sizePlatformRows()
        guard !split.terminalHidden else {
            return
        }
        let position = showsProgress ? min(maximumStageHeight, manualStageHeight ?? height) : 0
        split.setPosition(position, ofDividerAt: 0)
    }

    private static let helpIcon = NSImage(size: NSSize(width: 14, height: 14), flipped: false) { rect in
        NSColor(srgbRed: 0.78, green: 0.12, blue: 0.17, alpha: 1).setFill()
        NSBezierPath(ovalIn: rect.insetBy(dx: 0.5, dy: 0.5)).fill()
        let mark = "?" as NSString
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11, weight: .bold),
            .foregroundColor: NSColor.white
        ]
        let size = mark.size(withAttributes: attributes)
        mark.draw(at: NSPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2),
                  withAttributes: attributes)
        return true
    }

    private func configureHelpButton(_ button: NSButton, id: String) {
        button.identifier = NSUserInterfaceItemIdentifier(id)
        button.isBordered = false
        button.image = Self.helpIcon
        button.imagePosition = .imageLeading
        button.title = statusName("attention")
        button.font = .systemFont(ofSize: 11, weight: .medium)
        button.contentTintColor = .systemOrange
        button.setAccessibilityLabel(statusName("attention") + " · " + preferences.text("处理指引"))
        button.toolTip = preferences.text("处理指引")
        button.target = self
        button.action = #selector(showGuidance(_:))
        button.isHidden = true
    }

    // 仅压缩校验脚本的固定回执，保留构建后缀、完整范围及具体不匹配项。
    private func sdkRequirements(_ message: String) -> String {
        let pattern = #"\A候选鸿蒙 SDK 不满足当前工程约束（(Dart、Flutter|Dart|Flutter)）。Dart ([^，\r\n]+)，工程 environment\.sdk 要求 ([^；\r\n]+)；Flutter ([^，\r\n]+)，工程 environment\.flutter 要求 ([^。\r\n]+)。\z"#
        let source = message as NSString
        guard let expression = try? NSRegularExpression(pattern: pattern),
              let match = expression.firstMatch(in: message, range: NSRange(location: 0, length: source.length)) else {
            return message
        }
        func field(_ index: Int) -> String {
            return source.substring(with: match.range(at: index))
        }
        let mismatches = field(1).components(separatedBy: "、")
        func row(
            _ name: String,
            actual: String,
            constraint: String
        ) -> String {
            let mark = mismatches.contains(name) ? "× " : ""
            let requirement = constraint == "未声明" ? preferences.text("未声明") : preferences.text("要求") + " " + constraint
            return "\(mark)\(name) \(actual) · \(requirement)"
        }
        let dart = row("Dart", actual: field(2), constraint: field(3))
        let flutter = row("Flutter", actual: field(4), constraint: field(5))
        return dart + "\n" + flutter
    }

    private func harmonySelectionHint(for event: SetupEvent) -> String? {
        guard event.id == "flutter.harmony.compatibility", event.state == "attention",
              activeTarget == "ohos", targetStates["ohos"] == "running",
              child > 0, !finished, !cancellationRequested else { return nil }
        switch event.title {
        /// 查询正式标签前的回车确认
        case "选择兼容 SDK":
            return preferences.text("在终端按回车查询。用方向键选版本，回车安装；安装后自动复检。")
        /// 工程匹配到一个或多个正式版本
        case "选择安装版本":
            return preferences.text("在终端列表中用方向键选版本，回车安装，Esc 取消。")
        /// 暂无匹配时可独立准备推荐版本
        case "无匹配时的操作":
            return preferences.text("在终端按回车安装并复检鸿蒙支持的最高 Flutter 正式版，也可重新查询。")
        /// 其它阶段使用事件自己的状态
        default:
            return nil
        }
    }

    private func guidance(for id: String) -> Guidance {
        let specific = stageOrder.reversed().first { candidate in
            candidate != id && (rowColumns[candidate] == id || candidate.hasPrefix(id + ".")) &&
                (states[candidate] == "attention" || states[candidate] == "failed")
        }
        let key = specific ?? id
        let event = displayedEvents[key]
        let title = event?.title ?? id
        let message = event?.message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if let event, let hint = harmonySelectionHint(for: event) {
            return Guidance(subject: preferences.text(title),
                            detail: sdkRequirements(message),
                            advice: hint,
                            followUp: nil)
        }
        if event?.id == "flutter.harmony.compatibility",
           title == "暂无兼容正式版" || title == "鸿蒙 SDK 已就绪" {
            return Guidance(subject: preferences.text(title),
                            detail: sdkRequirements(message),
                            advice: preferences.text("适配仓库发布兼容正式版后，可重新配置 HarmonyOS。"),
                            followUp: nil)
        }
        let context = (key + " " + title + " " + message).lowercased()
        let advice: String
        if key == "ohos/flutter", targetStates["ohos"] == "attention", finalCode == 65 {
            advice = "重新检查时，配置工具会筛选兼容的鸿蒙正式版。"
        } else if context.contains("hdc") {
            advice = "在 DevEco Studio 的终端运行 hdc -v。若找不到命令，请在 SDK Manager 检查 Toolchains。要连接设备，再运行 hdc list targets，并在设备上确认调试授权。"
        } else if context.contains("xcode") {
            advice = "打开 Xcode 完成首次组件安装并查看许可提示，再重试这个 Apple 平台。"
        } else if context.contains("plugins") && (context.contains("鸿蒙") || key.hasPrefix("ohos/")) {
            advice = "查看终端列出的插件，核对支持鸿蒙的版本或联邦实现。更新项目依赖后再配置鸿蒙。"
        } else {
            advice = "打开日志，找到此步骤的最后一条工具输出，核对提示中的组件、路径或权限。"
        }
        let next = finished ? "本轮已结束。需要复检时，重新打开一键配置并勾选这个平台。" : "若下方终端正在等待输入，请回到终端按提示继续。"
        let unconfirmed = finished && event?.state == "running"
        let detail = message.isEmpty || unconfirmed ? preferences.text("此步骤没有提供具体原因。") : sdkRequirements(message)
        return Guidance(subject: preferences.text(title),
                        detail: detail,
                        advice: preferences.text(advice),
                        followUp: preferences.text(next))
    }

    @objc private func showGuidance(_ sender: NSButton) {
        guard let id = sender.identifier?.rawValue else { return }
        guidancePopover?.close()
        let guide = guidance(for: id)
        let inset: CGFloat = 20
        let width = min(380, (window.screen?.visibleFrame.width ?? 600) - 40)
        let innerWidth = width - 2 * inset
        let heading = NSTextField(labelWithString: preferences.text("处理指引"))
        heading.font = .systemFont(ofSize: 16, weight: .bold)
        let content = NSMutableAttributedString()
        func paragraph(_ value: String, font: NSFont, color: NSColor, gap: CGFloat) {
            let style = NSMutableParagraphStyle()
            style.lineSpacing = 3
            style.paragraphSpacing = gap
            content.append(NSAttributedString(string: value + "\n", attributes: [
                .font: font, .foregroundColor: color, .paragraphStyle: style
            ]))
        }
        paragraph(guide.subject, font: .systemFont(ofSize: 13, weight: .semibold), color: .labelColor, gap: 5)
        paragraph(guide.detail, font: .systemFont(ofSize: 13), color: .labelColor, gap: 14)
        paragraph(preferences.text("下一步"), font: .systemFont(ofSize: 13, weight: .semibold), color: .labelColor, gap: 5)
        paragraph(guide.advice, font: .systemFont(ofSize: 13), color: .labelColor, gap: 8)
        if let followUp = guide.followUp {
            paragraph(followUp, font: .systemFont(ofSize: 12), color: .secondaryLabelColor, gap: 0)
        }
        content.deleteCharacters(in: NSRange(location: content.length - 1, length: 1))
        let body = NSTextView()
        body.isEditable = false
        body.isSelectable = true
        body.drawsBackground = false
        body.textContainerInset = .zero
        body.textContainer?.lineFragmentPadding = 0
        body.textStorage?.setAttributedString(content)
        body.isVerticallyResizable = true
        body.autoresizingMask = [.width]
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        scroll.documentView = body
        body.frame.size.width = innerWidth
        body.textContainer?.widthTracksTextView = true
        guard let container = body.textContainer, let layout = body.layoutManager else { return }
        layout.ensureLayout(for: container)
        let height = ceil(layout.usedRect(for: container).height) + 2
        body.frame.size.height = height
        let visibleHeight = min(height, 300)
        let open = NSButton(title: preferences.text("打开日志"), target: self, action: #selector(openLogs))
        let root = NSView()
        for view in [heading as NSView, scroll, open] {
            view.translatesAutoresizingMaskIntoConstraints = false
            root.addSubview(view)
        }
        NSLayoutConstraint.activate([
            heading.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: inset),
            heading.topAnchor.constraint(equalTo: root.topAnchor, constant: 16),
            scroll.leadingAnchor.constraint(equalTo: heading.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -inset),
            scroll.topAnchor.constraint(equalTo: heading.bottomAnchor, constant: 12),
            scroll.heightAnchor.constraint(equalToConstant: visibleHeight),
            open.leadingAnchor.constraint(equalTo: heading.leadingAnchor),
            open.topAnchor.constraint(equalTo: scroll.bottomAnchor, constant: 14)
        ])
        let controller = NSViewController()
        let size = NSSize(width: width, height: 16 + heading.intrinsicContentSize.height + 12
                          + visibleHeight + 14 + open.intrinsicContentSize.height + 16)
        root.setFrameSize(size)
        controller.view = root
        controller.preferredContentSize = size
        let popover = NSPopover()
        popover.contentViewController = controller
        popover.contentSize = size
        popover.behavior = .transient
        let icon = sender.cell?.imageRect(forBounds: sender.bounds) ?? sender.bounds
        popover.show(relativeTo: icon.isEmpty ? sender.bounds : icon, of: sender, preferredEdge: .maxY)
        guidancePopover = popover
        guidanceID = id
    }

    private func eventTitle(_ id: String, event: SetupEvent) -> String {
        if let station = phaseTitles[id] { return station.stringValue }
        if event.id == "flutter.sdk" {
            return "Dart/Flutter SDK"
        }
        if event.id == "flutter.harmony.compatibility", event.title == "鸿蒙 SDK 已就绪" {
            return preferences.text("项目兼容性")
        }
        let component = id.split(separator: ".").last.map(String.init) ?? ""
        let tools = ["node": "Node", "ohpm": "OHPM", "hdc": "HDC", "hvigor": "Hvigor"]
        return tools[component] ?? preferences.text(event.title)
    }

    private func refreshSummary() {
        if finished {
            summary.stringValue = finishMessage()
        } else if cancellationRequested {
            summary.stringValue = preferences.text("正在取消任务")
        } else if !hasStarted {
            summary.stringValue = selectedTargets.isEmpty ? preferences.text(kind.emptySelectionHint) : ""
        } else if programTime.suspended {
            summary.stringValue = preferences.text("已暂停")
        } else if let id = summaryEventID {
            renderSummary(id)
        } else {
            let state = activeTarget.flatMap { targetStates[$0] } ?? "running"
            summary.stringValue = state == "running" && !programTime.waiting ? "" : activityName(state)
        }
    }

    private func renderSummary(_ id: String) {
        guard let event = displayedEvents[id], let state = states[id] else { return }
        let needsNotice = state == "attention" || state == "failed" || programTime.waiting
        summary.stringValue = harmonySelectionHint(for: event)
            ?? (needsNotice ? eventTitle(id, event: event) + " · " + activityName(state) : "")
        summary.toolTip = event.message
        summary.setAccessibilityHelp(event.message)
    }

    private func activityName(_ state: String) -> String {
        if programTime.suspended && state == "running" {
            return preferences.text("已暂停")
        }
        if programTime.waiting && state == "running" {
            return preferences.text("等待中")
        }
        return statusName(state)
    }

    private func renderStatus(_ id: String) {
        guard let event = displayedEvents[id], let state = states[id], let label = statusLabels[id] else { return }
        // 未开始的阶段只保留标题和空心站点，真实等待输入仍属于运行状态。
        if state == "pending" {
            label.stringValue = ""
            statusRows[id]?.isHidden = true
            if guidanceID == id {
                guidancePopover?.close()
            }
            return
        }
        statusRows[id]?.isHidden = false
        let root = phaseTitles[id] != nil
        let title = eventTitle(id, event: event)
        if state == "running" {
            label.textColor = needsTerminalInput ? SetupProgress.inputRequired : SetupProgress.green
        }
        let needsHelp = state == "attention"
        let stateText = needsHelp ? preferences.text("待处理") : activityName(state)
        let elapsed = phaseClocks[id]?.elapsed(at: programTime.now)
        let version = shownVersions[id]
        let shortVersion = version.flatMap { value -> String? in
            // 多工具回执中优先展示完整版本，例如 API 36 后的 Build-tools 36.0.0。
            let dotted = value.range(of: #"[0-9]+(?:\.[0-9]+)+[A-Za-z]?"#, options: .regularExpression)
            guard let range = dotted ?? value.range(of: #"[0-9]+"#, options: .regularExpression) else { return nil }
            return String(value[range])
        }
        let caption: String
        if root {
            let duration = elapsed.map { $0.hasPrefix("00:") ? String($0.dropFirst(3)) : $0 } ?? "—"
            let timing = preferences.text("耗时：") + duration
            let showState = needsHelp || state == "failed" || (state == "running" && programTime.paused)
            caption = showState ? stateText + " · " + timing : timing
        } else {
            let name = title + (shortVersion.map { "@" + $0 } ?? "")
            if needsHelp {
                caption = stateText + " " + name
            } else {
                caption = state == "succeeded" ? name : name + " " + stateText
            }
        }
        let detail = [title, activityName(state), elapsed, version, event.message]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
        label.stringValue = root ? caption : stateSymbol(state) + " " + caption
        (label as? SetupPulseStatus)?.dots = !root && state == "running" && !finished ? dotCount : 0
        label.toolTip = detail
        label.setAccessibilityLabel(detail)
        label.isHidden = needsHelp
        if let button = attentionButtons[id] {
            button.title = caption
            button.setAccessibilityLabel(title + " · " + statusName(state) + " · " + preferences.text("处理指引"))
            button.toolTip = detail
            button.isHidden = !needsHelp
            if !needsHelp, guidanceID == id { guidancePopover?.close() }
        }
    }

    private func paintRunningNodes(at time: TimeInterval?) {
        let phaseIsActive = activeTarget.map { targetStates[$0] == "running" } ?? true
        for row in platformRows.values {
            let running = row.keys.contains { states[$0] == "running" }
            row.route.pulseTime = phaseIsActive && running ? time : nil
        }
        for (id, label) in statusLabels {
            let isChild = displayedEvents[id]?.parent != nil
            (label as? SetupPulseStatus)?.pulseTime = isChild && phaseIsActive && states[id] == "running" ? time : nil
        }
    }

    private func refreshRunningAnimation() {
        let allowMotion = !finished && !cancellationRequested && !reduceMotionEnabled()
        start.setCometRunning(allowMotion && child > 0 && !programTime.suspended)
        let phaseIsActive = activeTarget.map { targetStates[$0] == "running" } ?? true
        let hasRunning = phaseIsActive && states.values.contains("running")
        guard allowMotion, hasRunning, !programTime.paused else {
            animationTimer?.invalidate()
            animationTimer = nil
            paintRunningNodes(at: nil)
            if dotCount != 0 {
                dotCount = 0
                for id in stageOrder { renderStatus(id) }
            }
            return
        }
        let start = ProcessInfo.processInfo.systemUptime
        paintRunningNodes(at: start)
        guard animationTimer == nil else { return }
        let timer = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in
            guard let self else { return }
            let now = ProcessInfo.processInfo.systemUptime
            self.paintRunningNodes(at: now)
            let count = Int((now - start) / 0.35) % 6
            if self.dotCount != count {
                self.dotCount = count
                for id in self.stageOrder where self.states[id] == "running" && self.phaseTitles[id] == nil {
                    (self.statusLabels[id] as? SetupPulseStatus)?.dots = count
                }
            }
        }
        animationTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func update(_ event: SetupEvent) {
        if event.id.hasPrefix("setup.next.") {
            guard event.id == "setup.next.\(lastRequest + 1)", event.state == "running",
                  pendingRequest == nil, hasStarted, child > 0 else {
                return
            }
            pendingRequest = lastRequest + 1
            answerNextRequest()
            return
        }
        if event.id == "setup.input" {
            guard event.state == "waiting" || event.state == "running" else {
                return
            }
            programTime.setWaiting(event.state == "waiting")
            if programTime.suspended && !programTime.waiting && !stoppedProcessGroup {
                if !signalTaskGroup(suspend: true) {
                    programTime.setSuspended(false)
                    refreshControls()
                }
            }
            refreshRunningAnimation()
            refreshInputPrompt()
            refreshClocks()
            refreshSummary()
            return
        }
        if event.id.hasPrefix("targets.") {
            let id = String(event.id.dropFirst("targets.".count))
            guard targetOrder.contains(id) || id == "common",
                  ["running", "failed", "succeeded", "attention"].contains(event.state) else {
                return
            }
            if event.state != "running" || activeTarget != id {
                programTime.setWaiting(false)
            }
            if event.state == "running", activeTarget != id {
                if !claimedTargets.contains(id) {
                    claimedTargets.append(id)
                }
                activeTarget = id
                if let row = platformRows.values.first(where: { row in
                    row.keys.contains { $0.hasPrefix(id + "/") }
                }) {
                    reveal(row)
                }
            }
            SetupClock.record(event.state, in: &targetClocks, for: id, at: programTime.now)
            targetStates[id] = event.state
            if event.state != "running" {
                closeRunningStages(for: id,
                                   state: event.state == "failed" ? "failed" : "attention")
            }
            refreshRunningAnimation()
            summaryEventID = nil
            refreshSummary()
            summary.toolTip = event.message
            refreshControls()
            return
        }
        renderStage(event,
                    for: activeTarget ?? "common")
    }

    // 脚本会在不同平台重复使用 platforms、pub 等事件名，状态和子步骤必须按平台分开。
    private func renderStage(
        _ event: SetupEvent,
        for target: String
    ) {
        let category = event.id.split(separator: ".").first.map(String.init) ?? ""
        let root: String
        if kind == .reactNative {
            root = category
        } else if target == "ios" || target == "macos" {
            // Apple 平台将 Pub、Pods 和 Swift 包分别计时，不再重复展示外层 pub 汇总。
            if event.id.hasSuffix(".pod-install") {
                root = "pub.pods"
            } else if category == "pub" {
                root = event.id.split(separator: ".").prefix(2).joined(separator: ".")
            } else {
                root = category
            }
        } else if category == "java" && target == "ohos" {
            root = "platforms"
        } else {
            root = event.id == "gradle.plugins" ? "pub" : category
        }
        renderEvent(event,
                    key: target + "/" + event.id,
                    column: target + "/" + root)
    }

    private func renderEvent(
        _ event: SetupEvent,
        key: String,
        column root: String
    ) {
        guard let column = columns[root], ["pending", "running", "succeeded", "failed", "attention"].contains(event.state), event.id.count < 128, event.title.count < 300 else { return }
        if displayedEvents[key] == nil { stageOrder.append(key) }
        displayedEvents[key] = event
        rowColumns[key] = root
        if event.id == "flutter.harmony.compatibility" {
            harmonyReceipt = event
        }
        SetupClock.record(event.state, in: &phaseClocks, for: key, at: programTime.now)
        if key != root, event.state == "running", states[root] == "pending",
           let pending = displayedEvents[root] {
            let parent = SetupEvent(id: pending.id,
                                    parent: nil,
                                    title: pending.title,
                                    state: "running",
                                    message: nil)
            renderEvent(parent,
                        key: root,
                        column: root)
        }
        if statusLabels[key] == nil {
            let status = SetupPulseStatus(labelWithString: "")
            status.alignment = .center
            status.font = .monospacedDigitSystemFont(ofSize: 11, weight: key == root ? .medium : .regular)
            status.lineBreakMode = .byTruncatingTail
            status.maximumNumberOfLines = 1
            let help = NSButton()
            configureHelpButton(help, id: key)
            help.alignment = .center
            help.cell?.lineBreakMode = .byTruncatingTail
            // 同一行由普通状态文字或可点击的问号按钮占据。
            let row = NSStackView(views: [status, help])
            row.orientation = .vertical
            row.alignment = .centerX
            row.spacing = 0
            row.detachesHiddenViews = true
            column.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: column.widthAnchor, constant: -8).isActive = true
            // 纵向拖高流程视口时，空余高度留在列外。
            row.heightAnchor.constraint(equalToConstant: detailRowHeight).isActive = true
            status.widthAnchor.constraint(equalTo: row.widthAnchor).isActive = true
            help.widthAnchor.constraint(lessThanOrEqualTo: row.widthAnchor).isActive = true
            status.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            help.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            statusRows[key] = row
            statusLabels[key] = status
            attentionButtons[key] = help
        }
        states[key] = event.state
        if key == root {
            refreshRoutes()
        }
        if let version = event.version?.trimmingCharacters(in: .whitespacesAndNewlines), !version.isEmpty {
            shownVersions[key] = version
        }
        let color = SetupProgress.color(for: event.state)
        phaseTitles[key]?.textColor = color
        statusLabels[key]?.textColor = color
        refreshRunningAnimation()
        renderStatus(key)
        if hasStarted && (summaryEventID == key || ["running", "attention", "failed"].contains(event.state)) {
            summaryEventID = key
            refreshSummary()
        }
        if event.state != "pending" {
            fitMilestonesToContent()
        }
    }

    private func readEvents() {
        let url = session.appendingPathComponent("events.jsonl")
        guard let input = try? FileHandle(forReadingFrom: url) else { return }
        defer { try? input.close() }
        do {
            try input.seek(toOffset: eventsOffset)
            let data = try input.read(upToCount: 262144) ?? Data()
            eventsOffset += UInt64(data.count)
            eventsBuffer.append(data)
            while let newline = eventsBuffer.firstIndex(of: 10) {
                let line = eventsBuffer.prefix(upTo: newline)
                eventsBuffer.removeSubrange(...newline)
                if line.count <= 65536, let event = try? JSONDecoder().decode(SetupEvent.self, from: line) { update(event) }
            }
            if eventsBuffer.count > 65536 { eventsBuffer.removeAll() }
        } catch { summary.stringValue = preferences.text("无法读取进度，请查看终端。") }
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, let body = message.body as? [String: Any], let kind = body["type"] as? String else { return }
        if kind == "ready" || kind == "resize" {
            if kind == "resize" && split.terminalHidden {
                return
            }
            terminalSize = (body["cols"] as? Int ?? 100, body["rows"] as? Int ?? 30)
            resize(cols: terminalSize.cols, rows: terminalSize.rows)
            if kind == "ready" {
                terminalReady = true
                refreshControls()
                applyTerminalAppearance()
            }
        } else if (kind == "input" || kind == "binary"),
                  let value = body["data"] as? String,
                  master >= 0, !finished, !programTime.suspended {
            let data = kind == "binary" ? Data(value.unicodeScalars.map { UInt8(truncatingIfNeeded: $0.value) }) : Data(value.utf8)
            data.withUnsafeBytes { bytes in if let pointer = bytes.baseAddress { _ = Darwin.write(master, pointer, bytes.count) } }
        }
    }

    private func startPTY(cols: Int, rows: Int) throws {
        var size = winsize(ws_row: UInt16(clamping: rows), ws_col: UInt16(clamping: cols), ws_xpixel: 0, ws_ypixel: 0)
        var environment = ProcessInfo.processInfo.environment
        environment["JOBS_SETUP_LIVE"] = "1"
        environment["JOBS_SETUP_TARGETS"] = targetOrder.joined(separator: ",")
        environment["TERM"] = "xterm-256color"
        environment["COLORTERM"] = "truecolor"
        environment["JOBS_FLUTTER_SETUP_EVENTS"] = session.appendingPathComponent("events.jsonl").path
        let arguments = ["/bin/zsh", "-l"] + kind.command(tools: tools,
                                                         project: project)
        var argv = arguments.map { strdup($0) } + [nil]
        var envp = environment.map { strdup("\($0.key)=\($0.value)") } + [nil]
        defer { argv.forEach { free($0) }; envp.forEach { free($0) } }
        child = argv.withUnsafeMutableBufferPointer { args in
            envp.withUnsafeMutableBufferPointer { env in
                let pid = forkpty(&master, nil, nil, &size)
                if pid == 0 {
                    execve("/bin/zsh", args.baseAddress!, env.baseAddress!)
                    _exit(127)
                }
                return pid
            }
        }
        guard child > 0 else { throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno)) }
        let fd = master
        reader = DispatchSource.makeReadSource(fileDescriptor: fd, queue: .main)
        reader?.setEventHandler { [weak self] in
            guard let self else { return }
            var buffer = [UInt8](repeating: 0, count: 65536)
            let count = Darwin.read(fd, &buffer, buffer.count)
            if count > 0 {
                self.acceptOutput(Data(buffer.prefix(count)))
            } else if count == 0 || (count < 0 && errno != EINTR && errno != EAGAIN) {
                self.reader?.cancel()
            }
        }
        reader?.resume()
        let pid = child
        DispatchQueue.global().async { [weak self] in
            var status: Int32 = 0
            while waitpid(pid, &status, 0) < 0 && errno == EINTR {}
            let code = (status & 0x7f) == 0 ? (status >> 8) & 0xff : 128 + (status & 0x7f)
            DispatchQueue.main.async { self?.finish(code: Int(code), error: nil) }
        }
    }

    private func acceptOutput(_ data: Data) {
        do { try rawLog.write(contentsOf: data) }
        catch { summary.stringValue = "原始日志写入失败：\(error.localizedDescription)" }
        web.evaluateJavaScript("window.feedPTY('\(data.base64EncodedString())')", completionHandler: nil)
    }

    private func drainRemainingOutput() {
        guard master >= 0 else { return }
        let original = fcntl(master, F_GETFL)
        _ = fcntl(master, F_SETFL, original | O_NONBLOCK)
        var buffer = [UInt8](repeating: 0, count: 65536)
        while true {
            let count = Darwin.read(master, &buffer, buffer.count)
            if count <= 0 { break }
            acceptOutput(Data(buffer.prefix(count)))
        }
    }

    private func resize(cols: Int, rows: Int) {
        guard master >= 0 else { return }
        var size = winsize(ws_row: UInt16(clamping: max(2, min(500, rows))), ws_col: UInt16(clamping: max(10, min(1000, cols))), ws_xpixel: 0, ws_ypixel: 0)
        _ = ioctl(master, TIOCSWINSZ, &size)
        if child > 0 { _ = kill(-child, SIGWINCH) }
    }

    // 平台退出时可能缺少子项结束事件，切到下一平台后不能让旧列继续计时。
    private func closeRunningStages(
        for target: String? = nil,
        state: String = "attention"
    ) {
        let color = SetupProgress.color(for: state)
        for id in stageOrder where states[id] == "running" {
            if let target, !id.hasPrefix(target + "/") {
                continue
            }
            states[id] = state
            SetupClock.record(state, in: &phaseClocks, for: id, at: programTime.now)
            phaseTitles[id]?.textColor = color
            statusLabels[id]?.textColor = color
            renderStatus(id)
        }
        refreshRoutes()
    }

    private func finish(code: Int, error: String?) {
        guard !finished else { return }
        sessionClock?.end = programTime.now
        finished = true
        if let closeSheet, !requestedClose, window.attachedSheet === closeSheet {
            window.endSheet(closeSheet,
                            returnCode: .cancel)
        }
        programTime.setSuspended(false)
        finalCode = code
        finalError = error
        drainRemainingOutput()
        readEvents()
        eventsTimer?.invalidate()
        refreshRunningAnimation()
        programTime.setWaiting(false)
        for id in targetOrder where targetStates[id] == "running" {
            SetupClock.record("attention", in: &targetClocks, for: id, at: programTime.now)
            targetStates[id] = "attention"
        }
        if hasStarted {
            start.outcome = SetupOutcome.resolve(targets: targetOrder,
                                                 states: targetStates,
                                                 code: finalCode,
                                                 cancelled: cancellationRequested)
        }
        refreshControls()
        summaryEventID = nil
        summary.stringValue = finishMessage()
        summary.toolTip = finalError ?? harmonyReceipt?.message
        closeRunningStages()
        try? rawLog.synchronize()
        if requestedClose { window.close() }
    }

    @objc private func openLogs() {
        NSWorkspace.shared.open(session)
    }

    // zsh 会把命令替换子进程的 STOP/CONT 状态误当退出码。保留管道写端，
    // 让它交回结果，读取结果的父进程和其它工作进程仍可暂停。
    private func returnsOutputToParent(_ pid: pid_t) -> Bool {
        func pipe(
            _ process: pid_t,
            _ descriptor: Int32
        ) -> pipe_info? {
            var info = pipe_fdinfo()
            let size = Int32(MemoryLayout<pipe_fdinfo>.size)
            guard proc_pidfdinfo(process,
                                 descriptor,
                                 PROC_PIDFDPIPEINFO,
                                 &info,
                                 size) == size else {
                return nil
            }
            return info.pipeinfo
        }
        guard let output = pipe(pid,
                                STDOUT_FILENO),
              output.pipe_peerhandle != 0 else {
            return false
        }
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid,
                           PROC_PIDTBSDINFO,
                           0,
                           &info,
                           size) == size else {
            return false
        }
        let parent = pid_t(info.pbi_ppid)
        guard parent > 1, getpgid(parent) == child else {
            return false
        }
        let stride = Int32(MemoryLayout<proc_fdinfo>.stride)
        let capacity = proc_pidinfo(parent,
                                    PROC_PIDLISTFDS,
                                    0,
                                    nil,
                                    0)
        guard capacity > 0 else {
            return false
        }
        var descriptors = [proc_fdinfo](repeating: proc_fdinfo(),
                                        count: Int(capacity / stride) + 8)
        let bytes = proc_pidinfo(parent,
                                 PROC_PIDLISTFDS,
                                 0,
                                 &descriptors,
                                 Int32(descriptors.count) * stride)
        return descriptors.prefix(max(0, Int(bytes / stride))).contains { descriptor in
            descriptor.proc_fdtype == PROX_FDTYPE_PIPE &&
                pipe(parent,
                     descriptor.proc_fd)?.pipe_handle == output.pipe_peerhandle
        }
    }

    private func suspendTaskGroup() -> Bool {
        let capacity = proc_listpgrppids(child,
                                        nil,
                                        0)
        guard capacity > 0 else {
            return false
        }
        var members = [pid_t](repeating: 0,
                              count: Int(capacity) + 16)
        let count = proc_listpgrppids(child,
                                     &members,
                                     Int32(members.count * MemoryLayout<pid_t>.stride))
        guard count > 0, members.prefix(Int(count)).contains(child) else {
            return false
        }
        let group = members.prefix(Int(count))
        let writers = Set(group.filter { $0 != child && returnsOutputToParent($0) })
        if writers.isEmpty {
            return kill(-child, SIGSTOP) == 0
        }
        for pid in group where pid > 1 && !writers.contains(pid) {
            guard getpgid(pid) == child else {
                continue
            }
            if kill(pid, SIGSTOP) != 0 && errno != ESRCH {
                _ = kill(-child, SIGCONT)
                return false
            }
        }
        return true
    }

    // forkpty 的子进程是本次配置独占的进程组组长。
    private func signalTaskGroup(suspend: Bool) -> Bool {
        guard child > 1, !finished else {
            return false
        }
        let success = suspend ? suspendTaskGroup() : kill(-child, SIGCONT) == 0
        guard success else {
            summary.stringValue = String(cString: strerror(errno))
            return false
        }
        stoppedProcessGroup = suspend
        return true
    }

    @discardableResult
    private func setTaskSuspended(_ suspended: Bool) -> Bool {
        guard child > 1, !finished, !cancellationRequested else {
            return false
        }
        guard suspended != programTime.suspended else {
            return true
        }
        // 等待输入时程序已阻塞，只冻结输入。向 fzf 所在的命令替换发 CONT 会改变 zsh 返回码。
        if suspended {
            readEvents()
        }
        if (suspended && !programTime.waiting) || (!suspended && stoppedProcessGroup) {
            guard signalTaskGroup(suspend: suspended) else {
                return false
            }
        }
        programTime.setSuspended(suspended)
        refreshRunningAnimation()
        refreshControls()
        refreshSummary()
        if !suspended {
            answerNextRequest()
            focusTerminal()
        }
        return true
    }

    private func cancelTask() {
        guard master >= 0, !finished, !cancellationRequested else { return }
        pendingRequest = nil
        if programTime.suspended {
            // 先让已停止的进程组恢复接收中断，再进入原来的有界退出流程。
            _ = setTaskSuspended(false)
        }
        cancellationRequested = true
        refreshControls()
        refreshRunningAnimation()
        var interrupt: UInt8 = 3
        _ = Darwin.write(master, &interrupt, 1)
        summary.stringValue = preferences.text("正在取消任务")
        let pid = child
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
            guard let self, !self.finished, pid > 0, self.child == pid else { return }
            _ = kill(-pid, SIGTERM)
            self.summary.stringValue = self.preferences.text("正在取消任务") + " (SIGTERM)"
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in
            guard let self, !self.finished, pid > 0, self.child == pid else { return }
            _ = kill(-pid, SIGKILL)
        }
    }

    private func closeButton(
        _ key: String,
        color: NSColor,
        action: Selector
    ) -> SetupCloseButton {
        let button = SetupCloseButton()
        button.isBordered = false
        button.target = self
        button.action = action
        button.fill = color
        button.attributedTitle = NSAttributedString(string: preferences.text(key),
                                                    attributes: [
                                                        .font: NSFont.systemFont(ofSize: 14,
                                                                                 weight: .semibold),
                                                        .foregroundColor: NSColor.white
                                                    ])
        button.setAccessibilityLabel(button.title)
        button.heightAnchor.constraint(equalToConstant: 40).isActive = true
        return button
    }

    @objc private func backgroundTask() {
        guard let closeSheet, setTaskSuspended(false) else {
            return
        }
        window.endSheet(closeSheet,
                        returnCode: .OK)
    }

    @objc private func endTaskAndClose() {
        guard let closeSheet else {
            return
        }
        requestedClose = true
        window.endSheet(closeSheet,
                        returnCode: .stop)
        cancelTask()
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if finished || child <= 0 {
            return true
        }
        guard closeSheet == nil, !requestedClose else {
            return false
        }
        let icon = NSImageView(image: NSWorkspace.shared.icon(forFile: project))
        icon.imageScaling = .scaleProportionallyUpOrDown
        let title = NSTextField(labelWithString: preferences.text("关闭配置窗口？"))
        title.font = .boldSystemFont(ofSize: 17)
        let name = NSTextField(labelWithString: projectName)
        name.textColor = .secondaryLabelColor
        name.lineBreakMode = .byTruncatingMiddle
        name.toolTip = project
        name.setContentCompressionResistancePriority(.defaultLow,
                                                    for: .horizontal)
        let minimize = closeButton("最小化到任务栏并后台任务",
                                   color: NSColor(srgbRed: 0.02,
                                                  green: 0.38,
                                                  blue: 0.82,
                                                  alpha: 1),
                                   action: #selector(backgroundTask))
        let stop = closeButton("完全关闭界面并结束任务",
                               color: NSColor(srgbRed: 0.79,
                                              green: 0.14,
                                              blue: 0.18,
                                              alpha: 1),
                               action: #selector(endTaskAndClose))
        minimize.keyEquivalent = "\r"
        let stack = NSStackView(views: [icon, title, name, minimize, stop])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 10
        stack.setCustomSpacing(18,
                               after: name)
        stack.translatesAutoresizingMaskIntoConstraints = false
        let width = max(304, ceil(max(minimize.attributedTitle.size().width,
                                     stop.attributedTitle.size().width)) + 40)
        let sheet = NSPanel(contentRect: NSRect(x: 0,
                                                y: 0,
                                                width: width + 48,
                                                height: 280),
                            styleMask: [.titled],
                            backing: .buffered,
                            defer: false)
        sheet.title = title.stringValue
        sheet.titleVisibility = .hidden
        sheet.appearance = sender.appearance
        let content = sheet.contentView!
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: content.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 60),
            icon.heightAnchor.constraint(equalTo: icon.widthAnchor),
            minimize.widthAnchor.constraint(equalToConstant: width),
            stop.widthAnchor.constraint(equalTo: minimize.widthAnchor),
            name.widthAnchor.constraint(lessThanOrEqualTo: minimize.widthAnchor)
        ])
        closeSheet = sheet
        sender.beginSheet(sheet) { [weak self] result in
            guard let self else {
                return
            }
            self.closeSheet = nil
            if result == .OK {
                self.window.miniaturize(nil)
            } else if result == .stop {
                self.window.orderOut(nil)
            }
        }
        return false
    }

    // 蓝色后台按钮、黄色最小化按钮和 ⌘M 统一跟随窗口生命周期。
    func windowDidMiniaturize(_ notification: Notification) {
        guard backgroundItem == nil else {
            return
        }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        guard let button = item.button else {
            NSStatusBar.system.removeStatusItem(item)
            return
        }
        backgroundItem = item
        let icon = NSImage(systemSymbolName: "folder.badge.gearshape",
                           accessibilityDescription: nil) ?? NSImage(named: NSImage.folderName)
        button.image = icon?.withSymbolConfiguration(.init(pointSize: 16, weight: .medium)) ?? icon
        button.imagePosition = .imageOnly
        button.target = self
        button.action = #selector(restoreWindow)
        updateBackgroundLabel()
    }

    private func updateBackgroundLabel() {
        guard let button = backgroundItem?.button else {
            return
        }
        let label = [preferences.text("恢复窗口"), window.title, projectName].joined(separator: " · ")
        button.toolTip = label
        button.setAccessibilityLabel(label)
    }

    @objc private func restoreWindow() {
        guard let window, !requestedClose else {
            return
        }
        NSApp.activate(ignoringOtherApps: true)
        if window.isMiniaturized {
            window.deminiaturize(nil)
        }
        window.makeKeyAndOrderFront(nil)
        if child > 0 {
            focusTerminal()
        }
    }

    func applicationShouldHandleReopen(
        _ sender: NSApplication,
        hasVisibleWindows flag: Bool
    ) -> Bool {
        if !flag || window?.isMiniaturized == true {
            restoreWindow()
        }
        return true
    }

    private func removeBackgroundItem() {
        if let item = backgroundItem {
            NSStatusBar.system.removeStatusItem(item)
            backgroundItem = nil
        }
    }

    func windowDidDeminiaturize(_ notification: Notification) {
        removeBackgroundItem()
    }

    func windowWillClose(_ notification: Notification) {
        removeBackgroundItem()
        NSApp.terminate(nil)
    }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if finished || child <= 0 { return .terminateNow }
        window.performClose(nil)
        return .terminateCancel
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        finish(code: 1, error: preferences.text("终端") + " · " + error.localizedDescription)
    }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        finish(code: 1, error: preferences.text("终端") + " · " + error.localizedDescription)
    }
    func applicationWillTerminate(_ notification: Notification) {
        removeBackgroundItem()
        if let observer = localeObserver { NotificationCenter.default.removeObserver(observer) }
        if let observer = motionObserver { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
        animationTimer?.invalidate()
        eventsTimer?.invalidate()
        reader?.cancel()
        if master >= 0 { Darwin.close(master) }
        try? rawLog.close()
        let carrier = tools.deletingLastPathComponent()
        if carrier.lastPathComponent.hasPrefix("JobsFlutterTools-") { try? FileManager.default.removeItem(at: carrier) }
    }
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(navigationAction.request.url?.isFileURL == true ? .allow : .cancel)
    }
}

if CommandLine.arguments.count == 5 || (CommandLine.arguments.count == 6 && CommandLine.arguments[5] == "--rn"),
   CommandLine.arguments[1] == "--project", CommandLine.arguments[3] == "--tools" {
    let kind: SetupProjectKind = CommandLine.arguments.count == 6 ? .reactNative : .flutter
    do {
        let delegate = try SetupProjectWindow(project: CommandLine.arguments[2],
                                              tools: URL(fileURLWithPath: CommandLine.arguments[4], isDirectory: true),
                                              kind: kind)
        let application = NSApplication.shared
        ProcessInfo.processInfo.processName = kind.rawValue + " 项目配置"
        application.setActivationPolicy(.regular)
        application.delegate = delegate
        application.run()
    } catch {
        fputs("\(kind.rawValue) 配置窗口启动失败：\(error)\n", stderr)
        exit(1)
    }
} else {
    fputs("用法：SetupProjectWindow --project <绝对路径> --tools <工具目录> [--rn]\n", stderr)
    exit(2)
}
