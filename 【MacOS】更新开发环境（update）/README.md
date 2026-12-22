# JobsEnvironmentUpdater

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、行为与确认](#jobs-toc-heading-2)
- [二、管理与交付](#jobs-toc-heading-3)
- [三、构建与验证](#jobs-toc-heading-4)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：57（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

桌面空白右键提供 **🔄 更新开发环境（update）**。独立功能 ID 为 `environment-update`，通过本目录的[管理入口](./【MacOS】管理开发环境更新Finder扩展.command)或同名 [App](./【MacOS】管理开发环境更新Finder扩展.app)安装／更新及卸载；同时接入上级[总管理面板](../【MacOS】🧩管理Finder扩展.command)。本目录是 Finder 入口，Windows 在资源管理器面板单独管理。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、行为与确认 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

**固定顺序背景菜单：** 应用程序中的联合 App 通过包内 `Contents/Resources/DesktopMenu.json` 指定唯一展示扩展，依次生成“新建文件 → 新建 iOS / Android / Harmony 模拟器 → Android / Harmony 模拟器检测与修复 → 显示 / 隐藏文件 → 更新开发环境（update）→ 磁盘剩余”；只显示已安装且适用的项目。各功能独立宿主、叶开关和安装 / 卸载边界保留。普通文件夹背景按同一顺序显示新建文件、文件显示开关和磁盘剩余。跨模块固定顺序需要将这四个模块均更新到支持清单的版本；独立构建目录路线继续使用原菜单。系统手动停用当前展示扩展会暂时隐藏整组背景菜单，重新启用或从面板安装 / 更新可恢复；从管理面板卸载模块时自动重选展示扩展。损坏清单、身份变化及过期点击不会派发业务。详见[右键菜单顺序资产盘点](../../.项目相关报告/右键菜单顺序资产盘点.md)。

- 仅在系统桌面的空白菜单展示；普通目录、文件或选中项不提供该动作。
- Finder 观察根目录以接收桌面事件，再用桌面白名单过滤菜单；观察范围不会把更新入口显示到普通目录，也不增加全盘读取权限。每个插件进程仅在自身系统临时目录保留最近一次初始化／菜单回调状态，文件名为 `JobsEnvironmentUpdater-menu-进程号.log`，不记录文件名或目录内容。
- 点击后由精确宿主打开一个独立 [**Terminal**](https://support.apple.com/guide/terminal/welcome/mac) 执行窗口，先 `launch` 启动而不发送开窗事件，再提交 `do script`，最后激活 Terminal，避免无窗口时额外打开空白窗口，不占用已有终端会话。无参数运行随包完整 `update`，与终端直接输入 `update` 一样默认低打扰。绿色自述后按回车开始更新，非空输入重问，无交互输入或取消时停止，Pub 缓存选择在对应阶段出现；`-t`、`--trust`、`--unattended` 不再接受，只保留 `-h`／`--help`。
- 启动时复用已有管理员授权，必要时系统通过 `sudo -v` 请求密码。脚本每 45 秒尝试以 `sudo -n -v` 保活。仅在前台交互终端，Homebrew 安装、重装、升级或清理需要提权时，可以由系统 `sudo` 再次请求密码。密码直接输入系统终端，脚本不读取、保存或代填，也不修改 `sudoers`。后台、重定向运行及其他工具不会追加密码提示。
- 先用 `brew outdated --cask --json=v2` 核对待更新名单，保留已锁定版本。`BREW_CASKS` 清单中的应用只走各自的逐项流程，避免把 Motrix 等应用的升级结果重复计入两组，Flutter 先检查 SDK 工作区。其余待更新应用按名称批量升级。空名单不执行批量升级，名单异常则报告未完成并继续逐项检查。升级失败时保留缓存。
- 普通子命令以输入结束运行，已知确认点沿用定点自动回答；需要额外认证或未知输入时报告未完成，不等待手工填写，也不自动打开下载页面。单项失败后继续，收尾直接汇总并退出，未完成时返回非零；需要再试时重新执行 `update`，`Ctrl+C` 可中止本轮。
- 支持原 `update` 的系统、Homebrew、Ruby、CocoaPods、全局 Flutter 等维护流程，保留项目 FVM SDK、选路、失败统计、日志及既有命令内部网络重试。与 `JobsMacEnvVarConfigs/scripts/【MacOS】update.command` 同轮维护。两侧均为完整业务入口，Finder 使用随包脚本及五组 `_lib` 资源。已有 Android SDK 从 Google 稳定频道维护最高正式平台及 Build Tools，保留并行版本与项目绑定。
- 系统更新仍自动安装全部可用项。连续 15 分钟无原生输出或总等待满 2 小时，记录未完成并继续其它工具，不强制终止安装。两入口共用安装锁。[独立日志与等待设置](./Scripts/【MacOS】update.command/README.md)在快照清理后仍可查询。
- 下载进度在一行内刷新，行尾显示旋转符。预取安装包时显示单文件速率、已下载量与总量、百分比和用时，Homebrew 无法定位单个文件时只显示共享缓存合计与变化。下载失败提示资源名，停用的 cask 跳过并保留。
- Cask 的 API 测速仅代表索引。官方 `homebrew/cask` 中可验证 SHA-256 的公开 GitHub Release 安装包，按实际版本和文件名并行试取 IPv4、IPv6 的前 `256 KiB`。大陆先查[山东大学镜像](https://mirrors.sdu.edu.cn/github-release/)，Motrix 也可试项目下载站。境外和未知地区从 GitHub 原地址开始。低速或失败时可换用 [GitHub 官方附件 API](https://docs.github.com/en/rest/releases/assets)。检查范围、长度及完整 SHA-256，持锁写入新缓存后由 Homebrew 复验。保留旧断点，不跨源拼接。禁用项、已有缓存、自定义来源、特殊下载参数及无法可靠校验的包交给 Homebrew 处理。下载连续 20 秒低于 64 KiB/s 时停止本次传输并尝试可用备用路径。
- 需要下载时限时查询公网出口地区，仅取地区码。中国大陆先测[清华](https://mirrors.tuna.tsinghua.edu.cn/help/homebrew-bottles/)和[中科大](https://mirrors.ustc.edu.cn/help/homebrew-bottles/)镜像。境外、港澳台和地区未知时，自动选路只用官方渠道，首选慢、失败或断网重试都不探测中国大陆镜像。此规则也适用于 Flutter、FVM、npm、pip、RubyGems 和公共 Specs。显式源、自定义下载配置及其空值优先。包下载持续低速时自动回退。支持颜色的终端在脚本输出和启动器最后一行都将退出码 `0` 显示为绿色，非零显示为红色。命令返回 `0` 但结果校验失败时保留原始数字，并将失败计入汇总。日志、重定向和禁色模式保留纯文本。
- 升级完成行在支持 ANSI 的交互式 Terminal 窗口中以绿色粗体显示。Apple Terminal 使用原窗口配色，无需查询终端色表。终端主日志 `$TMPDIR/【MacOS】update.log` 为纯文本。每次请求先创建权限 `0700` 的私有资源快照，结束后删除快照，日志按原脚本保留；宿主后续更新或卸载不会截断本轮已打开的更新终端。
- 全局 Flutter 升级前先检查 SDK 的 Git 工作区。Homebrew 更新 Flutter Cask 前也检查它管理的 SDK。若 stable 频道的 `pubspec.lock` 等文件有改动，终端和日志会列出首个变动文件及查看全部改动的命令。脚本保留文件，将该项记为未完成，继续其它更新。核对并处理改动后可重新执行 `update`。
- Dart pub 缓存选择出现在 FVM／全局 Flutter 更新前。直接回车保留缓存并更新，输入任意字符后回车先修复缓存再更新。非交互或输入结束时保留缓存。执行修复时终端原位显示用时，日志每 20 秒采样一次，并同步保留 Dart 输出。
- 在支持样式的终端中，“下载出口”后的 URL 用蓝色下划线，其余 URL 用绿色下划线，链接结束后恢复原有文字样式。日志及结果核验继续使用纯文本。
- `brew update` 单独探测 Homebrew 本体的 Git 服务。中国大陆先测中科大或清华，境外和未知出口只连 GitHub。仓库握手或传输失败时，大陆可切换候选，其他地区可在未指定 HTTP 版本时使用 HTTP/1.1 重试。只对默认公开仓库临时映射，保留自定义仓库、显式配置和其他 tap 的地址。若启动器会过滤 Git 变量，本次更新使用临时主目录引用原 Git 配置，沿用 Homebrew 缓存和日志目录。结束后清理临时配置，原 `origin` 保持不变。
- 需要提权的 npm 操作用管理员主目录与独立缓存。普通用户的默认 `~/.npm/_cacache` 有异主或只读目录时，仅该命令改用 `~/Library/Caches/JobsMacEnv/npm`。保留显式缓存设置和原缓存。CodeGraph 写缓存失败时保留真实退出码，不自动提权或重放安装。
- Oh My Zsh 只运行一次官方升级脚本。官方 HTTPS 仓库遇到明确的网络故障时，只重试对应 Git 命令一次，最后仍核对远端提交。CocoaPods 的自动选源若没有可刷新源，只对明确超时且能刷新的源再测一次。复测沿用原代理并用 HTTP/1.1 请求。CDN 恢复后未指定并发时使用两路并发。仍失败就保留缓存并报告未完成。
- 仅对子脚本设置 `LC_ALL=en_US.UTF-8` 以保留中文路径，清除 `JOBS_MAC_ENV_SOURCE_MODE` 和 `JOBS_MAC_ENV_SKIP_README`，不修改用户全局语言或Shell配置。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、管理与交付 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

管理面板默认空选，支持安装／更新和卸载、白天／黑夜／跟随系统、十种语言及跟随系统；沿用已有日志、关闭后台、权限及精确安装登记核验。安装本功能只部署本单元，不运行 `update`；点击菜单后在终端按回车才开始维护。

| 交付项 | 位置 |
| --- | --- |
| 完整工程 | [JobsEnvironmentUpdater.xcodeproj](./JobsEnvironmentUpdater.xcodeproj) |
| Finder 菜单 | [FinderSync.swift](./JobsEnvironmentUpdaterFinderSync/FinderSync.swift) |
| 请求、上下文、宿主定位 | `Shared/EnvironmentUpdate*.swift` |
| Terminal 快照与启动 | [EnvironmentUpdateTerminalLauncher.swift](./JobsEnvironmentUpdater/EnvironmentUpdateTerminalLauncher.swift) |
| 管理后台和资源 | [Scripts](./Scripts/README.md) |
| 可运行成品 | `work/PubCacheChoice-20261201/Build/Products/Debug/JobsEnvironmentUpdater.app`（含 FinderSync 插件及全部业务资源） |
| 验证与限制 | [资产盘点](../../.项目相关报告/右键菜单顺序资产盘点.md#environment-update) |

整体搬迁须保留工程、`Scripts/`、独立 `.command` 与同名 `.app`；启动器从自身位置定位资源，不依赖启动工作目录。本次源码和构建不等于本机已安装或菜单已人工验收。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、构建与验证 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

**可运行成品**。[JobsEnvironmentUpdater.app](./work/PubCacheChoice-20261201/Build/Products/Debug/JobsEnvironmentUpdater.app) 包含双架构宿主、FinderSync 与业务资源。源码、安装及运行验收见[资产盘点](../../.项目相关报告/右键菜单顺序资产盘点.md#environment-update)。

要求完整 [**Xcode**](https://developer.apple.com/xcode/) 及 MacOS 12+。从本目录构建：

```zsh
xcodebuild -project JobsEnvironmentUpdater.xcodeproj \
  -scheme JobsEnvironmentUpdater -configuration Debug \
  -derivedDataPath work/DerivedData \
  ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO \
  build
codesign --verify --deep --strict \
  work/DerivedData/Build/Products/Debug/JobsEnvironmentUpdater.app
```

Xcode 的 Mac App 构建可能自动登记构建路径。开发验证结束后，只对本次构建路径精确注销，避免把开发产物当成正式安装；不要全局重置登记库：

```zsh
/usr/bin/pluginkit -r \
  "$PWD/work/DerivedData/Build/Products/Debug/JobsEnvironmentUpdater.app/Contents/PlugIns/JobsEnvironmentUpdaterFinderSync.appex"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister \
  -u "$PWD/work/DerivedData/Build/Products/Debug/JobsEnvironmentUpdater.app"
```

2026-12-17 同步前台 Homebrew 授权和 Cask 升级修复。新开的终端与右键入口分别通过 323 项和 322 项隔离测试。授权成功、拒绝和无交互场景已验证。模拟 SDK 存在本地改动时，两个入口都保留文件并返回 `1`。宿主、内嵌和独立更新器严格验签通过。未实际提权或运行全量升级。

2026-12-17 较早的下载选路修复仅重装 `environment-update`，宿主、子应用及 FinderSync 严格验签通过，扩展唯一启用登记连续稳定 60 秒。其他 20 个模块的登记和启用状态、菜单顺序、Finder 进程不变。已安装脚本各 9 组隔离测试通过，终端 317 项、Finder 316 项，含每侧 52 项 Homebrew 网络测试。启动器 40 项和菜单集成 21 项检查通过。旧窗口沿用原快照，新打开的菜单使用新版。未通过真实菜单运行全量升级。

2026-12-16 仅重装本机联合 App 的更新模块，重新签名并核对唯一启用登记。其他 20 个模块和 Finder 进程不变。重装后直接以已安装脚本为目标，再跑入口、结果、审计、Homebrew 和 Specs 五组隔离测试，224 项通过。下列历史独立构建未在本轮重新发布。已打开的窗口保留原快照。新开菜单才使用本版脚本。

2026-12-14 已同步独立成品和本机联合 App 的更新脚本，核对签名、已启用路径和原有选择。下载量与可核实的百分比在一行内刷新。实际升级未作为验证操作，已打开的窗口沿用本轮启动时的快照。

2026-11-30 曾将 URL 样式和缓存修复反馈定向部署到联合 App，并核验签名与 FinderSync 登记。2026-12-01 核对时，联合 App 中没有此安装单元，系统也无相应 FinderSync 登记。新版缓存选择随上方成品交付，已经打开的更新窗口继续使用启动时的私有快照。源码、成品和隔离测试见[资产盘点](../../.项目相关报告/右键菜单顺序资产盘点.md#environment-update)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
