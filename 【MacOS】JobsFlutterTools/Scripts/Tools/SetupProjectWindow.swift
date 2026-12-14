//
//  SetupProjectWindow.swift
//  JobsFlutterTools
//
//  Created by Jobs on 2026年10月28日，星期三.
//

import AppKit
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

private final class SetupHorizontalSplit: NSSplitView {
    override var dividerThickness: CGFloat { 14 }
    var didDragDivider: (() -> Void)?

    override func drawDivider(in rect: NSRect) {
        NSColor.windowBackgroundColor.setFill()
        rect.fill()
        NSColor.secondaryLabelColor.setFill()
        NSBezierPath(roundedRect: NSRect(x: rect.midX - 24, y: rect.midY - 2, width: 48, height: 4), xRadius: 2, yRadius: 2).fill()
    }

    override func mouseDown(with event: NSEvent) {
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
    static let languageNames = ["", "🇨🇳 简体中文", "🇹🇼 繁體中文", "🇨🇳 བོད་ཡིག", "🇬🇧 English", "🇯🇵 日本語", "🇫🇷 Français", "🇪🇸 Español", "🇩🇪 Deutsch", "🇷🇺 Русский", "🇰🇷 한국어"]

    static let themeKey = "flutterProjectSetupTheme"

    var theme: String {
        let stored = defaults.string(forKey: Self.themeKey) ?? defaults.string(forKey: "theme")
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
选择平台后开始配置。|選擇平台後開始設定。|སྟེགས་བུ་བདམས་ནས་འགོ་ཚུགས།|Select platforms to configure.|設定するプラットフォームを選択してください。|Sélectionnez les plateformes à configurer.|Selecciona las plataformas que quieras configurar.|Plattformen zur Einrichtung auswählen.|Выберите платформы для настройки.|설정할 플랫폼을 선택하세요.
开始配置|開始設定|སྒྲིག་འགོད་འགོ་ཚུགས།|Start setup|設定を開始|Configurer|Iniciar configuración|Einrichtung starten|Начать настройку|설정 시작
缺少平台目录|缺少平台目錄|སྟེགས་བུའི་དཀར་ཆག་མེད།|Platform folder missing|フォルダがありません|Dossier absent|Falta la carpeta|Plattformordner fehlt|Нет папки платформы|플랫폼 폴더 없음
待初始化|待初始化|འགོ་འཛུགས་དགོས།|Needs initialization|初期化が必要|À initialiser|Por inicializar|Initialisierung nötig|Нужна инициализация|초기화 필요
主题|主題|བརྗོད་གཞི།|Theme|テーマ|Thème|Tema|Design|Оформление|테마
语言|語言|སྐད་ཡིག|Language|言語|Langue|Idioma|Sprache|Язык|언어
跟随系统|跟隨系統|མ་ལག་དང་མཐུན་པ།|System|システム|Système|Sistema|System|Системный|시스템
浅色|淺色|ཁ་མདོག་སྐྱ་བོ།|Light|ライト|Clair|Claro|Hell|Светлая|라이트
深色|深色|ཁ་མདོག་ནག་པོ།|Dark|ダーク|Sombre|Oscuro|Dunkel|Тёмная|다크
液态玻璃|液態玻璃|གཤེར་གཟུགས་ཤེལ།|Liquid Glass|リキッドグラス|Verre liquide|Vidrio líquido|Flüssigglas|Жидкое стекло|리퀴드 글래스
构建|建置|བཟོ་སྐྲུན།|Build|ビルド|Build|Compilación|Build|Сборка|빌드
等待|等待|སྒུག་བཞིན།|Waiting|待機中|En attente|En espera|Ausstehend|Ожидание|대기
等待中|等待中|གདམ་ག་སྒུག་བཞིན།|Awaiting input|入力待ち|Saisie attendue|Esperando entrada|Warte auf Eingabe|Ждём ввода|입력 대기 중
工程待适配，已跳过鸿蒙构建|專案待適配，已略過鴻蒙建置|ལས་གཞི་མི་མཐུན་པས་ HarmonyOS སྐྲུན་རྒྱུ་བསྐྱུར།|Project needs a compatible SDK. HarmonyOS build skipped|プロジェクトの要件を満たさないため HarmonyOS ビルドをスキップしました|SDK incompatible avec le projet. Compilation HarmonyOS ignorée|El proyecto requiere un SDK compatible. Se omitió la compilación de HarmonyOS|Projekt benötigt kompatibles SDK. HarmonyOS-Build übersprungen|Проекту нужен совместимый SDK. Сборка HarmonyOS пропущена|프로젝트에 호환 SDK 필요. HarmonyOS 빌드 건너뜀
进行中|進行中|ལག་བསྟར་བཞིན།|Running|実行中|En cours|En curso|Läuft|В процессе|진행 중
成功|成功|ལེགས་གྲུབ།|Succeeded|成功|Réussi|Correcto|Erfolgreich|Успех|성공
失败|失敗|བསྒྲུབ་མ་ཐུབ།|Failed|失敗|Échec|Error|Fehlgeschlagen|Ошибка|실패
待处理|待處理|ཐག་གཅོད་བྱ་རྒྱུ།|Needs action|要対応|À traiter|Pendiente|Aktion nötig|Нужно действие|조치 필요
需用户处理|需使用者處理|བེད་སྤྱོད་པས་ཐག་གཅོད་དགོས།|Needs attention|対応が必要|Action requise|Requiere atención|Aktion nötig|Нужно действие|조치 필요
打开日志|打開日誌|ཉིན་ཐོ་ཁ་ཕྱེ།|Open logs|ログを開く|Ouvrir les journaux|Abrir registros|Protokolle öffnen|Открыть журнал|로그 열기
取消任务|取消任務|ལས་ཀ་ཕྱིར་འཐེན།|Cancel task|タスクを中止|Annuler la tâche|Cancelar tarea|Aufgabe abbrechen|Отменить задачу|작업 취소
继续任务|繼續任務|ལས་ཀ་མུ་མཐུད།|Continue task|続行|Continuer|Continuar|Fortfahren|Продолжить|계속
取消并关闭|取消並關閉|ཕྱིར་འཐེན་བྱས་ནས་ཁ་རྒྱག|Cancel and close|中止して閉じる|Annuler et fermer|Cancelar y cerrar|Abbrechen und schließen|Отменить и закрыть|취소하고 닫기
终端|終端|མཐའ་སྣེ།|Terminal|ターミナル|Terminal|Terminal|Terminal|Терминал|터미널
平台工具链|平台工具鏈|སྟེགས་བུའི་ལག་ཆ།|Platform tools|プラットフォームツール|Outils de plateforme|Herramientas de plataforma|Plattformwerkzeuge|Инструменты платформы|플랫폼 도구
Gradle 分发|Gradle 散發|Gradle འགྲེམ་སྤེལ།|Gradle distribution|Gradle 配布|Distribution Gradle|Distribución de Gradle|Gradle-Distribution|Дистрибутив Gradle|Gradle 배포
依赖与插件|相依套件與外掛|བརྟེན་ཆས་དང་ཁ་སྣོན།|Dependencies|依存関係|Dépendances|Dependencias|Abhängigkeiten|Зависимости|종속 항목
设备与运行条件|裝置與執行條件|སྒྲིག་ཆས་དང་འཁོར་རྒྱུག་ཆ་རྐྱེན།|Device readiness|デバイスの準備|État des appareils|Disponibilidad del dispositivo|Gerätebereitschaft|Готовность устройств|기기 준비 상태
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
在下方终端按回车查询。用方向键选版本，回车安装；安装后自动复检。|在下方終端按 Enter 查詢。用方向鍵選版本，按 Enter 安裝；安裝後自動複檢。|འོག་གི་མཐའ་སྣེར་ Enter མནན་ནས་འཚོལ། མདའ་རྟགས་ཀྱིས་པར་གཞི་འདེམས་ནས་ Enter མནན་ཏེ་སྒྲིག་འཇུག་བྱོས། དེ་ནས་རང་འགུལ་ཁྱད་ཆོས་ཞིབ་བཤེར་བྱེད།|Press Enter in the terminal to search. Choose a version with the arrow keys and press Enter to install. Setup checks it automatically.|下の端末で Enter を押して検索します。矢印キーで選び、Enter でインストールすると、自動で再検証します。|Appuyez sur Entrée dans le terminal pour rechercher. Choisissez une version avec les flèches et validez avec Entrée. La vérification reprend automatiquement.|Pulsa Intro en la terminal para buscar. Elige una versión con las flechas y pulsa Intro para instalarla. Se comprobará automáticamente.|Im Terminal mit der Eingabetaste suchen. Mit den Pfeiltasten eine Version wählen und mit der Eingabetaste installieren. Danach wird sie automatisch geprüft.|Нажмите Enter в терминале для поиска. Выберите версию стрелками и нажмите Enter для установки. Затем она будет проверена автоматически.|아래 터미널에서 Enter를 눌러 검색하세요. 방향키로 버전을 선택하고 Enter로 설치하면 자동으로 다시 검사합니다.
重新检查时，配置工具会筛选兼容的鸿蒙正式版。|重新檢查時，設定工具會篩選相容的鴻蒙正式版。|བསྐྱར་ཞིབ་བྱེད་སྐབས་སྒྲིག་ཆས་ཀྱིས་མཐུན་པའི་ HarmonyOS པར་གཞི་བརྟན་པོ་འཚོལ།|Run the check again to search for compatible stable HarmonyOS releases.|再確認すると、互換性のある HarmonyOS 安定版が検索されます。|Relancez la vérification pour rechercher les versions stables de HarmonyOS compatibles.|Repite la comprobación para buscar versiones estables compatibles de HarmonyOS.|Die Prüfung erneut starten, um kompatible stabile HarmonyOS-Versionen zu suchen.|Повторите проверку для поиска совместимых стабильных версий HarmonyOS.|다시 검사하면 호환되는 HarmonyOS 안정 버전을 검색합니다.
此步骤没有提供具体原因。|此步驟未提供具體原因。|རྒྱུ་མཚན་ཞིབ་ཕྲ་བཀོད་མེད།|This step did not report a specific cause.|このステップに詳細な理由はありません。|Cette étape n’a pas précisé la cause.|Este paso no indicó una causa concreta.|Dieser Schritt hat keine konkrete Ursache gemeldet.|Шаг не сообщил точную причину.|이 단계에서 구체적인 원인을 보고하지 않았습니다.
如果只需配置环境，到这里就完成了。要验证启动，请选择设备并运行项目。|如果只需設定環境，到這裡就完成了。要驗證啟動，請選擇裝置並執行專案。|ཁོར་ཡུག་སྒྲིག་ཚར། ཚོད་ལྟར་སྒྲིག་ཆས་འདེམས་ནས་ལས་གཞི་སྒུལ།|Setup is complete if you only wanted to prepare the environment. Select a device and run the project to verify launch.|環境準備は完了です。起動を確認するにはデバイスを選び、プロジェクトを実行してください。|La préparation est terminée. Pour tester le lancement, choisissez un appareil et exécutez le projet.|El entorno está preparado. Para verificar el inicio, elija un dispositivo y ejecute el proyecto.|Die Umgebung ist vorbereitet. Zum Starttest ein Gerät wählen und das Projekt ausführen.|Среда подготовлена. Для проверки запуска выберите устройство и запустите проект.|환경 준비가 끝났습니다. 실행을 확인하려면 기기를 선택하고 프로젝트를 실행하세요.
在 DevEco Studio 的终端运行 hdc -v。若找不到命令，请在 SDK Manager 检查 Toolchains。要连接设备，再运行 hdc list targets，并在设备上确认调试授权。|在 DevEco Studio 終端執行 hdc -v。若找不到指令，請在 SDK Manager 檢查 Toolchains。連接裝置時執行 hdc list targets，並在裝置上確認偵錯授權。|DevEco Studio ནང་ hdc -v སྒུལ། མ་རྙེད་ན SDK Manager ནང་ Toolchains ཞིབ་བཤེར་བྱོས། སྒྲིག་ཆས་མཐུད་སྐབས hdc list targets སྒུལ་ནས་ཆོག་མཆན་གནོན།|Run hdc -v in the DevEco Studio terminal. If the command is missing, check Toolchains in SDK Manager. To connect a device, run hdc list targets and approve debugging on the device.|DevEco Studio の端末で hdc -v を実行します。見つからない場合は SDK Manager の Toolchains を確認します。実機では hdc list targets を実行し、デバッグを許可してください。|Exécutez hdc -v dans le terminal de DevEco Studio. Si la commande est introuvable, vérifiez Toolchains dans SDK Manager. Pour connecter un appareil, exécutez hdc list targets et autorisez le débogage sur l’appareil.|Ejecute hdc -v en el terminal de DevEco Studio. Si no está disponible, revise Toolchains en SDK Manager. Para conectar un dispositivo, ejecute hdc list targets y autorice la depuración en él.|Im DevEco-Studio-Terminal hdc -v ausführen. Fehlt der Befehl, Toolchains im SDK Manager prüfen. Zum Verbinden hdc list targets ausführen und Debugging am Gerät erlauben.|В терминале DevEco Studio выполните hdc -v. Если команды нет, проверьте Toolchains в SDK Manager. Для подключения выполните hdc list targets и разрешите отладку на устройстве.|DevEco Studio 터미널에서 hdc -v를 실행하세요. 명령이 없으면 SDK Manager의 Toolchains를 확인하세요. 기기를 연결하려면 hdc list targets를 실행하고 기기에서 디버깅을 허용하세요.
在目标平台的 IDE 中检查应用标识、签名团队和设备授权，然后重新执行启动验证。|在目標平台 IDE 檢查應用識別碼、簽署團隊和裝置授權，再次驗證啟動。|IDE ནང་མཉེན་ཆས་ཀྱི་ངོ་རྟགས་དང་མཚན་རྟགས། སྒྲིག་ཆས་ཀྱི་ཆོག་མཆན་བཤེར་ནས་ཡང་སྒུལ།|Check the app ID, signing team and device authorization in the target IDE, then retry launch.|対象 IDE でアプリ ID、署名チーム、デバイスの許可を確認して再実行してください。|Vérifiez l’identifiant, l’équipe de signature et l’autorisation de l’appareil dans l’IDE, puis relancez.|Revise el identificador, el equipo de firma y la autorización del dispositivo en el IDE y vuelva a iniciar.|App-ID, Signaturteam und Gerätefreigabe in der IDE prüfen und erneut starten.|В IDE проверьте ID приложения, команду подписи и доступ к устройству. Повторите запуск.|IDE에서 앱 ID, 서명 팀과 기기 권한을 확인한 뒤 다시 실행하세요.
打开 Xcode 完成首次组件安装并查看许可提示，再重试这个 Apple 平台。|開啟 Xcode 安裝首次啟動元件並查看授權提示，再重試此 Apple 平台。|Xcode ཁ་ཕྱེ་ནས་ལྷུ་ལག་སྒྲིག་འཇུག་དང་ཆོག་མཆན་བཤེར།|Open Xcode, finish installing its first-launch components and review the license prompt, then retry the Apple target.|Xcode で初回コンポーネントとライセンスを確認してから再試行します。|Ouvrez Xcode, terminez l’installation initiale et consultez la licence avant de réessayer.|Abra Xcode, termine la instalación inicial y revise la licencia antes de reintentar.|In Xcode Erstinstallation abschließen und Lizenz prüfen, dann das Apple-Ziel erneut versuchen.|В Xcode завершите начальную установку и ознакомьтесь с лицензией, затем повторите попытку.|Xcode에서 최초 구성 요소 설치와 라이선스 확인을 마친 뒤 다시 시도하세요.
启动目标平台的模拟器，或连接并授权真机，然后刷新设备列表。|啟動目標平台的模擬器，或連接並授權實機，再重新整理裝置列表。|ལད་ཟློས་འཕྲུལ་ཆས་སྒུལ། ཡང་ན་སྒྲིག་ཆས་མཐུད་ནས་ཆོག་མཆན་སྤྲོད། ཐོ་གཞུང་གསར་བརྗེ་བྱོས།|Start a simulator or connect and authorize a device, then refresh the device list.|シミュレータを起動するか実機を接続して許可し、デバイス一覧を更新してください。|Démarrez un simulateur ou connectez et autorisez un appareil, puis actualisez la liste.|Inicie un simulador o conecte y autorice un dispositivo. Actualice la lista.|Simulator starten oder ein Gerät verbinden und freigeben, dann die Geräteliste aktualisieren.|Запустите симулятор или подключите устройство и разрешите отладку, затем обновите список.|시뮬레이터를 시작하거나 기기를 연결해 승인한 뒤 목록을 새로 고치세요.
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

    var waiting: Bool {
        pausedAt != nil
    }

    var now: TimeInterval {
        (pausedAt ?? ProcessInfo.processInfo.systemUptime) - excluded
    }

    mutating func setWaiting(_ waiting: Bool) {
        guard waiting != self.waiting else {
            return
        }
        let uptime = ProcessInfo.processInfo.systemUptime
        if let pausedAt {
            excluded += uptime - pausedAt
        }
        pausedAt = waiting ? uptime : nil
    }
}

private struct SetupClock {
    let start: TimeInterval
    var end: TimeInterval?

    func elapsed(at now: TimeInterval) -> String {
        let seconds = max(0, Int((end ?? now) - start))
        return String(format: "%02d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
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
        guard let cell, let first = stringValue.first, let font else { return }
        let rect = cell.drawingRect(forBounds: bounds)
        let attributes: [NSAttributedString.Key: Any] = [.font: font]
        let textWidth = (stringValue as NSString).size(withAttributes: attributes).width
        // 装饰点单独绘制，不参与居中文本的宽度计算。
        if dots > 0 {
            let dot = "." as NSString
            let size = dot.size(withAttributes: attributes)
            let x = ceil(rect.midX + textWidth / 2) + 1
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
        let x = max(rect.minX, rect.midX - textWidth / 2) + markerWidth / 2
        SetupPulse.draw(at: NSPoint(x: x, y: rect.midY), time: time,
                        innerRadius: 3.5, outerRadius: 6.2, color: .controlAccentColor)
    }
}

private final class SetupRoute: NSView {
    var pulseTime: TimeInterval? {
        didSet { if pulseTime != oldValue { needsDisplay = true } }
    }
    var times: [String] = [] { didSet { needsDisplay = true } }
    var showsNames = true
    var stationColumns: [NSView] = []

    var showsPlatformFlow = false
    var isSinglePlatform: Bool {
        showsNames && stops.count == 1
    }
    private let platformTitleFont = NSFont.systemFont(ofSize: 20, weight: .semibold)
    private let platformTimeFont = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)

    // 标题、状态和计时作为一组居中；为运行波纹预留固定宽度。
    private var platformHeader: (title: NSRect, dot: NSPoint, time: NSRect) {
        let titleSize = ((stops.first?.name ?? "") as NSString).size(withAttributes: [.font: platformTitleFont])
        let timeSize = ((times.first ?? "—") as NSString).size(withAttributes: [.font: platformTimeFont])
        let titleWidth = ceil(titleSize.width)
        let timeWidth = ceil(timeSize.width)
        let x = (bounds.width - titleWidth - 32 - timeWidth) / 2
        let title = NSRect(x: x, y: bounds.midY - ceil(titleSize.height) / 2,
                           width: titleWidth, height: ceil(titleSize.height))
        let time = NSRect(x: title.maxX + 32, y: bounds.midY - ceil(timeSize.height) / 2,
                          width: timeWidth, height: ceil(timeSize.height))
        return (title, NSPoint(x: title.maxX + 16, y: bounds.midY), time)
    }

    // 只让波峰沿已经接通的绿色区段前进，到当前运行站为止。
    var platformFlow: (segments: Range<Int>, band: NSRect)? {
        guard showsPlatformFlow,
              let time = pulseTime,
              let destination = stops.firstIndex(where: { $0.state == "running" }) else {
            return nil
        }
        var origin = destination
        while origin > 0, stops[origin - 1].state == "succeeded" {
            origin -= 1
        }
        guard origin < destination else { return nil }

        let left = stationCenterX(at: origin) + 8
        let right = stationCenterX(at: destination) - 8
        let length = right - left
        guard length > 0 else { return nil }
        let width = min(152, length * 0.32)
        let fraction = CGFloat(time.truncatingRemainder(dividingBy: 2.8) / 2.8)
        let x = left - width + (length + width) * fraction
        let band = NSRect(x: x, y: stationCenterY - 1.75, width: width, height: 3.5)
        return (origin..<destination, band)
    }

    private static func flowGradient(_ crest: NSColor) -> NSGradient {
        NSGradient(colors: [crest.withAlphaComponent(0),
                            crest.withAlphaComponent(0.16),
                            crest.withAlphaComponent(0.58),
                            crest,
                            crest.withAlphaComponent(0)])!
    }

    private static let darkFlow = flowGradient(NSColor(srgbRed: 0.73,
                                                       green: 1.0,
                                                       blue: 0.82,
                                                       alpha: 1.0))
    private static let lightFlow = flowGradient(NSColor(srgbRed: 0.01,
                                                        green: 0.38,
                                                        blue: 0.21,
                                                        alpha: 1.0))

    private func drawFlow(
        _ band: NSRect,
        between left: CGFloat,
        and right: CGFloat
    ) {
        let track = NSRect(x: left, y: band.minY, width: right - left, height: band.height)
        let visible = band.intersection(track)
        guard !visible.isEmpty else { return }
        let isDark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let gradient = isDark ? Self.darkFlow : Self.lightFlow
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(rect: visible).addClip()
        gradient.draw(from: NSPoint(x: band.minX, y: band.midY),
                      to: NSPoint(x: band.maxX, y: band.midY),
                      options: [])
        NSGraphicsContext.restoreGraphicsState()
    }

    func stationCenterX(at index: Int) -> CGFloat {
        if isSinglePlatform { return platformHeader.dot.x }
        if stationColumns.indices.contains(index) {
            let column = stationColumns[index]
            return convert(column.bounds, from: column).midX
        }
        return bounds.minX + bounds.width * (CGFloat(index) + 0.5) / CGFloat(max(1, stops.count))
    }

    var stationCenterY: CGFloat {
        showsNames && !isSinglePlatform ? bounds.maxY - 37 : bounds.midY
    }

    func stationTitleRect(at index: Int) -> NSRect {
        if isSinglePlatform { return platformHeader.title }
        let width = bounds.width / CGFloat(max(1, stops.count))
        return NSRect(x: stationCenterX(at: index) - width / 2, y: bounds.maxY - 18, width: width, height: 18)
    }

    var stops: [(name: String, state: String)] = [] {
        didSet { needsDisplay = true }
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard !stops.isEmpty else { return }
        let spacing = bounds.width / CGFloat(stops.count)
        let centerY = stationCenterY
        let flow = platformFlow
        for (index, stop) in stops.enumerated() {
            let center = NSPoint(x: stationCenterX(at: index), y: centerY)
            let color: NSColor
            switch stop.state {
            case "running": color = .controlAccentColor
            case "succeeded": color = .systemGreen
            case "failed": color = .systemRed
            case "attention": color = .systemOrange
            default: color = .tertiaryLabelColor
            }
            if index + 1 < stops.count {
                let segment = NSBezierPath()
                segment.move(to: NSPoint(x: center.x + 8, y: centerY))
                segment.line(to: NSPoint(x: stationCenterX(at: index + 1) - 8, y: centerY))
                segment.lineWidth = 2
                (stop.state == "succeeded" ? NSColor.systemGreen : .separatorColor).setStroke()
                segment.stroke()
                if let flow, flow.segments.contains(index) {
                    drawFlow(flow.band,
                             between: center.x + 8,
                             and: stationCenterX(at: index + 1) - 8)
                }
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
            guard showsNames else { continue }
            if isSinglePlatform {
                let header = platformHeader
                (stop.name as NSString).draw(in: header.title,
                                             withAttributes: [.font: platformTitleFont, .foregroundColor: NSColor.labelColor])
                ((times.first ?? "—") as NSString).draw(in: header.time,
                                                       withAttributes: [.font: platformTimeFont, .foregroundColor: color])
                continue
            }
            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .center
            (stop.name as NSString).draw(in: stationTitleRect(at: index),
                                         withAttributes: [.font: NSFont.systemFont(ofSize: 12, weight: stop.state == "running" ? .semibold : .regular),
                                                          .foregroundColor: NSColor.labelColor, .paragraphStyle: paragraph])
            if times.indices.contains(index) {
                (times[index] as NSString).draw(in: NSRect(x: center.x - spacing / 2, y: 0, width: spacing, height: 14),
                                                withAttributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 10, weight: .regular),
                                                                 .foregroundColor: color, .paragraphStyle: paragraph])
            }
        }
    }
}


// 沿用原生按钮的键盘和辅助功能，绘制同一枚开关的待机、执行和按下状态。
private final class SetupPowerButton: NSButton {
    var running = false {
        didSet {
            needsDisplay = true
        }
    }

    private var face: NSRect {
        let inset = bounds.width * 0.095
        return bounds.insetBy(dx: inset, dy: inset)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        return NSBezierPath(ovalIn: face).contains(local) ? super.hitTest(point) : nil
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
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
        shadow.shadowBlurRadius = diameter * (pressed ? 0.025 : 0.09)
        shadow.shadowOffset = NSSize(width: 0, height: -diameter * 0.025)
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

        let ink = running ? NSColor.systemRed : NSColor.labelColor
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
    private let platforms = [("android", "Android"), ("ios", "iOS"), ("macos", "MacOS"), ("web", "Web"), ("ohos", "HarmonyOS")]
    private let picker = NSStackView()
    private let toggle = NSButton()
    private let start = SetupPowerButton()
    private lazy var powerSize = start.widthAnchor.constraint(equalToConstant: 142)
    private lazy var projectLabel: NSTextField = {
        let label = NSTextField(labelWithString: projectName)
        label.font = .systemFont(ofSize: 16, weight: .medium)
        label.textColor = .secondaryLabelColor
        label.lineBreakMode = .byTruncatingMiddle
        label.maximumNumberOfLines = 1
        label.toolTip = project
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return label
    }()
    private let themes = NSPopUpButton()
    private let languages = NSPopUpButton()
    private let footerHint = NSTextField(labelWithString: "")
    private let logs = NSButton()
    private let route = SetupRoute()
    private var platformRouteHeight: NSLayoutConstraint?
    private var targetButtons: [String: NSButton] = [:]
    private var availableTargets: Set<String> = []
    private var existingTargets: Set<String> = []
    private var targetOrder: [String] = []
    private let phaseRoute = SetupRoute()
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
    private var hasStarted = false
    private var finalCode = 0
    private var finalError: String?
    private var localeObserver: NSObjectProtocol?
    private var glassBackdrop: SetupGlassBackdrop!
    private var window: NSWindow!
    private var web: WKWebView!
    private var split: SetupHorizontalSplit!
    private var summary: NSTextField!
    private var heading: NSTextField!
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
    private var statusLabels: [String: NSTextField] = [:]
    private var states: [String: String] = [:]
    private var master: Int32 = -1
    private var child: pid_t = 0
    private var reader: DispatchSourceRead?
    private var rawLog: FileHandle!
    private var eventsTimer: Timer?
    private var motionObserver: NSObjectProtocol?
    private var cancellationRequested = false
    private var reduceMotionEnabled: () -> Bool = { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    private var animationTimer: Timer?
    private var dotCount = 0
    private var manuallySizedMilestones = false
    private var eventsOffset: UInt64 = 0
    private var eventsBuffer = Data()
    private var finished = false
    private var requestedClose = false
    private let phases = [("flutter", "Flutter SDK"), ("java", "Java SDK"), ("platforms", "平台工具链"), ("gradle", "Gradle 分发"), ("pub", "依赖与插件"), ("readiness", "设备与运行条件")]

    init(
        project: String,
        tools: URL,
        defaults: UserDefaults = UserDefaults(suiteName: "com.jobs.finderextensions.managementpanel.preferences")!
    ) throws {
        preferences = SetupPreferences(defaults: defaults)
        self.project = project
        self.tools = tools
        let versionData = try Data(contentsOf: tools.appendingPathComponent("SetupVersion.json"))
        toolVersion = try JSONDecoder().decode(SetupVersion.self, from: versionData)
        guard toolVersion.version.range(of: #"^[0-9]+\.[0-9]+\.[0-9]+$"#, options: .regularExpression) != nil,
              toolVersion.build.range(of: #"^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$"#, options: .regularExpression) != nil else {
            throw NSError(domain: "JobsFlutterSetup", code: 3, userInfo: [NSLocalizedDescriptionKey: "随包SetupVersion.json版本格式无效，请重新取得完整工具包。"])
        }
        var template = Array(FileManager.default.temporaryDirectory.appendingPathComponent("JobsFlutterSetup-XXXXXX").path.utf8CString)
        guard let path = mkdtemp(&template) else {
            throw NSError(domain: "JobsFlutterSetup", code: 1, userInfo: [NSLocalizedDescriptionKey: "无法创建私有会话目录。"])
        }
        session = URL(fileURLWithPath: String(cString: path), isDirectory: true)
        super.init()
        let log = session.appendingPathComponent("terminal.raw.log")
        guard FileManager.default.createFile(atPath: log.path, contents: nil, attributes: [.posixPermissions: 0o600]) else {
            throw NSError(domain: "JobsFlutterSetup", code: 2, userInfo: [NSLocalizedDescriptionKey: "无法创建终端日志。"])
        }
        rawLog = try FileHandle(forWritingTo: log)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildWindow()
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

    private var selectedTargets: [String] {
        platforms.compactMap { id, _ in
            targetButtons[id]?.state == .on && availableTargets.contains(id) ? id : nil
        }
    }

    private func platformName(_ id: String) -> String {
        platforms.first { $0.0 == id }?.1 ?? id
    }

    private func hasPlatformDirectory(_ id: String) -> Bool {
        let path = URL(fileURLWithPath: project).appendingPathComponent(id)
        guard let info = try? path.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]) else { return false }
        return info.isDirectory == true && info.isSymbolicLink != true
    }

    private func stateSymbol(_ state: String) -> String {
        let symbols = ["pending": "○", "running": "◉", "succeeded": "✓", "failed": "✕", "attention": "!"]
        return symbols[state] ?? "○"
    }

    private func statusName(_ state: String) -> String {
        let names = ["pending": "等待", "running": "进行中", "succeeded": "成功", "failed": "失败", "attention": "需用户处理"]
        return preferences.text(names[state] ?? "等待")
    }

    private func platformPicker() -> NSStackView {
        picker.orientation = .vertical
        picker.alignment = .leading
        picker.spacing = 3
        for (id, name) in platforms {
            let exists = hasPlatformDirectory(id)
            if exists {
                existingTargets.insert(id)
                availableTargets.insert(id)
            } else if id == "ohos" {
                let location = URL(fileURLWithPath: project).appendingPathComponent(id).path
                var info = stat()
                if lstat(location, &info) != 0 && errno == ENOENT {
                    availableTargets.insert(id)
                }
            }
            let box = NSButton(checkboxWithTitle: name, target: self, action: #selector(selectionChanged))
            box.state = .off
            box.isEnabled = availableTargets.contains(id)
            targetButtons[id] = box
            picker.addArrangedSubview(box)
        }
        toggle.target = self
        toggle.action = #selector(togglePicker)
        start.target = self
        start.action = #selector(startSelection)
        toggle.imagePosition = .imageLeading
        toggle.imageScaling = .scaleNone
        start.isBordered = false
        start.setButtonType(.momentaryChange)
        let choices = NSStackView(views: [toggle, picker])
        choices.orientation = .vertical
        choices.alignment = .leading
        choices.spacing = 4
        let margin = NSView()
        let controls = NSStackView(views: [choices, NSView(), start, margin])
        controls.orientation = .horizontal
        controls.alignment = .centerY
        controls.spacing = 0
        NSLayoutConstraint.activate([
            powerSize,
            start.heightAnchor.constraint(equalTo: start.widthAnchor),
            margin.widthAnchor.constraint(equalTo: controls.widthAnchor, multiplier: 0.09)
        ])
        let top = NSStackView(views: [controls, route])
        top.orientation = .vertical
        top.alignment = .leading
        top.spacing = 4
        controls.widthAnchor.constraint(equalTo: top.widthAnchor).isActive = true
        route.widthAnchor.constraint(equalTo: top.widthAnchor).isActive = true
        platformRouteHeight = route.heightAnchor.constraint(equalToConstant: 70)
        platformRouteHeight?.isActive = true
        route.showsPlatformFlow = true
        route.setAccessibilityElement(true)
        route.setAccessibilityRole(.group)
        return top
    }

    @objc private func togglePicker() {
        picker.isHidden.toggle()
        refreshControls()
    }

    @objc private func selectionChanged() {
        refreshControls()
    }

    private func refreshControls() {
        let chosen = targetOrder.isEmpty ? selectedTargets : targetOrder
        for (id, name) in platforms {
            let missing = existingTargets.contains(id) ? "" : " · " + preferences.text(availableTargets.contains(id) ? "待初始化" : "缺少平台目录")
            targetButtons[id]?.title = name + missing
            targetButtons[id]?.isEnabled = !hasStarted && !finished && availableTargets.contains(id)
        }
        toggle.title = preferences.text("平台") + " (\(chosen.count))"
        let arrow = picker.isHidden ? "chevron.right" : "chevron.down"
        let config = NSImage.SymbolConfiguration(pointSize: 15, weight: .bold)
        toggle.image = NSImage(systemSymbolName: arrow, accessibilityDescription: nil)?
            .withSymbolConfiguration(config)
        toggle.setAccessibilityExpanded(!picker.isHidden)
        powerSize.constant = picker.isHidden ? 64 : 142
        start.running = hasStarted && !finished
        start.isEnabled = !finished && !cancellationRequested &&
            (hasStarted ? child > 0 : terminalReady && !chosen.isEmpty)
        start.title = preferences.text(start.running ? "取消任务" : "开始配置")
        start.toolTip = start.running ? start.title + " (Ctrl+C)" : start.title
        start.setAccessibilityLabel(start.title)
        let stops = chosen.map { id in (name: platformName(id), state: targetStates[id] ?? "pending") }
        route.stops = stops
        platformRouteHeight?.constant = route.isSinglePlatform ? 42 : 70
        route.isHidden = !hasStarted
        route.setAccessibilityLabel(stops.map { $0.name + " " + activityName($0.state) }.joined(separator: ", "))
        refreshClocks()
    }

    private func refreshClocks() {
        let now = programTime.now
        route.times = targetOrder.map { targetClocks[$0]?.elapsed(at: now) ?? "—" }
        for id in stageOrder where states[id] == "running" { renderStatus(id) }
    }

    @objc private func startSelection() {
        if hasStarted {
            cancelTask()
            return
        }
        guard terminalReady, !selectedTargets.isEmpty, !hasStarted, !finished else { return }
        targetOrder = selectedTargets
        hasStarted = true
        milestoneScroll.isHidden = false
        let contentSize = window.contentView?.bounds.size ?? .zero
        window.minSize = NSSize(width: 800, height: 560)
        if contentSize.height < 650 {
            let top = window.frame.maxY
            let height = min(760, (window.screen?.visibleFrame.height ?? 800) - 64)
            window.setContentSize(NSSize(width: contentSize.width, height: height))
            window.setFrameTopLeftPoint(NSPoint(x: window.frame.minX, y: top))
        }
        picker.isHidden = true
        do {
            try startPTY(cols: terminalSize.cols, rows: terminalSize.rows)
            web.evaluateJavaScript("window.focusPTY()")
        } catch { finish(code: 1, error: error.localizedDescription) }
        refreshControls()
        fitMilestonesToContent()
    }

    @objc private func preferenceChanged(_ sender: NSPopUpButton) {
        let value = sender.selectedItem?.representedObject as? String ?? "system"
        preferences.defaults.set(value, forKey: sender === languages ? "language" : SetupPreferences.themeKey)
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
        heading.stringValue = "Flutter " + text("项目配置")
        window.title = heading.stringValue
        logs.toolTip = "v\(toolVersion.version) · \(text("构建")) \(toolVersion.build)"
        fillMenu(themes, [("system", "◐ " + text("跟随系统")), ("light", "☀ " + text("浅色")), ("dark", "☾ " + text("深色")), ("liquidGlass", text("液态玻璃"))], theme)
        let languageChoices = zip(SetupPreferences.languages, SetupPreferences.languageNames).map { ($0.0, $0.0 == "system" ? "🌐 " + text("跟随系统") : $0.1) }
        fillMenu(languages, languageChoices, preferences.defaults.string(forKey: "language") ?? "system")
        for (menu, key) in [(themes, "主题"), (languages, "语言")] {
            menu.toolTip = text(key)
            menu.setAccessibilityLabel(text(key))
            menu.target = self
            menu.action = #selector(preferenceChanged(_:))
        }
        // Re-label existing nodes in place; replaying events would change the current phase.
        for (id, name) in phases { phaseTitles[id]?.stringValue = text(name) }
        for id in stageOrder { renderStatus(id) }
        if let id = summaryEventID, !finished { renderSummary(id) }
        if !hasStarted && !finished {
            summary.stringValue = text("选择平台后开始配置。")
        } else if hasStarted && activeTarget == nil && !finished {
            summary.stringValue = activityName("running")
        }
        if finished { summary.stringValue = finishMessage() }
        footerHint.stringValue = text("终端")
        logs.title = text("打开日志")
        split.toolTip = text("平台") + " ↕ " + text("终端")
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
        if finalCode == 65, targetStates["ohos"] == "attention" {
            if harmonyReceipt?.title == "暂无兼容正式版" {
                return "HarmonyOS · " + preferences.text("暂无兼容正式版")
            }
            return "HarmonyOS · " + preferences.text("SDK 版本不兼容")
        }
        return "\(preferences.text("配置已结束")) · \(preferences.text("退出码")) \(finalCode)"
    }

    private func resetPhases() {
        for group in columns.values {
            for node in group.arrangedSubviews {
                group.removeArrangedSubview(node)
                node.removeFromSuperview()
            }
        }
        guidancePopover?.close()
        attentionButtons.removeAll()
        summaryEventID = nil
        statusLabels.removeAll()
        states.removeAll()
        stageOrder.removeAll()
        phaseClocks.removeAll()
        displayedEvents.removeAll()
        shownVersions.removeAll()
        for (id, name) in phases {
            update(SetupEvent(id: id, parent: nil, title: name, state: "pending", message: nil))
        }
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
        heading = NSTextField(labelWithString: "Flutter 项目配置")
        heading.font = .boldSystemFont(ofSize: 24)
        let header = NSStackView(views: [heading, projectLabel, themes, languages])
        header.spacing = 12
        header.distribution = .fill
        header.orientation = .horizontal
        header.alignment = .firstBaseline
        summary = NSTextField(labelWithString: "")
        summary.lineBreakMode = .byTruncatingTail
        summary.maximumNumberOfLines = 1
        summary.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        summary.font = .systemFont(ofSize: 12)
        summary.textColor = .secondaryLabelColor
        let selector = platformPicker()
        milestoneScroll = NSScrollView()
        milestoneScroll.hasHorizontalScroller = true
        milestoneScroll.hasVerticalScroller = true
        milestoneScroll.autohidesScrollers = true
        milestoneScroll.borderType = .noBorder
        milestoneScroll.backgroundColor = .controlBackgroundColor
        milestoneScroll.wantsLayer = true
        milestoneScroll.layer?.cornerRadius = 8
        let line = NSStackView()
        line.orientation = .horizontal
        line.alignment = .top
        line.spacing = 0
        line.distribution = .fillEqually
        line.edgeInsets = NSEdgeInsets(top: 0, left: 0, bottom: 10, right: 0)
        let titles = NSStackView()
        titles.orientation = .horizontal
        titles.distribution = .fillEqually
        titles.spacing = 0
        for phase in phases {
            let (id, name) = phase
            let title = NSTextField(labelWithString: name)
            title.font = .boldSystemFont(ofSize: 13)
            title.alignment = .center
            title.lineBreakMode = .byTruncatingTail
            titles.addArrangedSubview(title)
            phaseTitles[id] = title
            let column = NSStackView()
            column.orientation = .vertical
            column.alignment = .centerX
            column.spacing = 4
            column.distribution = .fill
            column.setHuggingPriority(.required, for: .vertical)
            column.widthAnchor.constraint(greaterThanOrEqualToConstant: 146).isActive = true
            line.addArrangedSubview(column)
            columns[id] = column
            update(SetupEvent(id: id, parent: nil, title: name, state: "pending", message: nil))
        }
        phaseRoute.stationColumns = phases.compactMap { columns[$0.0] }
        phaseRoute.showsNames = false
        phaseRoute.heightAnchor.constraint(equalToConstant: 34).isActive = true
        let diagram = SetupPhaseStack(views: [titles, phaseRoute, line])
        diagram.orientation = .vertical
        diagram.spacing = 0
        diagram.alignment = .leading
        diagram.translatesAutoresizingMaskIntoConstraints = false
        titles.widthAnchor.constraint(equalTo: line.widthAnchor).isActive = true
        phaseRoute.widthAnchor.constraint(equalTo: line.widthAnchor).isActive = true
        milestoneScroll.documentView = diagram
        line.translatesAutoresizingMaskIntoConstraints = false
        diagram.heightAnchor.constraint(greaterThanOrEqualTo: milestoneScroll.contentView.heightAnchor).isActive = true
        diagram.widthAnchor.constraint(equalTo: line.widthAnchor).isActive = true
        let viewportWidth = diagram.widthAnchor.constraint(equalTo: milestoneScroll.contentView.widthAnchor)
        viewportWidth.priority = .defaultHigh
        viewportWidth.isActive = true
        diagram.widthAnchor.constraint(greaterThanOrEqualTo: milestoneScroll.contentView.widthAnchor).isActive = true
        let config = WKWebViewConfiguration()
        config.userContentController.add(self, name: "pty")
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        let terminal = SetupTerminalView(frame: .zero, configuration: config)
        terminal.appearanceChanged = { [weak self] in self?.applyTerminalAppearance() }
        web = terminal
        web.navigationDelegate = self
        web.loadFileURL(tools.appendingPathComponent("SetupGUIAssets/terminal.html"), allowingReadAccessTo: tools.appendingPathComponent("SetupGUIAssets", isDirectory: true))
        footerHint.font = .systemFont(ofSize: 11)
        footerHint.textColor = .secondaryLabelColor
        logs.target = self
        logs.action = #selector(openLogs)
        split = SetupHorizontalSplit()
        split.isVertical = false
        split.dividerStyle = .thick
        split.delegate = self
        split.didDragDivider = { [weak self] in
            self?.manuallySizedMilestones = true
        }
        split.toolTip = "上下拖动此分隔条，调整任务线与终端高度；终端内容仍可独立滚动。"
        let stagePane = NSView()
        stagePane.addSubview(milestoneScroll)
        milestoneScroll.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            milestoneScroll.topAnchor.constraint(equalTo: stagePane.topAnchor),
            milestoneScroll.bottomAnchor.constraint(equalTo: stagePane.bottomAnchor),
            milestoneScroll.leadingAnchor.constraint(equalTo: stagePane.leadingAnchor),
            milestoneScroll.trailingAnchor.constraint(equalTo: stagePane.trailingAnchor)
        ])
        milestoneScroll.isHidden = true
        split.addArrangedSubview(stagePane)
        split.addArrangedSubview(web)
        let footer = NSStackView(views: [footerHint, NSView(), logs])
        footer.orientation = .horizontal
        footer.spacing = 12
        for view in [header, selector, summary!, split!, footer] {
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
            glassBackdrop.panel.bottomAnchor.constraint(equalTo: web.topAnchor, constant: -6),
            header.topAnchor.constraint(equalTo: content.topAnchor, constant: 16),
            selector.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 8),
            summary.topAnchor.constraint(equalTo: selector.bottomAnchor, constant: 6),
            split.topAnchor.constraint(equalTo: summary.bottomAnchor, constant: 12),
            split.bottomAnchor.constraint(equalTo: footer.topAnchor, constant: -12),
            footer.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -12)
        ])
        applyPreferences()
        content.layoutSubtreeIfNeeded()
        split.adjustSubviews()
        fitMilestonesToContent()
        window.center()
        window.makeKeyAndOrderFront(nil)
    }

