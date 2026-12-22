# `JobsAndroidSimulatorRepairer`

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、功能速览](#quick-look)
- [二、安装与卸载](#installation)
  - [2.1、安装位置、卸载与清理](#%E5%AE%89%E8%A3%85%E4%BD%8D%E7%BD%AE%E3%80%81%E5%8D%B8%E8%BD%BD%E4%B8%8E%E6%B8%85%E7%90%86)
- [三、运行与诊断](#usage)
- [四、容量、备份与失败处理](#capacity)
- [五、验证与实机边界](#validation)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：46（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

在 [**MacOS**](https://www.apple.com/macos/) 桌面空白处右键选择「🩺 Android 模拟器检测与修复」，或右键单个 Android、[**Flutter**](https://flutter.dev/) 项目根文件夹选择「🩺 Android模拟器检测与修复」。

## 一、<span id="quick-look">功能速览</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

两处共用一个开关。[**Finder Sync Extension**](https://developer.apple.com/documentation/findersync) 通过 Terminal 执行检查，只接受已启动的本机 [**Android Emulator**](https://developer.android.com/studio/run/emulator)。核心随 App 打包，不引用原双击脚本或其他扩展目录。

| 操作 | 结果与确认 |
| --- | --- |
| 只读诊断 | 检查模拟器身份、安装位置及 `/data`；低于 800 MB、安装位置非自动或查询失败返回异常，不写本工具日志。 |
| 恢复安装位置 | 选择动作后，回车跳过、非空执行 `pm set-install-location 0`，回读确认。 |
| 编译缓存重置 | 输入 `YES` 才执行 `cmd package compile --reset -a`；不保证释放空间，完成后复测。 |
| 卸载指定第三方包 | 输入精确包名、核对第三方包清单、再输入 `YES`；**删除对应应用及其数据**。不批量卸载内置应用。 |
| 增加 AVD 容量配置 | 只增大、不缩容；输入容量和 `YES`，停机并完整备份，改配置后另行确认冷启动，核验实际容量与剩余空间。 |

项目入口与开发辅助工具组同级。文件夹空白处、文件、多选、侧边栏及其它文件夹不显示此项。真机和离线设备不会进入修复流程。没有在线模拟器时先启动已有 AVD；本包不安装 SDK、下载镜像或创建新设备。需要创建时使用[独立新建包](<../【MacOS】新建 Android 模拟器/README.md>)。

## 二、<span id="installation">安装与卸载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

当前菜单安装由 [JobsDesktopTools](../【MacOS】桌面模拟器与文件显示工具/README.md#project-simulators) 统一承载。本目录的管理入口只启停 `android-simulator-repair` 这一叶；需要同仓 `【MacOS】桌面模拟器与文件显示工具/` 源码。桌面按三项新建、两项修复和文件显示开关排列，项目菜单按平台筛选。普通目录背景仅保留文件显示开关。独立构建目录下的产物位于 `../【MacOS】桌面模拟器与文件显示工具/work/DerivedData/Build/Products/Debug/JobsDesktopTools.app`，安装／卸载日志统一为系统临时目录 `JobsDesktopToolsInstall.log`。本目录原工程、旧 Bundle ID、旧 URL 和隔离回归仍保留，后文源码标识用于兼容实现参考，不是当前安装器注册目标。

菜单安装与卸载统一使用 [图形管理入口](./【MacOS】管理Android模拟器检测修复Finder扩展.app)。直接打开面板，选择“安装 / 更新”或“卸载”并勾选当前范围内的功能；默认空选，点击操作按钮即确认。功能整行可切换勾选，失败日志入口保留独立动作，拖动、滚动和执行中不误选。每项显示等待、正在安装 / 卸载、成功或失败；底部日志实时滚动，可选择复制或复制全部。运行中锁定选择，关闭直接退到 Dock（程序坞）及系统状态栏，不询问、不打断任务；空闲关闭时选择后台或完全退出，默认后台。状态项可恢复原面板，完成后继续驻留供查看结果与日志。首次打开或面板源码更新后会在后台编译，失败以桌面提示和启动日志说明。

原同名 `.command` 入口保留，终端只负责唤起独立 GUI，随后结束启动脚本；本次启动任务结束后自动关闭对应终端页，安装 / 卸载、进度与实时日志均由 GUI 后台处理。已有交互 Shell 中手工调用时保留原工作会话。内部实现为 `Scripts/【MacOS】ManageExtension.zsh/【MacOS】ManageExtension.zsh`；完整仓内单功能入口使用总面板的受限范围。可独立复制的包须整体保留 `.command`、`.app`、Scripts、工程源码和资源。

启动器按自身位置定位配套文件，不依赖本机固定目录或启动时的工作目录。`.command` 会把当前包目录传给同名 App；直接打开 App 无法定位 `Scripts` 时，按提示选择同时包含同名 App 与 `Scripts/` 的原始目录，取消选择不会执行安装或卸载。

本入口转交 [JobsDesktopTools](../【MacOS】桌面模拟器与文件显示工具/README.md)，只管理 `android-simulator-repair`，需要保留同仓聚合工程源码。旧宿主、扩展与 Xcode 工程仍供实现参考和隔离验证；常规菜单安装不再注册本目录的旧独立扩展。

需要 macOS 12+、完整 [**Xcode**](https://developer.apple.com/xcode/) 与 macOS SDK。安装成功后启用本入口对应功能并保留其它已装选择；卸载仅减去对应功能，仍有其它项时保留共享 App 和登记，最后一项才停用聚合扩展。源码、用户工程、SDK、模拟器、业务数据和既有业务配置保留；安装与卸载只管理菜单，不执行菜单业务。操作完成后刷新 Finder，请先结束 Finder 文件搬移。

安装 / 卸载日志为系统临时目录中的 `JobsDesktopToolsInstall.log`。

也可从 [总管理面板](../【MacOS】🧩管理Finder扩展.command) 选择一个或多个功能，在同一面板切换安装 / 更新或卸载。

### 2.1、<span id="安装位置、卸载与清理">安装位置、卸载与清理</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**安装 / 卸载位置：** 面板提供“使用「应用程序」中的联合 App 安装 / 卸载”复选框，首次打开默认勾选，可手动取消。不勾选时沿用本地 `work` 内的构建产物；勾选时将所选功能统一安装到 `/Applications/Jobs自定义右键菜单.app`，面板同时显示这个联合 App 的名字。完整宿主及其扩展收在联合 App 内，不再为本轮所选功能生成其它顶层 App。安装到应用程序后，清理仓库构建输出或移走源码不影响已安装功能；构建目录模式仍须保留正在使用的 App。两种方式都保留各功能自身的工具链依赖。

**安装后清理：** 仅在“安装 / 更新”且勾选应用程序路线时，显示“安装成功后清除此轮构建产物”；首次打开默认勾选，可手动取消。保持勾选时，只有当前模块部署、登记和提交全部成功才清理本轮对应的 DerivedData；卸载模式隐藏但保留当前选择，返回安装时恢复；构建目录路线隐藏并清空该选项。失败安装保留构建产物，清理失败会提示并保留已安装功能；不会整目录清理所有 `work`、其它模块或源码。

卸载按同一复选框选定的位置执行，所选位置没有 App 时保留另一位置及其功能配置；共享宿主仍有未卸载菜单时保留 App，最后一项移除后注销并删除该功能模块；联合 App 的最后一个模块移除后才删除外层 `Jobs自定义右键菜单.app`。切换位置安装会把登记切到新位置，构建目录中的另一份产物保留；所选功能的旧版顶层自有 App 在成功提交后收拢至联合 App，未知 App 不覆盖或删除。完整说明见[App 部署支持库](./Scripts/【MacOS】AppDeployment.zsh/README.md)。


**独立清理与停止：** 安装位置与安装后自动清理两个复选框紧邻排列，窄窗按需换行；红色“🧹 清除构建产物”按钮位于底部主操作按钮右侧，安装 / 更新和卸载两种模式保持一致。应用程序路线显示红底白字的“🧹 清除构建产物”按钮，安装 / 卸载页签均可单独清理当前勾选功能，不要求重新安装；没有勾选或正在执行任务时禁用。“安装成功后清除此轮构建产物”复选框仅在应用程序安装模式出现，首次打开默认勾选，可手动取消。构建目录路线隐藏并清空自动清理复选框，独立清理按钮保持显示但禁用，避免清除正在使用的产物。清理须核验已安装联合 App、精确扩展登记与来源占用，失败保留运行功能，不清理源码或其它模块。

安装中原操作按钮改为“停止安装”。点击只请求完成当前共享 App 安装单元后停止，不终止其编译、签名、登记或回滚；后续单元标记“未执行”，不计失败或已完成百分比。同一共享 App 的叶功能一起提交。清理使用独立计时，不覆盖安装或卸载耗时。

**App 管理授权：** 新版 GUI 从名称固定的 `Jobs右键菜单管理面板.app` 运行。若 macOS 拒绝修改联合 App，面板显示授权入口并停止后续安装；在“系统设置 → 隐私与安全性 → App 管理”中添加 / 启用实际负责的管理面板后重试。此权限用于允许 App 更新或删除其它 App，参见 [Apple 官方说明](https://support.apple.com/en-au/guide/mac-help/mchl211c911f/mac)。普通目录可写不能替代此授权，不使用提权运行整个安装器或修改 TCC 数据库。

## 三、<span id="usage">运行与诊断</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

以下命令在本 README 所在目录执行。直接运行脚本与右键使用相同核心：

```shell
/bin/zsh ./Scripts/RepairAndroidSimulator.zsh
```

只读检查全部在线模拟器，或指定一个目标：

```shell
/bin/zsh ./Scripts/RepairAndroidSimulator.zsh \
  --check \
  --serial emulator-5554
```

`--repair` 为默认交互模式；`--help` / `-h` 显示帮助；不提供 `--yes` 绕过确认。多台模拟器时先选目标，每次写操作再次校验序列号和 AVD 名称。参数错误返回 `2`，诊断异常或未完成修复返回非零。

工具按显式 `ANDROID_ADB_BIN` / `ANDROID_EMULATOR_BIN`、SDK 环境变量及常见 SDK 安装位置发现并检查；显式坏工具路径停止。AVD 根按 `ANDROID_AVD_HOME`、`ANDROID_USER_HOME/avd`、当前用户 Android 默认目录解析，支持描述符的 `path` / `path.rel`，越界、符号链接和身份不一致拒绝写入。具体发现顺序以[核心源码](./Scripts/【MacOS】RepairAndroidSimulator.zsh/【MacOS】RepairAndroidSimulator.zsh)为准。

修复日志为系统临时目录的 `JobsAndroidSimulatorRepairer-*.log`；宿主诊断 `JobsAndroidSimulatorRepairer.log`，构建后启用日志 `JobsAndroidSimulatorRepairerBuildPhase.log`。日志与结果在 Terminal 可见；只读检查不创建本工具日志。

## 四、<span id="capacity">容量、备份与失败处理</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

容量操作要求现有配置唯一、目标大于配置和实际 `/data` 总量，最大 1 TB。若使用 `-data` / `-datadir`、`disk.dataPartition.path` / `initPath`、外置数据镜像、链接、未知进程参数或无法确认 AVD 存储位置，则停止自动扩容；只读与轻量修复仍可使用。

停机成功并确认锁释放后，在所选 AVD 根创建 `.<AVD名>.repair-backup.XXXXXX/`，内含 `avd/` 完整副本与原 `<AVD名>.ini`。复制后逐字节比较；磁盘空间须能容纳备份、目标容量及 1 GB 余量，失败不改配置。备份不会自动删除。

**修改配置不等于已有用户分区已经增大。** 冷启动可能让 Emulator 调整 userdata / qcow2；不使用 `-wipe-data`。启动后必须确认实际总量增长且可用空间达到阈值才报告扩容通过。跳过启动或实际容量未增长都保留“待验证 / 未完成”，不报告修好。

需要恢复时先正常停止对应模拟器，保留当前失败现场，再将完整备份的 `avd/` 和描述符人工恢复至原位置；不要只恢复 `config.ini` 后假定数据也已还原。没有自动恢复或自动删除锁功能。

官方依据：[工具环境变量](https://developer.android.com/tools/variables?hl=en)、[ADB 目标选择](https://developer.android.com/tools/adb?hl=en)、[模拟器控制台](https://developer.android.com/studio/run/emulator-console?hl=en)、[冷启动与数据文件参数](https://developer.android.com/studio/run/emulator-commandline?hl=en)。

## 五、<span id="validation">验证与实机边界</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

总安装映射回归从仓库根运行 `ruby ./Tests/AndroidSimulatorRepairInstallerIntegrationTests.rb/AndroidSimulatorRepairInstallerIntegrationTests.rb`。共享请求、桌面范围和宿主验证使用假 ADB、临时 AVD，不执行真实卸载或容量调整。

2026-10-23 验证：业务 25 组 / 182 断言、独立安装 66、总映射 34、<u>[**Swift**](https://www.swift.org/)</u> 传输 66、宿主 26、新桌面菜单 14 断言通过；邻接桌面与模拟器创建映射回归通过。Debug 双 target 构建、深度签名、内置核心逐字节对账通过；临时系统登记已精确清理，结果与系统安装分开记录。**尚未真实安装本功能、验收 Finder 菜单或修改现有 AVD**，不以构建通过代替真实设备扩容验收。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
