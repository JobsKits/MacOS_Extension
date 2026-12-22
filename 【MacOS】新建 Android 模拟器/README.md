# 桌面右键新建 Android 模拟器

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行与依赖](#jobs-toc-heading-2)
- [二、安装单元与目录](#jobs-toc-heading-3)
- [三、调用流程与验证](#jobs-toc-heading-4)
- [四、安装位置、卸载与清理](#%E5%AE%89%E8%A3%85%E4%BD%8D%E7%BD%AE%E3%80%81%E5%8D%B8%E8%BD%BD%E4%B8%8E%E6%B8%85%E7%90%86)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：74（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

> 在桌面空白处或单个 [**Android**](https://developer.android.com/)、[**Flutter**](https://flutter.dev/) 项目根文件夹上右键，打开 Terminal 完成环境检查、选择机型及系统映像、创建并启动 Android AVD。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、运行与依赖</span><!-- jobs-toc:heading-end -->

| 入口 | 行为 |
| --- | --- |
| 桌面空白右键 | 新建 Android AVD，不要求 Flutter 项目。 |
| 主区域单选 Android 或 Flutter 项目根文件夹 | 「📱 新建Android模拟器」与开发辅助工具组同级，与桌面入口共用开关。 |
| 文件夹空白处、文件、多选、侧边栏及其它文件夹 | 不显示本菜单。 |
| [管理入口：安装 / 更新](./【MacOS】管理Android模拟器Finder扩展.command) | 选择安装模式后立即执行，只增加对应功能，保留其它已装菜单。 |
| [管理入口：卸载](./【MacOS】管理Android模拟器Finder扩展.command) | 选择卸载模式后立即执行，只移除对应菜单，保留其它功能与业务数据。 |

安装依赖 macOS 12.0+、完整 [**Xcode**](https://developer.apple.com/xcode/) 及 macOS SDK；创建 Android 模拟器使用 [**Android SDK Command-line Tools**](https://developer.android.com/tools)、可用 Java、`sdkmanager`、`avdmanager`、`emulator` 与匹配主机架构的系统映像。SDK 位置由当前环境和标准安装位置发现，不写死本机路径。

首屏明确说明影响后，回车即授权本次自动体检并补齐必要工具链，健康组件复用，不再逐层询问是否安装。SDK 根目录不存在时自动建立；Java 优先复用配置项、[**Android Studio**](https://developer.android.com/studio) 内置 JBR 或现有安装，均不可用才从 Adoptium 官方源安装可校验的用户级 [**Temurin 21**](https://adoptium.net/installation/archives/)，仅对本次进程设置 `JAVA_HOME`。Command-line Tools 缺失、损坏或仅有 Android CLI 下载启动器时，从 Google 官方元数据选择已验证传统 CLI 契约的稳定兼容版 21.0 归档（匹配主机架构或官方通用 macOS 包），校验长度、摘要和 ZIP 内容，在 SDK 同卷 `0700` 私有目录解压并排他发布独立版本，保留原有工具；缺失 emulator 自动补装，损坏时仅通过官方管理器重装 emulator 工具包，保留 AVD 与系统映像。网络失败、断流或单次超时后持续自动重试 SDK / Java 元数据、归档、在线清单与选定组件，间隔从 2 秒递增至最多 30 秒，无次数或总时长上限；归档保留可续传内容，Ctrl+C 可结束当前下载及重试。每层安装后仍复检；路径、权限、磁盘、版本或许可错误明确报告，环境未就绪不继续创建。

Command-line Tools 23.0 的 `sdkmanager` 会转调 Android CLI 下载启动器，即使 `--version` 也可能联网下载额外程序；不能据此认定工具包损坏，也不能把它用于承诺离线的 `--check`。本入口静态识别并跳过该包装器，保留 23.0，优先复用本地传统工具；缺失才新增 21.0，不覆盖 `latest`。21.0 的归档地址、字节长度和摘要始终读取官方清单；官方不再提供该版本时明确停止，不静默转用不同命令契约。

受限网络下，curl 下载与 Java `sdkmanager` 查询 / 安装共用本次代理。顺序为 `ANDROID_SIM_PROXY`、`https_proxy` / `HTTPS_PROXY`、`all_proxy` / `ALL_PROXY`，最后读取 macOS 已启用的 HTTPS / HTTP / SOCKS 静态代理；不修改任何持久设置。支持 `http://主机:端口`、`socks5://主机:端口`（不含认证信息），`direct` 强制本次直连；保留 `NO_PROXY` 对 Google 仓库的直连排除。PAC 和认证代理需使用 Android Studio SDK Manager，或提供可用的本地静态代理。例如：

```shell
ANDROID_SIM_PROXY=http://127.0.0.1:7890 /bin/zsh ./Scripts/CreateAndroidSimulator.zsh --prepare
```

绿色自述后按空回车继续。依次选择机型、系统映像并输入模拟器名，直接回车沿用默认名。清单用绿色显示机型、系统和模拟器名，黄色显示提示。回车确认后才下载缺失映像、创建并启动。带返回行的 fzf 菜单默认选中第一项业务。按 `←` 可从确认页依次返回命名、系统和机型，独立入口继续返回自述，重新按回车进入。按 `Esc` 取消菜单，`Ctrl+C` 中止。

没有完整本地映像时自动读取官方稳定清单，核对创建清单并确认后才安装；SDK 许可证交由官方工具交互，本人阅读接受，不自动同意。创建前仍确认型号、系统与名称，绝不覆盖已有同名 AVD，不删除已有设备，不改系统代理、Shell 配置或开发目录。

在本目录执行：

```shell
/bin/zsh ./Scripts/CreateAndroidSimulator.zsh --help
/bin/zsh ./Scripts/CreateAndroidSimulator.zsh --check
/bin/zsh ./Scripts/CreateAndroidSimulator.zsh --prepare
/bin/zsh ./Scripts/CreateAndroidSimulator.zsh --create
/bin/zsh ./Scripts/CreateAndroidSimulator.zsh
```

`--check` 只读检查，不联网、不安装组件、不建日志、不创建或启动设备；`--prepare` 首屏回车后仅体检和自动补齐工具链，完成即退出，不查询系统映像或创建设备；`--create` 直接进入新建流程，桌面和项目右键均使用此参数；无参数保留启动已有 AVD / 新建的选择。交互运行先展示内置自述，再按回车继续；使用 fzf，缺失或损坏时按需补齐并复检。空列表不会进入无效选择，失败可以修复后重新运行。创建与启动结果以及本次日志位置在终端中显示。宿主诊断日志是系统临时目录中的 `JobsAndroidSimulatorCreator.log`，安装日志为 `JobsAndroidSimulatorCreatorInstall.log`。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、安装单元与目录</span><!-- jobs-toc:heading-end -->

菜单安装与卸载统一使用 [图形管理入口](./【MacOS】管理Android模拟器Finder扩展.app)。直接打开面板，选择“安装 / 更新”或“卸载”并勾选当前范围内的功能；默认空选，点击操作按钮即确认。功能整行可切换勾选，失败日志入口保留独立动作，拖动、滚动和执行中不误选。每项显示等待、正在安装 / 卸载、成功或失败；底部日志实时滚动，可选择复制或复制全部。运行中锁定选择，关闭直接退到 Dock（程序坞）及系统状态栏，不询问、不打断任务；空闲关闭时选择后台或完全退出，默认后台。状态项可恢复原面板，完成后继续驻留供查看结果与日志。首次打开或面板源码更新后会在后台编译，失败以桌面提示和启动日志说明。

原同名 `.command` 入口保留，终端只负责唤起独立 GUI，随后结束启动脚本；本次启动任务结束后自动关闭对应终端页，安装 / 卸载、进度与实时日志均由 GUI 后台处理。已有交互 Shell 中手工调用时保留原工作会话。内部实现为 `Scripts/【MacOS】ManageExtension.zsh/【MacOS】ManageExtension.zsh`；完整仓内单功能入口使用总面板的受限范围。可独立复制的包须整体保留 `.command`、`.app`、Scripts、工程源码和资源。

启动器按自身位置定位配套文件，不依赖本机固定目录或启动时的工作目录。`.command` 会把当前包目录传给同名 App；直接打开 App 无法定位 `Scripts` 时，按提示选择同时包含同名 App 与 `Scripts/` 的原始目录，取消选择不会执行安装或卸载。

```text
./
├── JobsAndroidSimulatorCreator.xcodeproj/
├── JobsAndroidSimulatorCreator/       # 后台宿主与安全终端转发
├── JobsAndroidSimulatorFinderSync/    # 旧扩展仅提供桌面空白菜单
├── JobsAndroidSimulatorShared/        # 桌面白名单、固定 URL 请求
├── Scripts/                          # 自包含创建核心与注册帮助脚本
└── 【MacOS】管理Android模拟器Finder扩展.command
```

| 标识 | 值 |
| --- | --- |
| Scheme / App | `JobsAndroidSimulatorCreator` |
| 扩展产品 | `JobsAndroidSimulatorFinderSync.appex` |
| 宿主 Bundle ID | `com.jobs.androidsimulatorcreator` |
| 扩展 Bundle ID | `com.jobs.androidsimulatorcreator.findersync` |
| 总面板功能 ID | `android-simulator-create` |
| 唯一业务 URL | `jobsandroidsimulatorcreator://simulator/create`，不接受外部路径、脚本或附加参数。 |

原业务核心不依赖 `JobsCommand@Flutter` 仓库；菜单入口统一安装相邻 JobsDesktopTools。实际产物与登记身份见上方聚合说明，安装后保留该 App；旧 App / 资源不删除。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、调用流程与验证</span><!-- jobs-toc:heading-end -->

```mermaid
flowchart LR
    F[旧版 FinderSync.swift 桌面空白] --> R[固定 create URL]
    R --> A[main.swift / AppDelegate.swift]
    A --> L[AndroidSimulatorTerminalLauncher.swift]
    L -.-> T[外部 Terminal.app]
    T --> S[CreateAndroidSimulator.zsh]
    S -.-> D[外部 Android SDK / Java / AVD]
```

```mermaid
flowchart TD
    A[内置自述与回车] --> B[检查 SDK / Java / 工具健康]
    B --> C{缺少必要工具或组件?}
    C -->|是| D[显示官方来源 / 校验 / 自动补齐]
    D --> E[重新检查依赖]
    C -->|否| E
    E --> F[选择机型和兼容系统映像]
    F --> G[输入名称并核对创建清单]
    G -->|确认| H[按需下载映像并执行 avdmanager create avd]
    H --> I[emulator 启动 / 保留日志]
```

开发回归与构建方式见 [Scripts 说明](./Scripts/README.md)。隔离测试使用假 SDK 和临时目录，不下载映像或操作真实设备；构建检查不等于真实 Finder / Windows 桌面验收。右键无法打开终端时，检查系统设置“隐私与安全性 → 自动化”中本宿主控制 Terminal 的授权。

桌面挂载验证基线（2026-10-22）：宿主和传输隔离回归、macOS 两 target Debug 构建、深度签名、打包脚本字节核对及本机注册通过，真实 Desktop 目录空白菜单已显示 iOS / Android 两项。当时本机尚缺命令行工具与完整 ARM 系统映像，未下载安装归档或创建真实 AVD。

受限网络兼容验证基线（2026-10-23）：Android 隔离测试 58 组 / 425 断言覆盖 CLI 启动器、兼容工具并存、官方清单、代理传递、NO_PROXY、凭据脱敏及现有创建保护。本机官方 21.0 归档的长度 / 摘要、独立安装、`--check`、`--prepare` 和通过现有系统代理查询映像均已验证；这不代表系统映像下载、许可证接受或真实 AVD 创建已验收。扩展产物已做签名和资源字节核对，真实模拟器创建仍需交互验收。

## 四、<span id="安装位置、卸载与清理">安装位置、卸载与清理</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

当前菜单安装由 [JobsDesktopTools](../【MacOS】桌面模拟器与文件显示工具/README.md#project-simulators) 统一承载。本目录的管理入口只启停 `android-simulator-create` 这一叶；需要同仓 `【MacOS】桌面模拟器与文件显示工具/` 源码。桌面按三项新建、两项修复和文件显示开关排列，项目菜单按平台筛选。普通目录背景仅保留文件显示开关。独立构建目录下的产物位于 `../【MacOS】桌面模拟器与文件显示工具/work/DerivedData/Build/Products/Debug/JobsDesktopTools.app`，安装／卸载日志统一为系统临时目录 `JobsDesktopToolsInstall.log`。本目录原工程、旧 Bundle ID、旧 URL 仍保留，后文源码标识用于兼容实现参考，不是当前安装器注册目标。

**安装 / 卸载位置：** 面板提供“使用「应用程序」中的联合 App 安装 / 卸载”复选框，首次打开默认勾选，可手动取消。不勾选时沿用本地 `work` 内的构建产物；勾选时将所选功能统一安装到 `/Applications/Jobs自定义右键菜单.app`，面板同时显示这个联合 App 的名字。完整宿主及其扩展收在联合 App 内，不再为本轮所选功能生成其它顶层 App。安装到应用程序后，清理仓库构建输出或移走源码不影响已安装功能；构建目录模式仍须保留正在使用的 App。两种方式都保留各功能自身的工具链依赖。

**安装后清理：** 仅在“安装 / 更新”且勾选应用程序路线时，显示“安装成功后清除此轮构建产物”；首次打开默认勾选，可手动取消。保持勾选时，只有当前模块部署、登记和提交全部成功才清理本轮对应的 DerivedData；卸载模式隐藏但保留当前选择，返回安装时恢复；构建目录路线隐藏并清空该选项。失败安装保留构建产物，清理失败会提示并保留已安装功能；不会整目录清理所有 `work`、其它模块或源码。

卸载按同一复选框选定的位置执行，所选位置没有 App 时保留另一位置及其功能配置；共享宿主仍有未卸载菜单时保留 App，最后一项移除后注销并删除该功能模块；联合 App 的最后一个模块移除后才删除外层 `Jobs自定义右键菜单.app`。切换位置安装会把登记切到新位置，构建目录中的另一份产物保留；所选功能的旧版顶层自有 App 在成功提交后收拢至联合 App，未知 App 不覆盖或删除。完整说明见[App 部署支持库](./Scripts/【MacOS】AppDeployment.zsh/README.md)。

**独立清理与停止：** 安装位置与安装后自动清理两个复选框紧邻排列，窄窗按需换行；红色“🧹 清除构建产物”按钮位于底部主操作按钮右侧，安装 / 更新和卸载两种模式保持一致。应用程序路线显示红底白字的“🧹 清除构建产物”按钮，安装 / 卸载页签均可单独清理当前勾选功能，不要求重新安装；没有勾选或正在执行任务时禁用。“安装成功后清除此轮构建产物”复选框仅在应用程序安装模式出现，首次打开默认勾选，可手动取消。构建目录路线隐藏并清空自动清理复选框，独立清理按钮保持显示但禁用，避免清除正在使用的产物。清理须核验已安装联合 App、精确扩展登记与来源占用，失败保留运行功能，不清理源码或其它模块。

安装中原操作按钮改为“停止安装”。点击只请求完成当前共享 App 安装单元后停止，不终止其编译、签名、登记或回滚；后续单元标记“未执行”，不计失败或已完成百分比。同一共享 App 的叶功能一起提交。清理使用独立计时，不覆盖安装或卸载耗时。

**App 管理授权：** 新版 GUI 从名称固定的 `Jobs右键菜单管理面板.app` 运行。若 macOS 拒绝修改联合 App，面板显示授权入口并停止后续安装；在“系统设置 → 隐私与安全性 → App 管理”中添加 / 启用实际负责的管理面板后重试。此权限用于允许 App 更新或删除其它 App，参见 [Apple 官方说明](https://support.apple.com/en-au/guide/mac-help/mchl211c911f/mac)。普通目录可写不能替代此授权，不使用提权运行整个安装器或修改 TCC 数据库。

<a id="🔚" href="#前言">回到首页</a>
