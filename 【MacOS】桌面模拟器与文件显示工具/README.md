# JobsDesktopTools 固定顺序桌面菜单

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、顺序与范围](#menus)
- [二、安装、卸载与兼容入口](#install)
  - [2.1、面板、安装位置与清理](#%E9%9D%A2%E6%9D%BF%E3%80%81%E5%AE%89%E8%A3%85%E4%BD%8D%E7%BD%AE%E4%B8%8E%E6%B8%85%E7%90%86)
- [三、配置与失败恢复](#configuration)
- [四、源码与验证](#maintenance)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：70（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[**Finder Sync**](https://developer.apple.com/documentation/findersync) 在桌面空白处提供五项模拟器操作和文件显示开关。在项目根文件夹上右键，可直接选择适用的模拟器操作。已安装 App 自带五份业务脚本和隐藏文件偏好服务，运行时无需源码仓库或旧宿主 App。

## 一、<span id="menus">顺序与范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**固定顺序背景菜单：** 使用应用程序中的联合 App 安装时，安装事务会维护包内 `Contents/Resources/DesktopMenu.json`，由唯一的展示扩展按“新建文件 → 新建 iOS / Android / Harmony 模拟器 → Android / Harmony 模拟器检测与修复 → 显示 / 隐藏文件 → 更新开发环境（update）→ 磁盘剩余”生成完整菜单；只显示已安装且适用的功能，原独立宿主、叶开关与安装 / 卸载边界保留。普通文件夹背景按同一顺序显示新建文件、文件显示开关和磁盘剩余。跨模块固定顺序需要将这四个模块均更新到支持该清单的版本；独立构建目录路线继续使用各功能原菜单。系统手动停用当前展示扩展会暂时隐藏整组背景菜单，重新启用该扩展或从面板安装 / 更新可恢复；管理面板卸载模块时自动重选展示扩展。文件、多选和侧边栏继续沿用本功能原资格。清单损坏、身份变化和过期点击均不会派发业务。详见[右键菜单顺序资产盘点](../../.项目相关报告/右键菜单顺序资产盘点.md)。

| 顺序 | 菜单 | 保留的功能 ID | 业务入口 |
| --- | --- | --- | --- |
| 1 | 🍎 新建 iOS 模拟器 | `ios-simulator-create` | `CreateIOSSimulator.zsh --create` |
| 2 | 📱 新建 Android 模拟器 | `android-simulator-create` | `CreateAndroidSimulator.zsh --create` |
| 3 | 🌈 新建 Harmony 模拟器 | `harmony-simulator-create` | `CreateHarmonySimulator.zsh --create` |
| 4 | 🩺 Android 模拟器检测与修复 | `android-simulator-repair` | `RepairAndroidSimulator.zsh --repair` |
| 5 | 🧰 Harmony 模拟器检测与修复 | `harmony-simulator-repair` | `RepairHarmonySimulator.zsh --repair` |
| 6 | 👁️ 显示文件 / 🙈 隐藏文件 | `hidden-files-toggle` | 当前用户 Finder 偏好服务 |

桌面空白处按上表顺序显示已启用的功能。普通文件夹空白处仅保留最后一项。文件、多选、工具栏和侧边栏均不显示本扩展的菜单。

**<span id="project-simulators">项目根文件夹</span>**　在[总管理面板](../【MacOS】🧩管理Finder扩展.command)的「模拟器工具」中勾选功能并点「安装 / 更新」。在 Finder 主区域单选项目根文件夹后右键，模拟器操作与开发辅助工具组同级，可直接点击。

| 项目 | 模拟器之间的默认相对顺序（简体中文） |
| --- | --- |
| [**Android**](https://developer.android.com/) | 📱 新建Android模拟器 → 🩺 Android模拟器检测与修复 |
| [**Flutter**](https://flutter.dev/) | 🍎 新建iOS模拟器 → 📱 新建Android模拟器 → 🌈 新建鸿蒙模拟器 → 🩺 Android模拟器检测与修复 → 🧰 鸿蒙模拟器检测与修复 |
| [**鸿蒙**](https://developer.huawei.com/consumer/cn/) | 🌈 新建鸿蒙模拟器 → 🧰 鸿蒙模拟器检测与修复 |

Android 模拟器入口沿用[前端项目的识别规则](../【MacOS】前端开发相关辅助工具/README.md#project-detection)。仅有注释、备份脚本或链接目录下的清单时，普通 Gradle 工程不会出现模拟器操作。空的 `settings.gradle` 搭配当前项目内的真实 Android 清单仍可识别。

项目和桌面入口共用对应开关与脚本。项目菜单中的「鸿蒙」对应安装面板上的「Harmony」。关闭某项后，两处同时隐藏，其他操作保留相对顺序。联合 App 的[固定顺序菜单](../Scripts/OrderedFinderMenu/README.md)将所有新建项连续排列，打开项之后再连续显示修复。面板的组内顺序在各自类别中生效。使用独立构建目录时，跨扩展顺序由 Finder 决定。

项目菜单沿用管理面板的语言偏好，未取得设置时跟随系统。点击时会重新检查选中的文件夹、项目类型和功能开关。选中的项目只用于筛选菜单，终端脚本不会收到项目路径。

在 Terminal.app 中，五个模拟器操作都沿用窗口配色。菜单名为绿色粗体，说明和日志位置为绿色，回车确认提示为红色粗体，输入前恢复原色。Finder 打开的交互窗口即使继承 `NO_COLOR=1` 也按此显示，子命令的环境保持不变。需要纯文本时可用 `PLAIN_OUTPUT=1`。日志文件不含着色码。

隐藏文件菜单在文件隐藏时显示“👁️ 显示文件”，在文件可见时显示“🙈 隐藏文件”。每次打开重新读取 `com.apple.finder/AppleShowAllFiles`，异常类型或同步失败时将“⚠️ 隐藏文件状态不可用”置灰。扩展对 Finder 和管理面板的偏好域均只读，分别用于判断文件显示状态和选择项目菜单语言。非沙盒宿主按请求中指定的目标状态写入并刷新，外部状态变化后不会把同一菜单动作反向切换。

创建、修复的工具链、许可证、备份和危险确认均沿用原核心；具体能力见 [iOS 新建](<../【MacOS】新建 iOS 模拟器/README.md>)、[Android 新建](<../【MacOS】新建 Android 模拟器/README.md>)、[Harmony 新建](<../【MacOS】新建 Harmony 模拟器/README.md>)、[Android 修复](<../【MacOS】Android 模拟器检测与修复/README.md>)、[Harmony 修复](<../【MacOS】Harmony 模拟器检测与修复/README.md>)及[文件显示](<../【MacOS】显示 ／ 隐藏文件/README.md>)。Android / Harmony 的 SDK 工具、在线清单和镜像下载遇到网络失败或单次超时会自动持续重试，2～30 秒退避，直到成功或 Ctrl+C 主动结束；真实进度和逐次日志保留，明确权限、磁盘、版本及许可错误报告并停止下游。iOS 新建仅使用已经安装的 Runtime，两个修复入口不下载工具。安装、卸载和扩展登记不会执行这些业务。

Harmony 启停时，官方输出实时显示并追加到纯文本日志。查询运行状态期间也会更新等待进度。支持样式的终端将帮助和日志里的 URL 显示为绿色下划线。详情见[独立业务说明](<../【MacOS】Harmony 模拟器检测与修复/README.md>)。

## 二、<span id="install">安装、卸载与兼容入口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

菜单安装与卸载统一使用 [图形管理入口](./【MacOS】管理桌面工具Finder扩展.app)。直接打开面板，选择“安装 / 更新”或“卸载”并勾选当前范围内的功能；默认空选，点击操作按钮即确认。功能整行可切换勾选，失败日志入口保留独立动作，拖动、滚动和执行中不误选。每项显示等待、正在安装 / 卸载、成功或失败；底部日志实时滚动，可选择复制或复制全部。运行中锁定选择，关闭直接退到 Dock（程序坞）及系统状态栏，不询问、不打断任务；空闲关闭时选择后台或完全退出，默认后台。状态项可恢复原面板，完成后继续驻留供查看结果与日志。首次打开或面板源码更新后会在后台编译，失败以桌面提示和启动日志说明。

原同名 `.command` 入口保留，终端只负责唤起独立 GUI，随后结束启动脚本；本次启动任务结束后自动关闭对应终端页，安装 / 卸载、进度与实时日志均由 GUI 后台处理。已有交互 Shell 中手工调用时保留原工作会话。内部实现为 `Scripts/【MacOS】ManageExtension.zsh/【MacOS】ManageExtension.zsh`；完整仓内单功能入口使用总面板的受限范围。可独立复制的包须整体保留 `.command`、`.app`、Scripts、工程源码和资源。

启动器按自身位置定位配套文件，不依赖本机固定目录或启动时的工作目录。`.command` 会把当前包目录传给同名 App；直接打开 App 无法定位 `Scripts` 时，按提示选择同时包含同名 App 与 `Scripts/` 的原始目录，取消选择不会执行安装或卸载。

每项失败后，点击红色带下划线的“失败，见日志”，会新建 Terminal 会话并用 `cat` 显示本次完整会话日志；现有任务继续，已有终端保留。“日志文件”按钮仍用于在 Finder 中定位原始日志。

要求 [**macOS**](https://www.apple.com/macos/) 12+、完整 [**Xcode**](https://developer.apple.com/xcode/) 与 macOS SDK。上级[总管理面板](../【MacOS】🧩管理Finder扩展.command)保留六项独立选项，选择后只构建、注册本聚合工程一次；内部 `../Scripts/【MacOS】ManageFinderExtensions.zsh/【MacOS】ManageFinderExtensions.zsh` 顶部的“维护索引”说明面板、叶 ID、工程、菜单、宿主、资源及配置之间的对应关系。

本目录只保留 [桌面工具管理入口](./【MacOS】管理桌面工具Finder扩展.command)，省略 `--features` 时面板显示六项且默认空选，后台编排处理全部六项，指定时仅处理所列叶子。六个功能目录各有一个管理入口，只影响各自一叶；这些入口需要同仓 `【MacOS】桌面模拟器与文件显示工具/`，缺失时明确停止，不启用旧的重复菜单。

管理入口直接显示面板，选择操作与功能后点击按钮执行；状态和日志保留在面板中。`--action` 可预设操作，`--features` 限定逗号分隔的功能 ID；内部 `Scripts/【MacOS】ManageExtension.zsh/【MacOS】ManageExtension.zsh` 承接面板已确认的 `--action ... --non-interactive`；其 `--skip-finder-restart` 将 Finder 刷新交给外层，保留登记及身份核验。公开启动器不接受非交互执行开关。

只安装、卸载指定一项的可复制命令如下；不传 `--non-interactive` 时打开面板，并把 `--features` 限定为可见范围，仍需勾选并点击操作按钮：

```shell
/bin/zsh ./【MacOS】管理桌面工具Finder扩展.command \
  --action install \
  --features ios-simulator-create

/bin/zsh ./【MacOS】管理桌面工具Finder扩展.command \
  --action uninstall \
  --features ios-simulator-create
```

安装合并当前选择；只在首次迁移时带入 PlugInKit 明确启用的旧六项。后续安装不重新打开已关闭的旧功能。卸载只移除选定叶子，仍有其它项时保留聚合 App 和扩展；最后一项关闭后停用并注销扩展，保留源码、App 产物和所有业务数据。卸载隐藏开关不会改变当前显示状态。

### 2.1、<span id="面板、安装位置与清理">面板、安装位置与清理</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**主题与语言：** 面板右上角可选择“跟随系统 / 黑夜 / 白天 / 液态玻璃”和“简体中文 / 繁体中文 / 英文 / 跟随系统”，默认均为“跟随系统”。主题和语言下拉入口紧凑显示，当前文字居中；窄窗无法与标题同排时，工具组移至标题下一行并保持右对齐。选择后即时更新并保存，下次打开自动恢复；总面板、随包面板及联合 App 内置面板共用当前用户设置。切换保留勾选、安装 / 卸载任务、进度与日志；界面功能名称、状态和对话框按所选语言显示，后台工具原始日志保留原文。系统主题变化随原生外观更新，跟随系统语言在系统区域通知或窗口重新激活时重新读取。

**安装 / 卸载位置：** 面板提供“使用「应用程序」中的联合 App 安装 / 卸载”复选框，首次打开默认勾选，可手动取消。不勾选时沿用本地 `work` 内的构建产物；勾选时将所选功能统一安装到 `/Applications/Jobs自定义右键菜单.app`，面板同时显示这个联合 App 的名字。完整宿主及其扩展收在联合 App 内，不再为本轮所选功能生成其它顶层 App。安装到应用程序后，清理仓库构建输出或移走源码不影响已安装功能；构建目录模式仍须保留正在使用的 App。两种方式都保留各功能自身的工具链依赖。

**安装后清理：** 仅在“安装 / 更新”且勾选应用程序路线时，显示“安装成功后清除此轮构建产物”；首次打开默认勾选，可手动取消。保持勾选时，只有当前模块部署、登记和提交全部成功才清理本轮对应的 DerivedData；卸载模式隐藏但保留当前选择，返回安装时恢复；构建目录路线隐藏并清空该选项。失败安装保留构建产物，清理失败会提示并保留已安装功能；不会整目录清理所有 `work`、其它模块或源码。

卸载按同一复选框选定的位置执行，所选位置没有 App 时保留另一位置及其功能配置；共享宿主仍有未卸载菜单时保留 App，最后一项移除后注销并删除该功能模块；联合 App 的最后一个模块移除后才删除外层 `Jobs自定义右键菜单.app`。切换位置安装会把登记切到新位置，构建目录中的另一份产物保留；所选功能的旧版顶层自有 App 在成功提交后收拢至联合 App，未知 App 不覆盖或删除。完整说明见[App 部署支持库](./Scripts/【MacOS】AppDeployment.zsh/README.md)。


**独立清理与停止：** 安装位置与安装后自动清理两个复选框紧邻排列，窄窗按需换行；红色“🧹 清除构建产物”按钮位于底部主操作按钮右侧，安装 / 更新和卸载两种模式保持一致。应用程序路线显示红底白字的“🧹 清除构建产物”按钮，安装 / 卸载页签均可单独清理当前勾选功能，不要求重新安装；没有勾选或正在执行任务时禁用。“安装成功后清除此轮构建产物”复选框仅在应用程序安装模式出现，首次打开默认勾选，可手动取消。构建目录路线隐藏并清空自动清理复选框，独立清理按钮保持显示但禁用，避免清除正在使用的产物。清理须核验已安装联合 App、精确扩展登记与来源占用，失败保留运行功能，不清理源码或其它模块。

安装中原操作按钮改为“停止安装”。点击只请求完成当前共享 App 安装单元后停止，不终止其编译、签名、登记或回滚；后续单元标记“未执行”，不计失败或已完成百分比。同一共享 App 的叶功能一起提交。清理使用独立计时，不覆盖安装或卸载耗时。

**App 管理授权：** 新版 GUI 从名称固定的 `Jobs右键菜单管理面板.app` 运行。若 macOS 拒绝修改联合 App，面板显示授权入口并停止后续安装；在“系统设置 → 隐私与安全性 → App 管理”中添加 / 启用实际负责的管理面板后重试。此权限用于允许 App 更新或删除其它 App，参见 [Apple 官方说明](https://support.apple.com/en-au/guide/mac-help/mchl211c911f/mac)。普通目录可写不能替代此授权，不使用提权运行整个安装器或修改 TCC 数据库。

## 三、<span id="configuration">配置与失败恢复</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**桌面背景菜单构建记录**　[JobsDesktopTools.app](../work/FixedDesktopMenu-20261118/JobsDesktopTools.app) 与[源码 / 产物回执](../work/FixedDesktopMenu-20261118/receipt.json)对应，包含双架构宿主、FinderSync 与业务资源；仅完成隔离构建，安装和真实菜单验收另列。

| 对象 | 位置 / 标识 |
| --- | --- |
| 宿主 / 扩展 ID | `com.jobs.desktoptools` / `com.jobs.desktoptools.findersync` |
| 固定请求 | `jobsdesktoptools://perform/<功能ID>`；隐藏项另带唯一 `show=1` 或 `show=0` |
| 功能配置 | `~/Library/Application Support/JobsDesktopTools/EnabledFeatures.txt` |
| 迁移标记 | 同目录 `MigrationVersion.txt` |
| 产物 | `work/DerivedData/Build/Products/Debug/JobsDesktopTools.app` |
| 扩展 | App 内 `Contents/PlugIns/JobsDesktopToolsFinderSync.appex` |
| 安装 / 卸载日志 | 系统临时目录 `JobsDesktopToolsInstall.log` |
| 事务备份 | 系统临时目录 `JobsDesktopToolsTransaction.*/`，实际路径打印在日志中 |

配置按真实账户 Home 寻址，避免 Finder 沙盒容器重定向。缺失、空值、损坏、未知 ID、重复项、不可读文件和符号链接均不会默认全开。菜单点击和宿主派发再次校验当前功能开关，外部 URL 不能携带任意路径或命令。

管理器使用专用互斥锁。安装先备份现有 App 和配置，再构建、核对身份与深度签名、验证新扩展精确路径已启用，之后原子发布配置并停用旧六个扩展。失败或中断恢复本事务发布的配置、迁移标记和原启用状态；检测到外部改动时保留外部内容及事务备份，不覆盖未知改动。锁异常残留时，先检查是否仍有管理操作，再处理日志中指出的 `.manager-lock`，不要并行启动第二次安装。

## 四、<span id="maintenance">源码与验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

独立构建时，桌面菜单由 `Shared/DesktopMenuAction/` 维护六项内部顺序。联合 App 的背景菜单由四个相关功能内同源的 `Shared/OrderedDesktopMenu/OrderedDesktopMenuCoordinator.swift` 统一维护跨模块顺序与精确宿主派发。`JobsDesktopToolsFinderSync/FinderSync.swift` 负责资格、动态标题和点击；`DesktopActionExecutor` 负责宿主派发。`Resource/` 与 `Core/` 的原功能副本来源、目标路径及 SHA-256 记录在 [SourceManifest.json](./SourceManifest.json)，更新核心时同步副本并逐字节核对。脚本与旧启动器保持原样，不为聚合改动其业务语义。

[项目识别与菜单顺序](./Shared/SimulatorProject/SimulatorProject.swift)按项目类型返回适用操作。[菜单请求](./Shared/DesktopMenuRequest/DesktopMenuRequest.swift)只携带固定动作和受支持的语言标识。联合菜单遇到只支持桌面标题的旧宿主时，沿用原桌面请求。

以下验证只使用临时程序、文件和系统边界替身，不运行安装器、不注册扩展、不刷新 Finder、不切换隐藏文件或操作模拟器：

```shell
ruby Tests/MenuTests.rb/MenuTests.rb
```

菜单回归覆盖全部 64 种叶子组合、固定顺序、动态隐藏状态、读失败禁用、普通目录背景、失效上下文及固定请求。安装回归覆盖首次迁移、部分卸载、最后一项关闭、配置／标记失败回滚、外部并发修改保护、临时路径及资源字节一致。旧目录安装测试继续验证原构建 helper 和真实兼容入口转发；真实 Finder 加载与模拟器业务验收单独记录。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
