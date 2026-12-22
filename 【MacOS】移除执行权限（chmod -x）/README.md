# `JobsRunAuthorizationRevoker` 单文件移除执行权限

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、安装与卸载](#installation)
  - [【MacOS】管理解除运行授权Finder扩展.command](#jobs-toc-heading-3)
  - [1.2、面板、安装位置与清理](#%E9%9D%A2%E6%9D%BF%E3%80%81%E5%AE%89%E8%A3%85%E4%BD%8D%E7%BD%AE%E4%B8%8E%E6%B8%85%E7%90%86)
- [二、操作与独立调用](#usage)
- [三、工程结构与分发](#layout)
- [四、验证与排查](#verification)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：90（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

**选中一个已有执行位的普通文件 → 右键“➖ 移除执行权限（chmod -x）” → Terminal 核对路径并回车 → 执行 `chmod -x`。** 由 Jobs 维护，当前状态：维护中。

## 一、<span id="installation">安装与卸载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

菜单安装与卸载统一使用 [图形管理入口](./【MacOS】管理解除运行授权Finder扩展.app)。直接打开面板，选择“安装 / 更新”或“卸载”并勾选当前范围内的功能；默认空选，点击操作按钮即确认。功能整行可切换勾选，失败日志入口保留独立动作，拖动、滚动和执行中不误选。每项显示等待、正在安装 / 卸载、成功或失败；底部日志实时滚动，可选择复制或复制全部。运行中锁定选择，关闭直接退到 Dock（程序坞）及系统状态栏，不询问、不打断任务；空闲关闭时选择后台或完全退出，默认后台。状态项可恢复原面板，完成后继续驻留供查看结果与日志。首次打开或面板源码更新后会在后台编译，失败以桌面提示和启动日志说明。

原同名 `.command` 入口保留，终端只负责唤起独立 GUI，随后结束启动脚本；本次启动任务结束后自动关闭对应终端页，安装 / 卸载、进度与实时日志均由 GUI 后台处理。已有交互 Shell 中手工调用时保留原工作会话。内部实现为 `Scripts/【MacOS】ManageExtension.zsh/【MacOS】ManageExtension.zsh`；完整仓内单功能入口使用总面板的受限范围。可独立复制的包须整体保留 `.command`、`.app`、Scripts、工程源码和资源。

启动器按自身位置定位配套文件，不依赖本机固定目录或启动时的工作目录。`.command` 会把当前包目录传给同名 App；直接打开 App 无法定位 `Scripts` 时，按提示选择同时包含同名 App 与 `Scripts/` 的原始目录，取消选择不会执行安装或卸载。

每项失败后，点击红色带下划线的“失败，见日志”，会新建 Terminal 会话并用 `cat` 显示本次完整会话日志；现有任务继续，已有终端保留。“日志文件”按钮仍用于在 Finder 中定位原始日志。

### <span id="jobs-toc-heading-3" data-jobs-toc="v2">[【MacOS】管理解除运行授权Finder扩展.command](./【MacOS】管理解除运行授权Finder扩展.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 独立构建并启用“移除执行权限（chmod -x）”菜单。

- 展示本地源码、产物和日志位置，选择安装模式后立即执行，无需终端二次确认。
- 检查完整 [**Xcode**](https://developer.apple.com/xcode/) 与 macOS SDK，构建两个 target 并核验 Bundle ID 和签名。
- 精确注销同 ID 旧副本登记，注册当前 App / appex，启动后台初始化并刷新 Finder。
- 产物保留在 `./work/DerivedData/Build/Products/Debug/JobsRunAuthorizationRevoker.app`；日志为系统临时目录中的 `JobsRunAuthorizationRevokerInstall.log`。

**卸载模式：**

> **目的：** 移除本功能菜单及已登记产物。

- 选择卸载模式后立即执行，不要求终端二次确认。
- 只停用固定扩展并注销记录，删除名称、Bundle ID 和目录类型均核验通过的 App，刷新 Finder。
- 保留源码和所有用户文件；卸载不改变任何文件权限。日志为系统临时目录中的 管理入口同名 `.log`（以面板底部日志为准）。

依赖 macOS 12.0+、完整 Xcode、Finder Sync、Terminal 和系统 zsh；无第三方业务依赖。第一次派发可能要求允许 App 自动化控制 Terminal。总管理器的产物位于总仓 `work/`，安装器会处理同 ID 旧登记，构建产物应保留供系统运行。

### 1.2、<span id="面板、安装位置与清理">面板、安装位置与清理</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**主题与语言：** 面板右上角可选择“跟随系统 / 黑夜 / 白天 / 液态玻璃”和“简体中文 / 繁体中文 / 英文 / 跟随系统”，默认均为“跟随系统”。主题和语言下拉入口紧凑显示，当前文字居中；窄窗无法与标题同排时，工具组移至标题下一行并保持右对齐。选择后即时更新并保存，下次打开自动恢复；总面板、随包面板及联合 App 内置面板共用当前用户设置。切换保留勾选、安装 / 卸载任务、进度与日志；界面功能名称、状态和对话框按所选语言显示，后台工具原始日志保留原文。系统主题变化随原生外观更新，跟随系统语言在系统区域通知或窗口重新激活时重新读取。

**安装 / 卸载位置：** 面板提供“使用「应用程序」中的联合 App 安装 / 卸载”复选框，首次打开默认勾选，可手动取消。不勾选时沿用本地 `work` 内的构建产物；勾选时将所选功能统一安装到 `/Applications/Jobs自定义右键菜单.app`，面板同时显示这个联合 App 的名字。完整宿主及其扩展收在联合 App 内，不再为本轮所选功能生成其它顶层 App。安装到应用程序后，清理仓库构建输出或移走源码不影响已安装功能；构建目录模式仍须保留正在使用的 App。两种方式都保留各功能自身的工具链依赖。

**安装后清理：** 仅在“安装 / 更新”且勾选应用程序路线时，显示“安装成功后清除此轮构建产物”；首次打开默认勾选，可手动取消。保持勾选时，只有当前模块部署、登记和提交全部成功才清理本轮对应的 DerivedData；卸载模式隐藏但保留当前选择，返回安装时恢复；构建目录路线隐藏并清空该选项。失败安装保留构建产物，清理失败会提示并保留已安装功能；不会整目录清理所有 `work`、其它模块或源码。

卸载按同一复选框选定的位置执行，所选位置没有 App 时保留另一位置及其功能配置；共享宿主仍有未卸载菜单时保留 App，最后一项移除后注销并删除该功能模块；联合 App 的最后一个模块移除后才删除外层 `Jobs自定义右键菜单.app`。切换位置安装会把登记切到新位置，构建目录中的另一份产物保留；所选功能的旧版顶层自有 App 在成功提交后收拢至联合 App，未知 App 不覆盖或删除。完整说明见[App 部署支持库](./Scripts/【MacOS】AppDeployment.zsh/README.md)。


**独立清理与停止：** 安装位置与安装后自动清理两个复选框紧邻排列，窄窗按需换行；红色“🧹 清除构建产物”按钮位于底部主操作按钮右侧，安装 / 更新和卸载两种模式保持一致。应用程序路线显示红底白字的“🧹 清除构建产物”按钮，安装 / 卸载页签均可单独清理当前勾选功能，不要求重新安装；没有勾选或正在执行任务时禁用。“安装成功后清除此轮构建产物”复选框仅在应用程序安装模式出现，首次打开默认勾选，可手动取消。构建目录路线隐藏并清空自动清理复选框，独立清理按钮保持显示但禁用，避免清除正在使用的产物。清理须核验已安装联合 App、精确扩展登记与来源占用，失败保留运行功能，不清理源码或其它模块。

安装中原操作按钮改为“停止安装”。点击只请求完成当前共享 App 安装单元后停止，不终止其编译、签名、登记或回滚；后续单元标记“未执行”，不计失败或已完成百分比。同一共享 App 的叶功能一起提交。清理使用独立计时，不覆盖安装或卸载耗时。

**App 管理授权：** 新版 GUI 从名称固定的 `Jobs右键菜单管理面板.app` 运行。若 macOS 拒绝修改联合 App，面板显示授权入口并停止后续安装；在“系统设置 → 隐私与安全性 → App 管理”中添加 / 启用实际负责的管理面板后重试。此权限用于允许 App 更新或删除其它 App，参见 [Apple 官方说明](https://support.apple.com/en-au/guide/mac-help/mchl211c911f/mac)。普通目录可写不能替代此授权，不使用提权运行整个安装器或修改 TCC 数据库。

## 二、<span id="usage">操作与独立调用</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 能力 | 当前行为 |
| --- | --- |
| 显示范围 | 单个普通文件的所有者、组或其他用户至少有一个执行位。目录、应用包、符号链接、多选与空白菜单隐藏。 |
| 权限状态 | 右键打开时读取执行位。文件无执行位时，安装对应扩展后显示“➕ 添加执行权限（chmod +x）”。 |
| 权限操作 | 精确执行 `/bin/chmod -x`，保持调用时的 `umask`，保留读写位；被 `umask` 保护的执行位可能保留。 |
| 交互 | Terminal 展示文件路径后，空回车继续，非空输入（包括空格）重等，Ctrl+C 或 EOF 停止。 |
| 只读入口 | `--check --file <绝对路径>`，不创建日志、不修改权限。 |
| 安全边界 | 不执行目标、不递归、不提权、不改内容、ACL 或隔离属性；执行前按设备号和 inode 复核目标，成功后复读执行位。 |

两项 Finder 菜单分别安装，点击时复核执行位。普通文档、图片、二进制与脚本均可根据执行位显示对应操作。URL 请求、宿主与独立终端调用继续校验单个普通文件，终端确认后执行权限变更。

这是 [macOS Finder](https://support.apple.com/guide/mac-help/welcome/mac) 的独立 App + Finder Sync 工程，与[授予执行权限](<../【MacOS】授予执行权限（chmod +x）/README.md>)分别安装、分别卸载，并接入[总管理面板](../README.md)。整个目录可独立复制；不依赖兄弟工程或外部脚本，不建立内部 Git。[Windows 对应功能](../../WindowsOS@Extension/【WindowsOS】移除执行权限/README.md)通过当前用户的文件执行权限实现。

**清除执行位不等于恢复某次授权前的完整权限快照，也不能阻止解释器读取脚本。** ACL、系统策略与文件可信性不属于本入口的处理范围。执行位全部移除后可使用“添加执行权限”。`chmod -x` 保持原生 `umask` 语义，例如 `umask 077` 下 `755 → 655`；它与强制清除全部执行位的 `a-x` 不同，终端会明确提示剩余受保护的执行位。

- 在 Finder 或桌面上右键单个已有执行位的普通文件，选择“➖ 移除执行权限（chmod -x）”。

- 在 Terminal 核对路径和影响范围，再按回车。目标被删除、替换或变成链接时停止。

- 查看修改前后权限、`umask` 和私有日志位置，例如 `umask 022` 下 `755 → 644`、`751 → 640`；`umask 077` 下 `755 → 655`。独立终端命令在无执行位时仍可幂等调用。失败显示真实退出码，不尝试 `sudo`。

在本工程目录执行：

```shell
/bin/zsh ./Scripts/RevokeRun.zsh \
  --file "/目标目录/脚本.command"
```

只读检查：

```shell
/bin/zsh ./Scripts/RevokeRun.zsh \
  --check \
  --file "/目标目录/脚本.command"
```

参数必须精确匹配；多余参数、相对路径、多文件、目录、链接和特殊设备均拒绝。中文、空格、引号和换行按单个数据参数传递。日志目录为系统临时目录中的 `JobsRunAuthorizationRevoker.XXXXXXXX/`，权限 `700`，`run.log` 为 `600`；确认前不创建它。确认期间替换检测和修改后执行位复查不能构成对恶意并发文件系统替换的原子事务。

## 三、<span id="layout">工程结构与分发</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```text
./
├── JobsRunAuthorizationRevoker.xcodeproj/    # 两个 target 和共享 Scheme
├── JobsRunAuthorizationRevoker/             # main、AppDelegate、Model、Terminal 载体
├── JobsRunAuthorizationRevokerFinderSync/   # 单文件菜单及点击复检
├── JobsRunRevocationShared/                 # 校验器、URL 请求、本地系统工厂
├── Scripts/                                # RevokeRun.zsh、构建后登记
└── 【MacOS】管理解除运行授权Finder扩展.command
```

| 配置 | 当前值（2026-10-24，依据工程与源码） |
| --- | --- |
| App / Scheme | `JobsRunAuthorizationRevoker` |
| App Bundle ID | `com.jobs.JobsRunAuthorizationRevoker` |
| Extension Bundle ID | `com.jobs.JobsRunAuthorizationRevoker.FinderSyncExtension` |
| URL | `jobsrunrevoker://revoke?path=...` |
| 工具链 | <u>[**Swift**](https://www.swift.org/)</u> 语言模式 5.0、macOS deployment target 12.0，编译器随 Xcode。 |
| target / 业务 Swift 文件 | 2 个 target、8 个手写业务 Swift 文件；排除测试、脚本和配置。 |
| 网络、数据库、业务窗口、第三方直接依赖 | 均无；没有依赖锁文件。 |

```mermaid
flowchart LR
    Finder[FinderSync.swift] --> Request[RunRevocationRequest.swift]
    Request --> Host[main.swift / AppDelegate.swift]
    Host --> Model[RunRevocationModel.swift]
    Model --> Launcher[RunRevocationLauncher.swift]
    Launcher --> Terminal[Terminal]
    Terminal --> Script[RevokeRun.zsh]
```

```mermaid
flowchart TD
    File[恰好一个具备执行位的普通文件] --> Menu[移除执行权限]
    Menu --> Recheck[点击与宿主复检]
    Recheck --> Confirm[终端展示路径并确认]
    Confirm -->|回车| Identity[复检设备号与 inode]
    Confirm -->|取消或 EOF| Stop[停止]
    Identity --> Chmod[chmod -x，保持 umask]
    Chmod --> Verify[复读执行位及输出日志]
```

构建后注册脚本只采信当前精确路径，失败保留重试标记。隔离构建应设置 `JOBS_SKIP_FINDER_EXTENSION_BUILD_PHASE=1`；Xcode 自身可能登记临时产物，仍应核对并精确注销。完整[脚本说明](./Scripts/README.md)包含日志与注册边界。

## 四、<span id="verification">验证与排查</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 现象 | 排查 |
| --- | --- |
| 菜单不显示 | 只选一个已有执行位的普通文件，并检查 Finder 扩展开关。 |
| Terminal 不出现 | 查看系统临时目录中的 `JobsRunAuthorizationRevoker.log`，检查自动化权限。 |
| 操作失败 | 查看业务 `run.log` 中 chmod 原始错误、文件身份与修改前后权限；当前用户可能无权修改。 |
| 通过解释器仍能运行脚本 | 执行位控制直接执行，读取脚本由读权限和解释器决定。 |

源码和隔离回归不能替代真实 Finder、Terminal 自动化和目标文件的实机验收。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
