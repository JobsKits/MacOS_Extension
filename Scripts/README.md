# `Scripts`：Finder 功能管理选择器

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、目录与调用关系](#directory-and-caller)
- [二、功能标识与工程映射](#feature-identifiers)
- [三、运行方式与执行边界](#run-and-check)
  - [3.1、通过总管理器选择安装或卸载](#jobs-toc-heading-5)
  - [3.2、只预览选择窗口](#jobs-toc-heading-6)
  - [3.3、只做编译检查](#jobs-toc-heading-7)
  - [3.4、分组、排序与面板状态](#%E5%88%86%E7%BB%84%E3%80%81%E6%8E%92%E5%BA%8F%E4%B8%8E%E9%9D%A2%E6%9D%BF%E7%8A%B6%E6%80%81)
  - [3.5、外观、日志与后台任务](#%E5%A4%96%E8%A7%82%E3%80%81%E6%97%A5%E5%BF%97%E4%B8%8E%E5%90%8E%E5%8F%B0%E4%BB%BB%E5%8A%A1)
  - [3.6、安装选项与清理](#%E5%AE%89%E8%A3%85%E9%80%89%E9%A1%B9%E4%B8%8E%E6%B8%85%E7%90%86)
- [四、返回结果与调用流程](#return-contract)
- [五、日志与常见问题](#logs-and-troubleshooting)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 <font id=前言>前言</font></span><!-- jobs-toc:heading-end -->

> 当前总行数：304（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本目录维护 [**macOS**](https://www.apple.com/macos/) 原生 [**Finder**](https://support.apple.com/zh-cn/102339) 扩展管理窗口及后台启动库。面板用 [**Swift**](https://www.swift.org/) 与 [**AppKit**](https://developer.apple.com/documentation/appkit) 展示选择、逐项执行状态和底部实时日志；通过后台 Shell 管理器完成构建、注册、启停及配置保存。推荐双击[无终端 App 入口](../【MacOS】🧩管理Finder扩展.app)。

## 一、<span id="directory-and-caller">目录与调用关系</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[Finder 固定顺序菜单](./OrderedFinderMenu/README.md)由源码目录的总管理器在「应用程序」路线准备。各功能包仍能独立管理，联合 App 内的协调扩展按固定相对顺序展示当前适用菜单。

总管理 App 的[启动器源码](../【MacOS】🧩管理Finder扩展.app/Contents/MacOS/LaunchManager)与 App 同包。[管理面板目录](../管理面板/README.md)集中放置 Xcode 工程、AppKit 源码、测试和签名成品。启动器优先使用与两份 Swift 源文件和图标一致的成品，缺失或校验失败时采用[备用编译流程](./【MacOS】FinderManagerGUI.zsh/README.md)。勾选功能并点击操作按钮后，面板把功能 ID 交给[后台管理器](./【MacOS】ManageFinderExtensions.zsh/【MacOS】ManageFinderExtensions.zsh)。后台管理器使用带 `【MacOS】` 前缀的源码目录，联合 App 的随包副本继续使用原包内目录名。[构建与运行](#run-and-check) · [历史构建回执](../work/EnvironmentUpdateManagerBuildReceipt.json)

公开 App 的 `LaunchManager` 是后台启动器，公开入口保留自身 `Info.plist` 的 `LSUIElement=true`。完整 GUI 会话由 `FinderManagerGUI` 通过 LaunchServices 新建实际面板进程，启动壳随后结束，避免直接 `exec` 为普通应用后残留启动壳和面板两个 Dock 身份。联合 App 快照入口通过本会话 `JOBS_FINDER_GUI_WAIT=1` 等待实际面板完全退出再清理快照；普通公开入口不等待面板生命周期。内部同步调用保持原标准输出／退出码协议，实际面板的 regular 策略、Dock 恢复、后台驻留与任务保护继续生效。

管理入口、原生面板和已安装联合 App 复用仓库现有 `icon.png`。多尺寸图标位于 [JobsFinderManager.icns](./【MacOS】AppDeployment.zsh/Resources/JobsFinderManager.icns)，随部署库交付并在 App 中配置 `CFBundleIconFile`；面板单独校验图标内容，图标变化时更新缓存 App，签名失败保留旧版本。运行无需图片外链，也不依赖源码目录中的原 PNG。资源从管理脚本和部署库的实际位置定位，兼容中文、空格、目录搬迁及非 UTF-8 语言环境；不修改现有语言环境。图标缺失或含链接时，日志同时列出准确的源图标与目标资源路径并停止部署。



导航：[目录与调用关系](#directory-and-caller) · [功能标识](#feature-identifiers) · [运行方式](#run-and-check) · [返回结果](#return-contract) · [日志与排查](#logs-and-troubleshooting)

```text
./
├── README.md                                # 本目录说明
├── 【MacOS】FinderManagerGUI.zsh/【MacOS】FinderManagerGUI.zsh                     # App 引导、启动终端页收尾与编译缓存
└── 【MacOS】ManageFinderExtensions.zsh/【MacOS】ManageFinderExtensions.zsh               # 内部管理编排、后台安装与卸载
```

| 文件或调用方 | 职责 |
| --- | --- |
| [面板源码](../管理面板/SelectFinderExtensionFeatures.swift) | 十八组复选框、逐项状态、活动指示、按已处理项计数的总进度与百分比、安装 / 卸载独立计时、可复制的实时日志。接受 `--action`、`--scope`、`--manager`；已提交计划不随勾选变动，关闭窗口直接退到 Dock（程序坞）及系统状态栏继续运行。 |
| [启动支持库](./【MacOS】FinderManagerGUI.zsh/【MacOS】FinderManagerGUI.zsh) | 从同名 App 后台启动，按需编译并原子替换缓存；缺源码或编译失败时弹出 GUI 错误并提供启动日志。自包含功能包随包携带同一支持库和 `ManagementPanel.swift`。 |
| [原管理入口](../【MacOS】🧩管理Finder扩展.command) | 只负责唤起独立 App 并结束启动脚本；不执行安装或卸载，随后精确关闭本次启动终端页。 |
| [内部管理器](./【MacOS】ManageFinderExtensions.zsh/【MacOS】ManageFinderExtensions.zsh) | 在面板内执行已确认的计划，校验范围、安装 / 更新或逐叶卸载，并输出各叶状态事件，不要求终端二次确认。 |

面板源码和词库已移到[管理面板](../管理面板/README.md)。管理器按自身位置寻找该目录，按需使用 `../work/SelectFinderExtensionFeatures` 作为备用编译缓存。联合 App 内部沿用平铺快照。

后台先校验系统命令、Xcode 与注册工具等公共环境；这些必要条件失败时停止本次任务。工程源码只在处理当前勾选的安装单元前检查：缺少该工程的 `.xcodeproj/project.pbxproj` 时，日志列出真实缺失路径，该单元所属的已选功能标记失败，其它有效安装单元继续构建和登记；最后仍以非零退出码报告存在失败。未勾选工程不参与此次源码检查；卸载不要求工程源码，但仍校验卸载所需的系统命令和对应管理入口。

## 二、<span id="feature-identifiers">功能标识与工程映射</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**总面板有 226 个可选功能，按用途分为 18 组。** 组名左侧复选框控制本组，底部「全选」复选框控制当前范围内的全部功能。默认空选，切换页签保留当前勾选。没有勾选时执行按钮置灰，回车无法提交。底栏固定显示，超高时仅中间功能列表滚动。源码获取与安装环境见[仓库 README](../README.md)。

暂存与提交的四项开关使用同一个[项目工具宿主](<../【MacOS】IDE 项目工具 ／ Git操作/README.md>)。提交说明允许留空。提交后需要推送时，回车推送，输入任意字符只保留本地提交。打开或复制远程地址时，未配置远端的工作树会先在终端引导写入 `origin`。

总面板按用途分组，`JobsIOSTools` 的十五项均可分别勾选，安装器将同包选项归并为一次工程构建。[**Git**](https://git-scm.com/) 工具包含三个建仓入口、一个独立的[配置 Git 过滤器](<../【MacOS】配置 Git 过滤器/README.md>)入口和十一个「🌿 Git操作」子菜单项。前三项在文件夹本层没有 `.git` 时显示，包括两种 [**GitHub**](https://github.com) 创建方式。已有仓库的「⏫ 仅push」和「🪆 加入父仓库」默认依次紧随「commit+push」，只在单选工作树根文件夹或右键其侧边栏目标时显示。“用 [**Sourcetree**](https://www.sourcetreeapp.com/) 打开”已移除，旧配置也不会显示，旧 ID 仅兼容卸载。“Git 提交回退”在 Terminal 选择远端快照 soft、历史 soft 或历史 hard；hard 必须精确输入 `YES`，安装器不执行回退。iOS 开发辅助工具组将以下两项相邻显示 `Pod Install`、`Pod Update`，实际命令仍为小写 `pod install` / `pod update`；构建清理、新建模拟器、终端运行与打包可分别勾选，该组另含 IPA 重签。Flutter 的六十三个可执行叶子菜单均单独勾选，统一映射到 `JobsFlutterTools`，只构建注册一次。旧 `flutter-tools` 标识兼容全部动作；旧打包与体检标识分别展开三平台、两种体检。

两个 GitHub 建仓入口都允许在仓库名提示处直接回车使用目标文件夹的实际名称，也可手动输入。「仅创建GitHub远程仓库」不改本地。「新建Git本地仓并同步」和「创建GitHub仓库并同步」在首次暂存前按需配置 Markdown 过滤器，并在暂存后校验。单独选择「配置 Git 过滤器」时，普通目录只预置文件，工作树根目录启用本仓驱动。

联合菜单默认按类型分段，只显示当前可用的项目。依次为新建（文件、快捷入口、三个建仓入口）→ 配置 Git 过滤器 → 新建模拟器 → 打开（README、项目官网、终端、IDE、DevEco）→ 修复模拟器 → 发送到、文件操作和更新 → Git、iOS、Flutter、前端及编程语言工具 → 磁盘、构建清理和永久删除。同类操作默认连续显示。手动调整时，同组的功能可以越过原来的类别边界。联合菜单先按完整清单确定相对位置，再过滤本次不显示的功能，保留原有层级。Flutter 的原有子组按全组成员中最靠前的功能定位，隐藏部分动作时其余操作的相对顺序保持稳定。 请从源码总面板选择「应用程序」路线更新联合菜单。仅调整排序后重新右键即可。识别规则和具体命令见[编程语言工具](../【MacOS】编程语言开发辅助工具/README.md)。

按 2026 年 12 月 21 日的[功能清单](../管理面板/SelectFinderExtensionFeatures.swift)统计，每个可勾选的功能 ID 计一项，分组开关与旧卸载标识不计入。

| 用途分组 | 选项数 |
| --- | --- |
| IDE 项目打开 | 3 |
| Git 工具 | 11 |
| 文件与通用工具 | 21 |
| Flutter 工具 | 63 |
| 编程语言（7 组） | 52 |
| 前端工具（5 组） | 51 |
| iOS 开发辅助工具 | 16 |
| 模拟器工具 | 5 |

| 分组 | 窗口文案 | 返回标识 | 安装工程 |
| --- | --- | --- | --- |
| 🦀 Rust | 工具链体检 | `language-rust-doctor` | `JobsLanguageTools` |
| 🦀 Rust | 拉取依赖 | `language-rust-fetch` | `JobsLanguageTools` |
| 🦀 Rust | 检查代码 | `language-rust-check` | `JobsLanguageTools` |
| 🦀 Rust | 调试构建 | `language-rust-build` | `JobsLanguageTools` |
| 🦀 Rust | 发布构建 | `language-rust-release` | `JobsLanguageTools` |
| 🦀 Rust | 运行项目 | `language-rust-run` | `JobsLanguageTools` |
| 🦀 Rust | 运行测试 | `language-rust-test` | `JobsLanguageTools` |
| 🦀 Rust | 检查格式 | `language-rust-fmt` | `JobsLanguageTools` |
| 🦀 Rust | 代码检查 | `language-rust-clippy` | `JobsLanguageTools` |
| 🦀 Rust | 生成文档 | `language-rust-doc` | `JobsLanguageTools` |
| 🦀 Rust | 清理构建产物 | `language-rust-clean` | `JobsLanguageTools` |
| ☕ Java | 工具链体检 | `language-java-doctor` | `JobsLanguageTools` |
| ☕ Java | 解析依赖 | `language-java-deps` | `JobsLanguageTools` |
| ☕ Java | 构建项目 | `language-java-build` | `JobsLanguageTools` |
| ☕ Java | 运行项目 | `language-java-run` | `JobsLanguageTools` |
| ☕ Java | 运行测试 | `language-java-test` | `JobsLanguageTools` |
| ☕ Java | 清理构建产物 | `language-java-clean` | `JobsLanguageTools` |
| 🐹 Go | 工具链体检 | `language-go-doctor` | `JobsLanguageTools` |
| 🐹 Go | 下载依赖 | `language-go-deps` | `JobsLanguageTools` |
| 🐹 Go | 构建项目 | `language-go-build` | `JobsLanguageTools` |
| 🐹 Go | 运行项目 | `language-go-run` | `JobsLanguageTools` |
| 🐹 Go | 运行测试 | `language-go-test` | `JobsLanguageTools` |
| 🐹 Go | 检查代码 | `language-go-vet` | `JobsLanguageTools` |
| 🐹 Go | 检查格式 | `language-go-fmt` | `JobsLanguageTools` |
| 🐹 Go | 整理依赖 | `language-go-tidy` | `JobsLanguageTools` |
| 🔷 C++ | 工具链体检 | `language-cpp-doctor` | `JobsLanguageTools` |
| 🔷 C++ | 配置构建 | `language-cpp-configure` | `JobsLanguageTools` |
| 🔷 C++ | 调试构建 | `language-cpp-build` | `JobsLanguageTools` |
| 🔷 C++ | 发布构建 | `language-cpp-release` | `JobsLanguageTools` |
| 🔷 C++ | 运行项目 | `language-cpp-run` | `JobsLanguageTools` |
| 🔷 C++ | 运行测试 | `language-cpp-test` | `JobsLanguageTools` |
| 🔷 C++ | 清理构建产物 | `language-cpp-clean` | `JobsLanguageTools` |
| 🔹 C | 工具链体检 | `language-c-doctor` | `JobsLanguageTools` |
| 🔹 C | 配置构建 | `language-c-configure` | `JobsLanguageTools` |
| 🔹 C | 调试构建 | `language-c-build` | `JobsLanguageTools` |
| 🔹 C | 发布构建 | `language-c-release` | `JobsLanguageTools` |
| 🔹 C | 运行项目 | `language-c-run` | `JobsLanguageTools` |
| 🔹 C | 运行测试 | `language-c-test` | `JobsLanguageTools` |
| 🔹 C | 清理构建产物 | `language-c-clean` | `JobsLanguageTools` |
| 💎 Ruby | 工具链体检 | `language-ruby-doctor` | `JobsLanguageTools` |
| 💎 Ruby | 安装依赖 | `language-ruby-deps` | `JobsLanguageTools` |
| 💎 Ruby | 检查依赖 | `language-ruby-check` | `JobsLanguageTools` |
| 💎 Ruby | 运行项目 | `language-ruby-run` | `JobsLanguageTools` |
| 💎 Ruby | 运行测试 | `language-ruby-test` | `JobsLanguageTools` |
| 💎 Ruby | 列出任务 | `language-ruby-tasks` | `JobsLanguageTools` |
| 🐍 Python | 工具链体检 | `language-python-doctor` | `JobsLanguageTools` |
| 🐍 Python | 创建虚拟环境 | `language-python-venv` | `JobsLanguageTools` |
| 🐍 Python | 安装依赖 | `language-python-deps` | `JobsLanguageTools` |
| 🐍 Python | 检查依赖 | `language-python-check` | `JobsLanguageTools` |
| 🐍 Python | 运行项目 | `language-python-run` | `JobsLanguageTools` |
| 🐍 Python | 运行测试 | `language-python-test` | `JobsLanguageTools` |
| 🐍 Python | 构建分发包 | `language-python-build` | `JobsLanguageTools` |
| 项目工具 | 打开 [**Git**](https://git-scm.com/) 远程地址 | `git_remote` | `JobsProjectTools` |
| 项目工具 | 复制 Git 远程地址 | `git_remote_copier` | `JobsProjectTools` |
| 独立扩展 | 复制绝对路径 | `path_copier` | `JobsPathCopier` |
| 独立扩展 | 更新开发环境（update） | `environment-update` | [JobsEnvironmentUpdater](../【MacOS】更新开发环境（update）/README.md) |
| 独立扩展 | 磁盘空间总览（附：磁盘清理） | `disk-space-info` | [JobsDiskSpaceInfo](../【MacOS】磁盘空间总览（附：磁盘清理）/README.md) |
| 独立扩展 | 导出 Mermaid 图 | `mermaid-export` | [JobsMermaidExporter](<../【MacOS】导出 Mermaid 图/README.md>) |
| 独立扩展 | 新建Git本地仓并同步 | `git-init` | [JobsGitInitializer](../【MacOS】新建Git本地仓并同步/README.md) |
| 独立扩展 | 仅创建GitHub远程仓库 | `github-create` | [JobsGitHubCreator](../【MacOS】仅创建GitHub远程仓库/README.md) |
| 独立扩展 | 创建GitHub仓库并同步 | `github-init-push` | [JobsGitHubSync](../【MacOS】创建GitHub仓库并同步/README.md) |
| 独立扩展 | 配置 Git 过滤器 | `git-filter` | [JobsGitFilter](<../【MacOS】配置 Git 过滤器/README.md>) |
| 独立扩展 | 打开 README.md | `open-readme` | [JobsReadmeOpener](<../【MacOS】打开 README.md/README.md>) |
| 独立扩展 | 打开项目官网 | `project-website` | [JobsProjectWebsite](../【MacOS】打开项目官网/README.md) |
| 独立扩展 | 查看文件指纹 Hash（SHA-256） | `file-hash` | [JobsFileHasher](<../【MacOS】查看文件指纹 Hash（SHA-256）/README.md>) |
| 独立扩展 | 隐藏 / 显示所选项目 | `file-visibility` | [JobsFileVisibility](<../【MacOS】隐藏 ／ 显示所选项目/README.md>) |
| 独立扩展 | 永久删除所选项目 | `permanent-delete` | [JobsPermanentDeleter](../【MacOS】永久删除所选项目/README.md) |
| 独立扩展 | 发送到外部磁盘或网络卷 | `send-to` | [JobsSendTo](../【MacOS】发送到外部磁盘或网络卷/README.md) |
| 独立扩展 | 创建脚本快捷入口 | `command-shortcut-create` | [JobsCommandShortcutCreator](../【MacOS】创建脚本快捷入口/README.md) |
| 独立扩展 | 新建文件 | `file-create` | [JobsFileCreator](../【MacOS】新建文件/README.md) |
| 独立扩展 | 授予执行权限（chmod +x） | `run-authorize` | `JobsRunAuthorizer` |
| 独立扩展 | 移除执行权限（chmod -x） | `run-revoke` | `JobsRunAuthorizationRevoker` |
| 桌面工具 | 显示 / 隐藏文件 | `hidden-files-toggle` | `JobsDesktopTools` |
| 项目工具 | 用 [**Xcode**](https://developer.apple.com/xcode) 打开项目 | `xcode_opener` | `JobsProjectTools` |
| 项目工具 | 用 [**Visual Studio Code**](https://code.visualstudio.com/) 打开项目，窗口写作 `VSCode` | `vscode_opener` | `JobsProjectTools` |
| 项目工具 | 用 [**Android Studio**](https://developer.android.com/studio?hl=zh-c) 打开项目 | `android_studio_opener` | `JobsProjectTools` |
| 旧标识 | 安装/切换 Flutter SDK（[**FVM**](https://fvm.app/)） | `flutter_version_manager` | `JobsFlutterVersionMgr`（安装转交 `JobsFlutterTools`） |
| 项目工具 | 拉取 Git 到最新 | `git-pull` | `JobsProjectTools` |
| 项目工具 | [仅add](../【MacOS】仅add/README.md) | `git-add` | `JobsProjectTools` |
| 项目工具 | [add+commit](../【MacOS】add+commit/README.md) | `git-add-commit` | `JobsProjectTools` |
| 项目工具 | [add+commit+push](../【MacOS】add+commit+push/README.md) | `git-add-commit-push` | `JobsProjectTools` |
| 项目工具 | [commit+push](../【MacOS】commit+push/README.md) | `git_empty_commit_push` | `JobsProjectTools` |
| 项目工具 | [仅push](../【MacOS】仅push/README.md) | `git-push` | `JobsProjectTools` |
| 项目工具 | [加入父仓库](../【MacOS】加入父仓库/README.md) | `git-add-to-parent` | `JobsProjectTools` |
| 项目工具 | Git 提交回退 | `git-rollback` | `JobsProjectTools`；资源来自 `JobsGitRollback` |
| 旧标识 | 提取 Flutter 第三方依赖 | `flutter-dependency-extract` | `JobsFlutterDependencyExtractor`（安装转交统一包） |
| 旧标识 | 查看当前 Flutter SDK 版本 | `flutter_sdk_version` | `JobsFlutterSdkInspector`（安装转交统一包） |
| 旧标识 | Flutter打包 | `flutter-package` | `JobsFlutterPackager`（安装转交统一包） |
| Flutter 子功能 | 从终端运行 Flutter 项目 | `flutter-run` | `JobsFlutterTools` |
| 旧标识 | Flutter 项目体检 | `flutter-doctor` | `JobsFlutterDoctor`（安装转交统一包） |
| Flutter 子功能 | Flutter 自动化生产代码 | `flutter-codegen` | `JobsFlutterTools` |
| 独立扩展 | 新建 [**iOS**](https://developer.apple.com/ios/) 模拟器 | `ios-simulator-create` | `JobsDesktopTools` |
| 独立扩展 | 新建 [**Android**](https://developer.android.com/) 模拟器 | `android-simulator-create` | `JobsDesktopTools` |
| 独立扩展 | Android 模拟器检测与修复 | `android-simulator-repair` | `JobsDesktopTools` |
| 独立扩展 | 新建 Harmony 模拟器 | `harmony-simulator-create` | `JobsDesktopTools` |
| 独立扩展 | Harmony 模拟器检测与修复 | `harmony-simulator-repair` | `JobsDesktopTools` |
| 项目工具 | 配置 Git 动态代理 | `git-proxy-configure` | `JobsProjectTools` |
| Terminal 内含 | 用终端打开 | `terminal_open` | `JobsTerminalOpener` |
| Terminal 内含 | 📄 用终端查看文件内容；仅单个普通文件，超过阈值须在终端输入 `YES` | `file_content` | `JobsTerminalOpener`；内部动作 `file-content` |
| Terminal 内含 | 🧩 合并分卷；完整选择同目录同组分卷 | `file_merge` | `JobsTerminalOpener`；内部动作 `file-merge` |
| Terminal 内含 | ✂️ 拆分文件；单个普通文件 | `file_split` | `JobsTerminalOpener`；内部动作 `file-split` |
| iOS 开发辅助工具 | Pod Install，在 Terminal 直接执行 `pod install` 安装项目 [**CocoaPods**](https://cocoapods.org/) 依赖 | `pod_install` | `JobsIOSTools`；内部动作 `ios-pod-install` |
| iOS 开发辅助工具 | IPA 免编译重签 | `ipa-resign` | `JobsIPAResigner` |
| Flutter 子功能 | SDK、依赖、打包、体检、修复、清理维护，逐项见下表 | `flutter-<动作>` | `JobsFlutterTools` |
| Terminal 内含 | 清理 Android / OpenHarmony 构建产物；仅 Flutter、Android、OpenHarmony 工程文件夹及内部空白菜单 | `clean_build_artifacts` | `JobsTerminalOpener` |
| Terminal 内含 | 更新代码地图（`.codegraph`），使用 [**CodeGraph**](https://github.com/colbymchenry/codegraph) | `codegraph_bootstrap` | `JobsTerminalOpener` |
| iOS 开发辅助工具 | 清理 iOS/Xcode 构建产物 | `ios-clean-build-artifacts` | `JobsIOSTools` |
| iOS 开发辅助工具 | 🔓 PIF解锁 | `ios-pif-unlock` | `JobsIOSTools` |
| iOS 开发辅助工具 | 新建 iOS 模拟器 | `ios-create-simulator` | `JobsIOSTools` |
| iOS 开发辅助工具 | 从终端运行 iOS 项目 | `ios-run-project` | `JobsIOSTools` |
| iOS 开发辅助工具 | 打包 iOS 项目 | `ios-package-project` | `JobsIOSTools` |
| iOS 开发辅助工具 | 禁用 CocoaPods 构建沙盒 | `ios-disable-sandbox` | `JobsIOSTools` |
| iOS 开发辅助工具 | 安装 CocoaPods | `ios-install-cocoapods` | `JobsIOSTools` |
| iOS 开发辅助工具 | CocoaPods 源：CDN → GitHub | `ios-pods-source-github` | `JobsIOSTools` |
| iOS 开发辅助工具 | 提取项目所有 Pod 相关文件 | `ios-extract-pods` | `JobsIOSTools` |
| iOS 开发辅助工具 | Pod Update | `ios-pod-update` | `JobsIOSTools` |
| iOS 开发辅助工具 | 查询 Xcode 工程依赖关系 | `ios-xcode-dependencies` | `JobsIOSTools` |
| iOS 开发辅助工具 | 更新 CocoaPods 本地仓库 | `ios-pod-repo-update` | `JobsIOSTools` |
| iOS 开发辅助工具 | 检查本地 Pod 能否编译（仅同层 `.podspec`） | `ios-pod-build-check` | `JobsIOSTools` |
| iOS 开发辅助工具 | 安装 / 升级 JobsCodeSnippets | `ios-code-snippets` | `JobsIOSTools`；固定处理当前用户 Xcode 代码片段目录，所选工程只用于菜单资格校验 |

Flutter 子功能安装取现有配置与本次选择的并集，卸载只减去所选动作；配置保存在当前用户应用支持目录 `JobsFinderExtensions/flutter-tools-features.conf`，每次新建右键菜单及点击都会校验；没有选中 Flutter 时保留现有安装。独立 Flutter 管理入口同样打开受限范围的原生面板，可逐项勾选，不再使用终端 fzf 选择操作。管理窗口默认空选，不从旧配置自动勾选。

| Flutter 子菜单功能 | 窗口返回标识 | 配置动作 |
| --- | --- | --- |
| 一键配置 Flutter 项目 | `flutter-project-setup` | `project-setup` |
| 从终端运行 Flutter 项目 | `flutter-run` | `run` |
| 拉取 Flutter 第三方依赖 | `flutter-pub-get` | `pub-get` |
| 提取 Flutter 第三方依赖 | `flutter-extract` | `extract` |
| 导入 Flutter 第三方依赖 | `flutter-import-dependencies` | `import-dependencies` |
| 查看当前 Flutter 项目的 SDK 版本 | `flutter-sdk-version` | `sdk-version` |
| 安装 / 切换 Flutter SDK 版本 | `flutter-sdk-manage` | `sdk-manage` |
| 安装 / 切换 Flutter@OpenHarmony SDK | `flutter-ohos-sdk-manage` | `ohos-sdk-manage` |
| 安装 / 切换 Java 环境 | `flutter-java-manage` | `java-manage` |
| 下载 Gradle 插件 | `flutter-gradle-download` | `gradle-download` |
| Flutter 自动化生产代码 | `flutter-codegen` | `codegen` |
| 打包 iOS | `flutter-package-ios` | `package-ios` |
| 打包 Android | `flutter-package-android` | `package-android` |
| 打包 OpenHarmony | `flutter-package-ohos` | `package-ohos` |
| 原生 Flutter 项目体检 | `flutter-native-doctor` | `native-doctor` |
| OpenHarmony Flutter 环境体检 | `flutter-harmony-doctor` | `harmony-doctor` |
| 修复 Android SDK / platforms 缺失 | `flutter-repair-android` | `repair-android` |
| 修复 Flutter 项目中文路径 | `flutter-repair-imports` | `repair-imports` |
| 修复 Flutter 插件 namespace | `flutter-repair-namespace` | `repair-namespace` |
| 修复 Dart 相对 import 为 package 引用 | `flutter-repair-package-imports` | `repair-package-imports` |
| 清理当前 Flutter 项目构建产物 | `flutter-clean-build-artifacts` | `clean-build-artifacts` |
| 依赖与缓存维护 | `flutter-maintenance` | `maintenance` |

[Flutter清理维护](<../【MacOS】Flutter 工具/README.md#maintenance>) 沿用表中最后两个安装选项。第一个控制单独执行 `flutter clean` 的入口，第二个控制其余 15 项。Finder 直接显示各操作，安装配置仍兼容旧动作 ID。

选择器不判断目标项目是否满足各项右键功能的条件，也不会执行 Pod、Flutter、代码地图、Git 推送、运行授权、代理配置或模拟器创建。各工程负责运行时检查与实际动作；模拟器检测修复只处理模拟器，安装菜单不运行诊断、卸载或容量修改。Finder 右键单个普通文件时，无执行位显示“添加执行权限（chmod +x）”，有任意执行位显示“移除执行权限（chmod -x）”。点击时复核状态，Terminal 确认后执行，权限变更范围受 `umask` 影响。目录、目录包、符号链接、多选、空白处或权限无法读取时隐藏这两项。“新建 iOS 模拟器”“新建 Android 模拟器”“Android 模拟器检测与修复”“新建 Harmony 模拟器”和“Harmony 模拟器检测与修复”由同一个 `JobsDesktopTools` 聚合扩展承载、按叶启停，仅在系统桌面空白处使用，无须 Flutter 项目。Git 代理配置现行入口位于“Git操作”，点击后才打开配置流程，菜单安装和登记不执行代理业务。Android 入口使用本机 SDK、Java / JBR 与架构匹配系统映像，安装选择器不安装或接受这些组件的许可证。Harmony 创建入口要求 Mac ARM 与官方 Emulator 创建能力，缺工具从 SDL 补齐，缺镜像由官方 CLI 下载，许可原文展示后由本人回车同意；安装选择器不创建实例或接受许可。Harmony 检测修复入口只使用已有工具，按实例启动或冷启动；失效 SDK 路径先完整备份再修复，操作均在业务终端确认。详见[仓库功能说明](../README.md)与 [Android 工程依赖](<../【MacOS】新建 Android 模拟器/README.md>)。

“Flutter打包”已归入统一的 `JobsFlutterTools` 安装单元，仅在真实 Flutter 项目根目录显示；Finder 子菜单选择 iOS / Android / OpenHarmony，Terminal 仅选择 Android APK / AAB 或鸿蒙 HAP / APP。安装选择器不检查或安装鸿蒙 SDK，工具链与平台检查由[打包业务脚本](../【MacOS】Flutter打包/Scripts/README.md)负责。

“显示 / 隐藏文件”是 `JobsDesktopTools` 聚合包中的独立叶，标识为 `hidden-files-toggle`，仅在系统桌面和任意文件夹空白处出现；点击直接反转当前用户 Finder 的显示偏好并刷新 Finder，不打开 Terminal。安装器通过 `--initialize-finder-extension` 初始化宿主，不切换显示状态；卸载仅移除菜单。详见 [独立功能说明](<../【MacOS】显示 ／ 隐藏文件/README.md>)。

“更新开发环境（update）”由独立 [JobsEnvironmentUpdater](../【MacOS】更新开发环境（update）/README.md) 承载，标识 `environment-update`，位于“文件与通用工具”。仅系统桌面空白右键显示“🔄 更新开发环境（update）”；点击新建 Terminal 会话运行 App 内完整原脚本及 `_lib/` 依赖，不追加 `-t`，显示绿色自述，按空回车后开始维护，收尾汇总未完成项。总面板与单项面板均默认空选，安装／更新和卸载只管理菜单，不执行升级或删除已有工具。来源副本及验证边界见[资产盘点](../../.项目相关报告/右键菜单顺序资产盘点.md#environment-update)。

“磁盘空间总览（附：磁盘清理）”由独立 [JobsDiskSpaceInfo](../【MacOS】磁盘空间总览（附：磁盘清理）/README.md) 承载，标识 `disk-space-info`；在文件、文件夹、多选、背景及侧边栏右键中显示汇总容量和两位小数百分比；点击经宿主打开独立 Terminal 的随包清理脚本。Xcode 六组先行选择，随后旧 clean 六类仅大写 YES 执行；菜单生成和安装初始化不清理。

「🧜 导出 Mermaid 图」由 [JobsMermaidExporter](<../【MacOS】导出 Mermaid 图/README.md>) 提供。系统桌面空白处打开终端选择文件或目录，右键一个或多个 Markdown 文件直接带入全部路径。普通文件夹背景和混选隐藏。输出位置默认为系统桌面。

「📖 打开 README.md」由独立 [JobsReadmeOpener](<../【MacOS】打开 README.md/README.md>) 提供。在「文件与通用工具」勾选此项即可安装或卸载。对单个文件夹、侧边栏文件夹或普通文件夹背景，仅检查直属的普通文件 `README.md`，点击后用默认应用打开。

「🏠 打开项目官网」由 [JobsProjectWebsite](../【MacOS】打开项目官网/README.md) 提供。右键只检查直属的 `.官网` 或 `官网` 目录，点击时再检查首页。默认打开本地页面，选「远程官网」才会访问 GitHub Pages。

“🔎 查看文件指纹 Hash（SHA-256）”由独立 [JobsFileHasher](<../【MacOS】查看文件指纹 Hash（SHA-256）/README.md>) 承载，标识 `file-hash`；任意单个普通文件可用，新 Terminal 显示 SHA-256 并复制纯摘要，失败不改剪贴板；目录、符号链接、多选与空白隐藏。总面板及单项入口均可独立安装 / 卸载。

“创建脚本快捷入口”由独立 `JobsCommandShortcutCreator` 承载，标识 `command-shortcut-create`，位于“文件与通用工具”。仅合法 `.command` 同名脚本包显示，名称确认后在同级排他创建相对路径转发脚本并由 Finder 定位；不执行源脚本，不覆盖已有对象。安装及卸载只管理本项扩展，业务窗口与管理面板支持十语，业务窗口沿用原有三种主题，管理面板提供四种主题。详见[功能说明](../【MacOS】创建脚本快捷入口/README.md)。

“📃 新建文件…”由独立 `JobsFileCreator` 承载，标识 `file-create`，在“文件与通用工具”分组单独勾选；桌面和普通文件夹背景提供菜单，选中项、工具栏和侧边栏不显示。宿主弹出原生文件名输入框，默认 `未命名.txt`；确认后排他创建零字节文件并由 Finder 定位，取消不写入，遇到同名文件、目录或符号链接不覆盖。安装和初始化仅登记菜单，不创建文件；Windows 不增加该功能。详见[新建文件说明](../【MacOS】新建文件/README.md)。

该功能首次安装若出现“构建成功，但扩展一直未登记”，总管理器在后台初始化宿主后最多补一次精确路径的 PlugInKit 登记，再核验启用状态；仅重新发送启用命令不能补回缺失的记录。恢复失败仍标记本项失败，其它已成功的功能保留。

## 三、<span id="run-and-check">运行方式与执行边界</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

### <span id="jobs-toc-heading-5" data-jobs-toc="v2">3.1、通过总管理器选择安装或卸载 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

1、双击原[根管理脚本](../【MacOS】🧩管理Finder扩展.command)，终端仅唤起独立 GUI 后结束，本次启动页自动关闭，后续操作全部在 GUI。也可直接打开同名[根管理 App](../【MacOS】🧩管理Finder扩展.app)。后台按需编译面板，默认完整功能清单且空选；已有交互 Shell 中手工调用保留原工作会话。

2、选择安装／更新或卸载，再勾选一项或多项。总面板勾选组名左侧复选框即可选中本组，取消勾选即清空本组。底部「全选」同样操作当前范围内的所有功能。部分选中时显示短横线，点击会全选。计数即时更新，已提交的任务保留原选择，空选时禁用执行。切换操作保留全部已勾选功能。

3、点击操作按钮后留在面板内后台执行，不要求二次确认。每项显示等待中、安装中 / 卸载中、成功、失败或“未安装，无需卸载”；同工程叶子共同执行、工程只构建一次。总进度按已处理项 / 本次所选项显示计数和百分比；成功、失败和所选位置未安装均计入已处理，等待中和执行中不计入；“未安装，无需卸载”单独计数，不冒充删除成功，100% 只表示已处理完本次计划。安装 / 更新、卸载和独立清理分别计时，只在当前面板会话内保留。首次执行前隐藏用时。点击执行时只重置当前操作的计时，后台任务全部结束或启动失败时停止计时，显示对应的总用时。总面板状态区贴近分组右侧，状态文字右对齐，图标与活动指示器共用固定列并垂直居中；安装成功以独立绿色对勾图标和绿色“安装成功”文字显示。切换操作会显示该操作已有的耗时。编译阶段只显示单项活动状态，不估算当前项内部百分比。卸载按叶减去配置，最后一项才移除共享扩展。

卸载先核对本次所选位置，未安装时保留另一位置及共享配置，灰色显示“未安装，无需卸载”；路径是符号链接、被普通文件占用或 App 身份不符则明确失败，不按未安装处理。实际执行按共享 App 安装单元编排，各子进程退出码在管道结束后立即取回；某个共享单元失败只说明一次原始错误并关联其所选菜单，日志同时列安装单元数与菜单数，避免将一处 App 注销失败看成几十个不同故障。一般错误继续处理其它单元，失败保持最终非零退出码；遇到 App 管理／目录权限阻断（退出码 `77` 或专用阻断控制文件）时，保留此前成功和无需卸载的结果，只将当前单元标失败，后续单元显示“未执行”，暂停继续卸载并展示权限检查入口。

4、面板底部实时合并标准输出与错误输出，支持中文、无换行进度、文本选择、`⌘C`、复制日志及日志文件定位。拖动日志上方的横向分隔条可调整高度，窗口也可调整大小；功能列表和日志分别滚动，上下区域保留最小高度，操作按钮始终可用。日志右键提供“全选”，也可用 `⌘A` 全选；拖动不会清空日志或改变功能勾选。可关闭“自动滚动”查看历史；安装 / 更新或卸载运行中禁用切换、勾选和重复执行，关闭入口仍可用并直接退到 Dock（程序坞）及系统状态栏。结束后保留结果并可再次操作；选择后台或退出不会自行开始安装／卸载，编译缓存和启动日志仍会保留。

总面板的红色窗口关闭按钮、`⌘Q` 和应用退出请求共用同一规则。空闲时的确认标题居中，简体中文说明为「退到系统状态栏？还是完全退出安装／卸载面板？」，使用较小的灰色字体。「退到后台」「完全退出」「取消」三个按钮具有相同的可见宽度、高度和圆角。「完全退出」为红底白字，默认选择「退到后台」，取消或按 Esc 保留原窗口。安装、卸载或构建清理未结束时直接隐藏窗口并在 Dock（程序坞）及系统状态栏驻留。状态项复用随包应用图标，菜单可显示原面板及当前状态。忙碌时禁用「完全退出」，执行退出动作时再次核验空闲。后台继续接收日志与计时，任务完成仍驻留供查看。驻留选择仅本次会话有效，重复启动原入口会恢复同一面板的原窗口，保留选区、任务和日志。完全退出后可重新开始会话。只返回选择结果、未传 `--manager` 的内部兼容选择器保持原关闭返回约定。[总面板控件资产盘点](../../.项目相关报告/大前端右键工具资产盘点.md#macos-manager-selection-controls)

面板使用普通窗口层级和应用事件循环，不置顶；切换到其它应用时可被遮挡，后台任务及日志仍继续更新。

窗口最小宽度同时容纳完整进度说明、日志标题及右侧工具按钮；单功能范围也保留这些内容的显示空间。

### <span id="jobs-toc-heading-6" data-jobs-toc="v2">3.2、只预览选择窗口 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

需要检查窗口与返回值时，在本 `README.md` 所在目录执行：

```shell
/usr/bin/xcrun swiftc -O ../管理面板/SelectFinderExtensionFeatures.swift \
  -o "${TMPDIR:-/tmp/}SelectFinderExtensionFeatures" &&
"${TMPDIR:-/tmp/}SelectFinderExtensionFeatures" \
  --action uninstall \
  --scope git-pull,flutter-run
```

该命令需要本机图形桌面与 AppKit 可用，会激活原生窗口并等待点击按钮。它只将结果写到终端，不安装扩展，也不持久化勾选；没有桌面的自动化任务不应使用此方式验证。选择器自身不需要网络或额外第三方依赖。

### <span id="jobs-toc-heading-7" data-jobs-toc="v2">3.3、只做编译检查 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

以下命令不弹出选择窗口，也不调用安装器。编译产物保存在系统临时目录，命令结束后清理：

```shell
(
  selector_check_dir="$(/usr/bin/mktemp -d)" || exit 1
  trap '/bin/rm -f "$selector_check_dir/selector"; /bin/rmdir "$selector_check_dir"' EXIT
  /usr/bin/xcrun swiftc \
    -O ../管理面板/SelectFinderExtensionFeatures.swift \
    -o "$selector_check_dir/selector"
)
```

编译检查不能替代真实窗口布局、按钮点击或 Finder 扩展安装验收。

在本目录执行以下命令，可在隔离 Shell 与临时目录核对选择标识、工程完整性检查和安装 / 卸载映射；不会构建或注册扩展：

```shell
ruby ../Tests/FlutterInstallerIntegrationTests.rb/FlutterInstallerIntegrationTests.rb
ruby ../Tests/AndroidSimulatorInstallerIntegrationTests.rb/AndroidSimulatorInstallerIntegrationTests.rb
ruby ../Tests/IOSToolsInstallerIntegrationTests.rb/IOSToolsInstallerIntegrationTests.rb
ruby ../Tests/FinderFeatureSelectionTests.rb/FinderFeatureSelectionTests.rb
ruby ../Tests/FinderManagerPanelTests.rb/FinderManagerPanelTests.rb
ruby ../Tests/TerminalFeaturePanelTests.rb/TerminalFeaturePanelTests.rb
ruby ../Tests/FileCreatorInstallerIntegrationTests.rb/FileCreatorInstallerIntegrationTests.rb
ruby ../Tests/FinderManagerPreflightTests.rb/FinderManagerPreflightTests.rb
```

[主题与语言隔离验证](../Tests/PanelPreferencesTests.rb/README.md) 使用原生控件和临时偏好域核对选项、保存与恢复、系统语言识别及切换后的状态保留，不修改系统主题或语言。

`FinderManagerPreflightTests.rb` 只使用临时工程存在性夹具和假业务，覆盖未选工程缺失、所选共享工程多叶失败、全选时单工程缺失后继续、全局必要环境失败及无源码卸载；不会调用真实构建、登记、卸载或重启 Finder。

### 3.4、<span id="分组、排序与面板状态">分组、排序与面板状态</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**调整组内顺序**　组标题末尾的「✍️ 编辑」与「✅ 完成」按当前语言等宽显示。点「✍️ 编辑」后，行尾的选择状态和圆框换成浅绿色 ↑ 和浅黄色 ↓。点一次移动一格，也可拖动整行到本组内的插入位置。每组只有首行不能上移、末行不能下移。中间各行都可以双向移动，也可以越过默认的新建、打开等类别边界。点「✅ 完成」恢复勾选，已选择显示蓝字，未选择显示灰字。调整不会改变勾选，也不能把功能拖进其他组。「自动滚动」紧跟「实时日志（可选择文字并复制）」标题。

每次移动都会原子更新 `~/Library/Application Support/JobsFinderExtensions/feature-order.conf`，每行一个功能 ID，保留未选项、当前范围之外的条目和其他组。拖动组标题只调整面板布局。分组及行顺序均与任务执行进度分开保存。

**面板与状态**　主标题为“自定义Finder右键菜单”（繁体：自定義Finder右鍵菜單，英文：Customize Finder Context Menu）。总面板的逐项状态靠分组卡片右侧，文字右对齐，图标与活动指示器共用固定列。复选框、组名、「已选」计数及拖动手柄同排显示在卡片底色之外的上方。「已选」计数即时更新，分组滚动置顶时仍可勾选、拖动。分组可以同列排序或跨列移动，布局保存在当前用户偏好中。窄窗按布局顺序显示为单列。拖动和切换主题、语言或页签保留功能勾选、执行状态和日志。[总面板控件资产盘点](../../.项目相关报告/大前端右键工具资产盘点.md#macos-manager-selection-controls)

**功能搜索与分组标题**　右上角的搜索框按当前界面语言查找标题中的连续文字。结果列表在搜索框下方 10 点展开，两侧对齐，下拉和原条目同步显示黄底标记。点击结果或按方向键和回车会定位到原条目，查询随窗口保留，清空输入即移除高亮。蓝色标题条与功能卡片等宽。点击标题条或复选框全选或清空本组时，文件夹开合、显示器白屏点亮或黑屏熄灭、Flutter 蝴蝶和鸿蒙鸟扇翅、RN 标志和 Web 地球旋转。六点手柄负责拖动并与下方状态圆右侧对齐。[面板资产盘点](../../.项目相关报告/管理面板日志资产盘点.md#panel-feature-search)

### 3.5、<span id="外观、日志与后台任务">外观、日志与后台任务</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**主题与语言：** 面板右上角可选择“跟随系统 / 黑夜 / 白天 / 液态玻璃”和“简体中文 / 繁体中文 / 藏文 / 英文 / 日文 / 法文 / 西班牙文 / 德文 / 俄罗斯文 / 韩文 / 跟随系统”，默认均为“跟随系统”。主题和语言下拉入口紧凑显示，当前文字居中；窄窗无法与标题同排时，工具组移至标题下一行并保持右对齐。选择后即时更新并保存，下次打开自动恢复；总面板、随包面板及联合 App 内置面板共用当前用户设置。切换保留勾选、安装 / 卸载任务、进度与日志；界面功能名称、状态和对话框按所选语言显示，后台工具原始日志保留原文。选择“跟随系统”语言时，面板在收到系统区域变更通知或窗口重新激活时重新读取语言。 偏好保存在当前用户的 `com.jobs.finderextensions.managementpanel.preferences` 域：`theme` 为 `system` / `dark` / `light` / `liquidGlass`，`language` 为 `system` / `zh-Hans` / `zh-Hant` / `bo` / `en` / `ja` / `fr` / `es` / `de` / `ru` / `ko`；不会写入工程或修改系统主题与语言。藏文使用系统 Kailasa / Kokonor 字体；长状态与执行汇总按窗口宽度换行，保留完整字符。七种新增语言的标准词库为 [ManagerPanelTranslations.json](../管理面板/ManagerPanelTranslations.json)，同内容嵌入 Swift 及随包快照，分发产物不依赖源码绝对路径。

“跟随系统”和“液态玻璃”随系统明暗变化，“白天”和“黑夜”固定外观。当编译工具链支持时，[**MacOS**](https://www.apple.com/macos/) 26 及以上使用 `NSGlassEffectView`，其他环境使用 `NSVisualEffectView` 毛玻璃。开启“降低透明度”或“增强对比度”时，面板改用不透明背景。

**任务用时**　右上角以绿色大号数字显示用时，每秒刷新。计时从 `0` 开始，不足一分钟只显示秒，如 `9`。满一分钟显示分秒，如 `1:05`、`31:29`。满一小时显示时分秒，如 `1:00:05`，超过一天仍累计小时，如 `25:01:01`。窄窗自动调整布局。底部显示进度和结果，不重复显示用时。详见[计时与液态玻璃主题的实现及验证](../../.项目相关报告/管理面板日志资产盘点.md#panel-elapsed-glass)。

### 3.6、<span id="安装选项与清理">安装选项与清理</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**安装位置参数：** 总 worker 与单功能 worker 接受 `--install-location build|applications`，非交互调用默认 `build`。GUI 首次打开默认使用应用程序中的联合 App，并勾选安装成功后清理；显式参数或环境设置优先，用户可在面板手动取消。GUI 将“使用「应用程序」文件夹安装 / 卸载”的勾选状态作为明确参数传入，执行期间锁定该选择。不勾选时登记本地构建目录，勾选后通过[部署库](./【MacOS】AppDeployment.zsh/README.md)将完整签名功能模块收进 `/Applications/Jobs自定义右键菜单.app` 再登记；构建器始终写原来的构建目录。缺少目录写权限、同名 App 身份不符、复制或签名校验失败均报告失败，不隐式切回另一位置。

可选布尔参数 `--cleanup-build-products` 仅接受 `--action install --install-location applications`，其它组合在业务前报错。非交互 worker 默认不清理；GUI 首次打开默认勾选应用程序路线与安装成功后清理，用户可手动取消。UI 仅在应用程序安装模式显示自动清理选项，切换到卸载时隐藏但保留当前清理选择，返回安装时恢复；切换至构建目录才清空，切回应用程序路线不恢复旧勾选。文件事务提交后才核验并清理该模块本轮 DerivedData；普通清理错误沿既有策略记入日志并保留已提交 App，不回滚联合 App。全部本轮提交、可选构建清理和最终刷新完成后，还须通过登记稳定核验，才报告安装成功。

安装 / 更新切换登记位置而保留其它位置文件；卸载只处理本次位置，缺失副本不改另一位置的功能配置。共享宿主最后一叶移除后才注销并删除该模块，联合 App 中最后一个模块移除后才删除 `Jobs自定义右键菜单.app`。原有 SDK、业务文件与源码不删除。未使用 `--manager` 的旧选择预览模式保持原计划格式，不提供位置复选框。


**卸载与清理**　在总面板选择「应用程序」路线，卸载进行中可直接点「🧹 清除构建产物」，也可以先改选要清理的功能。正在卸载的范围不会改变。先启动独立清理时，也可切到「卸载」页提交卸载。两项都提交后，「安装 / 更新」页显示清理进度，「卸载」页显示卸载进度。卸载占用联合 App 时清理会等待，完成后自动核验再清理。两项分别保留日志、结果和用时，全部结束后才能安装、更新或更换部署位置。

**独立清理与停止：** 安装位置与安装后自动清理两个复选框紧邻排列，窄窗按需换行；红色“🧹 清除构建产物”按钮位于底部主操作按钮右侧，安装 / 更新和卸载两种模式保持一致。独立清理按钮在构建目录和应用程序路线均显示；仅应用程序路线可在安装 / 卸载页签单独清理当前勾选功能，不要求重新安装，没有勾选、正在安装或已在清理时禁用。“安装成功后清除此轮构建产物”复选框仅在应用程序安装模式出现，首次打开默认勾选，可手动取消。构建目录路线隐藏并清空自动清理复选框，独立清理按钮保持显示但禁用，避免清除正在使用的产物。清理须核验已安装联合 App、精确扩展登记与来源占用，失败保留运行功能，不清理源码或其它模块。

安装中原操作按钮改为“停止安装”。点击只请求完成当前共享 App 安装单元后停止，不终止其编译、签名、登记或回滚；后续单元标记“未执行”，不计失败或已完成百分比。同一共享 App 的叶功能一起提交。取消退出码 `129`／`130`／`143` 原样停止，取消后不开始登记修复或下一个安装单元；面板的“完成当前单元后停止”请求与此取消语义分别处理。清理使用独立计时，不覆盖安装或卸载耗时。

**App 管理授权：** 源码目录优先启动 `管理面板/JobsFinderManager.app`，备用编译入口使用缓存中的 `Jobs右键菜单管理面板.app`。若 macOS 拒绝修改联合 App，面板显示授权入口并停止后续安装；在“系统设置 → 隐私与安全性 → App 管理”中添加 / 启用实际负责的管理面板后重试。此权限用于允许 App 更新或删除其它 App，参见 [Apple 官方说明](https://support.apple.com/en-au/guide/mac-help/mchl211c911f/mac)。普通目录可写不能替代此授权，不使用提权运行整个安装器或修改 TCC 数据库。

## 四、<span id="return-contract">返回结果与调用流程</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 用户操作或异常 | 选择器结果 | 管理器行为 |
| --- | --- | --- |
| 安装 / 更新，至少一项 | 后台启动 `--non-interactive --action install --features ID,...` | 按工程安装并合并功能，面板实时更新 |
| 卸载，至少一项 | 后台启动 `--non-interactive --action uninstall --features ID,...` | 只移除这些叶子，保留兄弟 |
| 空选 | 执行按钮置灰，回车不能提交 | 等待重新勾选或取消 |
| 切换操作 | 保留勾选，留在面板 | 更新操作按钮与状态，点击前不执行 |
| 全选后确认 | 当前 `--scope` 内全部叶子；省略范围时为 226 项 | 点击管理按钮后直接按计划执行 |
| 执行前取消或关闭窗口 | `__CANCELLED__` | 正常退出，不执行功能操作 |
| 执行中关闭或 `⌘Q` | 拒绝关闭 | 等待当前任务结束，不强杀安装事务 |
| 选择器失败 | 非零退出码 | 停止并保留失败码 |
| `__NONE__` 或空文本 | 防御性未选择结果 | 正常退出 |
| 非法参数、操作或范围 | 标准错误说明，进程退出 2 | 不打开窗口，不产生计划 |
| 未知返回标识或范围外 ID | 校验失败 | 立即停止 |
| 所选工程缺少 `project.pbxproj` | 对应安装单元的叶子失败事件 | 记录真实缺失路径，继续其它已选有效工程；任务以非零码报告部分失败 |

未传 `--manager` 的兼容选择预览模式只返回计划。例如安装“用 Xcode 打开项目”和“用终端打开”，或仅卸载 Git 拉取，标准输出分别为：

```text
install|xcode_opener,terminal_open
uninstall|git-pull
```

面板参数为 `--action install|uninstall`（默认安装，可在面板切换）、`--scope ID,...`（仅显示范围内选项）、`--install-location build|applications`（管理面板默认应用程序路线；不启用后台管理的旧选择器默认构建目录）和 `--manager /管理脚本绝对路径`（启用后台执行）。未知值、空范围、不可读取脚本和缺参数值均停止。不传 `--manager` 时只返回计划，单独预览不会安装或卸载。worker 用独占行 `JOBS_MANAGER_EVENT<TAB>叶ID<TAB>running|succeeded|failed|not-installed|skipped<TAB>说明` 报告状态；未收到完成事件而提前退出的项目按失败显示。安装单元文件已部署时仍保持待核验状态，不提前发送 `succeeded`。

安装后核验在全部本轮文件事务提交、用户选择的构建清理及最终 Finder 刷新之后执行。本轮所有安装单元的精确目标共享连续 60 秒稳定观察窗口，不逐项增加 60 秒等待；总观察预算为 150 秒，每个扩展 ID 最多定向恢复 2 次，每次恢复完成后保留 5 秒只读等待，再判断是否重试。约每 10 秒输出观察进度，全部目标稳定后才统一报告最终成功。来源或目标路径节点变化、另一位置启用同 ID 扩展、系统登记查询失败均停止，不覆盖外部并发选择；取消码原样传播，不继续修复。时间预算在操作之间检查，不承诺强行中断内核 I/O 或正在返回的系统命令。

调用关系可用 [**Mermaid**](https://mermaid.js.org) 表示：

```mermaid
flowchart TD
    A[App 后台启动库] --> B[编译并打开 Swift 管理面板]
    B --> C{勾选并点击操作}
    C -->|关闭或空选| D[不执行功能操作]
    C -->|明确计划| E[后台 Shell worker 校验范围与依赖]
    E -->|安装| F[工程去重构建并合并功能]
    E -->|卸载| G[按叶减去配置并保留兄弟]
    F --> J[提交文件事务并按选择清理构建产物]
    J --> K[本轮最终刷新 Finder]
    K --> L[全部精确目标共享登记稳定核验]
    L --> H[最终逐叶事件及实时输出进入面板]
    G --> H
    E -->|失败| H
    H --> I[排空输出并显示退出码与结果，保持窗口]
```

修改功能时，选择器 `FeatureOption.all` 的输出顺序、`identifier`、`title`，以及根管理器的功能映射必须保持一致。`FeatureGroup` 只控制分组和显示顺序，每项必须恰好属于一组；分组重排不改变输出顺序。显示名称可以调整，返回标识不能只在一侧改名。

功能选择支持整行命中：复选框及标题仍走原生控件，图标、普通状态和行内空白在同一行按下并抬起后只转交一次原勾选动作；失败日志文字保留独立响应。超过拖动容差、滚动、离行／出界、窗口失焦、重排或任务忙碌都会取消待选择，保留 Tab／Space／无障碍以及原生滚动。实现位于标准源 `ManagerFeatureColumn`，保持既有平级控件与状态对齐，详见[面板行选择回归](../Tests/ManagerFeatureRowTests.rb/README.md)。

## 五、<span id="logs-and-troubleshooting">日志与常见问题</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 现象 | 检查方式 |
| --- | --- |
| App 提示找不到内部管理器，但同级有 `Scripts` | 核对准确文件 `./【MacOS】ManageFinderExtensions.zsh/【MacOS】ManageFinderExtensions.zsh` 是否可读。App 可能被系统从隔离位置运行；选择同时包含同名 App 与 `Scripts` 的原始目录，或通过旁边的 `.command` 传入当前包位置。选择错误目录会显示实际查找路径，取消不执行操作。 |
| 总管理器提示缺少功能选择 UI | 确认 `../管理面板/SelectFinderExtensionFeatures.swift` 存在，且 `Scripts` 与根管理器保持当前目录关系。 |
| 总管理器提示工程源码不完整 | 按日志中的真实 `.xcodeproj/project.pbxproj` 路径补齐对应功能目录的原始源码；只将该安装单元所属的已选功能标为失败，其它有效单元继续。未选工程缺失不阻塞本次安装；仅复制总管理器或创建空工程目录不能满足检查。 |
| 选择器编译失败 | 用上面的编译检查命令定位错误；不要用完整安装流程检查语法。 |
| 窗口没有出现或面板非零退出 | 检查是否在本机图形桌面运行、Xcode 与 AppKit 是否可用；编译失败弹窗提供本次启动日志位置。 |
| 上次勾选没有保留 | 属于当前行为：每次新建窗口都默认空选；同一窗口切换操作保留已勾选功能。Terminal 已安装功能的持久化配置由安装器或宿主 App 管理。 |
| 勾选 Terminal 多个功能，只构建一个工程 | 属于当前行为：功能逐项选择，工程去重构建。 |
| 安装器提示未知标识 | 对照两侧功能映射和本页上表，排除选择器与安装器版本不一致。 |

日志工具栏中的“自动滚动”紧跟“实时日志”标题，与“日志文件”和“复制日志”垂直居中。每次面板任务在系统临时目录创建独立的 `JobsFinderManager-<UUID>/manager.log`，权限仅当前用户读写，窗口“日志文件”可定位完整文本。显示区超过约六十万 UTF-16 字符时裁为最近五十万，完整输出仍保存在磁盘；“复制日志”复制当前显示区，历史全文从日志文件取得。Shell 另有 `【MacOS】🧩管理Finder扩展.log`，初始化会覆盖，不替代面板会话日志。首次编译失败查看弹窗给出的 `JobsFinderManagerLaunch.*`；兼容纯选择预览不创建任务日志。

从交互终端调用后台管理器时，支持样式的终端显示彩色反馈。空值 `NO_COLOR`、纯文本配置、非交互重定向和 Sourcetree 调用输出纯文本，落盘日志统一去除 ANSI。

日志区使用两套完整配色：白天浅底深字，黑夜深底浅字；正文、提示、成功、警告、错误及阶段标题各有对应颜色。主题切换会立即重新着色已有日志，“跟随系统”和“液态玻璃”都在这两套配色间自动切换，保留日志内容、文字选区和当前浏览位置。日志文件和复制结果仍为纯文本，不携带终端颜色控制符。

“自动滚动”初始勾选；触摸板、鼠标滚轮、拖动日志滚动条或导航键手动浏览后自动取消追尾，新输出不会把视图拉回底部。重新勾选即可跳到最新输出并恢复追尾。精确位移、动量和横向滚动由原生 AppKit 处理；上方功能列表滚动不会改变日志追尾状态。资产与验证范围见[日志资产盘点](../../.项目相关报告/管理面板日志资产盘点.md)。

失败行的红色下划线“失败，见日志”可点击，会在新的 Terminal 会话中执行 `cat` 读取本次完整日志，包括窗口已裁掉的历史内容。当前没有逐项独立日志；同次任务各失败行指向同一份会话日志。仅失败状态启用，切换状态后不再响应；日志缺失、不可读或终端启动失败会显示提示。日志路径按独立参数安全引用，正文只作数据显示，已有终端与后台任务继续保留；“日志文件”按钮仍用于 Finder 定位。

在本 `README.md` 所在目录运行以下只读检查，显示 App 运行位置、包目录、内部管理器路径和面板源码位置。启动器与内部管理器路径可用时返回 `0`，公开启动器缺失返回 `1`，包目录校验失败返回 `2`。

```shell
/bin/zsh ../【MacOS】🧩管理Finder扩展.command \
  --diagnose-paths
```

`--package-root <目录>` 是启动器传入的当前包位置，只在本次进程使用，不写入源码或保存为机器配置。直接 App 启动无法定位时使用系统目录选择窗口，校验同名 App 与准确 worker 同属所选目录；单功能包对应 `Scripts/【MacOS】ManageExtension.zsh/【MacOS】ManageExtension.zsh`。Shell 中直接运行诊断只验证该次 Shell 路径，不代表 LaunchServices 启动时也没有隔离；目标机弹窗中的已查找路径可帮助区分。路径恢复不修改系统安全设置；独立包仍需保留源码及其运行依赖。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>

Flutter 打包的 `flutter-package-ohos` 复用现有叶标识，面板标题为“打包鸿蒙（HAP + APP）”；对应统一菜单 `package-ohos`，固定一次构建 HAP 与 APP，两者成功才整体成功。总面板与各随包 `ManagementPanel.swift` 保持同一完整功能清单。