    func splitView(_ splitView: NSSplitView, constrainMinCoordinate proposedMinimumPosition: CGFloat, ofSubviewAt dividerIndex: Int) -> CGFloat {
        !hasStarted ? 0 : 64
    }

    func splitView(_ splitView: NSSplitView, constrainMaxCoordinate proposedMaximumPosition: CGFloat, ofSubviewAt dividerIndex: Int) -> CGFloat {
        max(64, splitView.bounds.height - splitView.dividerThickness - 180)
    }

    func splitView(_ splitView: NSSplitView, canCollapseSubview subview: NSView) -> Bool {
        false
    }

    func splitView(_ splitView: NSSplitView, shouldAdjustSizeOfSubview view: NSView) -> Bool {
        view === web
    }

    func splitViewDidResizeSubviews(_ notification: Notification) {
        guard let split, let milestones = split.subviews.first else {
            return
        }
        // 手动拉高流程后缩矮窗口，仍为终端保留可用高度。
        let limit = max(64, split.bounds.height - split.dividerThickness - 180)
        // WebKit can throttle resize observers while another application's window is active.
        if terminalReady {
            web.evaluateJavaScript("window.fitPTY()")
        }
        if milestones.frame.height > limit {
            split.setPosition(limit, ofDividerAt: 0)
        }
    }

