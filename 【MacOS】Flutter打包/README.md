# JobsFlutterPackager · Flutter打包

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、行为速览](#jobs-toc-heading-2)
- [二、安装与卸载](#jobs-toc-heading-3)
  - [2.1、安装位置、卸载与清理](#%E5%AE%89%E8%A3%85%E4%BD%8D%E7%BD%AE%E3%80%81%E5%8D%B8%E8%BD%BD%E4%B8%8E%E6%B8%85%E7%90%86)
- [三、运行与日志](#jobs-toc-heading-5)
- [四、目录与调用边界](#jobs-toc-heading-6)
- [五、验证与维护基线](#jobs-toc-heading-7)
  - [SDK获取前网络检测](#jobs-toc-heading-8)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：112（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

> 本功能的右键入口已迁入 [JobsFlutterTools](<../【MacOS】Flutter 工具/README.md>)。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、行为速览 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

> 以下保留旧独立工程的实现说明；新安装使用统一菜单与项目 FVM。当前平台入口为 `Flutter开发相关辅助工具 → Flutter打包 → iOS / Android / 鸿蒙`，Android 终端仅选择包型；鸿蒙的“📦 打包鸿蒙（HAP + APP）”一次生成两种 release 包，无需再次选择。

**SDK 获取策略：** 必需 SDK 的下载、安装中的网络获取及 Flutter 首次启动补齐 Dart / 引擎组件，默认失败自动持续重试，直到成功或用户按 Ctrl+C / 结束进程；不再询问是否重试，也不设次数或总时长上限。退避默认为 2、4、8、16、30 秒；`JOBS_SDK_RETRY_DELAY` / `JOBS_SDK_RETRY_MAX_DELAY` 可配置。保留工具原生进度与已有缓存，每次获取输出追加保存到原日志旁的 `.attempts.log`；版本选择、真正的许可证 / 权限操作及原始入口确认保留。确定的权限、磁盘、架构、参数或不存在版本错误直接说明原因并停止；项目构建与代码生成失败不整体重放。`--check` / `--help` 继续只读。

运行和打包在实际 `run` / `build` 前，先为已选设备 / 打包平台执行对应 `flutter precache --ios|--android|--web|--macos|--ohos`，平台资源获取失败持续重试；不会因此反复构建 App。鸿蒙先检查适配 SDK 是否支持 `--ohos`，不支持时在构建前明确说明。

> Jobs 维护的独立 [**macOS**](https://www.apple.com/macos/) [**Finder**](https://support.apple.com/guide/mac-help/welcome/mac) 扩展。仅在真实 [**Flutter**](https://flutter.dev/) 项目根文件夹或该目录背景显示一个“Flutter打包”菜单，点击后在 [**Terminal**](https://support.apple.com/guide/terminal/welcome/mac) 用 [**fzf**](https://github.com/junegunn/fzf) 选择 [**iOS**](https://developer.apple.com/ios/) / [**Android**](https://developer.android.com/) / [**HarmonyOS**](https://developer.huawei.com/consumer/cn/harmonyos/)（鸿蒙）。

| 项目 | 实际行为 |
| --- | --- |
| 菜单 | 单项 `Flutter打包`；Android / iOS / 鸿蒙平台在终端选择 |
| 可见目标 | 单选普通项目文件夹或项目根目录背景；当前层 `pubspec.yaml` 声明 `dependencies.flutter.sdk: flutter` |
| 隐藏目标 | 多选、普通文件、普通 Dart 项目、仅 `flutter_test`、链接文件夹或链接清单、父目录、`ios/` / `android/` / `ohos/` 平台子目录、桌面空白 |
| Android | fzf 再选 APK、AAB 或两者；默认 `release`，按模式 / flavor 核验非空产物，可复用 [**Gradle**](https://gradle.org/) 缓存 |
| iOS | `flutter build ipa`；需要完整 Xcode、项目签名和导出配置，只将此次新导出的 IPA 视为成功 |
| 鸿蒙 | fzf 再选 HAP、APP 或两者；使用鸿蒙适配 SDK 的 `flutter build hap` / `flutter build app`，要求已有 `ohos/` 工程及 DevEco 工具链 |
| SDK | 优先项目 `.fvm/flutter_sdk`；固定 [**FVM**](https://fvm.app/) 不静默切全局 SDK。鸿蒙允许显式指定适配 SDK，固定本地 SDK 缺失时停止 |
| 工程影响 | 运行 `flutter pub get`，随后构建并写入项目 `build/`；不主动 clean，不安装或升级工具 |
| 取消与失败 | 运行自述后回车继续；fzf 中 Esc / Ctrl+C 取消。缺依赖、构建失败或无匹配产物均停止并记录 |

功能源码位于本目录，安装后全部业务脚本随 App 打包；不依赖原 [**Sourcetree**](https://www.sourcetreeapp.com/) 脚本路径。原 Android / iOS 脚本继续保留。

鸿蒙入口同样只接受当前层 Flutter 根目录。项目尚无 `ohos/` 时仍可选择其它平台，选择鸿蒙会在依赖解析前明确停止；纯 ArkTS / ArkUI 工程不显示此 Flutter 菜单。HAP 为安装模块，APP 为发布包，详见[华为包型说明](https://developer.huawei.com/consumer/cn/doc/doccenter-getting-started/application-package-glossary)。普通 Android / iOS Flutter SDK 不能代替[鸿蒙适配 SDK](https://gitcode.com/CPF-Flutter/flutter_flutter)。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、安装与卸载 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

菜单安装与卸载统一使用 [图形管理入口](./【MacOS】管理Flutter打包Finder扩展.app)。直接打开面板，选择“安装 / 更新”或“卸载”并勾选当前范围内的功能；默认空选，点击操作按钮即确认。功能整行可切换勾选，失败日志入口保留独立动作，拖动、滚动和执行中不误选。每项显示等待、正在安装 / 卸载、成功或失败；底部日志实时滚动，可选择复制或复制全部。运行中锁定选择，关闭直接退到 Dock（程序坞）及系统状态栏，不询问、不打断任务；空闲关闭时选择后台或完全退出，默认后台。状态项可恢复原面板，完成后继续驻留供查看结果与日志。首次打开或面板源码更新后会在后台编译，失败以桌面提示和启动日志说明。

原同名 `.command` 入口保留，终端只负责唤起独立 GUI，随后结束启动脚本；本次启动任务结束后自动关闭对应终端页，安装 / 卸载、进度与实时日志均由 GUI 后台处理。已有交互 Shell 中手工调用时保留原工作会话。内部实现为 `Scripts/【MacOS】ManageExtension.zsh/【MacOS】ManageExtension.zsh`；完整仓内单功能入口使用总面板的受限范围。可独立复制的包须整体保留 `.command`、`.app`、Scripts、工程源码和资源。

启动器按自身位置定位配套文件，不依赖本机固定目录或启动时的工作目录。`.command` 会把当前包目录传给同名 App；直接打开 App 无法定位 `Scripts` 时，按提示选择同时包含同名 App 与 `Scripts/` 的原始目录，取消选择不会执行安装或卸载。

本入口转交 [JobsFlutterTools](<../【MacOS】Flutter 工具/README.md>)，只管理 `package-ios,package-android,package-ohos`，其中鸿蒙动作固定同时构建 HAP 与 APP，需要保留同仓聚合工程源码。旧宿主、扩展与 Xcode 工程仍供实现参考和隔离验证；常规菜单安装不再注册本目录的旧独立扩展。

需要 macOS 12+、完整 [**Xcode**](https://developer.apple.com/xcode/) 与 macOS SDK。安装成功后启用本入口对应功能并保留其它已装选择；卸载仅减去对应功能，仍有其它项时保留共享 App 和登记，最后一项才停用聚合扩展。源码、用户工程、SDK、模拟器、业务数据和既有业务配置保留；安装与卸载只管理菜单，不执行菜单业务。操作完成后刷新 Finder，请先结束 Finder 文件搬移。

安装日志为系统临时目录中的 `JobsFlutterToolsInstall.log`；卸载日志为聚合管理入口同名 `.log`，以面板底部日志为准。

也可从 [总管理面板](../【MacOS】🧩管理Finder扩展.command) 选择一个或多个功能，在同一面板切换安装 / 更新或卸载。

### 2.1、<span id="安装位置、卸载与清理">安装位置、卸载与清理</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**安装 / 卸载位置：** 面板提供“使用「应用程序」中的联合 App 安装 / 卸载”复选框，首次打开默认勾选，可手动取消。不勾选时沿用本地 `work` 内的构建产物；勾选时将所选功能统一安装到 `/Applications/Jobs自定义右键菜单.app`，面板同时显示这个联合 App 的名字。完整宿主及其扩展收在联合 App 内，不再为本轮所选功能生成其它顶层 App。安装到应用程序后，清理仓库构建输出或移走源码不影响已安装功能；构建目录模式仍须保留正在使用的 App。两种方式都保留各功能自身的工具链依赖。

**安装后清理：** 仅在“安装 / 更新”且勾选应用程序路线时，显示“安装成功后清除此轮构建产物”；首次打开默认勾选，可手动取消。保持勾选时，只有当前模块部署、登记和提交全部成功才清理本轮对应的 DerivedData；卸载模式隐藏但保留当前选择，返回安装时恢复；构建目录路线隐藏并清空该选项。失败安装保留构建产物，清理失败会提示并保留已安装功能；不会整目录清理所有 `work`、其它模块或源码。

卸载按同一复选框选定的位置执行，所选位置没有 App 时保留另一位置及其功能配置；共享宿主仍有未卸载菜单时保留 App，最后一项移除后注销并删除该功能模块；联合 App 的最后一个模块移除后才删除外层 `Jobs自定义右键菜单.app`。切换位置安装会把登记切到新位置，构建目录中的另一份产物保留；所选功能的旧版顶层自有 App 在成功提交后收拢至联合 App，未知 App 不覆盖或删除。完整说明见[App 部署支持库](./Scripts/【MacOS】AppDeployment.zsh/README.md)。


**独立清理与停止：** 安装位置与安装后自动清理两个复选框紧邻排列，窄窗按需换行；红色“🧹 清除构建产物”按钮位于底部主操作按钮右侧，安装 / 更新和卸载两种模式保持一致。应用程序路线显示红底白字的“🧹 清除构建产物”按钮，安装 / 卸载页签均可单独清理当前勾选功能，不要求重新安装；没有勾选或正在执行任务时禁用。“安装成功后清除此轮构建产物”复选框仅在应用程序安装模式出现，首次打开默认勾选，可手动取消。构建目录路线隐藏并清空自动清理复选框，独立清理按钮保持显示但禁用，避免清除正在使用的产物。清理须核验已安装联合 App、精确扩展登记与来源占用，失败保留运行功能，不清理源码或其它模块。

安装中原操作按钮改为“停止安装”。点击只请求完成当前共享 App 安装单元后停止，不终止其编译、签名、登记或回滚；后续单元标记“未执行”，不计失败或已完成百分比。同一共享 App 的叶功能一起提交。清理使用独立计时，不覆盖安装或卸载耗时。

**App 管理授权：** 新版 GUI 从名称固定的 `Jobs右键菜单管理面板.app` 运行。若 macOS 拒绝修改联合 App，面板显示授权入口并停止后续安装；在“系统设置 → 隐私与安全性 → App 管理”中添加 / 启用实际负责的管理面板后重试。此权限用于允许 App 更新或删除其它 App，参见 [Apple 官方说明](https://support.apple.com/en-au/guide/mac-help/mchl211c911f/mac)。普通目录可写不能替代此授权，不使用提权运行整个安装器或修改 TCC 数据库。

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">三、运行与日志 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

右键入口不询问项目路径。也可以直接执行业务脚本：

```shell
/bin/zsh ./Scripts/PackageFlutter.zsh \
  --project /path/to/flutter-app \
  --mode release \
  --flavor production \
  --target apk
```

`--mode` 支持 `release` / `debug` / `profile`；`--target` 为 Android 产物预设，支持 `apk` / `appbundle` / `all`，平台仍由 fzf 选择。也支持 `BUILD_MODE`、`FLAVOR`、`BUILD_TARGET`，`OPEN_AFTER_BUILD=0` 关闭成功后打开产物目录。iOS IPA 流程依赖项目实际支持的模式与签名，失败保留 Flutter 原始诊断。

鸿蒙可用 `--ohos-target hap|app|all` / `OHOS_BUILD_TARGET` 预设产物，省略时由 fzf 选择、首项为 HAP。`--flutter-sdk` / `FLUTTER_OHOS_SDK` 仅指定鸿蒙适配 SDK 根目录，优先于本地 FVM 和 PATH。工程声明 FVM 而本地 SDK 不可用时，鸿蒙分支停止且不隐式下载。鸿蒙使用工程默认 product / target，传入非空 `--flavor` / `FLAVOR` 时停止，避免部分 SDK 对未知 flavor 静默回退 default。

```shell
/bin/zsh ./Scripts/PackageFlutter.zsh \
  --project /path/to/flutter-app \
  --flutter-sdk /path/to/flutter-ohos \
  --ohos-target all \
  --mode release
```

```shell
/bin/zsh ./Scripts/PackageFlutter.zsh \
  --check \
  --project /path/to/flutter-app

/bin/zsh ./Scripts/PackageFlutter.zsh --help
```

`--check` 仅验证参数与项目身份，不运行 Flutter、不创建业务日志、不等待输入。`--help` 仅显示帮助。

| 日志 / 产物 | 位置 |
| --- | --- |
| 安装诊断 | 系统临时目录的 `JobsFlutterPackagerInstall.log` |
| 构建后注册 | 系统临时目录的 `JobsFlutterPackagerBuildPhase.log` |
| 宿主派发 | 系统临时目录的 `JobsFlutterPackager.log` |
| 每次业务运行 | 系统临时目录的 `JobsFlutterPackager.*/PackageFlutter.log`，终端显示实际位置 |
| 卸载诊断 | 系统临时目录的 `【MacOS】卸载Flutter打包Finder扩展.log` |
| Android | 项目 `build/app/outputs/flutter-apk/` 或 `build/app/outputs/bundle/` |
| iOS | 项目 `build/ios/ipa/`；仅归档未导出 IPA 会报告失败 |
| 鸿蒙 | 项目 `build/ohos/` 汇总目录，或 `ohos/build/`、`ohos/entry/build/` 等模块的 `outputs/` 目录 |

业务需要解析依赖、下载缺失依赖和构建。没有离线演示或假包回退；失败不把旧 IPA 当作成功，不执行 `flutter clean`、全局环境修改、Git 提交或推送。

鸿蒙逐步核对非空 HAP / APP，全部构建完成后再次复核已记录的包仍存在且非空；允许构建命令成功后复用现有增量产物并提示核对模式和签名；`-unsigned` 包会明确警告。生成包不代表真机安装、签名校验或应用市场审核通过。工具路径仅作用于当前终端进程及子进程。

## <span id="jobs-toc-heading-6" data-jobs-toc="v2">四、目录与调用边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```text
./
├── JobsFlutterPackager.xcodeproj/
├── JobsFlutterPackager/                 # 后台宿主、Terminal 启动、扩展状态与日志
├── JobsFlutterPackagerFinderSync/       # 单项菜单、点击时重验上下文
├── JobsFlutterPackagingShared/          # 项目判定、URL、桌面策略、系统创建工厂
├── Scripts/                            # 自包含打包脚本与构建后启用，见就近 README
└── 【MacOS】管理Flutter打包Finder扩展.command
```

```mermaid
flowchart LR
    F[FinderSync.swift] --> S[共享项目判定 / 菜单上下文]
    F --> R[FlutterPackagingRequest.swift]
    R --> A[AppDelegate.swift]
    A --> M[FlutterPackagingModel.swift]
    M --> L[FlutterPackagingLauncher.swift]
    L --> T[外部 Terminal]
    T --> P[PackageFlutter.zsh]
    P --> SDK[外部 Flutter / FVM / Xcode / Gradle / DevEco]
```

```mermaid
flowchart TD
    A[单选根目录或根目录背景] --> B{真实 Flutter 项目且非桌面空白}
    B -->|是| C[Flutter打包]
    C --> D[宿主一次派发 Terminal 私有载体]
    D --> E[自述与回车确认]
    E --> F[fzf 选择平台]
    F --> G[Android APK AAB / iOS IPA / 鸿蒙 HAP APP]
    G --> H[核验 SDK 与工具链]
    H --> I[pub get 与 build]
    I --> J[核验产物并显示日志]
```

路径由 URLComponents 传输；Terminal 仅接收物理单行启动命令。每次载体目录权限为 `0700`、脚本为 `0600`，项目路径作为独立参数，退出只清理本次私有载体。宿主在同次运行中只接受首个合法打包请求，避免双 URL 回调重复弹出终端；后台派发完成后退出。

## <span id="jobs-toc-heading-7" data-jobs-toc="v2">五、验证与维护基线 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

记录日期：2026-10-22。工程使用 Swift 5 语言模式，最低 macOS 12.0；宿主与 Finder 扩展两个 target，均为本仓 Jobs 自有源码。没有 CocoaPods、Swift Package 或其它直接链接的第三方依赖，也没有独立锁文件。Flutter / fzf / FVM / Xcode / Gradle / DevEco / ohpm / Hvigor 是用户环境工具，版本由目标机器及业务项目管理。

本目录是父仓普通功能目录，没有独立 Git 历史或子模块；提交历史遵循 `../` 所在 macOS 扩展仓。它没有前端页面、网络接口、服务端、数据库或定时任务；系统交互为 Finder、Terminal、LaunchServices 和 PlugInKit，日志保存在系统临时目录，未采集遥测、证书或凭据。

代码规模按 2026-10-22 本目录实际文件的物理行数（含注释 / 空行）统计；业务包含生产 Swift 与 `PackageFlutter.zsh`，当时的测试包含 Swift / Ruby，配置与脚本包含安装 / 卸载、启用脚本及 Xcode 工程 / scheme / plist / entitlements。排除文档、图片和构建产物；占比的分母是下表三类行数之和。

| 类别 | 文件数 | 行数 | 行数占比 |
| --- | --- | --- | --- |
| 业务代码 | 10 | 1,567 | 38.6% |
| 测试代码 | 4 | 1,346 | 33.2% |
| 配置与脚本 | 9 | 1,146 | 28.2% |
| 第三方依赖（排除） | 0 | 0 | — |

```mermaid
pie showData
    title 2026-10-22 代码物理行数
    "业务代码" : 1567
    "测试代码" : 1346
    "配置与脚本" : 1146
```

隔离回归覆盖 Flutter 判定、链接拒绝、单选 / 背景 / 桌面过滤、特殊路径 URL 往返、Terminal 私有载体权限 / 清理 / 退出码，以及独立安装的旧副本注销、失败停止与交互门禁。

打包业务假工具链回归为 55 项 / 507 断言，覆盖 Android / iOS 原流程和鸿蒙 HAP / APP / all、普通 SDK 拒绝、DevEco 健康检查、FVM / 显式 SDK 优先级、取消、失败退出码、空包、两类输出目录与增量产物提示；共享菜单边界回归 58 断言、AppDelegate 单次派发回归 5 断言通过。使用私有假工具与临时项目，没有运行真实 Flutter / Hvigor 构建、注册扩展或安装工具。

隔离构建时设置 `JOBS_SKIP_FINDER_EXTENSION_BUILD_PHASE=1`，使用系统临时目录的独立 DerivedData，阻止本工程自定义阶段启用扩展或重启 Finder。本机 Xcode 27.1 仍会自动执行 LaunchServices 登记，`REGISTER_APP_WITH_LAUNCH_SERVICES=NO` 和 `LS_REGISTER_URL=NO` 不能阻止它；验证结束后须只注销本次临时 App 的精确路径，并确认其 PlugInKit 记录已移除。构建与资源验证不能替代真实安装、Finder 菜单、Terminal 自动化权限或真实签名打包验收。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>


### <span id="jobs-toc-heading-8" data-jobs-toc="v2">SDK获取前网络检测</span><!-- jobs-toc:heading-end -->

Flutter SDK源码、Dart首次补齐及平台制品获取前，先以目标版本/engine/架构的小Range正文核对来源与现有网络路线；显式源和代理（包含空值）保留。AUTO只在获准的官方/CFUG等价公开对象及当前已配置网络中选择，配置仅传当前SDK子进程，不持久修改Shell、Git或系统代理。健康本地Dart缓存可直接复用；获取失败自动使路线缓存失效并持续退避重测，Ctrl+C结束。构建、运行及项目依赖业务不因SDK网络错误被整段重放。
