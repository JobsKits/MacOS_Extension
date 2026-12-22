# JobsFlutterSdkInspector

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、使用入口](#jobs-toc-heading-2)
- [二、安装与卸载](#jobs-toc-heading-3)
  - [2.1、安装位置、卸载与清理](#%E5%AE%89%E8%A3%85%E4%BD%8D%E7%BD%AE%E3%80%81%E5%8D%B8%E8%BD%BD%E4%B8%8E%E6%B8%85%E7%90%86)
- [三、Flutter 项目识别](#jobs-toc-heading-5)
- [四、终端行为与项目配置](#jobs-toc-heading-6)
- [五、工程与项目配置支持](#jobs-toc-heading-7)
- [六、验证与排查](#verification-troubleshooting)
  - [SDK获取前网络检测](#jobs-toc-heading-9)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：96（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

> 本功能的右键入口已迁入 [JobsFlutterTools](<../【MacOS】Flutter 工具/README.md>)。以下保留旧独立工程的实现说明；新安装使用统一菜单与项目 FVM。原“Flutter项目体检”在新菜单中称为“原生Flutter项目体检”。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、使用入口 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

**SDK 获取策略：** 必需 SDK 的下载、安装中的网络获取及 Flutter 首次启动补齐 Dart / 引擎组件，默认失败自动持续重试，直到成功或用户按 Ctrl+C / 结束进程；不再询问是否重试，也不设次数或总时长上限。退避默认为 2、4、8、16、30 秒；`JOBS_SDK_RETRY_DELAY` / `JOBS_SDK_RETRY_MAX_DELAY` 可配置。保留工具原生进度与已有缓存，每次获取输出追加保存到原日志旁的 `.attempts.log`；版本选择、真正的许可证 / 权限操作及原始入口确认保留。确定的权限、磁盘、架构、参数或不存在版本错误直接说明原因并停止；项目构建与代码生成失败不整体重放。`--check` / `--help` 继续只读。

**菜单范围：桌面空白处不显示本功能；文件夹与项目菜单仍按下文条件显示。桌面上选中的项目文件夹不受此空白菜单规则影响。**

独立的 macOS Finder 右键扩展，为指定 [**Flutter**](https://flutter.dev/) 项目**只读查询当前实际使用的 Flutter SDK 版本**。项目由 [**FVM**](https://fvm.app) 管理且已链接 SDK 时显示 FVM 版本；没有 FVM 或 SDK 未链接时显示系统 Flutter SDK 环境。右键直接进入系统 Terminal，版本执行、来源判定与约束核对均在终端中进行；宿主仅在后台转交请求，不显示管理窗口或 Dock 图标。

本工程是 [MacOS@Extension](../README.md) 中的普通源码目录，源码、文档与版本由总仓统一管理。取得总仓即可获得本工程，无需单独远端或子模块下载；旧源码工程仍可独立构建供调试，菜单由同仓聚合包管理。

本地文档保留 `[toc]`，由总仓的 [外置目录工具](../README.md#external-markdown-toc) 统一管理；本机整文件暂存时生成远端折叠目录，换机后需另行部署外置工具与本地属性。

| 入口 | 行为 |
| --- | --- |
| 父目录的总管理器 | 勾选“查看当前 Flutter SDK 版本”，构建并启用本功能 |
| [独立安装脚本](#jobs-toc-heading-4) | 只构建、注册并启用本工程 |
| Finder 右键项目文件夹 | 选择“查看当前 Flutter SDK 版本”进入终端 |
| 直接运行 `JobsFlutterSdkInspector.app` | 在后台检查、注册和启用扩展，完成后退出；不打开 Terminal |
| [独立卸载脚本](#jobs-toc-heading-5) | 精确卸载本 Finder 扩展，保留项目与 SDK 工具链 |

首次使用时，在系统扩展设置中允许本 Finder 扩展，并允许宿主 App 自动化控制 Terminal。扩展开关由系统设置或安装器处理；宿主在后台记录注册、启用和调度结果。安装过程会刷新 Finder；请先完成 Finder 中的重要文件操作。

点击菜单后，后台宿主向 Terminal 交付业务启动命令；终端显示业务自述与“已了解用途与影响，按回车继续”的首个确认。Finder 在实际点击时重新读取当前所选项目或空白处对应目录，再次检查项目身份；菜单打开后目录失效、请求无法创建或宿主无法启动时，扩展显示警告。宿主已在处理请求和由菜单首次启动都使用同一入口；后台初始化与所有终端派发完成后自动退出，业务脚本继续在 Terminal 中运行。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、安装与卸载 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

菜单安装与卸载统一使用 [图形管理入口](./【MacOS】管理FlutterSDK版本查看Finder扩展.app)。直接打开面板，选择“安装 / 更新”或“卸载”并勾选当前范围内的功能；默认空选，点击操作按钮即确认。功能整行可切换勾选，失败日志入口保留独立动作，拖动、滚动和执行中不误选。每项显示等待、正在安装 / 卸载、成功或失败；底部日志实时滚动，可选择复制或复制全部。运行中锁定选择，关闭直接退到 Dock（程序坞）及系统状态栏，不询问、不打断任务；空闲关闭时选择后台或完全退出，默认后台。状态项可恢复原面板，完成后继续驻留供查看结果与日志。首次打开或面板源码更新后会在后台编译，失败以桌面提示和启动日志说明。

原同名 `.command` 入口保留，终端只负责唤起独立 GUI，随后结束启动脚本；本次启动任务结束后自动关闭对应终端页，安装 / 卸载、进度与实时日志均由 GUI 后台处理。已有交互 Shell 中手工调用时保留原工作会话。内部实现为 `Scripts/【MacOS】ManageExtension.zsh/【MacOS】ManageExtension.zsh`；完整仓内单功能入口使用总面板的受限范围。可独立复制的包须整体保留 `.command`、`.app`、Scripts、工程源码和资源。

启动器按自身位置定位配套文件，不依赖本机固定目录或启动时的工作目录。`.command` 会把当前包目录传给同名 App；直接打开 App 无法定位 `Scripts` 时，按提示选择同时包含同名 App 与 `Scripts/` 的原始目录，取消选择不会执行安装或卸载。

本入口转交 [JobsFlutterTools](<../【MacOS】Flutter 工具/README.md>)，只管理 `sdk-version`，需要保留同仓聚合工程源码。旧宿主、扩展与 Xcode 工程仍供实现参考和隔离验证；常规菜单安装不再注册本目录的旧独立扩展。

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

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">三、Flutter 项目识别 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

仅对单个真实普通文件夹显示菜单，也支持该项目目录的 Finder 空白处右键。多选、普通文件、应用文件包、别名和符号链接不作为目标。只检查所选目录根层的 `pubspec.yaml`，不递归查找项目。

清单必须真实声明 `dependencies.flutter.sdk: flutter`。共享验证器用于菜单显示、点击复检和宿主启动，避免仅凭文件名、注释、`description` 或 `dev_dependencies.flutter_test` 误判。

```yaml
dependencies:
  flutter:
    sdk: flutter
```

也支持常见单行 flow 映射及带引号的键和值：

```yaml
dependencies: {flutter: {sdk: flutter}}
```

验证器采用保守的清单结构识别，拒绝含歧义的重复依赖键；复杂 YAML 锚点、多文档或跨行 flow 映射不属于原生菜单支持范围。遇到这种清单，可先改为上述标准块格式。

## <span id="jobs-toc-heading-6" data-jobs-toc="v2">四、终端行为与项目配置 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

业务脚本不安装或切换 SDK，不改写项目版本配置；Flutter 首次执行可能补齐自身缓存，下载明细与原生进度直接显示在终端。SDK 来源按以下顺序判定：

| 项目状态 | 显示结论 |
| --- | --- |
| `.fvm/flutter_sdk` 链接存在且可执行 | FVM 项目 SDK；执行该链接指向的 `flutter --version --machine` |
| 仅有 `.fvmrc` / `.fvm/fvm_config.json`，无有效链接 | 提示 FVM 配置版本未生效，回退显示系统 SDK |
| 无 FVM 配置 | 系统 Flutter SDK（PATH 与常见安装位置，含 `~/fvm/default`） |

版本结论以实际执行 `flutter --version --machine` 的输出为准，同时输出 Flutter / Dart 版本、发布渠道、Framework 与 Engine revision、SDK 路径，并与 `.fvmrc` 配置版本、`pubspec.yaml` 的 `environment.sdk` / `environment.flutter` 约束逐项核对；无法可靠判定的约束写法明确输出“未判定”，不假装满足。具体确认规则、系统候选顺序、超时与日志说明见 [Scripts 说明](./Scripts/README.md)。脚本也可以在终端独立执行：

```zsh
/bin/zsh "./Scripts/InspectFlutterSdkVersion.zsh" \
  --project "/路径/Flutter项目"
```

终端首个确认提示为“👉 已了解用途与影响，按回车继续；Ctrl+C 取消：”。回车后依次执行项目校验、SDK 定位与版本探测；查询结束输出汇总报告与日志路径。不会改变全局 Flutter 默认版本，也不会写项目任何文件。其它项目继续使用各自配置。

## <span id="jobs-toc-heading-7" data-jobs-toc="v2">五、工程与项目配置支持 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```text
./
├── JobsFlutterSdkInspector.xcodeproj/   # 工程和共享 Scheme
├── JobsFlutterSdkInspector/            # 后台宿主与终端调度
├── JobsFlutterSdkInspectorFinderSync/     # Finder 菜单扩展
├── JobsFlutterShared/                # 项目识别与请求类型
├── Scripts/                         # 版本查询业务和构建后挂载脚本
├── 【MacOS】管理FlutterSDK版本查看Finder扩展.command
└── work/                            # 本工程独立构建时的本地产物（忽略）
```

`Scripts/` 的实际入口与依赖见 [脚本说明](./Scripts/README.md)。总管理器的构建产物放在总仓 `work/`，本工程独立安装入口使用本工程 `work/`；产物承担系统注册路径，清理前先停用并注销对应扩展。

| 项目项 | 当前值 |
| --- | --- |
| [**Xcode**](https://developer.apple.com/xcode) 工程 / Scheme | `JobsFlutterSdkInspector.xcodeproj` / `JobsFlutterSdkInspector` |
| 宿主产品 / Bundle ID | `JobsFlutterSdkInspector.app` / `com.jobs.JobsFlutterSdkInspector` |
| 扩展产品 / Bundle ID | `JobsFlutterSdkInspectorFinderSync.appex` / `com.jobs.JobsFlutterSdkInspector.FinderSyncExtension` |
| 最低系统 | macOS 12.0 |
| 宿主运行方式 | `LSUIElement` 后台 App，无管理窗口和 Dock 图标，完成初始化与派发后自动退出 |
| Finder 到宿主 | `jobsfluttersdkinspector://inspect?path=...` |
| 宿主业务资源 | `InspectFlutterSdkVersion.zsh`，在宿主 Resources Build Phase 中打包 |
| 构建后挂载脚本 | `Scripts/【MacOS@Xcode】EnableFinderExtension.zsh/【MacOS@Xcode】EnableFinderExtension.zsh` |

`EnableFinderExtension.zsh` 在 Xcode 构建后注册并启用固定扩展，写入系统临时目录中的 `JobsFlutterSdkInspectorBuildPhase.log`；成功后刷新 Finder，尚未启用时保留 `JobsFlutterSdkInspectorNeedsFinderRestart` 标记，宿主启用成功后消费标记。外层安装器及隔离构建设置 `JOBS_SKIP_FINDER_EXTENSION_BUILD_PHASE=1`，避免构建期间发生重复注册。

Finder 扩展只读取项目和传送 URL；终端调度由独立宿主执行。宿主复制业务资源到本次专属临时目录，以单行 `/bin/zsh` 启动载体。目录权限 `0700`、文件权限 `0600`，特殊字符路径按字面量传递；正常退出、业务失败或可捕获中断时只清理本次载体及空目录，调度失败也精确清理。业务日志由业务脚本保留。

宿主采用无 nib 的纯代码入口，`main.swift` 显式挂接并持有应用代理，在应用启动完成前注册 URL Apple event 接收器，负责冷启动时的 Finder 请求。它不创建窗口、文件选择器或管理按钮；初始化和所有 Terminal 派发完成后退出，不等待 SDK 操作结束。宿主启动、扩展注册 / 启用、接收项目、Terminal 调度与退出状态会追加写入系统 `/tmp` 目录中的固定日志 `JobsFlutterSdkInspector.log`，并同步到系统日志；它与每次业务操作自己的日志分开保存。

## 六、<span id="verification-troubleshooting">验证与排查</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

已使用临时目录和假业务脚本检查清单、路径、载体权限、退出码和并发清理。

业务脚本的三种判定分支（系统 SDK、FVM 已链接、非 Flutter 项目拒绝）已在本机用假 SDK 与假项目目录验证：FVM 链接版本与 `.fvmrc` 一致性告警、`environment` 约束满足 / 不满足 / 未判定三类结论均按预期输出。

| 现象 | 排查 |
| --- | --- |
| 没有右键菜单 | 确认扩展开关；只选一个项目根文件夹，并核对清单格式 |
| 菜单出现但点击后没有 Terminal | 核对 `JobsFlutterSdkInspector.log` 是否有本次启动、项目请求及派发记录；宿主没有窗口和 Dock 图标属于正常运行方式 |
| 扩展提示菜单上下文失效 | 关闭菜单，重新选中项目根目录或在该目录空白处右键；点击时会重新读取和验证目标 |
| 日志提示项目无效 | 文件夹可能已移动；确认不是符号链接或文件包 |
| 日志已收到请求但 Terminal 未打开 | 核对日志中的调度错误；在系统隐私设置中允许宿主自动化控制 Terminal |
| 提示未找到可执行的 Flutter SDK | 先安装 Flutter 或用 FVM 安装版本；本功能不自动安装 SDK |
| 版本查询超时 | 按终端提示查看日志；首次补齐 SDK 自动持续重试；Ctrl+C 可结束，确定本地错误按日志处理 |

宿主日志按以下阶段定位。每次复现先记录时间，避免把之前的追加记录当作本次结果：

| 最后看到的记录 | 下一步核对 |
| --- | --- |
| 没有“宿主启动，URL 接收器已注册” | 直接运行本次安装产物，核对日志中是否出现后台初始化与扩展状态记录；在系统“控制台”按 `JobsFlutterSdkInspector` / `JobsFlutterSdkInspectorFinderSync` 查看启动及扩展错误 |
| 有启动记录，没有“收到 Finder 项目请求” | 核对 Finder 点击警告和扩展日志，确认菜单对应本次安装的宿主与 URL 注册 |
| 已“收到 Finder 项目请求”，没有“正在请求 Terminal” | 查看紧接其后的项目验证或请求错误 |
| 已“正在请求 Terminal”，没有“已交给 Terminal” | 查看宿主随后写入的自动化错误；核对 Terminal 控制权限 |
| 已“已交给 Terminal” | 切到 Terminal 查看业务自述或错误；这个状态只代表启动命令已交付，SDK 操作结果仍以终端为准 |
| 已“后台初始化与所有终端派发已完成，宿主退出” | 宿主按设计退出；已派发的业务继续在 Terminal 中运行，其结果查看终端与业务日志 |

系统交互验收至少覆盖：直接运行 App 只做后台初始化后退出，不出现管理窗口、Dock 图标或 Terminal；宿主未运行时从 Finder 菜单冷启动；后台仍在处理请求时继续接收请求；项目文件夹右键和项目内空白处右键。每条菜单路径均须到达 Terminal 的首个确认，核对目标路径，再按 `Ctrl+C` 退出即可验证启动链路，无需安装工具。构建成功、签名检查和隔离单测通过都不能替代这项验收；真实 SDK 的版本查询结果还需在真实项目上单独核对。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>


### <span id="jobs-toc-heading-9" data-jobs-toc="v2">SDK获取前网络检测</span><!-- jobs-toc:heading-end -->

Flutter SDK源码、Dart首次补齐及平台制品获取前，先以目标版本/engine/架构的小Range正文核对来源与现有网络路线；显式源和代理（包含空值）保留。AUTO只在获准的官方/CFUG等价公开对象及当前已配置网络中选择，配置仅传当前SDK子进程，不持久修改Shell、Git或系统代理。健康本地Dart缓存可直接复用；获取失败自动使路线缓存失效并持续退避重测，Ctrl+C结束。构建、运行及项目依赖业务不因SDK网络错误被整段重放。