    private func fitMilestonesToContent() {
        guard let split, !manuallySizedMilestones else {
            return
        }
        // 子节点出现前只占一条流程的高度，把剩余空间交给终端。
        if !hasStarted {
            split.setPosition(0, ofDividerAt: 0)
            return
        }
        let contentHeight = (columns.values.map { $0.fittingSize.height }.max() ?? 44) + 64
        let limit = max(64, min(240, split.bounds.height * 0.36))
        split.setPosition(min(max(64, contentHeight), limit), ofDividerAt: 0)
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
            return preferences.text("在下方终端按回车查询。用方向键选版本，回车安装；安装后自动复检。")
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
            candidate != id && candidate.hasPrefix(id + ".") &&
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
        if key == "flutter.harmony.compatibility",
           title == "暂无兼容正式版" || title == "鸿蒙 SDK 已就绪" {
            return Guidance(subject: preferences.text(title),
                            detail: sdkRequirements(message),
                            advice: preferences.text("适配仓库发布兼容正式版后，可重新配置 HarmonyOS。"),
                            followUp: nil)
        }
        let context = (key + " " + title + " " + message).lowercased()
        let advice: String
        if context.contains("仅准备") || context.contains("用户选择仅") {
            advice = "如果只需配置环境，到这里就完成了。要验证启动，请选择设备并运行项目。"
        } else if key == "flutter", activeTarget == "ohos", targetStates["ohos"] == "attention", finalCode == 65 {
            advice = "重新检查时，配置工具会筛选兼容的鸿蒙正式版。"
        } else if context.contains("hdc") {
            advice = "在 DevEco Studio 的终端运行 hdc -v。若找不到命令，请在 SDK Manager 检查 Toolchains。要连接设备，再运行 hdc list targets，并在设备上确认调试授权。"
        } else if context.contains("signing") || context.contains("签名") {
            advice = "在目标平台的 IDE 中检查应用标识、签名团队和设备授权，然后重新执行启动验证。"
        } else if context.contains("xcode") {
            advice = "打开 Xcode 完成首次组件安装并查看许可提示，再重试这个 Apple 平台。"
        } else if context.contains("devices") || context.contains("暂无目标") {
            advice = "启动目标平台的模拟器，或连接并授权真机，然后刷新设备列表。"
        } else if context.contains("plugins") && (context.contains("鸿蒙") || activeTarget == "ohos") {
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
                        followUp: advice.hasPrefix("如果只需") ? nil : preferences.text(next))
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
        if id == "flutter.harmony.compatibility", event.title == "鸿蒙 SDK 已就绪" {
            return preferences.text("项目兼容性")
        }
        let component = id.split(separator: ".").last.map(String.init) ?? ""
        let tools = ["node": "Node", "ohpm": "OHPM", "hdc": "HDC", "hvigor": "Hvigor"]
        return tools[component] ?? preferences.text(event.title)
    }

