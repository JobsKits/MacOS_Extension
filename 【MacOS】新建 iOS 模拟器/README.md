# `JobsIOSSimulatorCreator` 新建 iOS 模拟器

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、安装与卸载](#installation)
  - [1.1、菜单管理与清理](#%E8%8F%9C%E5%8D%95%E7%AE%A1%E7%90%86%E4%B8%8E%E6%B8%85%E7%90%86)
- [二、使用方式](#usage)
- [三、依赖、自检与影响范围](#requirements)
- [四、目录与安装单元](#layout)
- [五、模块与业务流程](#flow)
- [六、构建、验证与常见问题](#verification)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：116（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

在系统桌面空白处右键选择「🍎 新建 iOS 模拟器」，或右键单个 [**Flutter**](https://flutter.dev/) 项目根文件夹选择「🍎 新建iOS模拟器」。

## 一、<span id="installation">安装与卸载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

本工程是 [MacOS@Extension](../README.md) 中的普通源码目录，包含独立 `.xcodeproj`、Scheme、Bundle ID、统一管理入口；没有独立 Git 或子模块。业务从[原初始化脚本](../../../JobsCommand@iOS/【MacOS】其他/【MacOS】📱双击初始化iOS模拟器.command/README.md)整理，脚本随 App 打包，不依赖原脚本仍在磁盘上。不执行原脚本的 Simulator 清场，不影响已有设备。

菜单安装与卸载统一使用 [图形管理入口](./【MacOS】管理iOS模拟器Finder扩展.app)。直接打开面板，选择“安装 / 更新”或“卸载”并勾选当前范围内的功能；默认空选，点击操作按钮即确认。功能整行可切换勾选，失败日志入口保留独立动作，拖动、滚动和执行中不误选。每项显示等待、正在安装 / 卸载、成功或失败；底部日志实时滚动，可选择复制或复制全部。运行中锁定选择，关闭直接退到 Dock（程序坞）及系统状态栏，不询问、不打断任务；空闲关闭时选择后台或完全退出，默认后台。状态项可恢复原面板，完成后继续驻留供查看结果与日志。首次打开或面板源码更新后会在后台编译，失败以桌面提示和启动日志说明。

原同名 `.command` 入口保留，终端只负责唤起独立 GUI，随后结束启动脚本；本次启动任务结束后自动关闭对应终端页，安装 / 卸载、进度与实时日志均由 GUI 后台处理。已有交互 Shell 中手工调用时保留原工作会话。内部实现为 `Scripts/【MacOS】ManageExtension.zsh/【MacOS】ManageExtension.zsh`；完整仓内单功能入口使用总面板的受限范围。可独立复制的包须整体保留 `.command`、`.app`、Scripts、工程源码和资源。

启动器按自身位置定位配套文件，不依赖本机固定目录或启动时的工作目录。`.command` 会把当前包目录传给同名 App；直接打开 App 无法定位 `Scripts` 时，按提示选择同时包含同名 App 与 `Scripts/` 的原始目录，取消选择不会执行安装或卸载。

本入口转交 [JobsDesktopTools](../【MacOS】桌面模拟器与文件显示工具/README.md)，只管理 `ios-simulator-create`，需要保留同仓聚合工程源码。旧宿主、扩展与 Xcode 工程仍供实现参考和隔离验证；常规菜单安装不再注册本目录的旧独立扩展。

需要 macOS 12+、完整 [**Xcode**](https://developer.apple.com/xcode/) 与 macOS SDK。安装成功后启用本入口对应功能并保留其它已装选择；卸载仅减去对应功能，仍有其它项时保留共享 App 和登记，最后一项才停用聚合扩展。源码、用户工程、SDK、模拟器、业务数据和既有业务配置保留；安装与卸载只管理菜单，不执行菜单业务。操作完成后刷新 Finder，请先结束 Finder 文件搬移。

安装 / 卸载日志为系统临时目录中的 `JobsDesktopToolsInstall.log`。

也可从 [总管理面板](../【MacOS】🧩管理Finder扩展.command) 选择一个或多个功能，在同一面板切换安装 / 更新或卸载。

### 1.1、<span id="菜单管理与清理">菜单管理与清理</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

当前菜单安装由 [JobsDesktopTools](../【MacOS】桌面模拟器与文件显示工具/README.md#project-simulators) 统一承载。本目录的管理入口只启停 `ios-simulator-create` 这一叶；需要同仓 `【MacOS】桌面模拟器与文件显示工具/` 源码。桌面按三项新建、两项修复和文件显示开关排列，项目菜单按平台筛选。普通目录背景仅保留文件显示开关。独立构建目录下的产物位于 `../【MacOS】桌面模拟器与文件显示工具/work/DerivedData/Build/Products/Debug/JobsDesktopTools.app`，安装／卸载日志统一为系统临时目录 `JobsDesktopToolsInstall.log`。本目录原工程、旧 Bundle ID、旧 URL 仍保留，后文源码标识用于兼容实现参考，不是当前安装器注册目标。


**安装 / 卸载位置：** 面板提供“使用「应用程序」中的联合 App 安装 / 卸载”复选框，首次打开默认勾选，可手动取消。不勾选时沿用本地 `work` 内的构建产物；勾选时将所选功能统一安装到 `/Applications/Jobs自定义右键菜单.app`，面板同时显示这个联合 App 的名字。完整宿主及其扩展收在联合 App 内，不再为本轮所选功能生成其它顶层 App。安装到应用程序后，清理仓库构建输出或移走源码不影响已安装功能；构建目录模式仍须保留正在使用的 App。两种方式都保留各功能自身的工具链依赖。

**安装后清理：** 仅在“安装 / 更新”且勾选应用程序路线时，显示“安装成功后清除此轮构建产物”；首次打开默认勾选，可手动取消。保持勾选时，只有当前模块部署、登记和提交全部成功才清理本轮对应的 DerivedData；卸载模式隐藏但保留当前选择，返回安装时恢复；构建目录路线隐藏并清空该选项。失败安装保留构建产物，清理失败会提示并保留已安装功能；不会整目录清理所有 `work`、其它模块或源码。

卸载按同一复选框选定的位置执行，所选位置没有 App 时保留另一位置及其功能配置；共享宿主仍有未卸载菜单时保留 App，最后一项移除后注销并删除该功能模块；联合 App 的最后一个模块移除后才删除外层 `Jobs自定义右键菜单.app`。切换位置安装会把登记切到新位置，构建目录中的另一份产物保留；所选功能的旧版顶层自有 App 在成功提交后收拢至联合 App，未知 App 不覆盖或删除。完整说明见[App 部署支持库](./Scripts/【MacOS】AppDeployment.zsh/README.md)。


**独立清理与停止：** 安装位置与安装后自动清理两个复选框紧邻排列，窄窗按需换行；红色“🧹 清除构建产物”按钮位于底部主操作按钮右侧，安装 / 更新和卸载两种模式保持一致。应用程序路线显示红底白字的“🧹 清除构建产物”按钮，安装 / 卸载页签均可单独清理当前勾选功能，不要求重新安装；没有勾选或正在执行任务时禁用。“安装成功后清除此轮构建产物”复选框仅在应用程序安装模式出现，首次打开默认勾选，可手动取消。构建目录路线隐藏并清空自动清理复选框，独立清理按钮保持显示但禁用，避免清除正在使用的产物。清理须核验已安装联合 App、精确扩展登记与来源占用，失败保留运行功能，不清理源码或其它模块。

安装中原操作按钮改为“停止安装”。点击只请求完成当前共享 App 安装单元后停止，不终止其编译、签名、登记或回滚；后续单元标记“未执行”，不计失败或已完成百分比。同一共享 App 的叶功能一起提交。清理使用独立计时，不覆盖安装或卸载耗时。

**App 管理授权：** 新版 GUI 从名称固定的 `Jobs右键菜单管理面板.app` 运行。若 macOS 拒绝修改联合 App，面板显示授权入口并停止后续安装；在“系统设置 → 隐私与安全性 → App 管理”中添加 / 启用实际负责的管理面板后重试。此权限用于允许 App 更新或删除其它 App，参见 [Apple 官方说明](https://support.apple.com/en-au/guide/mac-help/mchl211c911f/mac)。普通目录可写不能替代此授权，不使用提权运行整个安装器或修改 TCC 数据库。

## 二、<span id="usage">使用方式</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

两处共用一个开关。在 Terminal 选择机型与系统，输入名称或留空回车，再核对清单并确认创建。本目录保留 Jobs 维护的独立宿主与 Finder Sync 扩展，旧版功能核对日期为 2026-10-21。

| 入口 / 行为 | 结果 |
| --- | --- |
| 系统桌面空白处 | 显示「🍎 新建 iOS 模拟器」。开发辅助工具组在桌面空白处隐藏。 |
| 主区域单选 Flutter 项目根文件夹 | 「🍎 新建iOS模拟器」与「🦋 Flutter开发相关辅助工具」同级。 |
| 文件夹空白处、文件、多选、侧边栏及其它文件夹 | 隐藏本入口。其它扩展仍按各自的项目条件显示。 |
| 系统版本与设备 | 完整保留 iPhone / iPad，优先显示有可搭配系统的型号，本机无可搭配系统的型号带“（本机无可搭配系统）”标注；选定型号后只列匹配该型号的系统，清单中显示已装、匹配及排除数量，确认支持的最新系统排首位，未确认支持的系统带“（未确认支持）”标注，回车采用首条实际选项。 |
| 选择与取消 | 使用 [**fzf**](https://formulae.brew.sh/formula/fzf) 时，首行是返回且未筛选时默认定位第二行。按 `↑/↓` 或 `Tab` 移动，回车确认。按 `←` 依次从确认页返回命名、系统、机型和自述。回到自述会再次等待回车，沿用本轮体检和日志。按 `Esc` 或 `Ctrl+C` 取消。 |
| 创建结果 | 阅读绿色自述后按回车，依次选机型、系统，再输入模拟器名称。直接回车采用默认名，重名或格式有误时重新输入。绿色清单列出机型、系统和模拟器名，黄色文字说明兼容性、工具链和日志位置。核对后在「创建并启动上述模拟器」上按回车才会创建。失败保留日志和已创建的 UDID。 |



两个入口使用相同的选择、命名与确认流程。完整列出 iPhone / iPad，按本机已装系统的兼容性调整推荐顺序（本机无可搭配系统的型号带“（本机无可搭配系统）”标注）→ 选定机型后只列匹配该型号的 Runtime，并打印“本机已装 N 个系统，其中 M 个匹配”（未确认支持的系统带“（未确认支持）”标注）→ 输入名称并核对清单 → `simctl create` 最终校验 → 启动。独立 `.command` 是核心规范源，右键脚本保留自包含副本并随 App 打包；两者均可脱离另一份文件运行，同步后需检查核心块一致，避免平行维护时分叉。不会把某个新 Runtime 的支持列表当成全部可选机型。

例如本机的 iOS 27.1 仅列出 Duo，而 27.0 支持 iPhone 18 Pro：直接回车首选 **iPhone 18 Pro / iOS 27.0**；88 个机型中 25 个（iPhone 8 / 7 / 6s、iPad Air 2 等老型号）本机无可搭配系统，选择前即可识别，误选后选择「重新选择型号和系统」回到机型选择。机型与系统不硬编码，`--check` 可只读查看当前电脑的机型匹配数量、每个系统支持的机型数及回车首选组合。兼容字段缺失时保留未知候选，不能据此保证创建成功；若组件不足则提示安装对应 Runtime。

| 入口封装 | 核心执行前的策略 |
| --- | --- |
| 独立双击脚本 | 保留构建 / 设备状态检查、原有清场确认与 Homebrew / fzf 自检；强制关闭必须输入 `YES`。 |
| 桌面或 Flutter 项目右键 | 直接体检工具链后进入相同核心，保留已有设备与调试会话。仅在确认后按需准备缺失的 fzf。 |
| 两侧 `--help` / `--check` | 在清场、安装及创建前分流；无 TTY 也可只读运行。 |

宿主是无 Dock 图标的后台转发进程，终端派发完成即退出。

1、从桌面或 Flutter 项目右键菜单选择新建 iOS 模拟器，阅读终端自述并回车，型号和系统使用 fzf 选择，初始高亮首选项；系统面板按 `←` 返回型号，Esc / Ctrl+C 取消。可输入自定义名称或直接回车采用默认名。确认清单后再回车创建并启动。若 Xcode 报告组合不兼容，可选中「重新选择型号和系统」。

2、创建成功会启动新设备，并打开所选 Xcode 配套的 Simulator 或 Device Hub。Device Hub 中按终端输出的设备名选中设备即可；新建的是 CoreSimulator 设备，不会在桌面生成一个文件夹。窗口启动失败时，终端保留新 UDID，可在 Xcode 中找到该设备。

## 三、<span id="requirements">依赖、自检与影响范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 依赖 | 健康检查 / 边界 |
| --- | --- |
| [**macOS**](https://www.apple.com/macos/) 12.0+ | 两个 target 的部署目标为 12.0，桌面菜单依赖 Finder Sync。 |
| [**Xcode**](https://developer.apple.com/xcode/) | 完整 Xcode、有效开发目录、macOS SDK（构建）和可用 `simctl`（创建）；只装 Command Line Tools 不够。 |
| [**iOS Simulator**](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices) | 至少一个本机可用 iOS Runtime；缺失时明确提示在 Xcode 的 Components / Platforms 安装，不自动下载。兼容传统 Simulator 与本机 Xcode 27.1 的 Device Hub。 |
| zsh / osascript / JXA | 系统工具，JSON 通过 JXA 解析，不需要 Python、Node、Ruby 或额外包运行创建流程。 |
| [**fzf**](https://github.com/junegunn/fzf) | 交互创建必需，先检查可执行性；缺失或损坏时在首屏确认后通过 Homebrew 准备并复检，失败则停止。`--help` / `--check` 不使用选择器。 |

本地依赖链为 `FinderSync → 后台宿主 → Terminal → zsh / JXA → 所选 Xcode simctl → 可用 iOS Runtime`。只查询环境并新增所选设备，不修改 `xcode-select`、代理、Shell 配置、其它设备或运行时。创建新设备会使用磁盘空间，设备数据由 CoreSimulator 管理。

只读自检和直接终端入口（在本工程目录）：

```shell
/bin/zsh ./Scripts/【MacOS】CreateIOSSimulator.zsh/【MacOS】CreateIOSSimulator.zsh --help
/bin/zsh ./Scripts/【MacOS】CreateIOSSimulator.zsh/【MacOS】CreateIOSSimulator.zsh --check
/bin/zsh ./Scripts/【MacOS】CreateIOSSimulator.zsh/【MacOS】CreateIOSSimulator.zsh
```

自检不会创建、启动、删除设备或安装工具。运行时固定从 App 的资源目录取得脚本，工程复制到任意目录后仍可独立构建和安装。

## 四、<span id="layout">目录与安装单元</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```text
./
├── JobsIOSSimulatorCreator.xcodeproj/  # 宿主 + 内嵌 Finder 扩展
├── JobsIOSSimulatorCreator/           # main / AppDelegate / Terminal 转发
├── JobsIOSSimulatorFinderSync/        # 旧扩展仅提供桌面空白菜单
├── Scripts/                          # 创建业务与构建后启用入口
└── 【MacOS】管理iOS模拟器Finder扩展.command
```

| 标识 | 值 |
| --- | --- |
| 宿主 / Scheme | `JobsIOSSimulatorCreator` |
| Finder 扩展产品 | `JobsIOSSimulatorFinderSync.appex` |
| 宿主 Bundle ID | `com.jobs.iossimulatorcreator` |
| 扩展 Bundle ID | `com.jobs.iossimulatorcreator.findersync` |
| 安装面板功能 ID | `ios-simulator-create` |
| 唯一业务 URL | `jobsiossimulatorcreator://simulator/create`，拒绝其它动作和附加参数 |

总管理器产物位于仓库 `work/JobsIOSSimulatorCreatorDerivedData/`，独立安装器产物位于本工程 `work/DerivedData/`。系统直接注册相应位置的 App / appex，使用期间保留该目录，清理前先卸载。两种安装方式使用相同 Bundle ID，不同时维护多份注册副本。

## 五、<span id="flow">模块与业务流程</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```mermaid
flowchart LR
    F["旧版 FinderSync.swift<br/>仅桌面空白右键"] --> R["固定 create 请求"]
    R --> A["main.swift / AppDelegate.swift<br/>后台宿主"]
    A --> L["TerminalLauncher<br/>安全传参"]
    L -.-> T["外部 Terminal.app"]
    T --> S["Scripts/【MacOS】CreateIOSSimulator.zsh/【MacOS】CreateIOSSimulator.zsh"]
    S -.-> X["外部 Xcode / simctl / CoreSimulator"]
```

```mermaid
flowchart TD
    A["CreateIOSSimulator.zsh<br/>自述与回车确认"] --> B["检查 Xcode / simctl / JSON"]
    B --> C{"有可用 iOS Runtime?"}
    C -->|否| D["提示安装运行时并退出"]
    C -->|是| E["选择机型与系统"]
    E --> N["输入名称或回车用默认名"]
    N --> F{"核对机型、系统、模拟器名"}
    F -->|返回| N
    F -->|否| G["取消，不新增设备"]
    F -->|是| H["simctl create"]
    H --> K{"组合受支持且创建成功?"}
    K -->|明确不兼容| M{"重新选择型号和系统?"}
    M -->|是| E
    M -->|取消| L
    K -->|其它失败| L["显示错误并停止"]
    K -->|是| I["simctl boot / 打开 Simulator"]
    I --> J["输出名称、UDID 与日志"]
```

## 六、<span id="verification">构建、验证与常见问题</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本工程目录只编译源码、跳过扩展注册：

```shell
JOBS_SKIP_FINDER_EXTENSION_BUILD_PHASE=1 xcodebuild \
  -project ./JobsIOSSimulatorCreator.xcodeproj \
  -scheme JobsIOSSimulatorCreator \
  -configuration Debug \
  -derivedDataPath ./work/VerificationDerivedData \
  build
```

- 运行测试与脚本职责见 [Scripts 说明](./Scripts/README.md)；开发验证只使用临时夹具，不创建真实模拟器。
- 菜单没有出现：确认扩展已启用、App 与 appex 签名有效、注册路径还存在，然后重新打开桌面右键菜单。Finder 菜单注册机制依据 [Apple Finder Sync 文档](https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/Finder.html)。
- 没有可用系统：到 Xcode 的 Components / Platforms 下载 iOS Runtime，再重试。运行时与设备是不同对象，说明见 [Apple 添加模拟器文档](https://developer.apple.com/documentation/safari-developer-tools/adding-additional-simulators)。
- 机型只剩 Duo：旧右键版先选 Runtime 再按白名单过滤。本机 2026-10-20 只读快照中 iOS 27.1 的名单只有 iPhone Duo，27.0 有 62 种设备。现按原脚本先列完整型号；传统机型可选 27.0 等支持它的系统，不能据此假定 27.1 支持全部机型。取得新源码后在目标 Mac 重新运行安装器，App 内的旧脚本才会被替换，仅更新源码目录不会改变已安装产物。
- Xcode 27 没有旧 `Simulator.app`：脚本会核验同一 Xcode 内的 Device Hub 并打开，不因此阻断创建。新的设备管理方式见 [Apple Device Hub 文档](https://developer.apple.com/documentation/xcode/managing-your-simulated-and-physical-devices-in-device-hub)。
- 无法打开 Terminal：在系统设置的“隐私与安全性 → 自动化”检查宿主控制 Terminal 的权限；不自动修改 TCC 数据库。
- 创建后启动失败：保留 UDID 和日志，修复环境后在 Xcode / Simulator 中启动；程序不以删除新设备掩盖失败。
- 选择列表重复出现：正常创建只选择一轮型号和系统。创建失败不会自动回到列表；明确不兼容时，可在菜单中选择「重新选择型号和系统」，按 `Esc` 或 `Ctrl+C` 停止。宿主在同一次运行中只派发一次合法创建请求，重复 URL 回调只记日志；已派发完成也不再次打开 Terminal。目标 Mac 需重新运行安装器以更新宿主与内嵌脚本。若仍重复，保留终端显示的业务日志和系统临时目录中的 `JobsIOSSimulatorCreator.log`，据此区分业务重选与重复启动。
- 一路回车遇到 `Incompatible device` / 403：型号首项与最新系统未必兼容，用户日志中的 iPhone 18 Pro / iOS 27.1 即属此类。现在选定型号后按 Runtime 的 `supportedDeviceTypes` 匹配，不再把两个独立列表的首项直接拼接；列表只显示匹配该型号的系统并标注数量，未被明确支持的系统带“（未确认支持）”。有效支持名单优先于通用版本范围；名单缺失或不完整时，仅以有效版本上下限排除明确越界的系统，其余保留为未知候选。
- 本工程无服务器、API、假数据模式或网络图片；列表只来自本机真实 CoreSimulator，空列表提供修复提示，重新运行即可重新读取。

旧独立扩展的桌面路径处理　沙盒中的 `NSHomeDirectoryForUser` 仍可能返回容器 Home，导致只监控 `Data/Desktop` 别名而收不到真实桌面的菜单回调。现用 `getpwuid_r(getuid())` 取得真实 Home，保留系统桌面别名，并监控根目录 `/` 接收 Finder 回调；菜单层按桌面完整路径白名单过滤，普通文件夹背景及所有选中项菜单均隐藏。白名单命中不依赖桌面文件属性读取权限。

2026-12-20 的隔离验证覆盖机型、系统、命名冲突、返回改名、回到自述、确认及取消。测试使用设备命令替身，未实际创建或启动模拟器。

历史验证日期 **2026-10-21（Asia/Shanghai）**：两侧分别通过同一套 57 项 / 429 断言隔离回归，核心块字节一致；覆盖 fzf 首项直接创建兼容组合、仅安装 Duo 系统时优先推荐 Duo 但保留传统机型、未知兼容字段保留、白名单优先级、版本边界、机型“（本机无可搭配系统）”标注、系统“（未确认支持）”标注与确认前风险提示、无可搭配系统时精确 `r` 重选、`catalog-summary` 数量汇总，以及既有取消、失败不重弹、只读分流和独立入口前置等边界。用户日志已经确认旧默认 iPhone 18 Pro / iOS 27.1 被 Xcode 以 403 / `Incompatible device` 拒绝；本机两侧真实只读 `--check` 均保留 88 种机型（其中 63 个已有可搭配系统，25 个本机无可搭配系统；iOS 27.0 支持 62 个机型、27.1 支持 1 个机型），首选组合均为 iPhone 18 Pro / iOS 27.0。此前真实 AppDelegate 配假 Model 的隔离回归已通过 26 条断言，生产宿主相关源码 Swift 类型检查通过；本轮未修改宿主。没有创建或启动真实模拟器，目标机器需重新安装后验收。

宿主与菜单既有验收：Xcode **27.1 / 27A9275**、macOS arm64 的 Debug 双 target 构建与 ad-hoc 深度签名验证通过；安装注册 10 项 / 66 断言、原生传输与菜单 66 断言、父安装映射 19 项 / 108 断言通过。真实只读 `--check` 已核验同一 Xcode 的 Device Hub。桌面范围回归 `Tests/DesktopFinderMenuTests.rb` 直接执行真实菜单源码，177 条 Swift 菜单断言通过。

本机已完成 8 个相关扩展的增量构建、深度签名和原路径启用校验，并统一刷新一次 Finder；其它四项扩展的注册路径与启用状态保留。现行产物使用总管理器的 `work/<工程名>DerivedData/` 位置。**真实桌面与普通文件夹空白右键均已验证：桌面只新增“新建 iOS 模拟器”；普通空文件夹保留原有通用菜单，不显示模拟器入口。** 验收截图属于本机 `work/` 生成产物，当前工作树未携带，不作为可分发文件链接。没有创建或启动真实模拟器，系统自动化授权和实际创建仍按实机运行验收。

桌面与普通文件夹菜单已完成实机验证；编译、菜单与隔离回归不替代真实系统授权和创建设备的验收。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
