# `MacOS@Extension`

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、环境先决条件](#environment-prerequisites)
- [二、工程索引](#jobs-toc-heading-3)
  - [2.1、开发工具与工程识别](#%E5%BC%80%E5%8F%91%E5%B7%A5%E5%85%B7%E4%B8%8E%E5%B7%A5%E7%A8%8B%E8%AF%86%E5%88%AB)
  - [2.2、桌面与侧边栏](#%E6%A1%8C%E9%9D%A2%E4%B8%8E%E4%BE%A7%E8%BE%B9%E6%A0%8F)
  - [2.3、菜单识别与替身](#%E8%8F%9C%E5%8D%95%E8%AF%86%E5%88%AB%E4%B8%8E%E6%9B%BF%E8%BA%AB)
  - [2.4、建仓、过滤器与推送](#%E5%BB%BA%E4%BB%93%E3%80%81%E8%BF%87%E6%BB%A4%E5%99%A8%E4%B8%8E%E6%8E%A8%E9%80%81)
  - [2.5、文件与文件夹菜单](#%E6%96%87%E4%BB%B6%E4%B8%8E%E6%96%87%E4%BB%B6%E5%A4%B9%E8%8F%9C%E5%8D%95)
  - [2.6、功能分组与安装单元](#%E5%8A%9F%E8%83%BD%E5%88%86%E7%BB%84%E4%B8%8E%E5%AE%89%E8%A3%85%E5%8D%95%E5%85%83)
  - [2.7、原生项目工具](#%E5%8E%9F%E7%94%9F%E9%A1%B9%E7%9B%AE%E5%B7%A5%E5%85%B7)
  - [2.8、右键操作与执行条件](#%E5%8F%B3%E9%94%AE%E6%93%8D%E4%BD%9C%E4%B8%8E%E6%89%A7%E8%A1%8C%E6%9D%A1%E4%BB%B6)
  - [2.9、菜单显示范围与回归](#%E8%8F%9C%E5%8D%95%E6%98%BE%E7%A4%BA%E8%8C%83%E5%9B%B4%E4%B8%8E%E5%9B%9E%E5%BD%92)
- [三、运行方式](#jobs-toc-heading-13)
  - [3.1、原生面板管理安装与卸载](#jobs-toc-heading-14)
  - [3.2、已安装 App 内调整 Terminal 功能](#jobs-toc-heading-15)
  - [3.3、单工程手动运行](#jobs-toc-heading-16)
  - [3.4、面板显示与后台任务](#%E9%9D%A2%E6%9D%BF%E6%98%BE%E7%A4%BA%E4%B8%8E%E5%90%8E%E5%8F%B0%E4%BB%BB%E5%8A%A1)
  - [3.5、分组与菜单顺序](#%E5%88%86%E7%BB%84%E4%B8%8E%E8%8F%9C%E5%8D%95%E9%A1%BA%E5%BA%8F)
  - [3.6、勾选与排序](#%E5%8B%BE%E9%80%89%E4%B8%8E%E6%8E%92%E5%BA%8F)
  - [3.7、安装位置、卸载与清理](#%E5%AE%89%E8%A3%85%E4%BD%8D%E7%BD%AE%E3%80%81%E5%8D%B8%E8%BD%BD%E4%B8%8E%E6%B8%85%E7%90%86)
- [四、维护边界](#jobs-toc-heading-21)
- [五、源码取得与单仓管理](#single-repository-management)
- [六、本仓目录与脚本入口](#repository-layout-and-entrypoints)
  - [【MacOS】🧩管理Finder扩展.command](#jobs-toc-heading-24)
- [七、项目统计与复核口径](#project-statistics)
  - [7.1、工具链与锁定状态](#jobs-toc-heading-26)
  - [7.2、源码与部署管理](#jobs-toc-heading-27)
  - [7.3、界面、功能与后端边界](#jobs-toc-heading-28)
  - [7.4、模块依赖与核心运行流程](#jobs-toc-heading-29)
  - [7.5、功能实现矩阵](#jobs-toc-heading-30)
  - [7.6、业务代码占比与聚合边界](#jobs-toc-heading-31)
- [八、直接依赖、来源与风险](#direct-dependencies)
- [九、运行、构建与验证补充](#run-and-verify)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 <font id=前言>前言</font></span><!-- jobs-toc:heading-end -->

> 当前总行数：595（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[**MacOS_Extension 官网**](https://jobskits.github.io/MacOS_Extension/) · [本地打开官网](./.官网/index.html)

**项目定位：** 面向 Jobs 与 macOS 开发人员的 Finder 日常开发工具集合。**状态：维护中**（基于当前源码与提交活动）；负责人 **Jobs** / [**JobsKits**](https://github.com/JobsKits)，未登记其他维护团队。功能、工程与代码规模的复核日期见统计章。

## 一、<span id="environment-prerequisites">环境先决条件</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 检查项 | 最低要求 | 说明 |
| --- | --- | --- |
| 系统版本 | macOS `12.0` 及以上 | 47 个扩展工程和管理面板 App 的部署目标均为 `12.0`，管理面板的测试目标为 `14.0`。 |
| 开发工具 | [**Xcode**](https://developer.apple.com/xcode) 可正常打开 `.xcodeproj` | 手动运行需要 Xcode；批量安装脚本还需要 `xcodebuild`。首次换机器构建时，按 Xcode 提示完成本机签名配置。 |
| 命令行工具 | `xcodebuild`、`pluginkit`、`pkill`、`killall` 可用 | `xcodebuild` 负责构建 App，`pluginkit` 负责注册和启用 Finder Sync Extension，`pkill pkd` 和 `killall Finder` 用来刷新扩展发现索引与 Finder 菜单缓存。 |
| 总面板选择 | 系统 `osascript` 与 AppKit 可用 | 根目录统一管理脚本打开原生复选框窗口，同时支持安装 / 更新和卸载。 |
| 管理面板 | AppKit 与 Swift 编译工具 | 总入口优先运行独立工程的签名成品，按需编译备用面板，单功能包保留随包入口；管理操作无需 fzf 或终端输入。 |
| Git 建仓和 Markdown 过滤器 | 本地建仓用 Git，配置过滤器需 Node.js `20+`，创建 GitHub 仓库需已登录的 `gh` | 过滤器按项目文档启用，仅创建远端时不执行本地初始化或过滤器安装。 |
| 扩展工程 | 本仓现行安装工程源码完整 | 源码随本仓一起取得。安装脚本会列出缺失的 `.xcodeproj` 路径并停止；恢复完整源码后重试。 |
| Finder 扩展权限 | 系统设置中允许对应 Finder 扩展 | 构建或安装后，如果右键菜单未出现，先到系统设置的扩展管理里确认对应 Finder 扩展已启用，再重新打开 Finder 窗口。 |
| 功能权限 | 按扩展 README 单独确认 | `JobsTerminalOpener` 需要允许控制 `Terminal.app`，iOS / Flutter 依赖操作还要求终端环境已安装 [**CocoaPods**](https://cocoapods.org/) 或 Flutter；代码地图操作会体检实际依赖链，缺失组件时等待回车确认，再按需经 Homebrew 补齐 Node/npm 并安装 CodeGraph；组合推送需要 Git 可用、当前分支和推送目标明确；`JobsGitRemoteOpener` 和 `JobsGitRemoteCopier` 需要读取目标仓库的 `.git/config`；`JobsPathCopier` 和 `JobsGitRemoteCopier` 主要依赖系统剪贴板。 |
| Android 模拟器创建 | [**Android SDK Command-line Tools**](https://developer.android.com/tools)、可运行的 Java / JBR、`sdkmanager`、`avdmanager`、`emulator` 与匹配主机架构的系统映像 | 仅使用本机选定 SDK；缺少 SDK / 命令行工具时提示修复，能补齐的组件展示来源与目标后等待输入；回车跳过安装，不自动接受许可证。`--check` 只读，不下载或创建设备。 |
| Android 模拟器检测修复 | 可用的 `adb`；调整容量并冷启动另需 `emulator` 与目标 AVD 配置 | 只处理已启动的本机模拟器；`--check` 只读。应用卸载与容量变更要求精确 `YES`，不自动 Wipe Data；容量写入后须启动复测，不能保证已有用户分区随配置增大。 |
| Harmony 模拟器创建 | Apple Silicon 原生 Terminal、官方 DevEco Emulator 6.1.0 Beta1+ 及已下载 Release 镜像 | `-help` 核验创建与镜像查询能力；没有本地镜像时读取官方清单并下载所选项，复检后继续。Windows 平行实现支持 x86_64（x64），本目录只实现 Mac ARM；macOS 27 尚未实际 DevEco SDK 验收。 |

常用自检命令：

```shell
xcode-select -p
xcodebuild -version
pluginkit -m -p com.apple.FinderSync -A -v
osascript -e 'return "AppKit UI 可用"'
```

在本仓根目录运行安装器集成回归，核对当前选择器与现行安装工程的映射，以及工程缺失时的停止提示；测试只使用隔离目录，不构建或注册扩展：

```shell
ruby Tests/FlutterInstallerIntegrationTests.rb/FlutterInstallerIntegrationTests.rb
ruby Tests/AndroidSimulatorInstallerIntegrationTests.rb/AndroidSimulatorInstallerIntegrationTests.rb
ruby Tests/HarmonySimulatorInstallerIntegrationTests.rb/HarmonySimulatorInstallerIntegrationTests.rb
ruby Tests/IOSToolsInstallerIntegrationTests.rb/IOSToolsInstallerIntegrationTests.rb
ruby Tests/FileCreatorInstallerIntegrationTests.rb/FileCreatorInstallerIntegrationTests.rb
```

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、工程索引 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

右键菜单在名称前使用功能对应的 emoji，不同功能不重复，同一功能的兼容入口和 Windows 入口保持一致。单个普通文件可显示“🔎 查看文件指纹 Hash（SHA-256）”。权限项每次按文件的 POSIX 执行位选择一项。有任意一个执行位时显示“➖ 移除执行权限（chmod -x）”，全部执行位均清除时显示“➕ 添加执行权限（chmod +x）”。目录、目录包、符号链接、多选、空白处或无法读取权限时隐藏权限项。

47 个扩展工程和 1 个管理面板工程的源码由本仓统一管理，取得与更新方式见[源码取得与单仓管理](#single-repository-management)。

| 工程 | 入口文案 | 核心用途 | 打开方式 |
| --- | --- | --- | --- |
| [JobsLanguageTools](./【MacOS】编程语言开发辅助工具/README.md) | 七种语言开发辅助工具 | 项目识别、工具链体检及 52 个可选动作 | `./【MacOS】编程语言开发辅助工具/JobsLanguageTools.xcodeproj` |
| [JobsFlutterTools](<./【MacOS】Flutter 工具/README.md>) | `Flutter开发相关辅助工具` | 统一 Flutter 开发、体检、修复与清理维护；下列七个旧 Flutter 工程保留兼容源码，安装均转交本包。 | `./【MacOS】Flutter 工具/JobsFlutterTools.xcodeproj` |
| [JobsProjectTools](<./【MacOS】IDE 项目工具 ／ Git操作/README.md>) | IDE 三项、Git操作十一项 | 三个 IDE 一级入口，十一项 Git 在同一子菜单，「仅push」和「加入父仓库」限工作树根。 | `./【MacOS】IDE 项目工具 ／ Git操作/JobsProjectTools.xcodeproj` |
| [JobsIOSTools](<./【MacOS】iOS 开发辅助工具/README.md>) | iOS 开发辅助工具十五项 | 含 Pod Install、构建清理、新建模拟器、终端运行及真机／模拟器打包。 | `./【MacOS】iOS 开发辅助工具/JobsIOSTools.xcodeproj` |
| `./【MacOS】打开 Git 远程地址` | `打开 Git 远程地址` | 缺少远端时可粘贴地址或创建公开仓库，写入 `origin` 后继续。单 remote 直接打开。多个 remote 在 Terminal 按空回车后用 [**fzf**](https://formulae.brew.sh/formula/fzf) 选择，取消不打开。 | `./【MacOS】打开 Git 远程地址/JobsGitRemoteOpener.xcodeproj` |
| `./【MacOS】复制 Git 远程地址` | `复制 Git 远程地址` | 沿用原始地址。无远端时在终端补齐 `origin` 后复制。 | `./【MacOS】复制 Git 远程地址/JobsGitRemoteCopier.xcodeproj` |
| `./【MacOS】复制绝对路径` | `复制绝对路径` | 右键任意一个本地文件或文件夹，把绝对路径写入剪贴板。 | `./【MacOS】复制绝对路径/JobsPathCopier.xcodeproj` |
| [JobsMermaidExporter](<./【MacOS】导出 Mermaid 图/README.md>) | `🧜 导出 Mermaid 图` | 在终端逐张渲染 Markdown 中的 Mermaid 图。可独立安装 / 卸载。 | `./【MacOS】导出 Mermaid 图/JobsMermaidExporter.xcodeproj` |
| [JobsReadmeOpener](<./【MacOS】打开 README.md/README.md>) | `📖 打开 README.md` | 配套应用复核直属文档后交给默认应用打开。首次访问「文稿」等目录时可能出现授权提示。 | `./【MacOS】打开 README.md/JobsReadmeOpener.xcodeproj` |
| [JobsProjectWebsite](./【MacOS】打开项目官网/README.md) | `🏠 打开项目官网` | 只看直属的 `.官网` 或 `官网` 文件夹。选择本地首页或已部署的 GitHub Pages。 | `./【MacOS】打开项目官网/JobsProjectWebsite.xcodeproj` |
| [JobsFileHasher](<./【MacOS】查看文件指纹 Hash（SHA-256）/README.md>) | `🔎 查看文件指纹 Hash（SHA-256）` | 新终端计算 SHA-256 并复制纯摘要；任意单个普通文件，独立安装 / 卸载。 | `./【MacOS】查看文件指纹 Hash（SHA-256）/JobsFileHasher.xcodeproj` |
| [JobsFileVisibility](<./【MacOS】隐藏 ／ 显示所选项目/README.md>) | `🙈 隐藏所选项目`／`👁️ 显示所选项目` | 文件／文件夹单选、多选隐藏属性，独立安装／卸载。 | `./【MacOS】隐藏 ／ 显示所选项目/JobsFileVisibility.xcodeproj` |
| [JobsPermanentDeleter](./【MacOS】永久删除所选项目/README.md) | `🗑️ 永久删除（不经过回收站）` | 文件／文件夹多选，二次确认后直接删除；独立安装／卸载。 | `./【MacOS】永久删除所选项目/JobsPermanentDeleter.xcodeproj` |
| [JobsSendTo](./【MacOS】发送到外部磁盘或网络卷/README.md) | `📨 发送到` | 为所选项目创建桌面替身，或多选复制至已挂载外部磁盘或网络卷，同名自动编号。 | `./【MacOS】发送到外部磁盘或网络卷/JobsSendTo.xcodeproj` |
| [JobsCommandShortcutCreator](./【MacOS】创建脚本快捷入口/README.md) | `创建脚本快捷入口` | 为同名 `.command` 脚本包生成同级转发脚本，独立安装 / 卸载。 | `./【MacOS】创建脚本快捷入口/JobsCommandShortcutCreator.xcodeproj` |
| [JobsFileCreator](./【MacOS】新建文件/README.md) | `📃 新建文件…` | 桌面和普通文件夹背景输入文件名，排他创建空文件并由 Finder 定位；可独立安装 / 卸载。 | `./【MacOS】新建文件/JobsFileCreator.xcodeproj` |
| [JobsDesktopTools](./【MacOS】桌面模拟器与文件显示工具/README.md) | 桌面与项目模拟器菜单 | 桌面按三项新建、两项修复和文件显示开关排列，项目根文件夹按平台显示模拟器操作。普通目录背景仅保留文件显示开关。 | `./【MacOS】桌面模拟器与文件显示工具/JobsDesktopTools.xcodeproj` |
| [JobsHiddenFilesToggler](<./【MacOS】显示 ／ 隐藏文件/README.md>) | `显示 / 隐藏文件` | 仅桌面及文件夹空白处，直接切换 Finder 隐藏文件显示并刷新。 | `./【MacOS】显示 ／ 隐藏文件/JobsHiddenFilesToggler.xcodeproj` |
| [JobsRunAuthorizer](<./【MacOS】授予执行权限（chmod +x）/README.md>) | `➕ 添加执行权限（chmod +x）` | 单个无执行位的普通文件；终端确认后执行 `chmod +x`，不递归、不运行文件。 | `./【MacOS】授予执行权限（chmod +x）/JobsRunAuthorizer.xcodeproj` |
| [JobsRunAuthorizationRevoker](<./【MacOS】移除执行权限（chmod -x）/README.md>) | `➖ 移除执行权限（chmod -x）` | 单个有执行位的普通文件；终端确认执行 `chmod -x`，不递归、不运行文件。 | `./【MacOS】移除执行权限（chmod -x）/JobsRunAuthorizationRevoker.xcodeproj` |
| [JobsEnvironmentUpdater](./【MacOS】更新开发环境（update）/README.md) | `🔄 更新开发环境（update）` | 系统桌面空白菜单；独立 Terminal 无参数运行随包完整 update，自动维护、直接汇总，最多启动阶段系统密码，不依赖外部命令别名。 | `./【MacOS】更新开发环境（update）/JobsEnvironmentUpdater.xcodeproj` |
| [JobsDiskSpaceInfo](./【MacOS】磁盘空间总览（附：磁盘清理）/README.md) | 磁盘空间总览（附：磁盘清理） | 汇总容量并对 APFS 容器去重。点击后打开随包清理，在终端选择开发产物及模拟器相关项目，也可另行确认历史、缓存和失效开发登记等常规步骤。 | `./【MacOS】磁盘空间总览（附：磁盘清理）/JobsDiskSpaceInfo.xcodeproj` |
| [JobsIPAResigner](<./【MacOS】IPA 免编译重签/README.md>) | `IPA 免编译重签` | 仅单个 `.ipa` 普通文件；终端确认后重签、验证、原路径替换，可选安装到设备。 | `./【MacOS】IPA 免编译重签/JobsIPAResigner.xcodeproj` |
| `./【MacOS】用 Xcode 打开项目` | `用 Xcode 打开项目` | 仅非空的明确 iOS 工程目录或有效关联工作区/工程包；Flutter 根目录排除，纯 macOS 工程及 Package.swift 不自动当 iOS。 | `./【MacOS】用 Xcode 打开项目/JobsXcodeOpener.xcodeproj` |
| `./【MacOS】用 VSCode 打开项目` | `用 VSCode 打开项目` | 非空、非 iOS 普通目录；菜单、点击和宿主复核。IDE 缺失时打开官方下载页。 | `./【MacOS】用 VSCode 打开项目/JobsVSCodeOpener.xcodeproj` |
| `./【MacOS】用 Android Studio 打开项目` | `用 Android Studio 打开项目` | 仅非空 Android 原生 / Flutter 官方或鸿蒙根目录；菜单、点击和宿主复核，IDE 缺失时打开官方下载页。 | `./【MacOS】用 Android Studio 打开项目/JobsAndroidStudioOpener.xcodeproj` |
| [JobsFlutterVersionMgr](<./【MacOS】安装／切换Flutter SDK/README.md>) | `安装/切换 Flutter SDK（FVM）` | 检查 Flutter 项目，终端体检依赖后用 fzf 选择历史或最新 SDK，通过 FVM 安装或切换。 | `./【MacOS】安装／切换Flutter SDK/JobsFlutterVersionMgr.xcodeproj` |
| [JobsFlutterDoctor](<./【MacOS】Flutter 项目体检/README.md>) | `Flutter 项目体检` | Terminal 检查当前项目 SDK 与开发工具链，保留异常诊断状态。 | `./【MacOS】Flutter 项目体检/JobsFlutterDoctor.xcodeproj` |
| [JobsFlutterCodegen](<./【MacOS】Flutter 自动化生产代码/README.md>) | `Flutter 自动化生产代码` | 按项目依赖与配置生成代码，危险选项交互确认。 | `./【MacOS】Flutter 自动化生产代码/JobsFlutterCodegen.xcodeproj` |
| [JobsFlutterPackager](./【MacOS】Flutter打包/README.md) | `Flutter打包` | 统一 Finder 子菜单选择 iOS / Android / OpenHarmony；终端仅选择包型，严格限 Flutter 根目录。 | `./【MacOS】Flutter打包/JobsFlutterPackager.xcodeproj` |
| [JobsFlutterSdkInspector](./【MacOS】查看当前Flutter项目工程的SDK版本/README.md) | `查看当前 Flutter SDK 版本` | 只读核对实际 SDK 版本与来源。 | `./【MacOS】查看当前Flutter项目工程的SDK版本/JobsFlutterSdkInspector.xcodeproj` |
| [JobsFlutterRunner](<./【MacOS】从终端运行 Flutter 项目/README.md>) | `从终端运行 Flutter 项目` | 终端选择设备、内置 iOS 模拟器初始化、独立后台运行与日志重连。 | `./【MacOS】从终端运行 Flutter 项目/JobsFlutterRunner.xcodeproj` |
| [JobsFlutterDependencyExtractor](<./【MacOS】提取 Flutter Pub 依赖/README.md>) | `提取 Flutter 第三方依赖` | 只读实际 Pub 解析，导出源码、许可证、manifest；目标回车默认桌面。 | `./【MacOS】提取 Flutter Pub 依赖/JobsFlutterDependencyExtractor.xcodeproj` |
| [JobsGitInitializer](./【MacOS】新建Git本地仓并同步/README.md) | `🌱 新建Git本地仓并同步` | 仅单个尚无 `.git` 的文件夹。独立安装开关 `git-init`。 | `./【MacOS】新建Git本地仓并同步/JobsGitInitializer.xcodeproj` |
| [JobsGitHubCreator](./【MacOS】仅创建GitHub远程仓库/README.md) | `🐙 仅创建GitHub远程仓库` | 仅创建 GitHub 公开空仓库，独立开关 `github-create`。 | `./【MacOS】仅创建GitHub远程仓库/JobsGitHubCreator.xcodeproj` |
| [JobsGitHubSync](./【MacOS】创建GitHub仓库并同步/README.md) | `🚀 创建GitHub仓库并同步` | 新建 GitHub 公开仓库和本地仓库，独立开关 `github-init-push`。 | `./【MacOS】创建GitHub仓库并同步/JobsGitHubSync.xcodeproj` |
| [JobsGitFilter](<./【MacOS】配置 Git 过滤器/README.md>) | `🧰 配置 Git 过滤器` | 预置或启用 Markdown 过滤器，独立开关 `git-filter`。 | `./【MacOS】配置 Git 过滤器/JobsGitFilter.xcodeproj` |
| [➕ 仅add](./【MacOS】仅add/README.md) | `Git操作 → 仅add` | 只暂存新增、修改和删除，不提交、不推送。 | 由 `JobsProjectTools.xcodeproj` 编译 |
| [📝 add+commit](./【MacOS】add+commit/README.md) | `Git操作 → add+commit` | 暂存后询问提交说明，完成本地提交后停止。 | 由 `JobsProjectTools.xcodeproj` 编译 |
| [🚀 add+commit+push](./【MacOS】add+commit+push/README.md) | `Git操作 → add+commit+push` | 暂存整个工作树，询问说明并提交，确认后推送当前分支。 | 由 `JobsProjectTools.xcodeproj` 编译 |
| [📤 commit+push](./【MacOS】commit+push/README.md) | `Git操作 → commit+push` | 只提交暂存区，确认后推送，保留未暂存的改动。 | 由 `JobsProjectTools.xcodeproj` 编译 |
| [JobsGitPusher](./【MacOS】仅push/README.md) | `Git操作 → 仅push` | 独立开关 `git-push`，只推送同名本地分支。 | 由 `JobsProjectTools.xcodeproj` 编译 |
| [JobsGitParent](./【MacOS】加入父仓库/README.md) | `Git操作 → 加入父仓库` | 独立开关 `git-add-to-parent`，将当前仓库登记为子模块。 | 由 `JobsProjectTools.xcodeproj` 编译 |
| [JobsGitPuller](<./【MacOS】拉取 Git 到最新/README.md>) | `拉取 Git 到最新` | 保护未提交改动，合并当前分支 upstream，冲突提供回滚、放弃、提交后三选一。 | `./【MacOS】拉取 Git 到最新/JobsGitPuller.xcodeproj` |
| [JobsGitRollback](<./【MacOS】Git 提交回退/README.md>) | `Git操作 → Git 提交回退` | 仅有效 Git 文件夹，终端选择远端快照 soft / 历史 soft / hard；识别子 Git，hard 输入 `YES`。安装转交统一项目工具。 | `./【MacOS】Git 提交回退/JobsGitRollback.xcodeproj` |
| [JobsIOSSimulatorCreator](<./【MacOS】新建 iOS 模拟器/README.md>) | `新建 iOS 模拟器` | 旧扩展仅提供桌面入口。选择已安装运行时和兼容机型，新建并启动设备。 | `./【MacOS】新建 iOS 模拟器/JobsIOSSimulatorCreator.xcodeproj` |
| [JobsAndroidSimulatorCreator](<./【MacOS】新建 Android 模拟器/README.md>) | `新建 Android 模拟器` | 旧扩展仅提供桌面入口。SDK 体检、架构匹配、独立创建并启动 AVD。 | `./【MacOS】新建 Android 模拟器/JobsAndroidSimulatorCreator.xcodeproj` |
| [JobsAndroidSimulatorRepairer](<./【MacOS】Android 模拟器检测与修复/README.md>) | `Android 模拟器检测与修复` | 旧扩展仅提供桌面入口。模拟器安装空间诊断、确认后修复与受保护的 AVD 配置调整。 | `./【MacOS】Android 模拟器检测与修复/JobsAndroidSimulatorRepairer.xcodeproj` |
| [JobsHarmonySimulatorCreator](<./【MacOS】新建 Harmony 模拟器/README.md>) | `新建 Harmony 模拟器` | 旧扩展仅提供桌面入口。Mac ARM 官方 Emulator CLI 创建本地镜像实例；保留现有设备与许可交互。 | `./【MacOS】新建 Harmony 模拟器/JobsHarmonySimulatorCreator.xcodeproj` |
| [JobsHarmonySimulatorRepairer](<./【MacOS】Harmony 模拟器检测与修复/README.md>) | `Harmony 模拟器检测与修复` | 旧扩展仅提供桌面入口。官方 CLI 诊断、按实例冷启动及完整备份后的 SDK 路径修复。 | `./【MacOS】Harmony 模拟器检测与修复/JobsHarmonySimulatorRepairer.xcodeproj` |
| [JobsGitProxyConfigurator](<./【MacOS】配置 Git 动态代理/README.md>) | `配置 Git 动态代理` | 常规入口转交 Git 子菜单，Terminal 安装、检查或恢复用户级动态入口；保留完整业务源码。 | `./【MacOS】配置 Git 动态代理/JobsGitProxyConfigurator.xcodeproj` |
| `./【MacOS】用终端打开` | 4 个可独立勾选的 Terminal 功能 | `用终端打开`、`📄 用终端查看文件内容`、Android / OpenHarmony构建产物清理、`更新代码地图（.codegraph）`；iOS、Git 和 Flutter 专属动作由对应子菜单提供。 | `./【MacOS】用终端打开/JobsTerminalOpener.xcodeproj` |

47 个扩展工程和 1 个管理面板工程均为本仓管理的普通源码目录；旧工程保留构建与卸载能力，现行安装按统一单元处理。各功能提供公开管理脚本，支持同名 `.app` 的工程也可从 App 进入。前端和编程语言使用各自的 `.command`，统一接管安装 / 更新与卸载，说明见各自 README 的「安装与卸载」章节；使用、自检与项目选择说明同样见各自 README。

总目录和每个功能目录各保留一个管理脚本及同名图形 App。总入口与单功能入口统一使用原生面板，单功能仅展示所属范围；默认空选，支持单项、多项、组内或全部选择。点击操作按钮后面板持续显示，后台执行并逐叶更新等待、正在安装 / 卸载、成功或失败；共享工程只执行一次，其所选叶同步更新状态。无法准确测量的构建阶段使用活动指示器。总进度按已处理项 / 本次所选项显示计数和百分比；成功与失败计入已处理，等待中和执行中不计入，100% 表示全部处理完毕，结果以成功 / 失败汇总为准。安装 / 更新、卸载和独立清理分别计时，只在当前面板会话内保留。首次执行前隐藏用时。点击执行时只重置当前操作的计时，后台任务全部结束或启动失败时停止计时，显示对应的总用时。总面板状态区贴近分组右侧，状态文字右对齐，图标与活动指示器共用固定列并垂直居中；安装成功以独立绿色对勾图标和绿色“安装成功”文字显示。切换操作会显示该操作已有的耗时。

### 2.1、<span id="开发工具与工程识别">开发工具与工程识别</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

> 3 个 IDE 入口和 11 项 Git 操作由 [JobsProjectTools](<【MacOS】IDE 项目工具 ／ Git操作/README.md>) 统一管理。IDE 先排除空目录：Android Studio 仅 Android / Flutter 官方或鸿蒙项目，VSCode 仅非 iOS 的非空普通目录，Xcode 仅明确的 iOS 工程；十一项 Git 进入可调整顺序的“Git操作”子菜单。其中「仅push」和「加入父仓库」只给本层为工作树根的选中文件夹，其余项目沿用原有工作树和空白处判断。旧独立入口转交统一包。

> Flutter 菜单由 [JobsFlutterTools](<【MacOS】Flutter 工具/README.md>)：可调整顺序的“Flutter开发相关辅助工具”，内含一键配置，以及“拉取Flutter项目工程相关依赖”“升级 Flutter 项目依赖”“提取Flutter项目工程依赖”“导入Flutter项目工程依赖”“安装/切换Flutter运行环境”“Flutter 资源与构建依赖”六个直属分组、“Flutter项目修复”和 iOS / Android / OpenHarmony打包子菜单，以及原生/Harmony 双层体检与清理维护。“准备原生库与构建依赖（组合操作）”位于“Flutter 资源与构建依赖”组内，与 Gradle 下载、Flutter 平台资源下载并列。修复组包含“修复 Dart 相对 import 为 package 引用”，只在 Flutter 项目根文件夹或其内部空白处显示。旧 Flutter 单项安装入口转到统一包；普通构建、依赖和 SDK 维护使用项目 FVM。一键配置默认勾选工程中已有的 Android、iOS、MacOS、Web，可以改选或清空。启动后按目标选择 Flutter 与 Java 来源，准备平台工具链、固定 Gradle 和工程依赖，完成后直接返回结果。白名单产物清理与相对 import 修复无需 SDK。详细菜单、显示条件与执行边界见功能说明。

**编程语言开发辅助工具**　[JobsLanguageTools](./【MacOS】编程语言开发辅助工具/README.md) 提供 Rust、Java、Go、C++、C、Ruby、Python 七组独立动作。只在单选项目根文件夹时出现，普通目录、文件、多选和空白处隐藏。以 Rust 为例，右键含 `Cargo.toml` 的文件夹，先体检，再选调试构建、运行、测试等命令。

**前端开发辅助工具**　[JobsFrontendTools](./【MacOS】前端开发相关辅助工具/README.md) 管理 RN、Android、鸿蒙、Web、uni-app 五组可独立勾选的功能，只在单独选中对应的项目根目录时显示。每类提供环境配置、运行、打包和依赖维护。RN 组勾选「🚀 配置开发环境」后，可在原终端入口和[一键配置 RN 项目](./【MacOS】前端开发相关辅助工具/README.md#rn-setup)窗口之间选择。窗口显示公共进度，按勾选分别列出 Android、iOS、macOS、Web、HarmonyOS 和 WindowsOS。WindowsOS 在 Mac 上只预检工程，未选平台时只准备公共工具和 JS 依赖。运行项目和启动 iOS 模拟器仍使用「▶️ 从终端运行项目」。鸿蒙组可另行启用顶层右键入口「🛠️ 用 DevEco-Studio 打开」，用已安装的 [**DevEco Studio**](https://developer.huawei.com/consumer/cn/deveco-studio/) 打开原生鸿蒙工程。

分层依赖按当前宿主与目标处理；Apple 仅 macOS，Windows / Linux 桌面须对应宿主。SDK / precache、平台包源解析和真实原生构建分别验证，成功仅覆盖所选版本、target、flavor、模式和架构，不保证任意配置全部离线。Pub 源码继续使用原快照；平台缓存由“提取Flutter项目工程依赖”和“导入Flutter项目工程依赖”中的十四个配对动作承接，按宿主、工具版本、组件、工程锁指纹与完整 hash 预检，冲突不覆盖，不执行归档脚本。逐类范围与敏感缓存边界见[能力矩阵](<./【MacOS】Flutter 工具/README.md#dependency-archives>)。

“Flutter项目体检”内包含“查看当前Flutter项目工程的SDK版本”。平台资源具体内容和组合操作重叠范围见 [Flutter FAQ](<./【MacOS】Flutter 工具/README.md#dependency-faq>)。

“🧳 一键提取 Flutter 依赖”和“📥 一键导入 Flutter 依赖”位于提取 / 导入组首项，默认私库，支持 ZIP 及按内容识别改名的原始 Pub / Gradle 缓存。专用 Pub 私库叶子继续支持 Git、path、自建 hosted 包及间接依赖。完整预检后精确输入 `YES` 才导入，冲突不覆盖；不迁移机器凭据、不自动 `pub get`。底稿清单与范围见 [Flutter 私库迁移](<./【MacOS】Flutter 工具/README.md#private-dependency-migration>)。

`MacOS@Extension` 用来收纳 Jobs 本机自用的 <u>[**Swift**](https://www.swift.org/)</u> macOS App + Finder Sync Extension 工程。按根层 `.xcodeproj/project.pbxproj` 核对，共 48 个源码工程，包含 1 个管理面板工程和 47 个扩展工程。扩展中 21 个兼容 / 单项工程保留源码与兼容入口，不计入上面的 26 个现行安装单元。主要能力包括打开 Git 远程地址、复制 Git 远程地址、复制文件或文件夹绝对路径、在桌面或普通文件夹空白处新建空文件、分别用 [**Xcode**](https://developer.apple.com/xcode/)、[**Visual Studio Code**](https://code.visualstudio.com/) 和 [**Android Studio**](https://developer.android.com/studio) 打开项目、用终端打开文件或文件夹所在目录、在合法 iOS 工程直接执行 `pod install`、在合法 [**Flutter**](https://flutter.dev/) 工程体检工具链、按声明与配置生成代码、查看当前 SDK 版本、通过子菜单选择 iOS / Android / OpenHarmony打包、通过 [**FVM**](https://fvm.app/) 安装或切换 SDK、提取与导入已解析的 Pub 第三方依赖、执行 `flutter pub get`、清理项目产物与维护缓存、更新普通文件夹中的 [**CodeGraph**](https://github.com/colbymchenry/codegraph) 代码地图、拉取 Git 到最新、在终端选择 soft / hard 提交回退，在桌面右键新建并启动 iOS / Android / Harmony 模拟器，以及在 Git 工作树内暂存、提交或推送。

### 2.2、<span id="桌面与侧边栏">桌面与侧边栏</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

> 桌面六项由 [JobsDesktopTools](./【MacOS】桌面模拟器与文件显示工具/README.md) 统一生成：新建 iOS → Android → Harmony 连续排列，再接 Android 修复 → Harmony 修复 → 动态显示／隐藏文件；六叶仍逐项安装。普通文件夹背景保留文件显示开关。旧六个独立入口转交同一聚合包。

**项目模拟器菜单**　在[总管理面板](./【MacOS】🧩管理Finder扩展.command)的「模拟器工具」中勾选所需功能并安装或更新。在 Finder 主区域单选项目根文件夹后右键，直接在右键主菜单选择[模拟器操作](./【MacOS】桌面模拟器与文件显示工具/README.md#project-simulators)。Android 和鸿蒙项目各提供本平台的新建、检测与修复。Flutter 项目可使用两端全部操作，还可新建 iOS 模拟器。桌面和项目入口共用对应开关。

**桌面 update：** [JobsEnvironmentUpdater](./【MacOS】更新开发环境（update）/README.md) 提供独立的“🔄 更新开发环境（update）”，仅在系统桌面空白处显示。在总管理面板“文件与通用工具”勾选“更新开发环境（update）”，或打开[单项管理入口](./【MacOS】更新开发环境（update）/【MacOS】管理开发环境更新Finder扩展.command)安装／更新或卸载。点击在新 Terminal 会话执行随 App 打包的完整更新脚本与私有依赖，与终端直接输入 `update` 一样默认低打扰；不再使用 `-t`，绿色自述后按空回车开始，非空输入重新等待。启动时可能需要管理员密码，Homebrew 必要时可再次请求。FVM／全局 Flutter 更新前可选修复 Dart Pub 缓存，直接回车保留缓存并更新，输入任意字符后回车先修复再更新。其余项目自动执行，不弹出手动下载页，未完成项汇总并返回非零，需重试时重新执行 `update`。安装、初始化与卸载不执行升级。菜单无需终端 `update` alias，也不依赖配置源码仓；两份实现各自独立，遵循同一默认交互约定。源码与成品、来源副本、验证及已安装状态见[资产盘点](../.项目相关报告/右键菜单顺序资产盘点.md#environment-update)。

<span id="sidebar-folder-menu">**侧边栏文件夹菜单：**</span> 支持对 Finder 侧边栏收藏的真实本地文件夹右键，可用菜单包括终端、复制路径、打开 README.md、打开项目官网及符合条件的 IDE、Git、Flutter、iOS 工具。通过 [Apple 侧边栏菜单接口](https://developer.apple.com/documentation/findersync/fimenukind/contextualmenuforsidebar)读取实际右键目标，主区域选中其它项目不影响操作对象。功能开关与工程类型过滤继续生效；目标不可用、失效收藏及最近使用、标签、隔空投送等虚拟位置隐藏路径菜单。侧边栏不提供新建文件、文件显示开关、项目模拟器快捷操作或文件专用动作。更新安装后生效，隔离菜单测试与真实 Finder 交互分别验收。

### 2.3、<span id="菜单识别与替身">菜单识别与替身</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**Finder 替身**　对替身打开 Jobs 自定义右键菜单时，按背后的文件或文件夹选择可用功能，点击时复核并将真实路径交给原动作。找不到目标或遇到循环时停止处理该次选择。永久删除确认框列出真实目标的完整路径。此规则覆盖联合 App 和独立构建目录中的 Finder 扩展。

### 2.4、<span id="建仓、过滤器与推送">建仓、过滤器与推送</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**[🌱 新建Git本地仓并同步](./【MacOS】新建Git本地仓并同步/README.md)**　在总面板「Git 工具」勾选并安装。右键单个本层没有 `.git` 的普通文件夹，在主菜单点击此项。终端显示首次提交清单，提交说明和分支默认 `first commit`、`main`。远端地址验证通过后，回车推送，成功后另按回车打开仓库网页，输入任意字符再回车只保存 `origin`。GitHub HTTPS 地址带或不带 `.git` 均可，推送时显示文件核对数、对象进度、累计数据量和速率。

**[🐙 仅创建GitHub远程仓库](./【MacOS】仅创建GitHub远程仓库/README.md)**　使用当前 `gh` 账号创建公开空仓库。仓库名默认取右键目标的实际文件夹名，例如选中 `JobsIM`，直接回车就用 `JobsIM`，也可输入其他名称再回车。目录名不合法时须手填，名称无效或重名会重问。创建后另按回车打开网页。此项不改本地文件。

**[🚀 创建GitHub仓库并同步](./【MacOS】创建GitHub仓库并同步/README.md)**　同样只对本层没有 `.git` 的文件夹提供。在仓库名提示处直接回车使用目标文件夹的实际名称，也可手动改名。确认新仓库为公开仓库后，自动使用返回的地址，再完成本地初始化、首次提交、选择分支及确认推送。推送后任何人都能查看提交内容。

**[🧰 配置 Git 过滤器](<./【MacOS】配置 Git 过滤器/README.md>)**　单选普通文件夹或工作树根目录，在终端核对路径后回车。未建仓时只预置 `.gitattributes` 和 `.jobs-markdown-toc/`，即使位于父仓内也不改父仓配置。手动执行 `git init` 后，在首次 `git add` 前再点一次，即可启用并校验本仓驱动。已有配置时直接回车取消，输入大写 `YES` 才更新配置和已识别的旧版工具。未知版本保留原文件并停止。没有匹配文档和旧清单时不写入。单独配置不暂存、提交或推送。

**首次提交前**　「新建Git本地仓并同步」和「创建GitHub仓库并同步」会在初始化后、首次暂存前按需启用 Markdown 过滤器。命中 `[toc]` 或前言行数标记时，使用 Node.js 20 或以上版本生成折叠目录或核对有效行数。首次暂存普通文件、根 `.gitignore` 和 `.github/` 中未被忽略的文件。命中过滤器规则时，另加根 `.gitattributes` 与 `.jobs-markdown-toc/` 中的转换工具、清单及说明。工作区和提交使用同一份属性与清单，只登记实际纳入的文档。其余顶层隐藏项和忽略项继续排除。暂存后校验失败会停止提交与推送，已建好的远端保留。

**推送失败时**，直接回车重试一次。再次失败仍可回车，不限次数。输入任意字符再回车、按 `Ctrl+C` 或结束输入即可停止。每次推送前复核仓库、原提交、分支和目标地址，发生变化立即停止。重试不会重复建仓、暂存、提交或强推。

**还没配置远端**　执行 `git init` 后，选择「打开 Git 远程地址」或「复制 Git 远程地址」。可以粘贴不含密码或令牌的 `HTTPS` 或 `SSH` 地址。没有现成地址时，在地址提示处直接回车，再按回车同意创建 GitHub **公开空仓库**。在确认处输入其他内容可取消。核对 `gh` 账号后，仓库名回车使用工作树根目录名，也可以手填。新建时会核对公开状态和仓库地址。复核本仓仍无远端后，写入 `origin`，再继续打开网页或复制原始地址。中途可按 `Ctrl+C` 停止。两项操作均不提交、不推送。

**暂存范围**　带 `add` 的三个入口从所选文件夹定位最近的工作树根，在根目录执行 `git add -A -- .`。即使右键的是子目录，也会暂存整个工作树的新增、修改和删除，包含未被忽略的隐藏文件。不会强制添加被忽略的未跟踪文件。已有的部分暂存也会更新。只想提交已挑好的内容时，用「commit+push」。

**提交说明**　三项包含 `commit` 的操作都会询问说明。输入文字后按回车提交，直接回车使用空说明。暂存区没有改动时也可创建无文件变化的提交。要取消请按 `Ctrl+C`。

**推送目标**　「add+commit+push」和「commit+push」使用当前分支的上游，未设置上游时使用 `origin` 的同名分支。提交后再按回车推送并设置上游，输入其他内容则只保留本地提交。推送失败后，直接回车只重试推送，不会再次暂存或提交。

**[🌿 Git操作 → ⏫ 仅push](./【MacOS】仅push/README.md)**　用于最后一步没有推完的仓库。只显示在有效工作树根，兼容 `.git` 指针文件。实时查询 `origin`，查询失败可按回车重新查询。使用 fzf 单选分支。查询成功但没有分支才询问新名称，直接回车使用 `main`。只推送同名本地分支。推送成功后显示仓库网页并询问「是否打开远端？」。直接回车用默认浏览器打开，输入任意字符再回车跳过。跳过或打开失败不影响已完成的推送。

**[🌿 Git操作 → 🪆 加入父仓库](./【MacOS】加入父仓库/README.md)**　右键工作树根，把当前仓库作为子模块加入最近的外层仓库。已有父仓时核对路径后直接回车，没有父仓时只询问是否初始化直属上级，回车默认否。父仓只暂存 `.gitmodules` 和指向子仓当前提交的记录。已登记时保留原指针，不自动提交或推送。

### 2.5、<span id="文件与文件夹菜单">文件与文件夹菜单</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**打开文件夹里的 README.md**　在总管理面板的「文件与通用工具」勾选[打开 README.md](<./【MacOS】打开 README.md/README.md>)并安装。右键单个文件夹、Finder 侧边栏的文件夹或普通文件夹内的空白处，点「📖 打开 README.md」，系统会用默认应用打开该目录下的文档。只查这一层。文档缺失时菜单隐藏。

**[🏠 打开项目官网](./【MacOS】打开项目官网/README.md)**　在「文件与通用工具」中单独勾选安装。目标文件夹直属的 `.官网` 或 `官网` 目录存在时显示。点击后按回车用默认浏览器打开本地首页，也可以选择「远程官网」。没有有效的 `index.html` 或按 Esc 取消时不打开。



“📃 新建文件…”由独立的 [JobsFileCreator](./【MacOS】新建文件/README.md) 提供，仅在桌面和普通文件夹空白处显示。在总管理面板“文件与通用工具”中勾选“新建文件”，或打开[独立管理入口](./【MacOS】新建文件/【MacOS】管理新建文件Finder扩展.command)安装 / 卸载。点击菜单后在原生输入框输入文件名，默认 `未命名.txt`，可自定扩展名；确认后创建零字节文件并在 Finder 中选中，取消不创建。无效文件名明确提示，同名文件、目录及符号链接均拒绝覆盖。Windows 使用系统自带“新建”，不增加对应扩展。真实 Finder 菜单和创建交互须在安装后验收，构建与隔离测试不替代实机验收。

“创建脚本快捷入口”由独立 [JobsCommandShortcutCreator](./【MacOS】创建脚本快捷入口/README.md) 提供。对含同名普通脚本的 `.command` 文件夹右键，在原生窗口确认入口名称后，将可执行的 `.command` 转发脚本放在该文件夹同级。入口通过相对路径调用包内原脚本，传递全部参数和退出码；原脚本与 README 保留，创建时不运行源脚本。默认名称避开已占用的同名文件夹，已有文件、目录及链接均不覆盖。总面板“文件与通用工具”可独立安装 / 卸载。命名窗口沿用当前用户的面板语言与主题偏好。

“🙈 隐藏所选项目”和“👁️ 显示所选项目”由独立 [JobsFileVisibility](<./【MacOS】隐藏 ／ 显示所选项目/README.md>) 提供，功能 ID 为 `file-visibility`。可见项目只显示隐藏动作，已设置隐藏标记的项目只显示恢复动作。多选时按实际右键点中的已选目标决定动作，并将选区统一设为该状态。仅修改所选对象的隐藏标记，不递归、不改名、不修改 Finder 的全局隐藏文件显示偏好。链接与特殊对象不处理，执行前复核；点号开头的名称仍受系统命名规则隐藏，取消标记不会自动改名。隐藏后可先用既有背景菜单显示隐藏文件，再选中项目恢复。总面板“文件与通用工具”及包内管理入口均可独立安装／卸载。

“🗑️ 永久删除（不经过回收站）”由独立 [JobsPermanentDeleter](./【MacOS】永久删除所选项目/README.md) 提供，功能 ID 为 `permanent-delete`。文件／文件夹可多选。确认框列出完整路径并读取管理面板语言与主题偏好，隐藏两个下拉框和左上角三个系统按钮。左侧红底白字“确认”，右侧蓝底白字“取消”，默认取消，回车或 Esc 可取消。确认后直接删除，文件夹递归删除、符号链接只删自身，不能从回收站恢复。总面板“文件与通用工具”和包内管理入口均可独立安装／卸载。源码、构建和真实菜单验证见[资产盘点](../../.项目相关报告/永久删除资产盘点.md)。

“📨 发送到”由独立 [JobsSendTo](./【MacOS】发送到外部磁盘或网络卷/README.md) 提供，功能 ID 为 `send-to`。选中文件或文件夹（支持多选）后，子菜单列出当前已挂载的外部磁盘、U 盘、移动硬盘及网络卷，包括已挂载的 Time Capsule 共享；点击目标卷后复制源项目，保留原件。同名默认自动增加序号，保留两份，不直接覆盖已有内容；未挂载的设备不会被自动连接。具体资格、失败与取消边界见包内说明。本功能仅覆盖 MacOS，可在总管理面板“文件与通用工具”或包内管理入口独立安装／卸载。

子菜单首项「发送到系统桌面快捷方式」在当前用户的系统桌面为所选文件或文件夹创建 Finder 替身，同名自动编号，原件保留。通过总管理面板的「发送到外部磁盘或网络卷」或功能包管理入口更新 `send-to` 即可使用。[桌面快捷方式资产盘点](../.项目相关报告/发送到系统桌面快捷方式资产盘点.md)

IDE 菜单共同排除空目录与仅含 `.DS_Store`、`Thumbs.db`、`desktop.ini` 的目录，其余隐藏项（含 `.git`）算内容；普通文件、链接、多选不显示三个 IDE 入口。具体工程标记与工作区引用规则见 [IDE 说明](<./【MacOS】IDE 项目工具 ／ Git操作/README.md>)。

新增的“📄 用终端查看文件内容”仅在选中一个普通文件时显示，通过 [JobsTerminalOpener](./【MacOS】用终端打开/README.md) 在 Terminal 只读查看。默认超过 1 MiB（1,048,576 字节）先显示大小和阈值，输入精确 `YES` 后才读取全文；回车或输入结束取消，`Ctrl+C` 中止。阈值可通过 `JOBS_FILE_VIEWER_MAX_BYTES` 设置；二进制或未识别文本另需确认。安装时在通用工具组单独勾选，旧配置不会自动增加此动作。


“🧩 合并分卷”和“✂️ 拆分文件”由 [JobsTerminalOpener](./【MacOS】用终端打开/README.md#file-volumes) 提供，可分别安装 / 卸载。合并仅在同目录完整选中同一组 `文件名@序号of总数` 的两个或更多非空分卷时显示；拆分仅单个普通文件显示。Terminal 内回车确认，拆分可选 50 / 100 / 1900 MiB 或自定义整数 MiB。结果经过大小、SHA-256 和源文件状态校验后无覆盖发布；始终保留原件，失败候选保留。输出为 `原文件.chunks/原文件@序号of总数`，合并结果位于所选分卷同目录。

### 2.6、<span id="功能分组与安装单元">功能分组与安装单元</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

> **总面板有 226 个 Finder 管理选项，按用途分为 18 组。组名左侧的复选框只控制本组，底部的「全选」复选框控制当前范围内的全部功能。** 依据选择器和根管理映射去重，共 26 个现行安装单元（按 2026-12-28 源码清单统计）。Flutter 的六十三项子功能、iOS 的十五项辅助工具、前端五组和七种语言的五十二项功能可逐项安装，同包只构建一次。

| 功能分组 | 选项数 | 可逐项勾选的功能 |
| --- | --- | --- |
| IDE | 3 | 用 Android Studio / VSCode / Xcode 打开项目 |
| Git | 15 | 新建Git本地仓并同步、仅创建GitHub远程仓库、创建GitHub仓库并同步、配置 Git 过滤器、拉取到最新、仅add、add+commit、add+commit+push、commit+push、仅push、加入父仓库、提交回退、打开远程地址、复制远程地址、动态代理 |
| 通用 | 21 | 更新开发环境（update）、磁盘空间总览（附：磁盘清理）、复制绝对路径、创建脚本快捷入口、新建文件、查看文件指纹 Hash、导出 Mermaid 图、打开 README.md、打开项目官网、隐藏 / 显示所选项目、永久删除所选项目、发送到外部磁盘或网络卷、授予执行权限、移除执行权限、显示 / 隐藏文件、用终端打开、用终端查看文件内容、合并分卷、拆分文件、清理 Android / OpenHarmony 构建产物、更新代码地图 |
| Flutter | 63 | Flutter开发相关辅助工具；一键配置、一键提取 / 导入、Gradle 分发 / 构建插件、Pub、私库迁移、Android 原生、Pods、SPM、OpenHarmony、原生库构建、平台资源、Web 依赖，以及运行、SDK、打包、体检、生成、修复和清理 |
| 编程语言（7 组） | 52 | [Rust 11、Java 6、Go 8、C++ 7、C 7、Ruby 6、Python 7](./【MacOS】编程语言开发辅助工具/README.md#projects)，各含工具链体检 |
| 前端开发（5 组） | 51 | RN、Android、鸿蒙、Web、uni-app 各有 10 个安装选项。RN 一键配置和终端环境配置共用一个选项，鸿蒙另有 1 项 DevEco Studio 打开入口 |
| iOS 开发辅助工具 | 16 | `Pod Install`、`Pod Update` 相邻，可逐项管理 PIF 解锁、清理构建产物、新建模拟器、终端运行、打包及 IPA 免编译重签 |
| 模拟器 | 5 | 新建 iOS / Android / Harmony 模拟器、Android / Harmony 模拟器检测与修复 |

### 2.7、<span id="原生项目工具">原生项目工具</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[JobsIOSTools](<./【MacOS】iOS 开发辅助工具/README.md>) 在「iOS 开发辅助工具」子菜单提供以下十五项功能，全部业务资源随 App 打包；安装菜单本身不执行清理、依赖安装或工程改写。`Pod Install` 和 iOS 构建产物清理也在此子菜单内。

| iOS 辅助菜单 | 对应脚本 / 作用 |
| --- | --- |
| `Pod Install` | 在现有交互 Shell 直接执行 `cd -- <安全引用的目标路径> && pod install`，保留 Podfile 原生交互 |
| `Pod Update` | `【MacOS】⬆️Pod_Update.command`；在目标工程执行依赖更新，与 `Pod Install` 相邻 |
| 清理 iOS/Xcode 构建产物 | 当前工程白名单产物预览后输入 `CLEAN` 删除；保留依赖、锁文件及其它工程产物 |
| 🔓 PIF解锁 | 在 Terminal 核对范围后直接按回车。复核通过后，结束所选 Xcode 的 GUI 构建服务。回到 Xcode 重试原操作。 |
| 新建 iOS 模拟器 | 在 Terminal 选系统版本和兼容机型，确认后新建模拟器 |
| 从终端运行 iOS 项目 | 选择 Scheme、真机或模拟器，在所选设备上构建、安装并启动 |
| 打包 iOS 项目 | 用 `fzf` 选择具体设备，导出真机 `.ipa` 或模拟器 `.app.zip`；可输入、拖入目录或回车使用系统桌面 |
| 禁用 CocoaPods 构建沙盒 | `【MacOS】⚙️双击禁用沙盒保证Cocoapods构建流程.command`；修改目标工程的构建沙盒配置 |
| 安装 CocoaPods | `【MacOS】⚙️双击安装Cocoapods.command`；按原脚本检查并安装工具链 |
| CocoaPods 源从 CDN 切换到 GitHub | `【MacOS】⚙️双击更换Cocoapods源[-]CDN[+]Github.command`；执行原源切换流程 |
| 提取项目全部 Pod 相关文件 | `【MacOS】⏳提取项目中所有的pod相关文件.command`；按脚本导出项目 Pod 文件 |
| 查询 Xcode 工程依赖关系 | `【MacOS】🔍查询Xcode工程依赖关系.command`；查看目标工程的依赖信息 |
| 更新 CocoaPods 本地仓库 | `【MacOS】⬆️双击更新Cocoapods本地仓库.command`；更新本机 Specs 仓库 |
| 自检当前本地 Pod 编译 | `【MacOS】自检具体的某个本地pod是否能编译通过.command`；仅在目标文件夹直接包含普通 `*.podspec` 文件时展示 |
| 安装 / 升级 JobsCodeSnippets | `【MacOS】⚙️双击安装JobsCodeSnippets.command`；对齐当前用户 Xcode `UserData/CodeSnippets`，首次安装或保护本地改动后升级，不操作所选 iOS 工程的 Git |

iOS 识别与专项门禁见[独立包说明](<./【MacOS】iOS 开发辅助工具/README.md>)。`Pod Install` 要求同层普通 `Podfile` 和 `*.xcodeproj`；构建清理、PIF 解锁、新建模拟器、终端运行与打包要求识别为原生 iOS 工程。本地 Pod 入口只认同层普通 `*.podspec`，子目录中的定义和 `.podspec.json` 不满足。其余八项按一般 iOS 工程条件展示。Finder 显示范围和实际工程请查[原生 iOS 资产盘点](../.项目相关报告/iOS开发辅助工具资产盘点.md)。

JobsCodeSnippets 点击后在 Terminal 中确认，固定处理当前用户 Xcode 的代码片段目录。已有安装时在完整副本保护暂存、未暂存及未跟踪内容，再取得并合并远端，全程不创建 commit 或推送；若有分叉，合并结果保留暂存供本人审阅提交。仍有冲突或更新失败时原安装目录保持更新前原状，终端给出手动合并指引并保留备份。菜单安装 / 卸载不安装、升级或移除代码片段；详见[功能边界](<./【MacOS】iOS 开发辅助工具/README.md#code-snippets>)。

### 2.8、<span id="右键操作与执行条件">右键操作与执行条件</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 右键入口 | 检查与执行结果 |
| --- | --- |
| [🔄 更新开发环境（update）](./【MacOS】更新开发环境（update）/README.md) | 仅系统桌面空白处；新 Terminal 无参数运行随包脚本与依赖，与终端 `update` 同样先显示绿色自述，空回车后开始维护并汇总，不等待逐项／重试确认，安装与卸载不维护或移除已有工具。 |
| [创建脚本快捷入口](./【MacOS】创建脚本快捷入口/README.md) | 对 `.command` 文件夹生成同级相对路径 `.command` 入口；须有同名普通脚本，命名确认后排他创建并定位，不运行源脚本，不覆盖已有对象。 |
| [📃 新建文件…](./【MacOS】新建文件/README.md) | 仅桌面和普通文件夹背景，原生输入框默认 `未命名.txt`，可自定扩展名；确认后创建零字节文件并由 Finder 定位，取消不写入，同名对象拒绝覆盖。 |
| [🧩 合并分卷 / ✂️ 拆分文件](./【MacOS】用终端打开/README.md#file-volumes) | 完整选中同组分卷才合并；单个普通文件才拆分，原件始终保留，已有结果拒绝覆盖。 |
| [🧜 导出 Mermaid 图](<./【MacOS】导出 Mermaid 图/README.md>) | 系统桌面空白处可输入或拖入 Markdown 文件、目录。在一个或多个 `.md` 文档上右键可直接导出。输出文件夹可拖入，默认系统桌面。支持 SVG、PNG、PDF。 |
| [📖 打开 README.md](<./【MacOS】打开 README.md/README.md>) | 直接打开文件夹下的普通 `README.md` 文件，跳过同名目录、符号链接和替身。支持单独安装和卸载。 |
| [🏠 打开项目官网](./【MacOS】打开项目官网/README.md) | 优先打开 `.官网/index.html`，其次是 `官网/index.html`。只有选择远程时才检查 GitHub Pages。 |
| [🔎 查看文件指纹 Hash（SHA-256）](<./【MacOS】查看文件指纹 Hash（SHA-256）/README.md>) | 任意单个普通文件；新 Terminal 显示路径与 SHA-256，成功后复制纯 64 位摘要。只读源文件，失败保留剪贴板；目录、符号链接、多选和空白隐藏。独立安装 / 卸载。 |
| [🙈 隐藏／👁️ 显示所选项目](<./【MacOS】隐藏 ／ 显示所选项目/README.md>) | 一个或多个普通文件／文件夹；明确设置或取消隐藏标记，保留其它标记，不递归、不改名、不改 Finder 全局显示偏好。独立安装／卸载。 |
| [🗑️ 永久删除所选项目](./【MacOS】永久删除所选项目/README.md) | 文件／文件夹多选，左红白确认／右蓝白取消，默认取消，确认后直接递归删除。Finder 替身按确认框列出的真实目标处理，POSIX 符号链接只删除链接自身。独立安装／卸载。 |
| [📨 发送到](./【MacOS】发送到外部磁盘或网络卷/README.md) | 支持文件／文件夹多选，在系统桌面创建 Finder 替身，或复制至当前已挂载的外部磁盘或网络卷。保留源件，同名自动编号。仅 MacOS，独立安装／卸载。 |
| [📄 用终端查看文件内容](./【MacOS】用终端打开/README.md) | 仅单个普通文件；Terminal 只读显示，默认超过 1 MiB 先输入 `YES` 确认，回车取消；二进制 / 未知编码另行确认，`Ctrl+C` 中止。 |
| [显示 / 隐藏文件](<./【MacOS】显示 ／ 隐藏文件/README.md>) | 系统桌面或任意文件夹空白处按状态显示“👁️ 显示文件”或“🙈 隐藏文件”，点击应用标题对应的目标并刷新 Finder，不弹终端。文件、文件夹及多选的选中项菜单均不显示。刷新时 Finder 窗口可能短暂消失，避免在 Finder 复制、移动文件时切换。 |
| [新建 iOS 模拟器](<./【MacOS】新建 iOS 模拟器/README.md>) | 在桌面空白处或 Flutter 项目根文件夹上右键，打开 Terminal 读取本机可用 iOS Runtime，选择兼容 iPhone / iPad 并创建、启动；不关闭已有设备，不自动下载运行时。 |
| [新建 Android 模拟器](<./【MacOS】新建 Android 模拟器/README.md>) | 在桌面空白处、Android 或 Flutter 项目根文件夹上右键打开 Terminal，首屏回车后检查并自动补齐 SDK / Java / 工具，选择匹配主机架构的系统映像及机型，新建并启动 AVD，保留已有设备。 |
| [Android 模拟器检测与修复](<./【MacOS】Android 模拟器检测与修复/README.md>) | 在桌面空白处、Android 或 Flutter 项目根文件夹上右键，终端检查已启动的 Android 模拟器安装位置与 `/data` 空间，按需修复、清理编译缓存或卸载指定包；容量配置先停机备份，不执行 Wipe Data；卸载会删除对应应用数据。Windows [对应包](<../WindowsOS@Extension/【WindowsOS】Android 模拟器检测与修复/README.md>)独立安装。 |
| [新建 Harmony 模拟器](<./【MacOS】新建 Harmony 模拟器/README.md>) | 在桌面空白处、鸿蒙或 Flutter 项目根文件夹上右键，在 Terminal 选择已下载 Release 镜像，官方 Emulator 创建并核验唯一实例，按需启动。Mac ARM，缺工具从 SDL 免登录镜像补齐；缺系统镜像走官方 CLI 下载，展示许可后本人回车同意。 |
| [Harmony 模拟器检测与修复](<./【MacOS】Harmony 模拟器检测与修复/README.md>) | 在桌面空白处、鸿蒙或 Flutter 项目根文件夹上右键，检查官方 Emulator、镜像和实例状态，按精确实例启动或确认后冷启动，完整备份后可修复失效 SDK 路径，不重置用户数据。Windows [对应包](<../WindowsOS@Extension/【WindowsOS】Harmony 模拟器检测与修复/README.md>)独立安装。 |
| [➕ 添加执行权限（chmod +x）](<./【MacOS】授予执行权限（chmod +x）/README.md>) | 单个无执行位的普通文件显示，Terminal 展示目标并等待确认后执行 `chmod +x`，按进程 `umask` 添加执行位；不递归、不运行文件，不改隔离属性。目录、目录包、符号链接、多选和空白处隐藏。 |
| [➖ 移除执行权限（chmod -x）](<./【MacOS】移除执行权限（chmod -x）/README.md>) | 单个有执行位的普通文件显示；Terminal 确认后执行 `chmod -x`，其移除范围受 `umask` 影响；保留读写位、内容与隔离属性，不执行文件。与授予执行权限分别安装；Windows 对应当前用户执行 ACL。 |
| [磁盘空间总览（附：磁盘清理）](./【MacOS】磁盘空间总览（附：磁盘清理）/README.md) | 在文件、文件夹、多选、桌面／目录背景及侧边栏右键菜单显示本地磁盘总余量、总容量和两位小数百分比。点击打开独立 Terminal，按 macOS 终端 `clean` 的流程选择开发产物、模拟器和常规清理，逐阶段核对范围并确认。 |
| [IPA 免编译重签](<./【MacOS】IPA 免编译重签/README.md>) | 仅单个 `.ipa` 普通文件显示，后缀大小写均可；目录、包、符号链接、多选和空白隐藏。Terminal 承接完整重签流程，确认后处理，验证成功原路径替换 IPA，再回车可选安装到设备。 |
| [🌱 新建Git本地仓并同步](./【MacOS】新建Git本地仓并同步/README.md) | 初始化后按需配置过滤器，再暂存、首次提交并校验远端。按左键可重填地址，确认同步后才推送。 |
| [🐙 仅创建GitHub远程仓库](./【MacOS】仅创建GitHub远程仓库/README.md) | 回车采用实际文件夹名，也可手填。创建公开空仓库后显示地址，再按回车打开网页。 |
| [🚀 创建GitHub仓库并同步](./【MacOS】创建GitHub仓库并同步/README.md) | 回车采用实际文件夹名，也可手填。新建公开远端后按需配置过滤器、首次提交并确认推送。 |
| [🧰 配置 Git 过滤器](<./【MacOS】配置 Git 过滤器/README.md>) | 普通文件夹预置工具和精确属性，工作树根目录直接安装并校验本仓驱动。 |
| [⏫ 仅push](./【MacOS】仅push/README.md) | 从「Git操作」推送已提交的同名本地分支，工作区和暂存区保持原状。 |
| [🪆 加入父仓库](./【MacOS】加入父仓库/README.md) | 单选工作树根，登记为最近父仓的子模块。无父仓时回车放弃创建。 |
| [Git操作](<./【MacOS】IDE 项目工具 ／ Git操作/README.md>) | 仅有效 Git 普通文件夹及其内部空白处显示，含拉取到最新、仅add、add+commit、add+commit+push、commit+push、仅push 和加入父仓库（均限选中的工作树根）、提交回退、打开 / 复制远程地址、动态代理。仓库根、子目录、子模块和 worktree 均检测；普通非 Git 目录、文件、多选和桌面空白隐藏。 |
| [配置 Git 动态代理](<./【MacOS】配置 Git 动态代理/README.md>) | 从“Git操作”进入 Terminal，安装、只读检查或恢复用户级 Git 入口。系统代理可用时优先，失败再直连。单目标 HTTP(S) 推送暂无可用线路时等待恢复。Windows [对应独立包](<../WindowsOS@Extension/【WindowsOS】配置 Git 动态代理/README.md>)继续提供其桌面入口。 |
| [拉取 Git 到最新](<./【MacOS】拉取 Git 到最新/README.md>) | 非 Git 目录静默退出；未提交内容列出后回车确认。先快照再合并，冲突可回滚、`YES` 放弃未提交内容后重试、输入 commit 信息提交后重试；空信息直接回车即可。保留本地提交、不推送、不递归子模块。Windows [对应独立包](<../WindowsOS@Extension/【WindowsOS】拉取 Git 到最新/README.md>)采用相同流程。 |
| [Flutter 项目体检](<./【MacOS】Flutter 项目体检/README.md>) | 仅精确 Flutter 根目录；Terminal 运行项目 SDK 的 doctor，命令失败或报告警告 / 错误均保留非零退出码。 |
| [Flutter 自动化生产代码](<./【MacOS】Flutter 自动化生产代码/README.md>) | 仅精确 Flutter 根目录；Terminal 先 pub get，再按依赖与配置执行生成任务。默认不 clean、不主动传冲突删除参数；生成器仍会改写管理产物，先保存修改。 |
| [Flutter打包](./【MacOS】Flutter打包/README.md) | 仅精确 Flutter 根目录；Finder 子菜单选择 iOS / Android / OpenHarmony；Terminal 仅选择 Android APK / AAB；鸿蒙“📦 打包鸿蒙（HAP + APP）”一次生成两种 release 包，仅已适配的鸿蒙 Flutter 根目录显示，完成两次构建和非空产物核对才报告成功。使用工程对应 SDK 与已有签名，鸿蒙要求已适配的 `ohos/` 平台；扩展自包含。 |
| [查看当前 Flutter SDK 版本](./【MacOS】查看当前Flutter项目工程的SDK版本/README.md) | 只读显示实际 SDK 来源、Flutter / Dart 版本与项目约束。 |
| [从终端运行 Flutter 项目](<./【MacOS】从终端运行 Flutter 项目/README.md>) | 只在精确 Flutter 项目根显示；可选择已有设备，或新建 iOS、Android、鸿蒙模拟器。选完机型和系统可输入名称，直接回车用默认名创建并启动。launchd 独立托管 Flutter，实时日志、热重载、停止，关闭终端继续运行。 |
| [分层拉取 Flutter 依赖](<./【MacOS】Flutter 工具/README.md#dependency-layers>) | 联网拉取组含 Pub、Android Maven、CocoaPods、Swift Package、OpenHarmony、Web；“Flutter 资源与构建依赖”组依次提供 Gradle 分发 / 插件、Flutter 平台资源与原生库组合操作。所有叶子均可独立安装 / 卸载。一键配置只准备工具链、资源与依赖，不选择设备或启动项。独立的原生库组合操作会实际编译，应用安装与启动另走运行入口。 |
| [升级 Flutter 项目依赖](<./【MacOS】Flutter 工具/README.md#dependency-upgrade>) | 精确 Flutter 工程根目录。Terminal 支持全部或按组升级，按清单显示计划、工具日志与执行汇总。 |
| [平台依赖快照提取 / 导入](<./【MacOS】Flutter 工具/README.md#dependency-archives>) | 各类导出 / 导入独立选择；Gradle 分发与 modules-2、OHPM 与 Hvigor 分组件，Pods / SPM 仅 macOS；native 是目标构建缓存，precache 仅 artifacts，Web node_modules 要求兼容宿主 / Node。完整预检后 YES 导入，同名冲突拒绝，不自动执行归档脚本或保证任意离线构建。 |
| [提取 Flutter 第三方依赖](<./【MacOS】提取 Flutter Pub 依赖/README.md>) | 精确 Flutter 项目，终端输入或拖入目标，直接回车默认系统桌面；复制全部已解析 Pub 第三方源码（含间接 / dev），保留许可证并输出版本清单。只读源目录，缺缓存或解析过期停止提示 pub get。Windows [独立包](<../WindowsOS@Extension/【WindowsOS】提取 Flutter 第三方依赖/README.md>)采用同一引擎。 |
| [导入 Flutter 第三方依赖](<./【MacOS】Flutter 工具/README.md#dependency-import>) | 在目标 Flutter 项目打开终端，拖入或输入完整依赖快照；识别完成状态、包名、版本和目标声明，通过后输入 `YES` 才复制到本项目并生成本地覆盖，保留原配置备份，冲突停止。 |
| 用 Xcode 打开项目 | 仅非空且有明确 iPhone 平台配置的当前层工程目录或有效 iOS workspace/project 工程包；Flutter 根目录优先排除，纯 macOS 工程、单独 Package.swift / Podfile 不算 iOS。直接打开，不检查安装或跳下载页。 |
| 用 VSCode 打开项目 | 仅非空、非 iOS 普通目录；macOS 工程和纯 Swift Package 可以显示。先复核资格，再检查 VSCode，未安装时停止并打开 [官方下载页](https://code.visualstudio.com/download)。 |
| 用 Android Studio 打开项目 | 仅非空 Android 原生、Flutter 官方或 Flutter 鸿蒙项目根目录；不能只凭目录名或普通 Gradle 文件猜测。先复核资格，再检查 Android Studio，缺失时打开官方下载页。 |
| 🛠️ 用 DevEco-Studio 打开 | 鸿蒙组的独立开关。仅单选含 `oh-package.json5` 和 `build-profile.json5` 的原生鸿蒙工程根目录时显示。点击复核后打开已安装的 IDE。找不到 IDE 时提示安装。[代码和验证](../.项目相关报告/大前端右键工具资产盘点.md#harmony-open-deveco) |
| `Pod Install` | 目标同层同时存在普通文件 `Podfile` 和至少一个 `*.xcodeproj` 目录包即显示入口，无需已有 workspace。点击后打开 Terminal，在现有交互 Shell 中直接执行单行 `cd -- <安全引用的目标路径> && pod install`；安装交互和错误由 `pod` / `Podfile` 原生处理。 |
| 更新代码地图（.codegraph） | 更新所选文件夹的代码地图；每次检查完整工具链并显示健康 / 异常。缺失工具时在 Terminal 等待回车确认，通过 [**Homebrew**](https://brew.sh/) 补齐 [**Node.js**](https://nodejs.org/) / [**npm**](https://docs.npmjs.com/)，再安装官方 CodeGraph 包。已有健康工具直接复用。 |
| 安装/切换 Flutter SDK（FVM） | 仅对根 `pubspec.yaml` 声明 Flutter SDK 依赖的文件夹显示；右键后直接进入 Terminal，后台宿主不显示管理窗口。在终端体检 Homebrew、FVM、[**fzf**](https://formulae.brew.sh/formula/fzf) 及实际依赖链，查询官方历史和最新发行版，用 fzf 单选精确版本，最终回车执行安装或切换、非空输入取消。详见[独立工程说明](<./【MacOS】安装／切换Flutter SDK/README.md>)。 |

工程产物清理先识别再显示：iOS 入口位于 `iOS 开发辅助工具 → 清理 iOS/Xcode 构建产物`；[JobsTerminalOpener](./【MacOS】用终端打开/README.md#build-artifacts) 的 `清理 Android / OpenHarmony 构建产物` 仅在 Flutter、Android、OpenHarmony 工程文件夹及其内部空白菜单显示。Flutter 根目录中的该入口只清 Android / OpenHarmony 平台产物，保留 iOS 产物及 `.dart_tool/`。[Flutter清理维护](<./【MacOS】Flutter 工具/README.md#maintenance>) 内可直接选择清空或修复 Pub 全局缓存、单独执行 `flutter clean`、清理后拉取依赖，或只清理七个平台中的一端。终端用 fzf 复核，按空格执行，回车取消。Windows 的[对应独立包](../WindowsOS@Extension/【WindowsOS】清理构建产物/README.md)仅支持 Flutter / Android，保留 iOS 目录。

### 2.9、<span id="菜单显示范围与回归">菜单显示范围与回归</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

<strong id="desktop-menu-scope">桌面与文件夹菜单范围</strong>

| 右键场景 | 本仓加入的菜单 |
| --- | --- |
| 系统桌面空白处 | 独立“📃 新建文件…”、“🔄 更新开发环境（update）”与“🧜 导出 Mermaid 图”；桌面聚合菜单固定按新建 iOS → Android → Harmony、Android 修复 → Harmony 修复、动态显示／隐藏文件排列，仅过滤未启用叶子 |
| 普通文件夹背景 | 提供“📃 新建文件…”；按状态提供“👁️ 显示文件”或“🙈 隐藏文件”，按项目条件显示开发菜单；有效 Git 工作树显示“Git操作”，不加入模拟器创建或检测修复 |
| 单选文件夹或右键侧边栏文件夹 | 若本层没有 `.git` 文件、目录或链接，显示「🌱 新建Git本地仓并同步」「🐙 仅创建GitHub远程仓库」「🚀 创建GitHub仓库并同步」。排除 Git 元数据目录和空白处，父仓不影响判断。 |
| 单选普通文件夹或工作树根目录，含侧边栏 | 可用「🧰 配置 Git 过滤器」。排除文件、多选、空白处、符号链接、系统根目录和 Git 元数据目录。 |
| 选中单个文件夹、侧边栏文件夹或普通文件夹背景 | 目标目录下有普通文件 `README.md` 时显示「📖 打开 README.md」。文件多选、同名目录、目录包和桌面背景不显示此项。 |
| 单个文件夹、侧边栏文件夹或普通文件夹背景 | 直属子目录有 `.官网` 或 `官网` 时显示「🏠 打开项目官网」。同名文件、深层目录和多选不触发。 |
| 选中一个或多个 Markdown 文档 | 全部为普通 `.md` 文件时显示「🧜 导出 Mermaid 图」，忽略扩展名大小写。混选其它类型时隐藏。 |
| 选中一个本地普通文件（含桌面上的文件） | 显示“查看文件指纹 Hash（SHA-256）”，按执行位显示“添加执行权限”或“移除执行权限”；`.ipa` 文件另提供“IPA 免编译重签” |
| 主区域单选项目根文件夹 | [模拟器操作](./【MacOS】桌面模拟器与文件显示工具/README.md#project-simulators)与对应的开发辅助工具组同级。Android 和鸿蒙项目各显示本平台两项，Flutter 项目显示三端共五项。只显示已启用的功能。 |
| 选中文件夹、目录包、多选或空白处 | 保留原有条件菜单，“查看文件指纹 Hash”“授予执行权限”“移除执行权限”和“IPA 免编译重签”隐藏 |

系统自带的“新建文件夹”“更改墙纸”等菜单继续由 macOS 管理。“新建文件…”为独立 Finder 扩展，系统决定其插入位置，不保证紧邻“新建文件夹”。规则按系统桌面真实路径判断，不会把其它位置名为 `Desktop` 的普通目录当作桌面。

隐藏文件菜单根据当前状态只显示一个下一步动作：“👁️ 显示文件”或“🙈 隐藏文件”；异常状态置灰。菜单范围限定为空白处，切换状态则对当前用户的整个 Finder 生效。它只改变显示偏好，不更改文件名、权限或隐藏属性；安装、宿主初始化及卸载都不会切换该状态，卸载后保留最后一次选择。独立安装与验证见 [JobsHiddenFilesToggler](<./【MacOS】显示 ／ 隐藏文件/README.md>)。

桌面范围隔离回归直接编译菜单源码，验证桌面专用功能的显示范围。

```shell
ruby Tests/DesktopFinderMenuTests.rb/DesktopFinderMenuTests.rb
```

## <span id="jobs-toc-heading-13" data-jobs-toc="v2">三、运行方式 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

**管理 Finder 右键菜单**　双击 [JobsFinderManager.app](./管理面板/JobsFinderManager.app)，搜索并勾选功能，再点「安装 / 更新」。想调整顺序，可查看[组内编辑示例](./管理面板/README.md#use)。

**双端管理面板**　点击截图查看原图。Git 操作可在各自面板逐项勾选，安装与更新不会替你提交或推送。macOS 截图来自 2026-12-24 的 225 项面板。Windows 截图来自 2026-12-22 的 197 项面板，当时尚无「加入父仓库」。

| 操作 | **macOS · Finder** | **Windows · 资源管理器** |
| --- | --- | --- |
| **勾选功能** | [![macOS · Finder · 勾选功能](./管理面板/Screenshots/manager.png)](./管理面板/Screenshots/manager.png) | [![Windows · 资源管理器 · 勾选功能](./管理面板/Screenshots/Windows/manager.png)](./管理面板/Screenshots/Windows/manager.png) |
| **组内排序** | [![macOS · Finder · 组内排序](./管理面板/Screenshots/edit.png)](./管理面板/Screenshots/edit.png) | [![Windows · 资源管理器 · 组内排序](./管理面板/Screenshots/Windows/edit.png)](./管理面板/Screenshots/Windows/edit.png) |

**交互脚本**　支持颜色的终端用绿色显示用途、影响和风险，用红色粗体显示确认提示。输入前恢复原样，按空回车继续。输入文字或空格会重新等待，`Ctrl+C` 或输入结束时停止。首屏不代替后续的范围选择、覆盖或删除确认。禁色和重定向输出使用纯文本。在 Apple 终端中保留当前主题。右键启动时会使用已安装应用中的资源副本，新版本从下一次打开菜单生效。

### <span id="jobs-toc-heading-14" data-jobs-toc="v2">3.1、原生面板管理安装与卸载 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

跨电脑复制时保留完整功能目录：同名 `.app`、`.command`、`Scripts/` 及对应工程源码一起传输。入口按自身位置定位，不依赖开发机路径或终端当前目录。`.command` 会把当前包目录传给 App；直接双击 App 若找不到内部管理器，会提示选择同时含同名 App 和 `Scripts` 的原始文件夹，取消不执行操作。macOS 的 [App 路径隔离](https://developer.apple.com/documentation/fileprovider/nsfileprovidererror/code/providertranslocated)可能让 App 在临时位置运行，即使原目录中存在 `Scripts`，也会影响向外查找。路径检查方法见 [Scripts 排查说明](./Scripts/README.md#logs-and-troubleshooting)。

1、双击原 [`.command` 管理入口](./【MacOS】🧩管理Finder扩展.command)。终端只负责唤起独立 GUI，随后结束启动脚本；本次启动页在任务结束后自动关闭。已有交互 Shell 中手工调用时保留原工作页。也可直接打开同名 [图形 App](./【MacOS】🧩管理Finder扩展.app)。首次或面板源码更新后后台编译，需要等待数秒；编译失败以桌面提示说明启动日志位置。总入口默认展示完整功能清单，单功能入口仅限定自身范围。

2、原生面板顶部选择“安装 / 更新”或“卸载”，再勾选一个或多个菜单功能。总面板组名左侧的复选框只影响本组，底部「全选」作用于当前范围。面板默认空选，空选时无法执行。切换操作保留已勾选的功能，操作按钮按当前页签执行安装／更新或卸载。首次点击执行前取消或关闭窗口均不启动操作。底栏固定，超高列表可滚动。

3、点击操作按钮后，任务在后台执行，面板保留每项状态；底部实时合并显示标准输出和错误输出，支持自动滚动、暂停跟随、选择复制、复制当前显示日志及定位完整日志。上下拖动日志上方的分隔条可调整高度，也可缩放窗口；功能列表和日志分别滚动，操作按钮保留可见。日志右键提供“全选”，支持 `⌘A` 全选及 `⌘C` 复制。失败行的红字“失败，见日志”可点击，在新的 Terminal 会话中通过 `cat` 读取本次完整日志；日志内容只作显示，原管理任务继续运行。面板为普通窗口，不置顶，切换其它应用时任务继续。安装 / 更新或卸载运行中锁定操作和勾选，关闭直接退到 Dock（程序坞）及系统状态栏继续执行；空闲关闭时询问后台或完全退出。状态项可恢复原面板，结束后继续保留结果，供复制日志或重新选择。取消、空选或关闭尚未执行的面板均不修改扩展。

4、安装按十一个现行单元去重，只构建、注册所选功能涉及的 App，清理同 Bundle ID 的旧登记，保留同包其它已启用功能。系统或全局必需工具缺失时停止；某个所选工程缺少源码或配置时列出准确路径，只将该工程所选功能标记失败，继续其它完整工程，不自动下载缺失源码。未选工程的缺失不阻止当前安装。卸载不执行 `xcodebuild`、不要求全部工程配置齐全，按叶功能减去所选配置，仍有兄弟功能时保留共享 App 和扩展登记，最后一项才停用、注销对应扩展。

首次使用图形面板或选择器源码更新时仍需 Swift 编译工具；明确的非交互功能计划可跳过面板。

5、成功后统一刷新 Finder，在面板汇总每项结果，并保留系统临时目录中的管理操作日志；GUI 另存本次完整日志，位置见面板日志提示。源码、项目、SDK、模拟器、业务产物与菜单已经执行过的业务配置保留。先完成 Finder 中的复制、移动操作，再管理菜单。

`Pod Install` 与 `Pod Update` 相邻，iOS 构建产物清理也在 iOS 分组。iOS、Flutter、Terminal、IDE / Git 和桌面聚合功能的安装 / 更新均增量合并，保留本次未选的已装功能；卸载只减去所选叶，不因共享工程一起移除。配置分别位于当前用户应用支持目录：`JobsIOSTools/EnabledFeatures.txt`、`JobsFinderExtensions/flutter-tools-features.conf`、`JobsTerminalOpener/EnabledFinderMenuFeatures.txt`，以及对应聚合包的配置目录。配置不改写签名后的 App 资源，空的右键父菜单自动隐藏。

可在终端预设面板操作或限定范围；预设操作仍可在面板中切换：

```shell
/bin/zsh ./【MacOS】🧩管理Finder扩展.command \
  --action uninstall \
  --scope git-pull,flutter-run
```

| 参数 | 作用与边界 |
| --- | --- |
| `--action install\|uninstall` | 预设安装 / 更新或卸载；省略时为安装 / 更新 |
| `--scope <叶ID,...>` | 仅显示范围内选项；未知或空标识停止 |
| 内部 `Scripts/【MacOS】ManageFinderExtensions.zsh/【MacOS】ManageFinderExtensions.zsh` 的 `--features <叶ID,...> --non-interactive` | 仅供面板提交已确认计划；必须同时明确 `--action`，会实际执行，不能用于只读检查。公开启动入口只唤起 GUI，不接受此绕过面板的开关 |

总入口不接受 `--skip-finder-restart`；该参数只供单功能内部管理器把刷新交给上级统一处理。现存 Flutter / Terminal 功能配置损坏时停止，避免覆盖未能识别的选择。

### <span id="jobs-toc-heading-15" data-jobs-toc="v2">3.2、已安装 App 内调整 Terminal 功能 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

1、打开已经安装的 `JobsTerminalOpener` App。

2、在“可选功能”区域查看九个独立复选框；每个功能单独占一行，并显示对应的适用条件。

3、勾选后点击“保存功能选择”，关闭当前 Finder 右键菜单并重新右键即可生效，不需要重新编译或重新安装。

4、九项记录保留兼容；当前外层菜单使用“用终端打开”“📄 用终端查看文件内容”“🧩 合并分卷”“✂️ 拆分文件”、Android / OpenHarmony产物清理和代码地图。Pod Install 与 iOS 构建清理由 iOS 包配置，commit+push 由项目工具包配置；修改旧 Terminal 对应复选框不会重新加入外层菜单。

### <span id="jobs-toc-heading-16" data-jobs-toc="v2">3.3、单工程手动运行 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

1、进入目标工程目录。

2、用 [**Xcode**](https://developer.apple.com/xcode) 打开对应 `.xcodeproj`。

3、选择同名 Scheme 运行主 App。

4、App 或 Xcode Build Phase 会注册并启用 Finder Sync Extension。

5、回到 Finder，右键符合条件的文件或文件夹，点击对应一级菜单入口。

### 3.4、<span id="面板显示与后台任务">面板显示与后台任务</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**单一 Dock 图标：** 公开管理 App 使用 `LSUIElement=true`，通过 LaunchServices 将实际原生面板作为独立 App 进程打开后结束启动壳，避免 `exec` 沿用原启动身份而留下两个图标。实际面板保留普通应用策略，退到后台后点击面板图标恢复同一窗口、任务和日志。联合 App 的私有管理快照保留独立监督等待，直到实际面板退出才清理；内部同步调用继续保留标准输出与退出码合同。运行中的旧面板保持原会话，正常完全退出后再打开采用新的启动链。

**面板与状态**　主标题为“自定义Finder右键菜单”（繁体：自定義Finder右鍵菜單，英文：Customize Finder Context Menu）。总面板逐项状态靠分组卡片右侧，文字右对齐，状态图标与活动指示器共用固定列。默认按整组卡片高度分配两列，左列含文件与通用工具、iOS、模拟器、RN、Android、鸿蒙、uni-app、Rust、Go、Python，右列含 Git、Flutter、IDE、Web、Java、C++、C、Ruby。按住组标题或右侧两排六点手柄可拖动排序和跨列移动，滚动置顶后的标题也可拖动。手动排列保存在当前用户偏好中。旧默认分栏在下次打开时采用新版布局，并保留相关组的组内排序。拖动和切换主题、语言或操作模式保留功能勾选、执行状态和日志。窄屏仍按现有排列显示为单列。[默认布局与原生验证](../.项目相关报告/大前端右键工具资产盘点.md#leaf-selection)

**功能搜索**　右上角输入功能标题中的任意一段文字即可看到下拉结果，英文字母忽略大小写。下拉列表与搜索框等宽，两侧对齐，垂直间距为 10 点。窄窗会一起收缩。匹配文字在结果和原始标题中均以黄色底标记。点击结果或用方向键及回车可滚动到原条目，按 Esc 可收起列表。重名条目附显示分组。[功能搜索与分组资产盘点](../.项目相关报告/管理面板日志资产盘点.md#panel-feature-search)

**勾选功能**　分组蓝色标题条与下方功能卡片等宽，图标、放大的组名、「已选」计数及右侧手柄同排，滚动置顶后仍可操作。点击蓝色标题区或复选框会全选或清空该组，部分选择时点击会全选。整组选择或清空时，「文件与通用工具」的文件夹开合，「模拟器工具」的显示器白屏点亮或黑屏熄灭，Flutter 蝴蝶与鸿蒙鸟扇翅，RN 标志与 Web 地球旋转。两种状态图标随勾选更新，动效遵循系统「减少动态效果」设置。六点手柄的右边缘与条目状态圆对齐。底部「全选」复选框以同样方式作用于当前范围。每个功能名称前显示与动作对应的彩色图标，切换语言时图标随名称显示。点击功能复选框、标题、图标、普通状态区或行内空白都可切换该项，单次完整点击只切换一次。失败日志入口只读日志。拖动、滚动、移出、失焦或执行中不会误改选择，键盘与原生无障碍操作保留。[总面板控件资产盘点](../.项目相关报告/大前端右键工具资产盘点.md#macos-manager-selection-controls)

**主题与语言：** 面板右上角可选择“跟随系统 / 黑夜 / 白天 / 液态玻璃”和“简体中文 / 繁体中文 / 藏文 / 英文 / 日文 / 法文 / 西班牙文 / 德文 / 俄罗斯文 / 韩文 / 跟随系统”，默认均为“跟随系统”。主题和语言下拉入口紧凑显示，当前文字居中；窄窗无法与标题同排时，工具组移至标题下一行并保持右对齐。选择后即时更新并保存，下次打开自动恢复；总面板、随包面板及联合 App 内置面板共用当前用户设置。切换保留勾选、安装 / 卸载任务、进度与日志；界面功能名称、状态和对话框按所选语言显示，后台工具原始日志保留原文。选择“跟随系统”语言时，面板在收到系统区域变更通知或窗口重新激活时重新读取语言。

“跟随系统”和“液态玻璃”随系统明暗变化，“白天”和“黑夜”固定外观。面板优先使用系统原生玻璃材质，旧系统使用毛玻璃。开启“降低透明度”或“增强对比度”时，面板改用不透明背景。

**任务用时**　右上角以绿色大号数字显示用时，每秒刷新。计时从 `0` 开始，不足一分钟只显示秒，如 `9`。满一分钟显示分秒，如 `1:05`、`31:29`。满一小时显示时分秒，如 `1:00:05`，超过一天仍累计小时，如 `25:01:01`。窄窗自动调整布局。底部显示进度和结果，不重复显示用时。详见[计时与液态玻璃主题的实现及验证](../.项目相关报告/管理面板日志资产盘点.md#panel-elapsed-glass)。

**日志配色与滚动：** 日志有白天浅底深字、黑夜深底浅字两套配色，并区分成功、警告、错误、提示和阶段标题；切换主题时已有日志同步换色，保持文字选区和浏览位置。触摸板、滚轮、滚动条及导航键均可浏览；手动滚动暂停“自动滚动”，重新勾选后恢复追尾。完整磁盘日志及复制内容保持纯文本，见[日志说明](./Scripts/README.md#logs-and-troubleshooting)及[资产盘点](../.项目相关报告/管理面板日志资产盘点.md)。

**重复打开管理面板**　同一用户再次双击管理 App 或命令入口会恢复原窗口。已隐藏或最小化的窗口会重新显示，勾选、日志和任务继续保留。完全退出后下一次启动创建新会话。

**关闭与后台驻留**　以窗口左上角关闭按钮或 `⌘Q` 关闭总面板。空闲时显示居中的确认标题，说明文字较小并使用灰色，简体中文为「退到系统状态栏？还是完全退出安装／卸载面板？」。「退到后台」「完全退出」「取消」三个按钮的可见宽度、高度和圆角一致。「完全退出」为红底白字，默认选择「退到后台」，取消或按 Esc 保留窗口。安装／卸载／构建清理未结束时直接隐藏窗口并保留 Dock 和状态栏入口，任务、日志和计时继续，完成后继续驻留。状态项可恢复原窗口，忙碌时禁用完全退出，空闲可退出并移除状态项。驻留选择只作用于当前会话。内部只返回计划的兼容选择器保持原有关闭约定。[总面板控件资产盘点](../.项目相关报告/大前端右键工具资产盘点.md#macos-manager-selection-controls)

### 3.5、<span id="分组与菜单顺序">分组与菜单顺序</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**点击组名保持展开**　联合 App 内的 [Jobs Finder 菜单](./Scripts/OrderedFinderMenu/README.md) 获得访达的控制权限后，可让 Finder 中的 Jobs 右键分组在左键点击后保持展开。只在含分组的右键菜单中按需启动，未授权时可悬停展开。

**Finder 菜单顺序**　从源码根目录重新打开总管理面板，程序会在源码更新后重新编译面板。要让已安装的联合 App 生效，请从总面板选择「应用程序」路线，勾选所需功能并执行安装 / 更新。随后编辑顺序，重新右键即可查看。独立构建目录继续使用各自的 Finder 扩展，无法统一不同扩展的先后。

联合菜单默认按类型分段，只显示当前可用的项目。依次为新建（文件、快捷入口、三个建仓入口）→ 配置 Git 过滤器 → 新建模拟器 → 打开（README、项目官网、终端、IDE、DevEco）→ 修复模拟器 → 发送到、文件操作和更新 → Git、iOS、Flutter、前端及编程语言工具 → 磁盘、构建清理和永久删除。同类操作默认连续显示。手动调整时，同组的功能可以越过原来的类别边界。联合菜单先按完整清单确定相对位置，再过滤本次不显示的功能，保留原有层级。Flutter 的原有子组按全组成员中最靠前的功能定位，隐藏部分动作时其余操作的相对顺序保持稳定。 [排序实现](./Scripts/OrderedFinderMenu/README.md)及[顺序资产盘点](../.项目相关报告/右键菜单顺序资产盘点.md)。

### 3.6、<span id="勾选与排序">勾选与排序</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

安装面板按叶功能独立选择，并按现行安装单元去重构建。桌面、IDE／Git、Flutter、iOS 分别由聚合包维持菜单顺序；旧工程保留兼容源码，每个功能目录只保留一个管理入口，六个桌面功能入口只启停各自叶子。Terminal 当前三项、iOS 辅助十五项均可逐项选择。文档目录与有效行数的维护方式见[本仓 Markdown 过滤器](#external-markdown-toc)。


**调整组内顺序**　组标题末尾的「✍️ 编辑」与「✅ 完成」按当前语言等宽显示。点「✍️ 编辑」后，行尾的选择状态和圆框换成浅绿色 ↑ 和浅黄色 ↓。点一次移动一格，也可拖动整行到本组内的插入位置。每组只有首行不能上移、末行不能下移。中间各行都可以双向移动，也可以越过默认的新建、打开等类别边界。点「✅ 完成」恢复勾选，已选择显示蓝字，未选择显示灰字。调整不会改变勾选，也不能把功能拖进其他组。「自动滚动」紧跟「实时日志（可选择文字并复制）」标题。

每次移动都会原子更新 `~/Library/Application Support/JobsFinderExtensions/feature-order.conf`，每行一个功能 ID，保留未选项、当前范围之外的条目和其他组。拖动组标题只调整面板布局。分组及行顺序均与任务执行进度分开保存。

### 3.7、<span id="安装位置、卸载与清理">安装位置、卸载与清理</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**安装 / 卸载位置：** 面板提供“使用「应用程序」中的联合 App 安装 / 卸载”复选框，首次打开默认勾选，可手动取消。不勾选时沿用本地 `work` 内的构建产物；勾选时将所选功能统一安装到 `/Applications/Jobs自定义右键菜单.app`，面板同时显示这个联合 App 的名字。完整宿主及其扩展收在联合 App 内，不再为本轮所选功能生成其它顶层 App。安装到应用程序后，清理仓库构建输出或移走源码不影响已安装功能；构建目录模式仍须保留正在使用的 App。两种方式都保留各功能自身的工具链依赖。

**安装后清理：** 仅在“安装 / 更新”且勾选应用程序路线时，显示“安装成功后清除此轮构建产物”；首次打开默认勾选，可手动取消。保持勾选时，只有当前模块部署、登记和提交全部成功才清理本轮对应的 DerivedData；卸载模式隐藏但保留当前选择，返回安装时恢复；构建目录路线隐藏并清空该选项。失败安装保留构建产物，清理失败会提示并保留已安装功能；不会整目录清理所有 `work`、其它模块或源码。

**联合 App 内置管理：** 打开 `Jobs自定义右键菜单.app` 可管理并卸载已安装功能，不要求保留原源码目录。安装 / 更新仍使用源码仓中的管理入口；App 内的管理会话独立于 App 本体，卸载最后一个模块时也能完成剩余步骤并保留结果日志。

卸载按同一复选框选定的位置执行，所选位置没有 App 时保留另一位置及其功能配置；共享宿主仍有未卸载菜单时保留 App，最后一项移除后注销并删除该功能模块；联合 App 的最后一个模块移除后才删除外层 `Jobs自定义右键菜单.app`。切换位置安装会把登记切到新位置，构建目录中的另一份产物保留；所选功能的旧版顶层自有 App 在成功提交后收拢至联合 App，未知 App 不覆盖或删除。完整说明见[App 部署支持库](./Scripts/【MacOS】AppDeployment.zsh/README.md)。


**卸载与清理**　在总面板选择「应用程序」路线，卸载进行中可直接点「🧹 清除构建产物」，也可以先改选要清理的功能。正在卸载的范围不会改变。先启动独立清理时，也可切到「卸载」页提交卸载。两项都提交后，「安装 / 更新」页显示清理进度，「卸载」页显示卸载进度。卸载占用联合 App 时清理会等待，完成后自动核验再清理。两项分别保留日志、结果和用时，全部结束后才能安装、更新或更换部署位置。

**独立清理与停止：** 安装位置与安装后自动清理两个复选框紧邻排列，窄窗按需换行；红色“🧹 清除构建产物”按钮位于底部主操作按钮右侧，安装 / 更新和卸载两种模式保持一致。独立清理按钮在构建目录和应用程序路线均显示；仅应用程序路线可在安装 / 卸载页签单独清理当前勾选功能，不要求重新安装，没有勾选、正在安装或已在清理时禁用。“安装成功后清除此轮构建产物”复选框仅在应用程序安装模式出现，首次打开默认勾选，可手动取消。构建目录路线隐藏并清空自动清理复选框，独立清理按钮保持显示但禁用，避免清除正在使用的产物。清理须核验已安装联合 App、精确扩展登记与来源占用，失败保留运行功能，不清理源码或其它模块。

安装中原操作按钮改为“停止安装”。点击只请求完成当前共享 App 安装单元后停止，不终止其编译、签名、登记或回滚；后续单元标记“未执行”，不计失败或已完成百分比。同一共享 App 的叶功能一起提交。清理使用独立计时，不覆盖安装或卸载耗时。

**App 管理授权：** 源码目录优先启动 `管理面板/JobsFinderManager.app`，备用编译入口使用缓存中的 `Jobs右键菜单管理面板.app`。若 macOS 拒绝修改联合 App，面板显示授权入口并停止后续安装；在“系统设置 → 隐私与安全性 → App 管理”中添加 / 启用实际负责的管理面板后重试。此权限用于允许 App 更新或删除其它 App，参见 [Apple 官方说明](https://support.apple.com/en-au/guide/mac-help/mchl211c911f/mac)。普通目录可写不能替代此授权，不使用提权运行整个安装器或修改 TCC 数据库。

## <span id="jobs-toc-heading-21" data-jobs-toc="v2">四、维护边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

<strong id="single-repository-quick-look">源码与工程边界速览</strong>

47 个 Finder 扩展工程均为本仓中的普通源码目录，源码、文档和版本由 `MacOS@Extension` 统一管理。各功能工程使用普通目录，不使用工程内 `.gitmodules`、gitlink 或 `.git` 关联；克隆或更新本仓即可一并取得全部工程源码，无需递归下载子模块。

- 48 个 Xcode 工程保持独立目录与 `.xcodeproj`。另有「仅add、add+commit、add+commit+push、commit+push、仅push、加入父仓库」六个功能目录，由项目工具工程编译；当前桌面、IDE / Git、iOS、Flutter、前端和编程语言分别使用统一包管理多项功能。安装器按用户功能逐项选择、按现行安装单元去重构建；保留旧单项工程作实现参考与兼容，不重新启用重复外层菜单。
- Finder Sync Extension 菜单位置由 macOS 决定，本目录只保证扩展注册、启用和菜单动作逻辑。
- 如果 `pluginkit` 显示扩展前缀为 `+`，但 Finder 右键菜单仍缺少对应入口，优先重新运行根目录安装脚本；脚本会清理旧会话、旧 DerivedData 或散落 appex 留下的同 Bundle ID 注册记录。
- 新增同类工程时优先沿用 `JobsGitRemoteOpener` 的主 App 注册流程、Build Phase 启用脚本和 README 结构。
- 根目录只做工程索引；每个工程的具体使用、排查和卸载说明写在各自 `README.md`。

[**Homebrew**](https://brew.sh/) 安装路径由用户选择：已有可运行安装时复用；确实需要安装时先强提示，只有精确输入大写 `YES` 才选择系统标准目录，其它输入或直接回车选择当前用户的 `.local/homebrew`。`YES` 只表示选择路径，权限与密码由官方安装器实际处理；有管理员权限也可以选用户目录。选定路径失败立即停止，不自动切换；`Ctrl+C` / 输入结束取消整个任务。

## 五、<span id="single-repository-management">源码取得与单仓管理</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

本仓由父仓 [`JobsGenesis`](../../README.md) 的 [`.gitmodules`](../../.gitmodules) 直接登记；`OS@Extension/` 只是普通分类目录，没有独立 Git：

```ini
[submodule "MacOS@Extension"]
    path = OS@Extension/MacOS@Extension
    url = ../MacOS_Extension.git
    branch = main
```

`path` 是相对父仓的本地路径，`url` 使用真实远端仓名；本仓根部 `.git` 指向 `../../.git/modules/MacOS@Extension`，不为源码工程重建子 Git。父仓已配置线路的解析如下：

| 父仓地址 | 本仓解析地址 |
| --- | --- |
| `ssh://git@github.com/JobsKits/JobsGenesis.git` | `ssh://git@github.com/JobsKits/MacOS_Extension.git` |
| `git@gitee.com:JobsGo/JobsGenesis.git` | `git@gitee.com:JobsGo/MacOS_Extension.git` |

两平台须拥有父仓 gitlink 引用的提交；`branch = main` 不能代替固定提交，父仓关联提交并推送后才会随远端克隆分发。

从 [**GitHub**](https://github.com/JobsKits/MacOS_Extension) 或 [**Gitee**](https://gitee.com/JobsGo/MacOS_Extension) 取得本仓，48 个工程源码随仓库一起检出。例如：

```shell
git clone https://github.com/JobsKits/MacOS_Extension.git
cd MacOS_Extension
```

已有工作区使用本仓现行分支和 upstream 正常更新；未提交改动先保留、审阅，再按日常 Git 流程处理。工程目录不再单独提交或推送，版本审阅与提交统一在本仓进行。

原根目录的子模块下载、关联修复和 `gitmodules` 更新三个入口已撤销。安装器只检查本仓工程文件是否完整；缺失时列出具体路径并停止，由使用者恢复完整源码后重试。各工程原有独立构建、安装及卸载能力保持不变。

功能目录使用 `【MacOS】` 加安装面板中文名，去掉开头的装饰图标，路径中的斜线换成全角 `／`。多个菜单共用的工程按分组或安装单元命名。Xcode 工程、Scheme、Bundle ID、已安装的 App 和联合管理资源继续使用固定技术标识。

忽略规则集中在根目录 `./.gitignore`，各功能目录不再保留独立 `.gitignore`；功能专属规则带目录前缀，保持原有作用范围。

<strong id="external-markdown-toc">本仓 Markdown 过滤器</strong>

本仓包含[过滤器工具](./.jobs-markdown-toc/MarkdownToc.mjs)、[文档清单](./.jobs-markdown-toc/manifest.json)和[精确路径属性](./.gitattributes)。整文件暂存时，过滤器把独占一行的 `[toc]` 转为折叠目录，检出写入文件时还原标签。两次转换都会更新前言中已有的有效行数。只推送已有提交不会触发转换。

在本仓根目录运行以下只读命令，分别核对实际驱动、README 属性和工作区转换。

```shell
node .jobs-markdown-toc/MarkdownToc.mjs status
git check-attr filter -- README.md
node .jobs-markdown-toc/MarkdownToc.mjs verify
```

本地驱动配置不会随克隆传播。新克隆确认没有同名驱动后，在首次暂存前运行 `node .jobs-markdown-toc/MarkdownToc.mjs install`，或在仓库根目录右键选择「🧰 配置 Git 过滤器」。旧工作区若仍指向外置工具，先核对驱动和 `info/attributes`，保留现有配置。整文件暂存后用 `node .jobs-markdown-toc/MarkdownToc.mjs check` 检查暂存区。

## 六、<span id="repository-layout-and-entrypoints">本仓目录与脚本入口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**管理面板工程**　[直接打开 App](./管理面板/JobsFinderManager.app) · [Xcode 工程](./管理面板/JobsFinderManager.xcodeproj) · [Swift 界面源码](./管理面板/SelectFinderExtensionFeatures.swift) · [构建与测试](./管理面板/README.md)。原来的[启动器](./【MacOS】🧩管理Finder扩展.app/Contents/MacOS/LaunchManager)和命令入口都优先使用与源码、图标一致的签名成品。备用编译流程见[启动支持库](./Scripts/【MacOS】FinderManagerGUI.zsh/README.md)。

本仓 53 个一级功能目录以 `【MacOS】` 加面板中文名命名，省略装饰图标，斜线写作 `／`。管理器以功能 ID 找到中文目录，再按原工程名定位 Xcode 工程和安装资源。联合 App 内部沿用原包名和选择记录。

以下为本仓统一管理的源码与维护入口；依赖环境、Git 元数据、构建缓存和生成产物略去，工程仅列目录。

```text
.
├── .gitattributes  # 过滤器精确路径规则
├── .gitignore
├── .jobs-markdown-toc/  # 目录与行数转换工具、文档清单
├── 【MacOS】🧩管理Finder扩展.app
├── 【MacOS】🧩管理Finder扩展.command
├── icon.png
├── 【MacOS】编程语言开发辅助工具/  # 七组命令、部署脚本、识别与菜单测试
├── 【MacOS】复制 Git 远程地址/  # 本仓普通源码目录
├── 【MacOS】打开 Git 远程地址/  # 本仓普通源码目录
├── 【MacOS】复制绝对路径/  # 本仓普通源码目录
├── 【MacOS】导出 Mermaid 图/  # 从 Markdown 导出完整 Mermaid 图
├── 【MacOS】新建Git本地仓并同步/  # 首次提交与远端同步
├── 【MacOS】仅创建GitHub远程仓库/  # 仅创建公开远端
├── 【MacOS】创建GitHub仓库并同步/  # 新建远端与首次同步
├── 【MacOS】配置 Git 过滤器/  # 预置或启用本仓 Markdown 过滤器
├── 【MacOS】仅add/  # 只暂存新增、修改和删除，不提交、不推送
├── 【MacOS】add+commit/  # 暂存后询问提交说明，完成本地提交后停止
├── 【MacOS】add+commit+push/  # 暂存整个工作树，询问说明并提交，确认后推送当前分支
├── 【MacOS】commit+push/  # 只提交暂存区，确认后推送，保留未暂存的改动
├── 【MacOS】仅push/  # 由 JobsProjectTools 承载
├── 【MacOS】加入父仓库/  # 由 JobsProjectTools 承载
├── 【MacOS】打开 README.md/  # 打开文件夹直属的 README.md
├── 【MacOS】打开项目官网/  # 本地首页与远程 GitHub Pages
├── 【MacOS】查看文件指纹 Hash（SHA-256）/  # 单文件 SHA-256 显示与复制
├── 【MacOS】隐藏 ／ 显示所选项目/  # 所选文件／文件夹隐藏属性
├── 【MacOS】永久删除所选项目/  # 二次确认后永久删除
├── 【MacOS】发送到外部磁盘或网络卷/  # 创建桌面替身或复制至外部磁盘或网络卷
├── 【MacOS】创建脚本快捷入口/  # 同级相对路径脚本快捷入口
├── 【MacOS】新建文件/  # 桌面 / 普通文件夹背景新建空文件
├── 【MacOS】磁盘空间总览（附：磁盘清理）/     # 磁盘容量汇总与点击清理
├── 【MacOS】桌面模拟器与文件显示工具/      # 桌面与项目菜单共用模拟器开关
├── 【MacOS】更新开发环境（update）/  # 桌面右键更新开发环境
├── 【MacOS】显示 ／ 隐藏文件/  # 桌面 / 文件夹空白处切换隐藏文件显示
├── 【MacOS】授予执行权限（chmod +x）/  # 单文件运行授权
├── 【MacOS】移除执行权限（chmod -x）/ # 单文件清除全部执行位
├── 【MacOS】IPA 免编译重签/  # 单个 IPA 文件免编译重签与可选设备安装
├── 【MacOS】用 Xcode 打开项目/  # 本仓普通源码目录
├── 【MacOS】用 VSCode 打开项目/  # 本仓普通源码目录
├── 【MacOS】用 Android Studio 打开项目/  # 本仓普通源码目录
├── 【MacOS】IDE 项目工具 ／ Git操作/  # 统一 IDE 与 Git 菜单
├── 【MacOS】Flutter 工具/  # 统一 Flutter 工具菜单
├── 【MacOS】Flutter 项目体检/                  # Flutter 项目体检
├── 【MacOS】Flutter 自动化生产代码/                 # Flutter 自动化生产代码
├── 【MacOS】Flutter打包/                # Flutter打包
├── 【MacOS】查看当前Flutter项目工程的SDK版本/             # 查看 SDK 版本
├── 【MacOS】从终端运行 Flutter 项目/  # 本仓普通源码目录
├── 【MacOS】安装／切换Flutter SDK/  # 本仓普通源码目录
├── 【MacOS】提取 Flutter Pub 依赖/  # 本仓普通源码目录
├── 【MacOS】拉取 Git 到最新/  # 本仓普通源码目录
├── 【MacOS】Git 提交回退/  # Git 提交回退
├── 【MacOS】新建 iOS 模拟器/  # 桌面右键新建 iOS 模拟器
├── 【MacOS】新建 Android 模拟器/  # 桌面右键新建 Android 模拟器
├── 【MacOS】Android 模拟器检测与修复/ # 桌面右键检测与修复 Android 模拟器
├── 【MacOS】新建 Harmony 模拟器/  # 桌面右键新建 Harmony 模拟器
├── 【MacOS】Harmony 模拟器检测与修复/ # 桌面右键检测与修复 Harmony 模拟器
├── 【MacOS】配置 Git 动态代理/  # 用户级 Git 动态代理
├── 【MacOS】iOS 开发辅助工具/  # iOS 开发辅助工具十五项及专项门禁
├── 【MacOS】用终端打开/  # 本仓普通源码目录
├── README.md
├── 管理面板/
│   ├── JobsFinderManager.xcodeproj
│   ├── JobsFinderManager.app
│   ├── SelectFinderExtensionFeatures.swift
│   └── README.md
├── Scripts/
│   └── README.md
├── Tests/
│   ├── DesktopFinderMenuTests.rb
│   ├── AndroidSimulatorInstallerIntegrationTests.rb
│   └── FlutterInstallerIntegrationTests.rb
└── work/
    └── README.md
```

* 原有四个扩展工程均为普通源码目录；本仓统一维护各工程、统一管理入口及 `管理面板/SelectFinderExtensionFeatures.swift` 原生选择界面。
  * [JobsGitRemoteCopier](<./【MacOS】复制 Git 远程地址/README.md>)、[JobsGitRemoteOpener](<./【MacOS】打开 Git 远程地址/README.md>)、[JobsPathCopier](./【MacOS】复制绝对路径/README.md)、[JobsTerminalOpener](./【MacOS】用终端打开/README.md)。
* 三个 IDE 工程也由本仓统一管理，各自保留独立构建和安装能力：[JobsXcodeOpener](<./【MacOS】用 Xcode 打开项目/README.md>)、[JobsVSCodeOpener](<./【MacOS】用 VSCode 打开项目/README.md>)、[JobsAndroidStudioOpener](<./【MacOS】用 Android Studio 打开项目/README.md>)。
* [JobsMermaidExporter](<./【MacOS】导出 Mermaid 图/README.md>) 在桌面选择源文件或目录，在 Markdown 文件上直接带入已选文档。
* [JobsReadmeOpener](<./【MacOS】打开 README.md/README.md>) 只打开目标文件夹下的 `README.md`，不搜索子目录，也不创建文件。
* [JobsProjectWebsite](./【MacOS】打开项目官网/README.md) 由配套应用把所选首页交给默认浏览器。
* [JobsFileHasher](<./【MacOS】查看文件指纹 Hash（SHA-256）/README.md>)：独立单文件 SHA-256 菜单，新终端显示完整摘要并复制到剪贴板；不受扩展名限制，目录、多选及符号链接隐藏。管理面板单独勾选“查看文件指纹 Hash（SHA-256）”。
* [JobsCommandShortcutCreator](./【MacOS】创建脚本快捷入口/README.md)：独立“创建脚本快捷入口”菜单，针对 `.command` 同名脚本包生成同级可执行转发脚本；参数、退出码及目录整体移动后路径保持有效。
* [JobsFileCreator](./【MacOS】新建文件/README.md)：独立“📃 新建文件…”菜单，在桌面和普通文件夹背景输入文件名后创建零字节文件；取消不写入，同名对象拒绝覆盖。管理入口与本包 README 平级，完整包可独立复制使用。
* [JobsRunAuthorizer](<./【MacOS】授予执行权限（chmod +x）/README.md>)：单个无执行位普通文件的“➕ 添加执行权限（chmod +x）”入口；Terminal 确认后执行 `chmod +x`，不递归、不执行文件。一个管理入口直接放在该目录内，统一提供安装 / 更新与卸载。
* [JobsRunAuthorizationRevoker](<./【MacOS】移除执行权限（chmod -x）/README.md>)：单个有执行位普通文件的“➖ 移除执行权限（chmod -x）”入口，Terminal 确认后执行 `chmod -x` 并复读权限，不运行文件；安装 / 卸载和日志独立。
* [JobsIPAResigner](<./【MacOS】IPA 免编译重签/README.md>)：单个 `.ipa` 普通文件的“IPA 免编译重签”入口；完整业务脚本随 App 打包，保持原团队与 Bundle ID，验证成功后原路径替换 IPA，再按确认可选安装。独立管理入口与本包 README 平级，总面板可单独勾选。
* [JobsFlutterRunner](<./【MacOS】从终端运行 Flutter 项目/README.md>)：独立 Flutter 运行扩展；Terminal 选设备，launchd 独立托管，关闭终端后继续；仅打包运行脚本与 JXA helper。
* [JobsFlutterVersionMgr](<./【MacOS】安装／切换Flutter SDK/README.md>)：保留 Flutter SDK 安装 / 切换功能源码的兼容工程，保留宿主、Finder 扩展与终端脚本，管理入口转交 Flutter 聚合包；Windows 对应实现见[平行仓库](../WindowsOS@Extension/README.md)。
* [JobsFlutterDependencyExtractor](<./【MacOS】提取 Flutter Pub 依赖/README.md>)：独立安装工程，包含 Flutter 依赖提取宿主与 Finder 扩展；[桌面脚本源包](<./【MacOS】提取 Flutter Pub 依赖/【MacOS】提取Flutter第三方依赖.command/README.md>)可整体拷走使用。
* [JobsGitInitializer](./【MacOS】新建Git本地仓并同步/README.md) 在文件夹右键主菜单中提供独立的建仓和首次同步操作。
* [JobsGitHubCreator](./【MacOS】仅创建GitHub远程仓库/README.md) 和 [JobsGitHubSync](./【MacOS】创建GitHub仓库并同步/README.md) 使用当前 `gh` 账号创建公开仓库，后者另含本地首次同步。
* [JobsGitFilter](<./【MacOS】配置 Git 过滤器/README.md>) 在工作树根目录配置本仓过滤器，在未建仓目录预置相同的工具与清单。
* [JobsGitPuller](<./【MacOS】拉取 Git 到最新/README.md>)：兼容工程，保留宿主、Finder 扩展及业务源码，管理入口转交项目工具包；拉取 Git 与冲突三选一在 Terminal 内执行。
* [JobsGitRollback](<./【MacOS】Git 提交回退/README.md>)：提交回退独立源码与完整随包业务；安装 / 卸载转交统一“Git操作”单项，支持子模块、嵌套 Git 和 linked worktree，不递归回退子仓。
* [JobsIOSSimulatorCreator](<./【MacOS】新建 iOS 模拟器/README.md>)：保留旧桌面扩展源码。后台宿主转发至 Terminal 选择运行时、机型和名称；不清理已有模拟器，内含一个管理入口，转交桌面聚合包启停本叶。
* [JobsAndroidSimulatorCreator](<./【MacOS】新建 Android 模拟器/README.md>)：保留旧桌面扩展源码。SDK / Java 体检后选择机型和架构匹配映像，固定以 `--create` 新建；不删除或覆盖已有 AVD，内含一个管理入口，转交桌面聚合包启停本叶。
* [JobsAndroidSimulatorRepairer](<./【MacOS】Android 模拟器检测与修复/README.md>)：保留旧桌面扩展源码。内置核心脚本，不依赖原双击脚本或其它扩展；卸载菜单保留 AVD、备份和日志。
* [JobsHarmonySimulatorCreator](<./【MacOS】新建 Harmony 模拟器/README.md>)：保留旧桌面扩展源码。以官方 `Emulator -create` 新建并复查实例；要求 Mac ARM / DevEco 6.1.0 Beta1+，缺工具从 SDL 免登录镜像补齐；缺系统镜像时读取官方清单并下载所选 Release 镜像，展示许可后由本人回车同意，不覆盖既有设备。
* [JobsHarmonySimulatorRepairer](<./【MacOS】Harmony 模拟器检测与修复/README.md>)：保留旧桌面扩展源码。使用官方 CLI 核对实例并按选择启动、冷启动或完整备份后修复失效 SDK 路径；保留应用与用户数据，不清锁或重置实例。
* [JobsGitProxyConfigurator](<./【MacOS】配置 Git 动态代理/README.md>)：保留完整动态代理脚本与旧独立工程，管理入口转交项目工具包对应单项。仅安装菜单不会执行 Git 配置；卸载菜单保留已安装的 Git 运行态，需从配置脚本选择恢复。
* [JobsIOSTools](<./【MacOS】iOS 开发辅助工具/README.md>)：独立 iOS 辅助菜单包，十五项可分别安装，资源内含完整业务，本地 Pod 编译只对直接含 `*.podspec` 的目录显示。独立管理入口与 README 平级。
* [Scripts 目录说明](./Scripts/README.md)：安装器使用的原生功能选择界面及调用约定。
* [本仓 Markdown 过滤器](#external-markdown-toc) 使用相对路径清单。新增文档时同步登记清单和 `.gitattributes`。
* [work 目录说明](./work/README.md)：本地 DerivedData、生成 App 与扩展的保存位置及 Git 忽略边界。未勾选“使用「应用程序」文件夹安装 / 卸载”时，安装器直接注册其中的 App / appex，正在使用时不能当作纯缓存删除；勾选后登记 `/Applications` 中的副本，构建输出可清理；复制 Git 地址可在总面板或单功能管理入口逐项卸载。
* 总管理面板安装和卸载共用同一份 226 项功能清单（依据当前选择器和管理器映射，2026-12-28）。支持选择一个、多个、整组或全部功能，共享工程只移除所选配置。

### <span id="jobs-toc-heading-24" data-jobs-toc="v2">[【MacOS】🧩管理Finder扩展.command](./【MacOS】🧩管理Finder扩展.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 在一个面板中安装 / 更新或卸载所选 Finder 右键功能。

* 阅读自述并回车；面板默认空选，顶部切换操作时保留已勾选功能。
* 单项、多项、组内全选和当前范围全选均按叶功能形成计划；点击取消、关闭窗口或空选不执行业务。
* 点击操作按钮即执行，终端只显示计划和进度，不要求二次确认。
* 安装按工程去重构建、核验、注册并合并功能配置；卸载只减去所选功能，保留同包兄弟，最后一项才停用和注销共享扩展。
* 对成功项统一刷新 Finder，汇总成功、失败与日志位置；保留源码和业务数据，不自动撤回菜单已执行的 Git、SDK 或权限操作。

## 七、<span id="project-statistics">项目统计与复核口径</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

本章按当前功能清单、工程目录与源码核对运行边界；源码规模使用下方标明日期的单仓快照。本仓没有根 `.codegraph/`，未创建索引。

### <span id="jobs-toc-heading-26" data-jobs-toc="v2">7.1、工具链与锁定状态 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 类别 | 名称 / 版本 | 依据与锁文件入库状态 |
| --- | --- | --- |
| 语言 / SDK | Swift 语言模式 `5.0`；macOS SDK 随所选 Xcode | 48 个 `*.xcodeproj/project.pbxproj` 的 `SWIFT_VERSION` 指定语言模式，编译器由所选 Xcode 提供。 |
| 构建工具 | Xcode 未固定精确版本；工程 `LastUpgradeCheck = 2650` | 此字段仅为工程升级检查记录，最低可构建 Xcode 版本待实机矩阵核实；用 `xcodebuild -version` 记录实际环境。 |
| 最低系统 | macOS `12.0` | 47 个扩展工程和管理面板 App 的 `MACOSX_DEPLOYMENT_TARGET` 为 `12.0`。面板测试需要 macOS `14.0` 以上。 |
| 安装 / 维护 | 系统 zsh、osascript、swiftc、PlugInKit、Git；Ruby 用于隔离测试 | 未设精确版本；本机版本由环境自检确认，不把本机输出视为仓库版本约束。 |
| Node 工具链 | Markdown 过滤器使用 Node.js `20+`；CodeGraph `1.6.2` 安装链要求 `>=20 <25`，修复使用 Homebrew `node@24` | [本仓 Markdown 过滤器](#external-markdown-toc)与 Terminal 工程 `TerminalOpener.swift`；CodeGraph 兼容范围于 2026-10-20 复核，健康既有工具先复用，非精确补丁版本锁。 |
| 功能工具 | FVM / fzf / Flutter / Dart；Pod 功能直接使用终端环境中的 CocoaPods；CodeGraph 经健康检查复用 | 工具按功能使用现有环境或原有安装链，版本来源与风险见[依赖清单](#direct-dependencies)。 |
| Android 模拟器工具链 | SDK Command-line Tools、Java / Android Studio JBR、Android Emulator 与系统映像均未锁精确版本 | `./【MacOS】新建 Android 模拟器/Scripts/【MacOS】CreateAndroidSimulator.zsh/【MacOS】CreateAndroidSimulator.zsh` 逐层体检并自动补齐，按主机硬件选择 `arm64-v8a` / `x86_64` 映像；只使用选定 SDK，SDK 许可证由本人确认。 |
| 依赖锁定 | 无已入库 `Package.resolved`、`Podfile.lock`、`pubspec.lock` 或 npm 锁文件 | 扩展源码没有第三方 SPM / Pod 包依赖；目标项目自己的锁文件属于操作对象，不属于扩展依赖。源码版本统一由本仓提交记录；这不替代外部工具自身的版本锁。 |

### <span id="jobs-toc-heading-27" data-jobs-toc="v2">7.2、源码与部署管理 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

本仓自有源码、功能目录与配套说明统一管理。功能目录不是独立后端服务，用户运行的是本地菜单、宿主、终端和工具链；安装单元与功能数量按下方当前目录及清单说明读取。

### <span id="jobs-toc-heading-28" data-jobs-toc="v2">7.3、界面、功能与后端边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 端 / 单位 | 页面数 | 子页面数 | 页面路由数 | 统计依据与排除项（2026-10-22） |
| --- | --- | --- | --- | --- |
| macOS / `NSViewController` | `7` | `0` | `0` | 七个宿主的 `MainViewController.swift`，对应 Git 打开、Git 复制、路径复制、三个 IDE、Terminal。未发现子控制器导航或页面路由表。 |
| 独立安装面板 | 不并入页面数 | — | — | `管理面板/SelectFinderExtensionFeatures.swift` 使用 `NSWindow` / `NSObject`，是安装工具界面；按控制器单位排除。 |
| iOS / Android / Web | 不适用 | 不适用 | 不适用 | 本仓未交付这些平台的前端。Finder 菜单、`NSAlert`、文件选择对话框、终端及外部 IDE 窗口不计页面；无 H5 / 跨端页面容器。 |

2026-10-22 的 14 个宿主 `Info.plist` URL Scheme 基线（Terminal、VSCode、FVM、SDK 查看、Flutter 打包 / 体检 / 代码生成 / 运行、Git 拉取 / 动态代理、依赖提取、运行授权、iOS / Android 模拟器创建）用于 Finder 到宿主的进程间请求，**不算 Web 页面路由或后端 RPC 接口**。当前选择标识与安装单元以本 README 前言中的总面板清单为准。

| 后端统计项 | 结果与依据（部署单元于 2026-12-21 复核，其余为 2026-10-26） |
| --- | --- |
| 对外接口：HTTP / RPC / MQ | 均为 `0`；各宿主、FinderSync 与终端脚本未提供对外监听服务。下载与 Git 网络请求是客户端出站调用，不计入。 |
| 服务模块 / 部署单元 | 后端服务 `0`；按安装映射去重后有 26 个现行安装单元，另有 1 个独立管理面板工程，仓库共 48 个源码工程。 |
| 核心业务表 | `0`；未声明自有业务数据库。目标 `.codegraph` 的 SQLite 由外部工具管理。 |
| 业务状态机 | 后端业务状态机 `0`；安装、确认、冲突恢复是本地操作流程，不作为订单等服务业务对象计数。 |
| 外部系统集成 | 无支付 / 短信 / ERP 等业务服务；Git 托管、官方 SDK / 包源及 IDE 为条件工具集成，详见依赖表，目标服务地址随项目配置变化。 |
| 定时 Job / 批处理消费者 | `0` 个常驻调度任务 / 消费者；入口均由用户操作触发，无后台定时同步。 |
| 中间件 | 未声明 Redis、MQ、搜索或对象存储服务；操作目标的依赖不计入扩展自身。 |
| 运行时规模 | QPS、日增数据、存储量不适用；本地耗时、缓存体积未测量，不给出推算值。 |

本地工具没有“页面 : 接口”的业务映射，因此不应用页面与接口比例校验。

### <span id="jobs-toc-heading-29" data-jobs-toc="v2">7.4、模块依赖与核心运行流程 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

以下为可编辑 [**Mermaid**](https://mermaid.js.org) 源码，虚线表示外部系统或进程边界，节点标出真实入口文件。

```mermaid
flowchart TD
    A["统一管理入口<br/>【MacOS】🧩管理Finder扩展.command"] --> B["原生选择器<br/>管理面板/SelectFinderExtensionFeatures.swift"]
    A --> C["26 个现行安装单元 / 47 个扩展工程<br/>安装映射 + 各 project.pbxproj"]
    C --> D["宿主 App<br/>各工程 AppDelegate.swift / main.swift"]
    C --> E["Finder 扩展<br/>各 FinderSync.swift"]
    E --> F["直接系统操作<br/>ProjectOpener.swift / GitRemoteResolver.swift / PathClipboardWriter.swift"]
    E --> D
    D --> N["原生文件创建 · JobsFileCreator 宿主<br/>FileCreationController.swift / FileCreationService.swift"]
    N -.-> O["本地文件系统 / Finder 定位"]
    D --> G["终端业务桥<br/>TerminalOpener.swift / 各 TerminalLauncher.swift"]
    G --> GP["把当前工作树登记为子模块<br/>AddToParent.zsh"]
    G --> S["Git 操作与无远端引导<br/>PushGitRepository.zsh"]
    S -.-> T["Git / GitHub CLI / 浏览器 / 剪贴板"]
    G --> P["配置 Git 过滤器<br/>ConfigureGitFilter.zsh / PrepareMarkdownToc.mjs"]
    P -.-> Q["项目级精确属性与清单<br/>本仓 Git 驱动 / Node.js"]
    G --> H["业务脚本<br/>ManageFlutterVersion.zsh / PullGitRepository.zsh / RollbackGitRepository.zsh / ExtractFlutterDependencies.zsh<br/>CreateIOSSimulator.zsh / CreateAndroidSimulator.zsh / AuthorizeRun.zsh / RevokeRun.zsh / RepairHarmonySimulator.zsh / ConfigureGitDynamicProxy.command<br/>JobsIOSTools 十五项 iOS 动作与随包资源"]
    F -.-> I["外部 macOS / 剪贴板 / IDE / 浏览器"]
    H -.-> J["外部 Git / FVM / Pub / CocoaPods / CodeGraph / simctl<br/>Android SDK / Java / emulator / chmod"]
    A -.-> K["外部 xcodebuild / PlugInKit / Finder"]
```

```mermaid
flowchart TD
    A["Finder 右键<br/>各 FinderSync.swift"] --> B{"所选目标符合功能条件?"}
    B -->|否| C["隐藏入口 / 停止并提示"]
    B -->|是| D{"系统直达、原生对话框或终端业务?"}
    D -->|新建文件| M["FileCreationController.swift<br/>原生文件名输入与确认"]
    M -->|取消| I
    M -->|确认| N["FileCreationService.swift<br/>排他创建零字节文件并由 Finder 定位"]
    N -->|无效名称 / 同名 / 写入失败，保留输入并提示| M
    D -->|系统操作| E["ProjectOpener / Resolver / ClipboardWriter<br/>打开目标或复制结果"]
    D -->|打开或复制但无远端| F
    D -->|终端业务| F["宿主 AppDelegate.swift<br/>解码路径并重新校验"]
    F --> G["TerminalLauncher / TerminalOpener.swift<br/>派发终端命令或私有脚本与参数"]
    G -->|pod install| P["Terminal 交互 Shell<br/>cd -- 目标目录 && pod install"]
    P -.-> K
    G -->|脚本动作| H["各 Scripts 业务脚本<br/>自检、展示来源、等待对应确认"]
    H -->|取消 / 失败| I["退出或保留诊断 / 恢复快照"]
    H -->|确认| J["执行所选工具并核验结果"]
    J -.-> K["外部工具及远端 / 项目文件"]
    J --> L["终端展示结果与日志位置"]
```

各动作确认方式不同：授予执行权限 / 移除执行权限先展示单文件目标并等待终端确认，FVM 最终回车执行，Git 提交说明直接回车留空，Git 拉取冲突三选一；具体交互沿用[前述运行说明](#前言)与对应工程文档。

```mermaid
flowchart TD
    A["打开或复制 Git 远程地址"] --> B{"已配置远端？"}
    B -->|是| C["沿用现有远端选择规则"]
    B -->|否| D["终端询问远程地址"]
    D -->|粘贴| E{"HTTPS 或 SSH 地址有效？"}
    E -->|否| D
    D -->|空回车| F{"创建公开 GitHub 仓库？"}
    F -->|取消| X["停止，不写入 origin"]
    F -->|回车同意| G["核对账号与仓库名<br/>默认工作树根目录名"]
    G --> H["创建公开空仓，核对公开状态和地址"]
    H --> I{"校验通过且本仓仍无远端？"}
    E -->|是| I
    I -->|否| X
    I -->|是| J["新增并复核 origin"]
    J --> K{"原来选择的动作？"}
    C --> K
    K -->|打开| L["打开仓库网页"]
    K -->|复制| M["复制原始地址"]
```

```mermaid
flowchart TD
    A["核对工作树根，含 push 时预检目标"] --> B{"入口包含 add？"}
    B -->|是| C["从仓库根执行 git add -A -- ."]
    C -->|仅add| X["保留暂存结果"]
    B -->|commit+push| D["沿用当前暂存区"]
    C -->|包含 commit| E["询问提交说明，空回车留空"]
    D --> E
    E --> F["提交一次，允许无文件改动"]
    F -->|add+commit| G["仅保留本地提交"]
    F -->|包含 push| M{"回车确认推送？"}
    M -->|非空| G
    M -->|是| H{"原提交、分支和推送目标仍一致？"}
    H -->|否| I["停止，保留已完成的操作"]
    H -->|是| J{"推送成功？"}
    J -->|是| K["推送完成"]
    J -->|否| L{"回车重试推送？"}
    L -->|是| H
    L -->|否| I
```

### <span id="jobs-toc-heading-30" data-jobs-toc="v2">7.5、功能实现矩阵 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 类目 | 是否涉及 / 实现方式与证据 |
| --- | --- |
| 网络与安全 | 涉及出站 HTTPS、Git 认证复用；无自有 OAuth / JWT / Session 服务、接口加解密或证书绑定实现。FVM 官方清单和来源校验在 `./【MacOS】安装／切换Flutter SDK/Scripts/【MacOS】ManageFlutterVersion.zsh/【MacOS】ManageFlutterVersion.zsh`；Git 网络能力由 Git 承担，不复制用户密钥。 |
| 持久化 / 缓存 / 迁移 | 涉及功能选择配置、终端日志、恢复快照、构建缓存；`JobsTerminalShared/FinderMenuFeatureConfiguration.swift` 位于 Terminal 工程，FVM 脚本保留项目配置字段；无自有数据库 / 通用数据库迁移层。 |
| 端能力 | 涉及 Finder Sync、剪贴板、LaunchServices、AppleEvent / Terminal，见各 `FinderSync.swift`、宿主 `AppDelegate.swift`；蓝牙、推送、定位、相机、相册、生物识别、扫码、NFC、支付未实现，复制路径不计系统分享能力。 |
| 国际化 / 埋点 / 崩溃 | 管理面板通过 `管理面板/SelectFinderExtensionFeatures.swift` 内置翻译表提供简体中文、繁体中文、藏文、英文、日文、法文、西班牙文、德文、俄罗斯文、韩文及跟随系统；总面板、随包面板与联合 App 内置面板共用。系统右键业务菜单及工具输出保留各功能原文。未引入分析 SDK 或崩溃上传 SDK；系统 Console / 终端日志用于诊断。 |
| 热更新 / CI / 多环境 | 无热更新服务与 dev / test / prod API 配置；各工程 Debug / Release。本仓未配置 CI；`Tests/FlutterInstallerIntegrationTests.rb` 为本地隔离集成检查，工程测试各自维护。 |
| 后端工程能力 | 幂等、限流、降级、熔断、分布式锁、业务事务、链路追踪、灰度、对账均无服务端实现；安装去重、临时目录权限和 Git 快照是本地安全机制。 |
| 权限 / 隐私 / 脱敏 | 各工程 `*.entitlements`、`Info.plist` 管理 Finder / 自动化权限；外部路径与远程地址进入日志时需按各实现脱敏，复制 Git 地址按功能保留原始值。未发现已入库 `PrivacyInfo.xcprivacy`，发布前需按实际 API / 数据行为复核，不宣称已经完成商店隐私验收。 |

### <span id="jobs-toc-heading-31" data-jobs-toc="v2">7.6、业务代码占比与聚合边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

<strong id="current-source-statistics">单仓源码规模快照（2026-10-27）</strong>

依据本仓 `git ls-files -c -o --exclude-standard` 合并候选、按相对路径去重，统计现存普通 UTF-8 自有文本；包含未提交与未跟踪源码，排除 Markdown、图片等非源码资源、锁文件、第三方 / vendor、Generated、`xcuserdata`、`work` 与常规依赖 / 构建目录。纳入 Swift、Dart、JXA、Shell、Ruby、Python、C++ / 头文件、JS/MJS、AppleScript、Xcode / plist / entitlements / Scheme / JSON / YAML 和 Git 属性 / 忽略配置、FVM 配置。物理行数含空行与注释；`Tests/` 独立计为测试，其余运行时 Swift / Dart / JXA、自有随包业务 zsh（排除构建后启用、聚合菜单安装管理与旧菜单退役脚本）及 Git 动态代理核心 command 计为业务，根 `Scripts` 选择器和其它工具 / 配置计为配置与脚本。此日期快照不含 `JobsFileCreator` 的源码、测试和管理入口，不代表当前完整规模。该快照包含 30 个单功能管理入口、1 个总管理入口，以及 `FinderManagerTests.rb`、`SingleFeatureManagerTests.rb` 和 `IsolatedInstallerDefinitions.rb`；不代表已提交或远端发布。

| 类别 | 文件数 | 物理行数 | 行数占比 |
| --- | --- | --- | --- |
| 业务代码 | `268` | `53109` | `43.79%` |
| 测试代码 | `109` | `25910` | `21.36%` |
| 配置与脚本 | `269` | `42274` | `34.85%` |
| 纳入合计 | `646` | `121293` | `100.00%` |

```mermaid
pie showData
    title 2026-10-27 单仓源码物理行数快照
    "业务代码" : 53109
    "测试代码" : 25910
    "配置与脚本" : 42274
```

## 八、<span id="direct-dependencies">直接依赖、来源与风险</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

统计日期 **2026-10-26**。30 个 Xcode 工程未声明外部 SPM / Pod 直接源码包，因此构建链接的第三方包数为 `0`；配置窗口另随包提供 xterm.js 6.0.0 与 Fit 0.11.0 两个 MIT 前端资源包，不计入原生链接包。Jobs 工程是自有模块，不当作第三方库。`JobsFileCreator` 仅使用 AppKit、FinderSync 与系统文件 API，没有增加第三方源码包或外部工具依赖。下表列直接调用的外部工具，均为公开官方来源、私库地址不适用；每项按功能条件使用，不将工具自身的传递依赖或目标项目依赖计入包总数。许可证链接核对上游声明，不替代实际分发版本的 LICENSE / NOTICE。

| 直接工具 | 版本 / 来源 | 许可证 | 用途与仍在使用 |
| --- | --- | --- | --- |
| Git | 未锁定；[官方公库](https://git-scm.com/) / 系统 CLI | [GPL-2.0](https://github.com/git/git/blob/master/COPYING) | 用于本地初始化、Markdown 过滤器配置、远程解析、拉取、提交与推送。 |
| Homebrew | 健康安装复用；缺失时官方稳定发行版，未锁精确版；[公库](https://github.com/Homebrew/brew) | [BSD-2-Clause](https://github.com/Homebrew/brew/blob/master/LICENSE.txt) | 是，按功能需要；依赖安装 / 修复。 |
| xterm.js / addon-fit | 固定 `6.0.0` / `0.11.0`；[公库](https://github.com/xtermjs/xterm.js) | MIT；随包保留 LICENSE、npm 来源和 SHA-512 校验记录 | Flutter 和 RN 配置窗口均使用随包资源显示内嵌 PTY 终端，无需连接 CDN。 |
| FVM | 健康版本能力检测；[公库](https://github.com/leoafarias/fvm)，未锁精确版 | [MIT](https://github.com/leoafarias/fvm/blob/main/LICENSE) | 是；当前目标 Flutter SDK 管理。 |
| fzf | 未锁定；[公库](https://github.com/junegunn/fzf) | [MIT](https://github.com/junegunn/fzf/blob/master/LICENSE) | 是；SDK 单选、Flutter 打包产物选择（旧 CLI 未指定平台时也选择平台）及单功能管理入口的操作二选一；总管理面板使用原生窗口。 |
| Flutter / Dart | 目标项目精确 SDK 或健康本机工具；[Flutter](https://github.com/flutter/flutter) / [Dart](https://github.com/dart-lang/sdk) 公库 | [Flutter BSD-3-Clause](https://github.com/flutter/flutter/blob/master/LICENSE) / [Dart BSD-3-Clause](https://github.com/dart-lang/sdk/blob/main/LICENSE) | 是；pub get、打包、选版验证、运行自有提取引擎；未将 SDK 源码打入扩展。 |
| Node.js / npm | 文档 Node `20+`。CodeGraph 优先复用实际可用的 Node，缺少可用 Node/npm 时使用 Homebrew 当前 `node` 公式。[Node](https://nodejs.org/) / [npm](https://docs.npmjs.com/) | [Node MIT 及附带第三方条款](https://github.com/nodejs/node/blob/main/LICENSE)；npm 分发条款须随实际版本复核 | 是；文档目录、FVM JSON 辅助与 CodeGraph 安装链。 |
| CodeGraph | 健康 CLI 复用；代码注释和行为基线 `1.6.2`，macOS 安装未锁精确包版本；[公有 npm 包](https://www.npmjs.com/package/@colbymchenry/codegraph) | [MIT](https://github.com/colbymchenry/codegraph/blob/main/LICENSE) | 是；用户触发代码地图创建 / 同步；源码位于 Terminal 工程 `TerminalOpener.swift`。 |
| Ruby / CocoaPods | 复用本机终端环境，精确版由使用者和目标工程决定；[Ruby](https://www.ruby-lang.org/) / [CocoaPods](https://github.com/CocoaPods/CocoaPods) 公有来源 | [Ruby / BSD-2-Clause 双选](https://www.ruby-lang.org/en/about/license.txt)；[CocoaPods MIT](https://github.com/CocoaPods/CocoaPods/blob/master/LICENSE) | 是；Pod 入口直接执行 `pod install`，Ruby 也用于本地测试。 |
| Android SDK 工具 / 系统映像 | 复用选定 SDK 的 `sdkmanager` / `avdmanager` / `emulator`，只列稳定频道与匹配主机架构的映像；精确版未锁定；[官方工具说明](https://developer.android.com/tools/sdkmanager) | [Android SDK 许可协议](https://developer.android.com/studio/terms)；各组件的开源许可、LICENSE / NOTICE 按实际安装包核对 | 是；仅 Android AVD 创建 / 启动。首屏回车后自动补齐必要工具，选定映像后直接安装；不全量升级、不自动接受许可证，不随扩展分发 SDK 二进制。 |
| Java / JBR | 优先验证现有 `JAVA_HOME`、Android Studio 内置 JBR 或本机 Java；均不可用时自动补齐用户目录内的官方 Temurin 21，并校验归档及运行能力；[官方运行环境说明](https://developer.android.com/build/jdks) | 依所用 JDK / JBR 发行版的 LICENSE / NOTICE 核对；[Temurin 官方来源](https://adoptium.net/temurin/releases/) | 是；运行 Android SDK 命令行工具；复用健康依赖，仅调整本次进程环境，不改全局 Java 配置。 |
| Xcode / Apple 系统框架、IDE 与浏览器 | Xcode / AppKit / FinderSync 随环境；VSCode、Android Studio 按本机安装 | Apple SDK 与各 IDE 自身产品许可；本仓不再分发其二进制 | 是；系统集成与打开目标；不并入第三方源码包数。 |

**风险与处置：** 多数工具浮动或由目标工程决定，首次安装与升级需记录实际 `--version`，健康检查通过仍需验收新版本；尤其 macOS CodeGraph 没有固定 npm 版本，不能把行为基线视为已锁定。Git 的 GPL-2.0 单独标注，当前按外部 CLI 调用，若将工具二进制或源码随产品分发须按该版本条款复核。npm 与 IDE 的完整分发许可仍待核实。未实施安全公告 / 归档状态的全量版本审计，不能声称无漏洞或所有上游均在维护。

Android 新建流程在首屏说明自动补齐范围并等待回车；之后沿 SDK / Java / 命令行工具 / Emulator 逐层体检，缺失或损坏时自动修复一次并立即复检。没有系统映像时自动读取官方列表，选中映像后直接安装；SDK 许可证仍由本人阅读确认，`--check` 始终只读。官方已在 [sdkmanager 文档](https://developer.android.com/tools/sdkmanager)标记弃用并推荐 Android CLI，当前脚本兼容已有 Command-line Tools，不声称覆盖替代 CLI。Android SDK 与 Java 的完整许可依具体分发版本核对。

## 九、<span id="run-and-verify">运行、构建与验证补充</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[环境先决条件](#environment-prerequisites)与既有运行、安装、卸载章节保留完整操作说明。

**项目配置支持**　[JobsProjectTools 工程](<./【MacOS】IDE 项目工具 ／ Git操作/JobsProjectTools.xcodeproj/project.pbxproj>)的 `Preserve Script Resource Names` 构建阶段按输入、输出依赖调用 zsh，把[加入父仓库脚本](./【MacOS】加入父仓库/Scripts/【MacOS】AddToParent.zsh/【MacOS】AddToParent.zsh)同步复制到宿主的 `Contents/Resources/AddToParent.zsh`。与拉取、推送、回退和代理脚本共用该阶段。保留各功能包相对位置，资源缺失、链接替换或复制失败会阻断构建，详情见 Xcode 构建日志。构建时只打包脚本，右键确认后才登记子模块。

开发时可在根目录仅构建一个工程，以下示例为 VSCode 工程：

```shell
xcodebuild \
  -project './【MacOS】用 VSCode 打开项目/JobsVSCodeOpener.xcodeproj' \
  -scheme JobsVSCodeOpener \
  -configuration Debug \
  -derivedDataPath ./work/JobsVSCodeOpenerDerivedData \
  CODE_SIGNING_ALLOWED=NO \
  JOBS_SKIP_FINDER_EXTENSION_BUILD_PHASE=1 \
  build
```

此命令用于源码构建检查，跳过自有扩展注册 Build Phase；`CODE_SIGNING_ALLOWED=NO` 的产物不能作为已通过签名或 Finder 加载验收。Xcode 自身可能仍登记 App，隔离构建时须按测试产物精确路径处理。用户正式安装使用管理入口的安装模式完成签名、注册和刷新，不把上述命令当作安装。

| 环境 / 问题 | 配置与处理 |
| --- | --- |
| dev / test / prod | 未设置服务器环境；Debug / Release 在各 `project.pbxproj`。Terminal 功能配置由安装选择与 `FinderMenuFeatureConfiguration.swift` 管理；测试使用临时项目，避免写真实仓库。 |
| 启动 | 用 Xcode 运行同名宿主 Scheme，或按第三章根管理入口部署；FVM、拉取、提取、模拟器创建宿主只做后台转发，不应期待独立管理窗口。 |
| 测试 | 本仓运行 `ruby Tests/FlutterInstallerIntegrationTests.rb/FlutterInstallerIntegrationTests.rb`；文档只读检查见 [本仓 Markdown 过滤器](#external-markdown-toc) 的 `verify` 命令。 |
| 菜单缺失 | 检查 Finder 扩展启用、签名与同 Bundle ID 旧注册；按既有维护章节处理，不能仅以构建成功认定真实菜单可用。 |
| 找不到子工程 / 工具 | 工程缺失时恢复本仓完整源码；缺 Xcode Command Line Tools 或对应 SDK 时先修环境。目标路径、Pod 同层 `Podfile` / `*.xcodeproj` 或 Flutter 根声明不合法时修目标，不绕过门禁。 |
| 网络 / 离线 | 本仓没有 API 假数据模式；FVM 官方列表失败仅可选就绪缓存，其余联网工具依原实现停止并展示来源与错误。 |

本章统计与图按静态源码核对；未因文档维护执行真实安装、卸载、依赖下载、构建、Finder 重启或远端推送。签名加载和全部菜单交互仍以对应设备的实际验收为准。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