    private func renderSummary(_ id: String) {
        guard let event = displayedEvents[id], let state = states[id] else { return }
        summary.stringValue = harmonySelectionHint(for: event)
            ?? (eventTitle(id, event: event) + " · " + activityName(state))
        summary.toolTip = event.message
        summary.setAccessibilityHelp(event.message)
    }

    private func activityName(_ state: String) -> String {
        if programTime.waiting && state == "running" {
            return preferences.text("等待中")
        }
        return statusName(state)
    }

    private func renderStatus(_ id: String) {
        guard let event = displayedEvents[id], let state = states[id], let label = statusLabels[id] else { return }
        let root = phaseTitles[id] != nil
        let title = eventTitle(id, event: event)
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
        var parts: [String] = []
        if root {
            parts.append(stateText)
            if let elapsed {
                parts.append(elapsed.hasPrefix("00:") ? String(elapsed.dropFirst(3)) : elapsed)
            }
        } else if needsHelp {
            parts += [stateText, title]
        } else {
            parts.append(title)
            if state != "succeeded" { parts.append(stateText) }
        }
        if let shortVersion { parts.append(shortVersion) }
        let caption = parts.joined(separator: " ")
        let detail = [preferences.text(event.title), activityName(state), elapsed, version, event.message]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "\n")
        label.stringValue = stateSymbol(state) + " " + caption
        (label as? SetupPulseStatus)?.dots = state == "running" && !finished ? dotCount : 0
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
        route.pulseTime = targetStates.values.contains("running") ? time : nil
        phaseRoute.pulseTime = phaseIsActive && phases.contains(where: { states[$0.0] == "running" }) ? time : nil
        for (id, label) in statusLabels {
            let isChild = displayedEvents[id]?.parent != nil
            (label as? SetupPulseStatus)?.pulseTime = isChild && phaseIsActive && states[id] == "running" ? time : nil
        }
    }

    private func refreshRunningAnimation() {
        let phaseIsActive = activeTarget.map { targetStates[$0] == "running" } ?? true
        let hasRunning = targetStates.values.contains("running") || (phaseIsActive && states.values.contains("running"))
        guard hasRunning, !finished, !programTime.waiting, !cancellationRequested, !reduceMotionEnabled() else {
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
                for id in self.stageOrder where self.states[id] == "running" {
                    (self.statusLabels[id] as? SetupPulseStatus)?.dots = count
                }
            }
        }
        animationTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func update(_ event: SetupEvent) {
        if event.id == "setup.input" {
            guard event.state == "waiting" || event.state == "running" else {
                return
            }
            programTime.setWaiting(event.state == "waiting")
            refreshRunningAnimation()
            refreshClocks()
            if let summaryEventID, !cancellationRequested {
                renderSummary(summaryEventID)
            } else if !cancellationRequested {
                let target = activeTarget.map { platformName($0) + " · " } ?? ""
                summary.stringValue = target + activityName("running")
            }
            route.setAccessibilityLabel(route.stops.map { $0.name + " " + activityName($0.state) }.joined(separator: ", "))
            return
        }
        if event.id.hasPrefix("targets.") {
            let id = String(event.id.dropFirst("targets.".count))
            guard targetOrder.contains(id), ["running", "failed", "succeeded", "attention"].contains(event.state) else { return }
            if event.state != "running" || activeTarget != id {
                programTime.setWaiting(false)
            }
            if event.state == "running", activeTarget != id {
                activeTarget = id
                resetPhases()
            }
            SetupClock.record(event.state, in: &targetClocks, for: id, at: programTime.now)
            targetStates[id] = event.state
            refreshRunningAnimation()
            summaryEventID = nil
            summary.stringValue = platformName(id) + " · " + statusName(event.state)
            summary.toolTip = event.message
            refreshControls()
            return
        }
        renderEvent(event)
    }

    private func renderEvent(_ event: SetupEvent) {
        let category = event.id.split(separator: ".").first.map(String.init) ?? ""
        let dependencyStep = event.id == "gradle.plugins" || event.id.contains(".native-dependencies") || event.id.hasSuffix(".pod-install")
        let root = dependencyStep ? "pub" : category
        guard let column = columns[root], ["pending", "running", "succeeded", "failed", "attention"].contains(event.state), event.id.count < 128, event.title.count < 300 else { return }
        if displayedEvents[event.id] == nil { stageOrder.append(event.id) }
        displayedEvents[event.id] = event
        if event.id == "flutter.harmony.compatibility" {
            harmonyReceipt = event
        }
        SetupClock.record(event.state, in: &phaseClocks, for: event.id, at: programTime.now)
        if event.id != root, event.state == "running", states[root] == "pending", let name = phases.first(where: { $0.0 == root })?.1 {
            update(SetupEvent(id: root, parent: nil, title: name, state: "running", message: nil))
        }
        if statusLabels[event.id] == nil {
            let status = SetupPulseStatus(labelWithString: "")
            status.alignment = .center
            status.font = .monospacedDigitSystemFont(ofSize: 11, weight: event.id == root ? .medium : .regular)
            status.lineBreakMode = .byTruncatingTail
            status.maximumNumberOfLines = 1
            let help = NSButton()
            configureHelpButton(help, id: event.id)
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
            row.heightAnchor.constraint(equalToConstant: 22).isActive = true
            status.widthAnchor.constraint(equalTo: row.widthAnchor).isActive = true
            help.widthAnchor.constraint(lessThanOrEqualTo: row.widthAnchor).isActive = true
            status.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            help.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            statusLabels[event.id] = status
            attentionButtons[event.id] = help
        }
        states[event.id] = event.state
        if event.id == root {
            phaseRoute.stops = phases.map { (name: $0.1, state: states[$0.0] ?? "pending") }
        }
        if let version = event.version?.trimmingCharacters(in: .whitespacesAndNewlines), !version.isEmpty {
            shownVersions[event.id] = version
        }
        let color: NSColor
        switch event.state {
        case "running": color = .systemBlue
        case "succeeded": color = .systemGreen
        case "failed": color = .systemRed
        case "attention": color = .systemOrange
        default: color = .secondaryLabelColor
        }
        phaseTitles[event.id]?.textColor = color
        statusLabels[event.id]?.textColor = color
        refreshRunningAnimation()
        renderStatus(event.id)
        if hasStarted && (summaryEventID == event.id || ["running", "attention", "failed"].contains(event.state)) {
            summaryEventID = event.id
            renderSummary(event.id)
        }
        fitMilestonesToContent()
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
            terminalSize = (body["cols"] as? Int ?? 100, body["rows"] as? Int ?? 30)
            resize(cols: terminalSize.cols, rows: terminalSize.rows)
            if kind == "ready" {
                terminalReady = true
                refreshControls()
                applyTerminalAppearance()
            }
        } else if (kind == "input" || kind == "binary"), let value = body["data"] as? String, master >= 0, !finished {
            let data = kind == "binary" ? Data(value.unicodeScalars.map { UInt8(truncatingIfNeeded: $0.value) }) : Data(value.utf8)
            data.withUnsafeBytes { bytes in if let pointer = bytes.baseAddress { _ = Darwin.write(master, pointer, bytes.count) } }
        }
    }

    private func startPTY(cols: Int, rows: Int) throws {
        var size = winsize(ws_row: UInt16(clamping: rows), ws_col: UInt16(clamping: cols), ws_xpixel: 0, ws_ypixel: 0)
        var environment = ProcessInfo.processInfo.environment
        environment["JOBS_SETUP_TARGETS"] = targetOrder.joined(separator: ",")
        environment["TERM"] = "xterm-256color"
        environment["COLORTERM"] = "truecolor"
        environment["JOBS_FLUTTER_SETUP_EVENTS"] = session.appendingPathComponent("events.jsonl").path
        let arguments = ["/bin/zsh", "-l", tools.appendingPathComponent("SetupFlutterProject.zsh").path, "--project", project]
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

    private func finish(code: Int, error: String?) {
        guard !finished else { return }
        finished = true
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
        refreshControls()
        summaryEventID = nil
        summary.stringValue = finishMessage()
        summary.toolTip = finalError ?? harmonyReceipt?.message
        for (id, state) in states where state == "running" {
            phaseTitles[id]?.textColor = .systemOrange
            states[id] = "attention"
            SetupClock.record("attention", in: &phaseClocks, for: id, at: programTime.now)
            statusLabels[id]?.textColor = .systemOrange
            renderStatus(id)
        }
        phaseRoute.stops = phases.map { (name: $0.1, state: states[$0.0] ?? "pending") }
        try? rawLog.synchronize()
        if requestedClose { window.close() }
    }

    @objc private func openLogs() { NSWorkspace.shared.open(session) }
    @objc private func cancelTask() {
        guard master >= 0, !finished, !cancellationRequested else { return }
        cancellationRequested = true
        start.isEnabled = false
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

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if finished || child <= 0 { return true }
        let alert = NSAlert()
        alert.messageText = preferences.text("取消任务") + "?"
        alert.informativeText = projectName
        alert.addButton(withTitle: preferences.text("继续任务"))
        alert.addButton(withTitle: preferences.text("取消并关闭"))
        if alert.runModal() == .alertSecondButtonReturn { requestedClose = true; cancelTask() }
        return false
    }

    func windowWillClose(_ notification: Notification) { NSApp.terminate(nil) }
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

if CommandLine.arguments.count == 5, CommandLine.arguments[1] == "--project", CommandLine.arguments[3] == "--tools" {
    do {
        let delegate = try SetupProjectWindow(project: CommandLine.arguments[2], tools: URL(fileURLWithPath: CommandLine.arguments[4], isDirectory: true))
        let application = NSApplication.shared
        application.setActivationPolicy(.regular)
        application.delegate = delegate
        application.run()
    } catch { fputs("Flutter配置窗口启动失败：\(error)\n", stderr); exit(1) }
} else {
    fputs("用法：SetupProjectWindow --project <绝对路径> --tools <工具目录>\n", stderr)
    exit(2)
}
