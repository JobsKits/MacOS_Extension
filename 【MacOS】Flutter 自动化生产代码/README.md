# JobsFlutterCodegen

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、菜单与 SDK 范围](#section-1)
- [二、安装与卸载](#section-2)
  - [2.1、安装位置、卸载与清理](#%E5%AE%89%E8%A3%85%E4%BD%8D%E7%BD%AE%E3%80%81%E5%8D%B8%E8%BD%BD%E4%B8%8E%E6%B8%85%E7%90%86)
- [三、终端与只读检查](#section-3)
- [四、工程与请求链](#section-4)
- [五、验证与排查](#section-5)
  - [SDK获取前网络检测](#jobs-toc-heading-8)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：72（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

> 本功能的右键入口已迁入 [JobsFlutterTools](<../【MacOS】Flutter 工具/README.md>)。以下保留旧独立工程的实现说明；新安装使用统一菜单与项目 FVM。原“Flutter项目体检”在新菜单中称为“原生Flutter项目体检”。

## <span id="section-1">一、菜单与 SDK 范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**SDK 获取策略：** 必需 SDK 的下载、安装中的网络获取及 Flutter 首次启动补齐 Dart / 引擎组件，默认失败自动持续重试，直到成功或用户按 Ctrl+C / 结束进程；不再询问是否重试，也不设次数或总时长上限。退避默认为 2、4、8、16、30 秒；`JOBS_SDK_RETRY_DELAY` / `JOBS_SDK_RETRY_MAX_DELAY` 可配置。保留工具原生进度与已有缓存，每次获取输出追加保存到原日志旁的 `.attempts.log`；版本选择、真正的许可证 / 权限操作及原始入口确认保留。确定的权限、磁盘、架构、参数或不存在版本错误直接说明原因并停止；项目构建与代码生成失败不整体重放。`--check` / `--help` 继续只读。

独立的 [**macOS**](https://www.apple.com/macos/) [**Finder**](https://support.apple.com/zh-cn/102339) 右键扩展，为当前 [**Flutter**](https://flutter.dev/) 项目提供“Flutter 自动化生产代码”。项目由 Jobs 维护，状态为维护中。宿主在后台转交请求，业务在系统 Terminal 中交互执行。

先执行 `flutter pub get`，再按项目依赖和配置运行实际可用的生成任务。支持 build_runner、Flutter launcher icons / native splash、Flutter l10n、ffigen、带 `@ConfigurePigeon` 的 Pigeon 配置和 protobuf / grpc。缺少声明或配置的任务会跳过；任何选中任务失败立即停止并保留非零退出码。

本目录是 [MacOS@Extension](../README.md) 中的普通源码目录；保留自己的宿主 App、Finder 扩展、Xcode 工程和独立安装 / 卸载脚本。业务资源完整打包在 App 中，旧源码工程仍可独立构建供调试；运行时不需要 SourceTree 或其它扩展目录。

只接受当前层 `pubspec.yaml` 以 `dependencies.flutter.sdk: flutter` 声明 Flutter 的真实普通目录，不递归搜索，不接受文件包、目录符号链接、多选、普通 Dart 包或 `ios/` 子目录。系统桌面空白处隐藏此功能；桌面上选中的 Flutter 项目仍可使用。

SDK 顺序为项目 `.fvm/flutter_sdk`，再到 PATH 中可执行的 Flutter。发现 [**FVM**](https://fvm.app/) 配置但项目 SDK 缺失时停止，提示先安装 / 切换项目 SDK，不回退到全局 SDK；Dart 必须来自选定的同一 SDK，不跨 SDK 混用。不会修改全局 Flutter 默认版本。

会修改项目锁文件、依赖元数据及生成文件。默认不执行 `flutter clean`，不主动传入强制删除冲突输出参数；生成器仍会改写其管理的产物，执行前请保存修改。`CLEAN_FIRST=1` 与 `DELETE_CONFLICTING_OUTPUTS=1` 启用时须在终端输入精确大写 `YES` 后才执行；`WATCH=1` 仅在交互终端启用。

## <span id="section-2">二、安装与卸载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

菜单安装与卸载统一使用 [图形管理入口](./【MacOS】管理Flutter自动化生产代码Finder扩展.app)。直接打开面板，选择“安装 / 更新”或“卸载”并勾选当前范围内的功能；默认空选，点击操作按钮即确认。功能整行可切换勾选，失败日志入口保留独立动作，拖动、滚动和执行中不误选。每项显示等待、正在安装 / 卸载、成功或失败；底部日志实时滚动，可选择复制或复制全部。运行中锁定选择，关闭直接退到 Dock（程序坞）及系统状态栏，不询问、不打断任务；空闲关闭时选择后台或完全退出，默认后台。状态项可恢复原面板，完成后继续驻留供查看结果与日志。首次打开或面板源码更新后会在后台编译，失败以桌面提示和启动日志说明。

原同名 `.command` 入口保留，终端只负责唤起独立 GUI，随后结束启动脚本；本次启动任务结束后自动关闭对应终端页，安装 / 卸载、进度与实时日志均由 GUI 后台处理。已有交互 Shell 中手工调用时保留原工作会话。内部实现为 `Scripts/【MacOS】ManageExtension.zsh/【MacOS】ManageExtension.zsh`；完整仓内单功能入口使用总面板的受限范围。可独立复制的包须整体保留 `.command`、`.app`、Scripts、工程源码和资源。

启动器按自身位置定位配套文件，不依赖本机固定目录或启动时的工作目录。`.command` 会把当前包目录传给同名 App；直接打开 App 无法定位 `Scripts` 时，按提示选择同时包含同名 App 与 `Scripts/` 的原始目录，取消选择不会执行安装或卸载。

本入口转交 [JobsFlutterTools](<../【MacOS】Flutter 工具/README.md>)，只管理 `codegen`，需要保留同仓聚合工程源码。旧宿主、扩展与 Xcode 工程仍供实现参考和隔离验证；常规菜单安装不再注册本目录的旧独立扩展。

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

## <span id="section-3">三、终端与只读检查</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 操作 | 实际行为 |
| --- | --- |
| 总管理器勾选“Flutter 自动化生产代码” | 构建 `JobsFlutterTools` 并只增加本项菜单，可与其它功能分别选择 |
| [管理入口：安装 / 更新](./【MacOS】管理Flutter自动化生产代码Finder扩展.command) | 选择安装模式后立即执行，只增加对应功能，保留其它已装菜单。 |
| Finder 单选 Flutter 根目录或根目录内空白处 | 二次校验项目后打开 Terminal，展示业务自述与目标 |
| [管理入口：卸载](./【MacOS】管理Flutter自动化生产代码Finder扩展.command) | 选择卸载模式后立即执行，只移除对应菜单，保留其它功能与业务数据。 |

在本目录运行以下命令，不安装 Finder 扩展：

```shell
/bin/zsh ./Scripts/GenerateFlutterCode.zsh \
  --check \
  "/路径/Flutter项目"
```

`--check` 只检查项目声明、SDK 选择和任务计划，不调用 Flutter / Dart、不写业务日志。`--help` 显示参数。实际执行去掉 `--check`，在终端阅读自述并回车继续；`Ctrl+C` 取消。选项可放在项目路径前后，路径包含空格或中文时保持引用。

## <span id="section-4">四、工程与请求链</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```text
./
├── JobsFlutterCodegen.xcodeproj/          # 宿主与 Finder Extension，共享 Scheme
├── JobsFlutterCodegen/                   # 后台宿主、日志与 Terminal 派发
├── JobsFlutterCodegenFinderSync/         # 菜单上下文与点击时重新校验
├── JobsFlutterCodegenShared/             # 精确 Flutter 判定与 URL 请求
├── Scripts/                 # 自包含业务资源与构建后启用入口
├── 【MacOS】管理Flutter自动化生产代码Finder扩展.command
└── README.md
```

| 配置 | 值 |
| --- | --- |
| 工程 / Scheme | `JobsFlutterCodegen.xcodeproj` / `JobsFlutterCodegen` |
| 宿主 / Bundle ID | `JobsFlutterCodegen.app` / `com.jobs.JobsFlutterCodegen` |
| 扩展 / Bundle ID | `JobsFlutterCodegenFinderSync.appex` / `com.jobs.JobsFlutterCodegen.FinderSyncExtension` |
| Finder 请求 | `jobsfluttercodegen://generate?path=...`，只允许一个绝对路径参数 |
| 打包业务资源 | `./Scripts/【MacOS】GenerateFlutterCode.zsh/【MacOS】GenerateFlutterCode.zsh` |
| 运行窗口 | 无管理窗口或 Dock 图标，完成初始化和全部派发后退出 |

```mermaid
flowchart LR
    A[FinderSync.swift 验证当前根目录] --> B[URL 请求]
    B --> C[AppDelegate.swift 验证并接收]
    C --> D[FlutterCodegenLauncher.swift 私有载体]
    D --> E[Terminal 业务自述与确认]
    E --> F[GenerateFlutterCode.zsh]
```

Terminal 仅收到一条物理单行命令。多行业务代码和用户路径留在私有载体，目录权限 `0700`、脚本 `0600`；路径按数据传递，单引号、反斜线、命令替换和控制字符不进入 Terminal 输入流。正常退出、失败或可捕获中断时只清理本次载体，保留业务日志和其它并发请求。

构建阶段的 `Scripts/【MacOS@Xcode】EnableFinderExtension.zsh/【MacOS@Xcode】EnableFinderExtension.zsh` 默认负责注册并刷新本扩展；外层安装器与隔离构建使用 `JOBS_SKIP_FINDER_EXTENSION_BUILD_PHASE=1` 跳过该阶段的系统修改。

## <span id="section-5">五、验证与排查</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

总仓 `Tests/DesktopFinderMenuTests.rb` 验证桌面背景隐藏、项目菜单及点击回调；`Tests/FlutterInstallerIntegrationTests.rb` 核对安装与卸载映射。

| 现象 | 排查 |
| --- | --- |
| 菜单未出现 | 确认只选一个 Flutter 根目录，检查系统扩展开关和清单格式 |
| 点击后无 Terminal | 查看 `JobsFlutterCodegen.log`，核对请求接收 / 派发状态和 Terminal 自动化权限 |
| 提示 FVM 项目 SDK 不可用 | 在终端按项目配置执行 FVM 安装 / 切换，然后重试 |
| 业务失败 | 查看 Terminal 与业务日志；失败码会保留，不把部分成功当成整体成功 |
| 卸载后菜单短暂残留 | 重新打开 Finder 窗口或注销登录，检查 `pluginkit` 对应固定 Bundle ID |

源码、隔离回归和构建验证不能代替目标设备的 Finder 菜单与真实项目业务验收。本工程未自动执行真实业务、安装启用或重启 Finder。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>


### <span id="jobs-toc-heading-8" data-jobs-toc="v2">SDK获取前网络检测</span><!-- jobs-toc:heading-end -->

Flutter SDK源码、Dart首次补齐及平台制品获取前，先以目标版本/engine/架构的小Range正文核对来源与现有网络路线；显式源和代理（包含空值）保留。AUTO只在获准的官方/CFUG等价公开对象及当前已配置网络中选择，配置仅传当前SDK子进程，不持久修改Shell、Git或系统代理。健康本地Dart缓存可直接复用；获取失败自动使路线缓存失效并持续退避重测，Ctrl+C结束。构建、运行及项目依赖业务不因SDK网络错误被整段重放。
