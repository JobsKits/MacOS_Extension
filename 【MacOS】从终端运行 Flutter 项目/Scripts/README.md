# JobsFlutterRunner 脚本

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行与风险](#runtime)
  - [1.1、工具链检查与下载](#%E5%B7%A5%E5%85%B7%E9%93%BE%E6%A3%80%E6%9F%A5%E4%B8%8E%E4%B8%8B%E8%BD%BD)
  - [1.2、设备选择与模块分工](#%E8%AE%BE%E5%A4%87%E9%80%89%E6%8B%A9%E4%B8%8E%E6%A8%A1%E5%9D%97%E5%88%86%E5%B7%A5)
- [二、验证与故障](#verify)
- [三、管理器与安装位置](#%E7%AE%A1%E7%90%86%E5%99%A8%E4%B8%8E%E5%AE%89%E8%A3%85%E4%BD%8D%E7%BD%AE)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：46（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本目录负责[独立 Flutter 运行扩展](../README.md)的环境体检、终端交互、设备选择、后台会话和构建后注册。业务、JSON 脚本及[运行前体检模块](./【MacOS】Flutter运行前体检.zsh/README.md)以及[模拟器启动环境包](./SimulatorCreators/【MacOS】模拟器启动环境.zsh/README.md)必须完整随包，保留相对目录结构。

## 一、<span id="runtime">运行与风险</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**独立 Dart Demo：** 在 Finder 中右键 Flutter 工程内单个真实 `.dart` 文件，选择“🦋 Flutter开发相关辅助工具 → ▶️ 从终端运行 Flutter Demo”。文件菜单只开放已启用的运行功能；最近的 `pubspec.yaml` 必须声明 Flutter SDK，不越过嵌套的其它包。Terminal 确认后沿用现有 FVM、环境体检和设备选择，将选中文件作为 `flutter run -t` 的真实目标；运行前拒绝无可识别 `main()` 的辅助文件。不同项目、设备和入口各自保存后台会话，重新打开同一入口才重连该入口日志。主题由 Finder 跟随系统；新增 Demo 标题支持管理面板的十种语言选择。源码与隔离验证通过不代表当前已安装菜单已更新。

在本目录运行：

```shell
/bin/zsh -l ./RunFlutterProject.zsh \
  --project '/实际 Flutter 项目根目录'
```

先显示用途、影响与日志位置，空回车继续，非空输入重等。复用项目 FVM SDK；项目声明版本但链接未就绪时，自动调用本机 [**fvm**](https://fvm.app) 补齐，缓存已有版本只绑定、没有才下载。未声明 FVM 时沿用 PATH Flutter；不安装或升级全局 Flutter。设备选择分为“目前已有的真实移动端设备”“移动端虚拟设备”和“其他运行目标（桌面 / Web）”，另有重新加载入口。真实设备组只展示当前已连接的手机及鸿蒙连接诊断，不混入模拟器；桌面、浏览器和自定义平台保留在其他目标中。虚拟设备组按 iOS、Android、Harmony 分别进入子菜单，每组先列已有实例，最后一项为“新建 iOS / Android / Harmony 虚拟设备”（按所在系统显示实际名称）；无已有实例时仍可选择新建，不隐式执行创建。

选定虚拟设备系统后，先在当前流程完成宿主环境体检、兼容正式更新、缺失组件准备与复检，再展示已有实例及新建入口。启动环境不先改工程 SDK、生成 `ohos/` 或检查第三方插件；已有实例、数据及镜像保持原样，运行中的实例直接复用，失败不改选其它设备。新建 iOS、Android 或鸿蒙模拟器时，选好机型和系统镜像后输入名称，直接回车采用提示中的默认名。核对绿色清单中的机型、系统和模拟器名，阅读黄色提示后按回车确认创建并启动。名称无效或已占用时重新输入，已有实例保持原名。系统及工具链许可按需处理，不要求其它创建扩展已安装，也不要求当前工程已有对应平台目录。创建并启动成功后，通过本轮私有回执承接精确标识：Android 按 AVD 名等待开机后匹配 serial，iOS 按 UDID、Harmony 按实例端口及 HDC 核验同一 Flutter ID；就绪后自动继续原工程预缓存与 `flutter run`，无需二次选择。取消、无有效回执或等待失败均不运行其它设备；工程缺对应平台目录时保留新设备并返回分组。

设备、机型和系统菜单按 `Esc` / `Ctrl+C` 取消，按 `←` 或选择通用的“← 返回上一层”逐层返回；纯文本模式用 `b` 返回。平台实例列表最后始终为新建项，返回通过按键完成；返回保留本轮已准备并复检的工具。`↑/↓` 移动、回车确认、输入可筛选。SDK 下载上下文的说明为绿色，URL 为蓝色下划线。环境准备与 Flutter 构建运行等阶段标题仍用红色粗体。纯文本环境和落盘日志不含颜色控制码。

**体检、准备与日志：** 每个平台的缺项逐行显示，合格为绿色勾、失败为红色叉。所选 iOS / Android 环境缺失时直接补齐并复检；所选 Harmony 沿原设备身份准备 SDK、工具、平台和依赖。选用已有目标时，可按“回车后台补齐；任意字符加回车不补”选择是否准备其它未就绪平台；新建目标就绪后直接继续原项目运行，运行日志可输入 `e` 停止经身份复核的本工程后台任务；后台只写隔离缓存和工程草稿，不修改当前运行工程、FVM 或依赖索引；实际选用时再应用项目集成并复检，插件适配、许可和授权不冒充自动完成。SDK 下载上下文对照官网当前最新稳定 SDK、本机环境和工程 FVM 声明／解析结果，官网查询失败明确未知，不自动升级工程绑定。其余 URL 用绿色下划线，错误正文红色，结构日志保留原标签并加 emoji；纯文本及原始日志不含 ANSI。iOS Pod 下载遇到明确网络断流会保留锁及原设备，在本任务内切换 Git HTTP/1.1 并持续重试依赖获取，成功后继续原设备；认证、校验、版本冲突与编译错误不误重试。

SDK 补齐会先显示版本、FVM 可执行文件和本次完整日志路径；`fvm install` 的下载 / 初始化输出与 `fvm use` 的绑定输出约每秒原样显示到终端，保留工具提供的百分比、速度、剩余时间和回车刷新，同时保存到 `<操作日志>.fvminstall` / `<操作日志>.fvmuse`。已有 SDK 首次调用 `flutter --version` 时仍可能补齐 Dart / SDK 组件，该检查同样实时显示并保存到 `<操作日志>.version`；后台构建日志也按回车或换行及时显示下载进度。不生成虚假百分比；工具暂时没有输出时继续等待。下载 / 初始化和绑定的单次窗口均为 1800 秒，版本首启单次窗口为 1800 秒，超时自动重试；失败保留原始日志。设备查询等机器 JSON 输出仍只写文件，避免进度混入解析结果。

设备枚举前先检查所选 SDK 的公共缓存；完整本地 stamp、组件目录及工具依赖均就绪时直接复用，不新增联网前提。否则先执行 `flutter precache --universal`，沿用本次网络选路、真实进度和持续重试，单次窗口为 1800 秒，直到就绪或 `Ctrl+C` 结束；这一步不下载所有目标平台。输出保存到 `<操作日志>.discovery-sdk`；每次尝试结束后，将输出和退出码追加到 `<操作日志>.discovery-sdk.attempts.log`，中断时保留当次日志。公共组件完成后才运行短时 `flutter devices --machine`，避免机器模式下的隐式下载被设备查询超时反复中止。

已打开的旧终端使用启动时的脚本副本，不会自动加载源码修改。菜单需安装 / 更新后重新发起；已有下载可在另一终端用 `tail -f '<本次操作日志>.fvminstall'` 查看，`Ctrl+C` 只退出该查看窗口，不影响原下载。

启动已有 Android AVD 后按 AVD 名精确匹配 adb 序列号，最多等待 240 秒开机，再等待同一目标被 Flutter 识别后运行。新建 Android 复用桌面完整准备流程，可补齐工具链及选中的镜像，许可证由本人阅读接受，不覆盖同名 AVD、清除数据或升级其它包。

已有 Android SDK 按 `ANDROID_HOME`、`ANDROID_SDK_ROOT`、用户 `Library/Android/sdk` 和 PATH emulator 解析，工具保持同一 SDK；已有 AVD 无需 Java / avdmanager。Android job 与 Flutter 会话分别管理。新建的三种模拟器脚本均在 [SimulatorCreators](./SimulatorCreators/README.md) 中随包携带；复制完整目录后可脱离源码运行。

单文件 Demo 的后台会话以项目 / 设备 / 实际 Dart 入口为独立身份；项目根目录运行默认入口时保留原项目 / 设备会话键。通过 `launchctl bootstrap gui/<UID>` 管理 `/bin/zsh` 同脚本的私有 `--worker` 入口。启动前将脚本与 helper 保存至会话目录，Worker 的输入连接 FIFO，不继承终端 stdin、EOF 或 HUP。`--worker` 只用于已准备的会话，无独立用户确认。 保活用的 fd 9 以读写模式打开 FIFO，传给 Flutter stdin 的 fd 0 则单独以只读模式打开；macOS 下 Dart 异步 stdin 无法正确消费读写模式的 FIFO，不能直接 `<&9`。

终端由 `FlutterRunner.jxa watch-log` 增量读取并分级展示日志，保留跨写入的 UTF-8 和半行；`format-log` 可离线重放验证。依赖版本明细与已知系统索引噪声折叠；快捷指令 / Spotlight 的 `WF*` 参数转换与缺失扩展诊断只显示一条 `[提示]`，不会因其中的 `Failed` 被误标为 Flutter 构建失败。真正编译错误、machine 应用错误、非零索引错误计数、停维依赖、SPM 插件名称和未知事件保留；仅 `app.started` 显示启动成功。完整 machine 日志仍保存到用户资源库 `Application Support/JobsFlutterRunner/sessions/` 的 `run.log`，不影响后台控制。操作日志在系统临时目录，终端打印精确路径。`r` 热重载、`R` 热重启、`s` 停止运行、`e` 停止本工程后台环境准备、`d` 离开，输入后回车；关闭 Terminal、Ctrl+C 或 EOF 都只离开查看。重复右键原项目根目录或同一个 Dart 入口，并选择相同设备才重连该目标；切换 Dart 文件会建立独立会话。注销 / 关机仍会终止当前用户会话，不提供自动重启。

Flutter 可能下载项目依赖、生成构建目录；创建模拟器会增加一个本机设备。停止只处理所选会话，不向无关 Flutter、模拟器或终端进程发信号。日志保留项目路径与目标输出，分享前检查。卸载菜单不清理或停止已有后台会话。

### 1.1、<span id="工具链检查与下载">工具链检查与下载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**运行前环境体检：** 项目 SDK 与公共缓存准备完成后，先展示 iOS、Android、OpenHarmony 三端状态，再选择设备；仅本次运行平台必须全部通过，其它平台缺项不阻断。检查 SDK 构建能力、当前依赖索引和平台工具链；鸿蒙额外检查 DevEco／HDC／OHPM／Hvigor／Java、`ohos/` 工程结构及原生插件声明。检查失败、超时、结果无法解析或体检资源缺失时停止，不进入目标预缓存或后台运行。体检本身不安装工具、不切换 SDK、不生成平台源码；选中未就绪鸿蒙设备时直接在本轮承接准备；已有模拟器通过独立启动环境模块处理宿主缺项，之后仍须通过工程门禁。原始检查输出保存在操作日志旁的 `.preflight.*` 文件。检查通过仍需以实际构建和设备启动结果验收。

**下载版本与组件：** 运行器在 SDK 安装 / 首次补齐及选定平台预缓存之前，先展示项目声明 Flutter、实际解析的 SDK 根路径、本地 Git 精确 tag / 提交或本地版本记录、下载宿主架构、目标平台和 Engine 提交；不靠执行 Flutter / Dart 探测版本。Git 查询只读、禁止隐式联网且单次最多 5 秒，无法确认就明确未解析。Darwin 下载架构按物理 ARM 能力识别，兼容 Rosetta。Dart 目标版本只采信 SDK 明确声明，或与目标 Engine 一致的版本 JSON / 当前缓存 stamp；`.old` 和不匹配的缓存不当作本次目标。尚无可信记录时显示“版本尚未解析，待目标 SDK 下载完成后确认”，目标版本展示不代表已经安装验收。

已打开的终端使用启动时的脚本快照，源码改动不替换当前下载进程；安装 / 更新菜单后重新发起才加载新的上下文展示。版本上下文与重试提示进入本次操作日志，原生机器输出文件及退出码保持原路径。

**SDK 获取策略：** 必需 SDK 的下载、安装中的网络获取及 Flutter 首次启动补齐 Dart / 引擎组件，默认失败自动持续重试，直到成功或用户按 Ctrl+C / 结束进程；不再询问是否重试，也不设次数或总时长上限。退避默认为 2、4、8、16、30 秒；`JOBS_SDK_RETRY_DELAY` / `JOBS_SDK_RETRY_MAX_DELAY` 可配置。保留工具原生进度与已有缓存，每次获取输出追加保存到原日志旁的 `.attempts.log`；版本选择、真正的许可证 / 权限操作及原始入口确认保留。确定的权限、磁盘、架构、参数或不存在版本错误直接说明原因并停止；项目构建与代码生成失败不整体重放。`--check` / `--help` 继续只读。

运行和打包在实际 `run` / `build` 前，先为已选设备 / 打包平台执行对应 `flutter precache --ios|--android|--web|--macos|--ohos`，平台资源获取失败持续重试；不会因此反复构建 App。鸿蒙先检查适配 SDK 是否支持 `--ohos`，不支持时在构建前明确说明。

### 1.2、<span id="设备选择与模块分工">设备选择与模块分工</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

设备、型号和系统选择使用 fzf 全屏临时界面，退出后恢复原来的终端日志，避免内嵌高度模式在 Terminal 重绘时留下两份菜单。用户的 fzf 默认布局不影响本次选择；上下键移动、回车选择，Esc 取消，子层左键返回。交互终端先核验 fzf 版本与所需选项，缺失 / 运行失败明确停止；只有 `JOBS_FLUTTER_RUNNER_FZF=0` 或非 TTY 才使用文本编号路径，子层 `b` 返回、空输入取消。

iOS 清单来自当前 Xcode 的 CoreSimulator，包含已关闭的模拟器。Device Hub 看不到时，先将过滤器切到 `All Devices` / `Simulators` 并展开 `Available` 分组。历史测试设备不会随工程关闭而删除；清理时按设备 UUID 使用 Xcode 或 `simctl delete` 注销，不直接删除 `Devices` 目录，也不删除共享 Runtime。

| 文件 | 入口与职责 |
| --- | --- |
| `./【MacOS】RunFlutterProject.zsh/【MacOS】RunFlutterProject.zsh` | `/bin/zsh -l` 运行；`--project <根目录或 Dart 入口>` 验证 Flutter、选择设备、启动或连接相应入口的 launchd 会话、追踪日志和热重载。无参数时可输入或拖入根目录、单个 `.dart`。 |
| `./FlutterRunner.jxa/FlutterRunner.jxa` | macOS `osascript -l JavaScript` 调用；严格项目声明识别、设备 / 模拟器 JSON、launchd plist 和 Flutter machine 控制数据；不执行用户字符串中的 Shell 命令。 |

## 二、<span id="verify">验证与故障</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

隔离测试与构建命令见[工程验证说明](../README.md#verify)。脚本语法检查不会启动项目：

```shell
/bin/zsh -n ./RunFlutterProject.zsh
/bin/zsh -n ./【MacOS@Xcode】EnableFinderExtension.zsh/【MacOS@Xcode】EnableFinderExtension.zsh
```

公共 SDK 获取完成后，设备发现、模拟器就绪才使用有界超时；普通设备刷新为 30 秒，模拟器识别依次为 120 / 60 / 30 / 30 秒。超时后保留诊断和已启动设备并允许重试；公共制品下载不使用这些短窗口，持续运行的 Flutter 不设整体超时。`launchctl` 失败时确认从当前登录桌面的 Terminal 启动。构建日志报签名、依赖或平台工具错误时修复目标环境，不把提交 launchd 成功当作 Flutter 运行成功。真实 launchd 配合假 Flutter 的 HUP 存活、日志增长、重连与停止已通过；Finder 安装、真实设备运行和关闭终端后的真实 Flutter App 生命周期仍需单独验收。

## 三、<span id="管理器与安装位置">管理器与安装位置</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[ManageExtension.zsh](./【MacOS】ManageExtension.zsh/【MacOS】ManageExtension.zsh) 是本功能的内部管理器，由上级 `.command` 启动器唤起的独立 App 调用；启动器结束后，安装 / 卸载确认、逐项状态和实时日志都在 GUI 内处理。正常使用从上级管理入口进入，后台非交互参数仅由面板提交已确认的计划。



| `./【MacOS@Xcode】EnableFinderExtension.zsh/【MacOS@Xcode】EnableFinderExtension.zsh` | Xcode Build Phase 的扩展注册与 Finder 刷新；`JOBS_SKIP_FINDER_EXTENSION_BUILD_PHASE=1` 跳过，用于隔离构建及外层安装器接管。 |


**安装位置参数：** 总 worker 与单功能 worker 接受 `--install-location build|applications`，非交互调用默认 `build`。GUI 首次打开默认使用应用程序中的联合 App，并勾选安装成功后清理；显式参数或环境设置优先，用户可在面板手动取消。GUI 将“使用「应用程序」文件夹安装 / 卸载”的勾选状态作为明确参数传入，执行期间锁定该选择。不勾选时登记本地构建目录，勾选后通过[部署库](./【MacOS】AppDeployment.zsh/README.md)将完整签名功能模块收进 `/Applications/Jobs自定义右键菜单.app` 再登记；构建器始终写原来的构建目录。缺少目录写权限、同名 App 身份不符、复制或签名校验失败均报告失败，不隐式切回另一位置。

可选布尔参数 `--cleanup-build-products` 仅接受 `--action install --install-location applications`，其它组合在业务前报错。非交互 worker 默认不清理；GUI 首次打开默认勾选应用程序路线与安装成功后清理，用户可手动取消。UI 仅在应用程序安装模式显示自动清理选项，切换到卸载时隐藏但保留当前清理选择，返回安装时恢复；切换至构建目录才清空，切回应用程序路线不恢复旧勾选。成功提交之后才核验并清理该模块本轮 DerivedData，清理错误进入日志而不回滚已成功安装的联合 App。

安装 / 更新切换登记位置而保留其它位置文件；卸载只处理本次位置，缺失副本不改另一位置的功能配置。共享宿主最后一叶移除后才注销并删除该模块，联合 App 中最后一个模块移除后才删除 `Jobs自定义右键菜单.app`。原有 SDK、业务文件与源码不删除。未使用 `--manager` 的旧选择预览模式保持原计划格式，不提供位置复选框。


**独立清理与停止：** 安装位置与安装后自动清理两个复选框紧邻排列，窄窗按需换行；红色“🧹 清除构建产物”按钮位于底部主操作按钮右侧，安装 / 更新和卸载两种模式保持一致。应用程序路线显示红底白字的“🧹 清除构建产物”按钮，安装 / 卸载页签均可单独清理当前勾选功能，不要求重新安装；没有勾选或正在执行任务时禁用。“安装成功后清除此轮构建产物”复选框仅在应用程序安装模式出现，首次打开默认勾选，可手动取消。构建目录路线隐藏并清空自动清理复选框，独立清理按钮保持显示但禁用，避免清除正在使用的产物。清理须核验已安装联合 App、精确扩展登记与来源占用，失败保留运行功能，不清理源码或其它模块。

安装中原操作按钮改为“停止安装”。点击只请求完成当前共享 App 安装单元后停止，不终止其编译、签名、登记或回滚；后续单元标记“未执行”，不计失败或已完成百分比。同一共享 App 的叶功能一起提交。清理使用独立计时，不覆盖安装或卸载耗时。

**App 管理授权：** 新版 GUI 从名称固定的 `Jobs右键菜单管理面板.app` 运行。若 macOS 拒绝修改联合 App，面板显示授权入口并停止后续安装；在“系统设置 → 隐私与安全性 → App 管理”中添加 / 启用实际负责的管理面板后重试。此权限用于允许 App 更新或删除其它 App，参见 [Apple 官方说明](https://support.apple.com/en-au/guide/mac-help/mchl211c911f/mac)。普通目录可写不能替代此授权，不使用提权运行整个安装器或修改 TCC 数据库。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>

SDK自举前若精确Dart归档已有写入者，会显示PID与缓存路径并等待其释放；只读句柄不阻塞。Ctrl+C结束当前等待，不杀其它会话、不清理续传缓存。
