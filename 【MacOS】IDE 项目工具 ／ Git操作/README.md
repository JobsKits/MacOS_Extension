# `JobsProjectTools`

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、功能与显示条件](#jobs-toc-heading-2)
- [二、安装与逐项启停](#jobs-toc-heading-3)
  - [2.1、面板设置与安装位置](#%E9%9D%A2%E6%9D%BF%E8%AE%BE%E7%BD%AE%E4%B8%8E%E5%AE%89%E8%A3%85%E4%BD%8D%E7%BD%AE)
- [三、实现与验证](#jobs-toc-heading-5)
- [四、输入、状态与副作用](#jobs-toc-heading-6)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：87（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

一个 [**Finder Sync**](https://developer.apple.com/documentation/findersync) 扩展按固定顺序提供三个 IDE 一级入口和“Git操作”一级子菜单。十四项可独立启停；[**Git**](https://git-scm.com/) 的十一项功能集中在同一个「🌿 Git操作」子菜单中。“用 [**Sourcetree**](https://www.sourcetreeapp.com/) 打开”已移除，已有配置也不会显示此入口。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、功能与显示条件 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

**侧边栏：** 收藏的真实本地文件夹支持相同的 IDE 与 Git 筛选；菜单和点击均针对侧边栏右键目标。普通非仓库目录隐藏本组 Git 操作，IDE 继续按下表项目类型显示；失效收藏和虚拟位置隐藏路径菜单。

| 顺序 | 操作 | 显示规则 |
| --- | --- | --- |
| 1 | 🧭 用 Android Studio 打开项目 | 非空的 Android 原生、Flutter 官方或 Flutter 鸿蒙项目根目录 |
| 2 | 📝 用 VSCode 打开项目 | 非空、非 iOS 项目的普通文件夹；普通非 iOS 目录、macOS 工程和纯 Swift Package 可用 |
| 3 | 🛠️ 用 Xcode 打开项目 | 非空的 iOS 工程目录或有效 iOS `.xcodeproj` / `.xcworkspace` 工程包 |
| 4 | Git操作 → 拉取 Git 到最新 | 有效 Git 工作树内的普通文件夹，沿用原拉取脚本的复核和交互流程 |
| 5 | Git操作 → [➕ 仅add](../【MacOS】仅add/README.md) | 在工作树内选择普通文件夹。暂存整个工作树，完成后停止 |
| 6 | Git操作 → [📝 add+commit](../【MacOS】add+commit/README.md) | 在工作树内选择普通文件夹。暂存整个工作树，询问提交说明后提交到本地 |
| 7 | Git操作 → [🚀 add+commit+push](../【MacOS】add+commit+push/README.md) | 在工作树内选择普通文件夹。暂存整个工作树，询问提交说明，提交后再询问是否推送 |
| 8 | Git操作 → [📤 commit+push](../【MacOS】commit+push/README.md) | 在工作树内选择普通文件夹。只用已有暂存区，询问提交说明，提交后再询问是否推送 |
| 9 | Git操作 → [⏫ 仅push](../【MacOS】仅push/README.md) | 单选实际工作树根目录或右键其侧边栏收藏。本层须有有效的 `.git` 目录或 `gitdir:` 指针文件 |
| 10 | Git操作 → [🪆 加入父仓库](../【MacOS】加入父仓库/README.md) | 单选工作树根，加入最近外层仓库。无父仓时询问是否初始化直属上级，默认否 |
| 11 | Git操作 → Git 提交回退 | 有效工作树内的普通文件夹；独立 Terminal 中选择远端快照 soft、历史 soft 或历史 hard，hard 必须精确输入 `YES` |
| 12 | Git操作 → 打开 Git 远程地址 | 同上；点击后解析所属仓库并在默认浏览器打开远程网页 |
| 13 | Git操作 → 复制 Git 远程地址 | 同上；复制选定 remote 的原始地址 |
| 14 | Git操作 → 配置 Git 动态代理 | 同上；在 Terminal 安装、只读检查或恢复用户级动态 Git 入口 |

所有 IDE 入口先验证所选对象是可读取的非空目录；仅含 `.DS_Store`、`Thumbs.db`、`desktop.ini` 时视为空，其余隐藏项（包括 `.git`）仍算内容。普通文件、符号链接、多选、失效路径和不支持的目录包不显示；不把普通文件或无效工程包归一到父目录。菜单生成、点击及宿主派发前共用同一规则，目录被清空或项目类型改变时停止打开，也不先查询 IDE 安装或进入下载页。

Android 原生根目录要求本层存在 `settings.gradle` 或 `settings.gradle.kts`，并在本层 / `app/` 的构建脚本中有 Android 插件声明，或存在本层 / `src/main/` / `app/src/main/` 的 `AndroidManifest.xml`；普通 Gradle 项目不满足。Flutter 官方和 Flutter 鸿蒙根目录均以 `pubspec.yaml` 的有效 `dependencies.flutter.sdk: flutter` 声明识别，并优先于本层原生工程。只检查当前层与明确的 Android 标准路径，不递归向上或向下寻找项目。

iOS 资格要求本层 `.xcodeproj/project.pbxproj` 明确配置 `SDKROOT = iphoneos / iphonesimulator`，或 `SUPPORTED_PLATFORMS` 含 iPhone 平台；`.xcworkspace` 必须通过明确的本地工程引用指向这类项目。纯 macOS 工程、仅有 `Package.swift` 或 `Podfile` 不自动当作 iOS 项目。Flutter 根目录即使包含 `ios/` 子工程仍保留 Android Studio / VSCode；单独进入 `ios/` 才按本层工程判断。

读取 Xcode 元数据时单文件上限为 1 MiB；已存在但不可读、编码 / XML 损坏、超过上限或明确的工程引用无法解析时，按未知类型处理，隐藏 VSCode / Android Studio 项目入口，不把读取失败当作非 iOS。可正常读取的 macOS 工程、SDK 宏以及纯 Swift Package 不因此禁用 VSCode。

**暂存与提交**　从工作树内任一普通目录开始，先在终端核对最近的仓库根。带 add 的三项在根目录执行 `git add -A -- .`，覆盖新增、修改和删除，也包含未被忽略的隐藏文件。仅想提交已挑选的内容时，使用「commit+push」。提交说明直接回车即为空，无改动也可创建提交。含推送的组合预先检查上游，没有上游时检查 `origin` 同名分支。

```mermaid
flowchart TD
  A["核对工作树根目录"] -->|仅add 或 add 组合| B["暂存整个工作树"]
  A -->|commit+push| C["保留已有暂存区"]
  B -->|仅add| D["查看暂存摘要并结束"]
  B -->|含 commit| E["输入说明，直接回车留空"]
  C --> E
  E --> F["提交暂存区"]
  F -->|add+commit| G["保留本地提交"]
  F -->|含 push| H{"是否推送到所示分支？"}
  H -->|输入任意字符| G
  H -->|直接回车| I["推送本次提交"]
  I -->|失败后按回车| I
  I -->|失败后输入任意字符| G
  I -->|成功| J["可选打开远端"]
```

**首次配置远端**　已执行 `git init` 但还没有远端时，「打开 Git 远程地址」和「复制 Git 远程地址」会打开终端。粘贴 HTTPS 或 SSH 仓库地址并回车，或直接回车进入建仓确认。再次回车同意在当前 GitHub 账号下创建公开空仓库，输入其他内容取消。仓库名默认取工作树根目录名，可手动修改。地址写入并核实为 `origin` 后继续原操作，不提交、不上传。

打开 Git 远程地址时，唯一 remote 直接打开默认浏览器；多个 remote 才进入 Terminal 的 [**fzf**](https://formulae.brew.sh/formula/fzf) 列表，显示远程名称与网页地址。↑/↓ 或 Tab 选择，回车打开。←、Esc 或 Ctrl+C 取消，空选和选择器失败也会直接结束。多远程需要健康的 fzf（`brew install fzf`）和 Terminal 自动化授权，缺失时停止并提示；复制远程地址保留原有优先规则。

**[加入父仓库](../【MacOS】加入父仓库/README.md)**　右键工作树根，把当前仓库作为子模块加入最近的外层仓库。已有父仓时核对路径后直接回车，没有父仓时只询问是否初始化直属上级，回车默认否。父仓只暂存 `.gitmodules` 和指向子仓当前提交的记录。已登记时保留原指针，不自动提交或推送。

**仅推送已有提交**　选中仓库根目录，依次点击「🌿 Git操作 → ⏫ 仅push」。终端查询 `origin`，用 [**fzf**](https://formulae.brew.sh/formula/fzf) 的 ↑／↓ 选远端分支，回车确认推送同名本地分支。← 返回，Esc 取消。远端没有分支时可输入分支名，直接回车默认 `main`。缺少同名本地分支时停止。推送成功后设置上游，终端分别显示文件检查、对象传输和远端确认，操作不会自动提交或强推。推送成功后显示仓库网页并询问「是否打开远端？」。直接回车用默认浏览器打开，输入任意字符再回车跳过。跳过或打开失败不影响已完成的推送。

「仅push」和「加入父仓库」只认选中目录自己的工作树，支持普通仓库、嵌套仓库、子模块与独立工作树。仅父目录有仓库、伪造或损坏的标记、元数据目录、背景和多选均隐藏。菜单、点击、宿主及业务执行时复核路径与身份，目录或 Git 元数据被替换后需重新右键。其余九项 Git 操作可从有效工作树内的普通文件夹及内部空白处使用。旧 `git-sourcetree` 配置仅保留卸载兼容，菜单与宿主均拒绝此动作。

Finder 只控制本扩展内的顺序；整组相对其他扩展的位置由系统决定。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、安装与逐项启停 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

菜单安装与卸载统一使用 [图形管理入口](./【MacOS】管理项目工具Finder扩展.app)。直接打开面板，选择“安装 / 更新”或“卸载”并勾选当前范围内的功能；默认空选，点击操作按钮即确认。功能整行可切换勾选，失败日志入口保留独立动作，拖动、滚动和执行中不误选。每项显示等待、正在安装 / 卸载、成功或失败；底部日志实时滚动，可选择复制或复制全部。运行中锁定选择，关闭直接退到 Dock（程序坞）及系统状态栏，不询问、不打断任务；空闲关闭时选择后台或完全退出，默认后台。状态项可恢复原面板，完成后继续驻留供查看结果与日志。首次打开或面板源码更新后会在后台编译，失败以桌面提示和启动日志说明。

原同名 `.command` 入口保留，终端只负责唤起独立 GUI，随后结束启动脚本；本次启动任务结束后自动关闭对应终端页，安装 / 卸载、进度与实时日志均由 GUI 后台处理。已有交互 Shell 中手工调用时保留原工作会话。内部实现为 `Scripts/【MacOS】ManageExtension.zsh/【MacOS】ManageExtension.zsh`；完整仓内单功能入口使用总面板的受限范围。可独立复制的包须整体保留 `.command`、`.app`、Scripts、工程源码和资源。

启动器按自身位置定位配套文件，不依赖本机固定目录或启动时的工作目录。`.command` 会把当前包目录传给同名 App；直接打开 App 无法定位 `Scripts` 时，按提示选择同时包含同名 App 与 `Scripts/` 的原始目录，取消选择不会执行安装或卸载。

每项失败后，点击红色带下划线的“失败，见日志”，会新建 Terminal 会话并用 `cat` 显示本次完整会话日志；现有任务继续，已有终端保留。“日志文件”按钮仍用于在 Finder 中定位原始日志。

保留完整仓库，双击 [管理入口（安装模式）](./【MacOS】管理项目工具Finder扩展.command)，或在根管理器中勾选需要的 IDE / Git 功能。IDE、Git 拉取 / 暂存 / 提交 / [仅push](../【MacOS】仅push/【MacOS】管理仅pushFinder扩展.command) / [加入父仓库](../【MacOS】加入父仓库/【MacOS】管理加入父仓库Finder扩展.command) / 提交回退、远程地址及动态代理的单项安装入口也转到此包，并且只增加所选功能。

首次安装读取已经启用的旧 IDE / Git 功能，以及 Terminal 中的空白提交选择，以及已经启用的旧独立提交回退菜单，将它们连同本次选择保存到当前用户 Application Support 下的 `JobsProjectTools/EnabledFeatures.txt`。统一扩展成功启用后，停止对应旧宿主、停用旧独立扩展并刷新 Finder。构建或注册失败不会先关闭旧菜单。以后重新安装会合并功能，保留其他选择；动态代理不再从系统桌面空白处单独显示。

宿主和 Finder 扩展都通过系统账户信息取得真实 Home，读取上述同一份配置；Finder 沙盒的 Home 别名不改变配置位置。配置缺失、空白或不可读时保持全部关闭，不创建容器副本或自动启用功能；读取失败的系统诊断只记录配置路径和错误。

打开 [图形管理入口](./【MacOS】管理项目工具Finder扩展.app)，选择卸载并勾选需要关闭的项；各单功能管理入口及总面板仅关闭所选项。最后一项关闭时注销统一扩展，保留空配置以免下次恢复全部功能。源码和构建缓存保留；关闭代理菜单不撤回业务脚本安装的 Git 配置。

构建输出位于 `work/DerivedData`。普通 [**Xcode**](https://developer.apple.com/xcode/) Build 不运行自动启用脚本；使用安装入口完成注册和功能状态合并。旧独立工程仅保留作实现参考和回归验证，不应再直接构建、运行其宿主来重新启用旧菜单。

### 2.1、<span id="面板设置与安装位置">面板设置与安装位置</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**主题与语言：** 面板右上角可选择“跟随系统 / 黑夜 / 白天 / 液态玻璃”和“简体中文 / 繁体中文 / 英文 / 跟随系统”，默认均为“跟随系统”。主题和语言下拉入口紧凑显示，当前文字居中；窄窗无法与标题同排时，工具组移至标题下一行并保持右对齐。选择后即时更新并保存，下次打开自动恢复；总面板、随包面板及联合 App 内置面板共用当前用户设置。切换保留勾选、安装 / 卸载任务、进度与日志；界面功能名称、状态和对话框按所选语言显示，后台工具原始日志保留原文。系统主题变化随原生外观更新，跟随系统语言在系统区域通知或窗口重新激活时重新读取。

**安装 / 卸载位置：** 面板提供“使用「应用程序」中的联合 App 安装 / 卸载”复选框，首次打开默认勾选，可手动取消。不勾选时沿用本地 `work` 内的构建产物；勾选时将所选功能统一安装到 `/Applications/Jobs自定义右键菜单.app`，面板同时显示这个联合 App 的名字。完整宿主及其扩展收在联合 App 内，不再为本轮所选功能生成其它顶层 App。安装到应用程序后，清理仓库构建输出或移走源码不影响已安装功能；构建目录模式仍须保留正在使用的 App。两种方式都保留各功能自身的工具链依赖。

**安装后清理：** 仅在“安装 / 更新”且勾选应用程序路线时，显示“安装成功后清除此轮构建产物”；首次打开默认勾选，可手动取消。保持勾选时，只有当前模块部署、登记和提交全部成功才清理本轮对应的 DerivedData；卸载模式隐藏但保留当前选择，返回安装时恢复；构建目录路线隐藏并清空该选项。失败安装保留构建产物，清理失败会提示并保留已安装功能；不会整目录清理所有 `work`、其它模块或源码。

卸载按同一复选框选定的位置执行，所选位置没有 App 时保留另一位置及其功能配置；共享宿主仍有未卸载菜单时保留 App，最后一项移除后注销并删除该功能模块；联合 App 的最后一个模块移除后才删除外层 `Jobs自定义右键菜单.app`。切换位置安装会把登记切到新位置，构建目录中的另一份产物保留；所选功能的旧版顶层自有 App 在成功提交后收拢至联合 App，未知 App 不覆盖或删除。完整说明见[App 部署支持库](./Scripts/【MacOS】AppDeployment.zsh/README.md)。


**独立清理与停止：** 安装位置与安装后自动清理两个复选框紧邻排列，窄窗按需换行；红色“🧹 清除构建产物”按钮位于底部主操作按钮右侧，安装 / 更新和卸载两种模式保持一致。应用程序路线显示红底白字的“🧹 清除构建产物”按钮，安装 / 卸载页签均可单独清理当前勾选功能，不要求重新安装；没有勾选或正在执行任务时禁用。“安装成功后清除此轮构建产物”复选框仅在应用程序安装模式出现，首次打开默认勾选，可手动取消。构建目录路线隐藏并清空自动清理复选框，独立清理按钮保持显示但禁用，避免清除正在使用的产物。清理须核验已安装联合 App、精确扩展登记与来源占用，失败保留运行功能，不清理源码或其它模块。

安装中原操作按钮改为“停止安装”。点击只请求完成当前共享 App 安装单元后停止，不终止其编译、签名、登记或回滚；后续单元标记“未执行”，不计失败或已完成百分比。同一共享 App 的叶功能一起提交。清理使用独立计时，不覆盖安装或卸载耗时。

**App 管理授权：** 新版 GUI 从名称固定的 `Jobs右键菜单管理面板.app` 运行。若 macOS 拒绝修改联合 App，面板显示授权入口并停止后续安装；在“系统设置 → 隐私与安全性 → App 管理”中添加 / 启用实际负责的管理面板后重试。此权限用于允许 App 更新或删除其它 App，参见 [Apple 官方说明](https://support.apple.com/en-au/guide/mac-help/mchl211c911f/mac)。普通目录可写不能替代此授权，不使用提权运行整个安装器或修改 TCC 数据库。

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">三、实现与验证 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- `Shared/ProjectMenuAction.swift`：稳定顺序、显示条件、功能配置、URL 请求编解码。
- [工作树判定](./Shared/GitRepositoryValidator.swift)和[终端启动器](../【MacOS】仅push/JobsGitPusher/GitPushTerminal/GitPushTerminal.swift)校验目录身份，再按动作将 `PushGitRepository.zsh` 或 [`AddToParent.zsh`](../【MacOS】加入父仓库/Scripts/【MacOS】AddToParent.zsh/README.md) 的副本交给系统终端。
- `Shared/SourcetreeApplication.swift`：保留的历史安装检测实现，仅供兼容回归。
- `JobsProjectTools/SourcetreeProjectOpener.swift`：保留的历史打开实现；当前菜单与宿主门禁不再派发。
- `JobsProjectTools/main.swift`：纯代码宿主显式挂接并强持有 `AppDelegate`，在进入应用主循环前建立启动委托；冷启动和已运行时均由同一 URL 回调接收 Finder 请求。
- `JobsProjectToolsFinderSync/FinderSync.swift`：IDE 一级入口、Git 子菜单和独立 selector；点击时复核上下文。
- `JobsProjectTools/AppDelegate.swift`：宿主再次校验功能与项目条件，执行 IDE、Git 和剪贴板操作。
- `../【MacOS】打开 Git 远程地址/JobsGitRemoteOpener/GitRemoteBrowserOpener.swift`：共用单 remote 直开、多 remote 终端选择；读取 Git 的实际配置，不修改 remote。
- Xcode 工程直接引用既有项目检测器、Git 远程解析器、Git 拉取 / 仅推送 / 提交回退 / 动态代理 launcher 和 Terminal 动作实现；业务脚本随统一 App 打包，安装后不读取源码目录。
- [Scripts/【MacOS】ManageProjectTools.zsh/【MacOS】ManageProjectTools.zsh](./Scripts/README.md)：统一构建、注册、保存功能状态和逐项关闭。

```sh
xcodebuild \
  -project ./JobsProjectTools.xcodeproj \
  -scheme JobsProjectTools \
  -configuration Debug \
  -derivedDataPath ./work/DerivedData \
  build
```

菜单回归使用真实 NSMenu / selector、临时项目和替身 Finder / 工作区，不实际打开 IDE、拉取仓库或写入系统剪贴板。安装回归模拟系统注册，覆盖旧功能迁移、部分安装 / 卸载、重新启用及失败保留。

宿主启动回归单独验证生产 `main.swift` 的委托挂接与强持有，补齐直接构造 `AppDelegate` 的派发测试无法覆盖的启动链路；真实 Finder 菜单仍须在更新扩展后单独验收。

配置回归调用生产路径计算与读取实现，分别准备真实 Home 和沙盒 Home 下的不同配置，验证外部选择保持、容器副本缺失、缺失 / 空白 / 非 UTF-8 配置，以及未知标识和重复项；不修改当前用户配置。

## <span id="jobs-toc-heading-6" data-jobs-toc="v2">四、输入、状态与副作用 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

管理入口省略 `--features` 时，面板显示十四项且默认空选；后台编排保留旧标识的卸载兼容；指定逗号分隔的 ID 则仅处理对应项：`android_studio_opener`、`vscode_opener`、`xcode_opener`、`git-pull`、`git-add`、`git-add-commit`、`git-add-commit-push`、`git_empty_commit_push`、`git-push`、`git-add-to-parent`、`git-rollback`、`git_remote`、`git_remote_copier`、`git-proxy-configure`。`--action install|uninstall` 可预设操作，普通运行打开 GUI，由面板按钮最终确认；`--non-interactive` 仅属于内部 `Scripts/【MacOS】ManageExtension.zsh/【MacOS】ManageExtension.zsh` 的已确认编排协议，公开启动器不接受，普通操作始终在 GUI 确认。需要面板逐项或多项勾选时使用 [总管理器](../【MacOS】🧩管理Finder扩展.command)。旧 `git-sourcetree` 不能重新安装；如需清除旧选择，显式执行 `/bin/zsh ./Scripts/【MacOS】ManageProjectTools.zsh/【MacOS】ManageProjectTools.zsh uninstall git-sourcetree`，只清除此标识并保留其它选择。

构建输出位于 `./work/DerivedData/`。安装先成功注册并确认统一扩展启用，再保存配置、停用对应单项扩展；其它启用选择保留。卸载移除所选功能，全部关闭后注销统一扩展，保留源码、构建缓存和空配置。两种模式均刷新 Finder，会影响当前 Finder 窗口；脚本没有单独文件日志，诊断保留在终端。

代理配置的安装 / C 检查 / R 恢复及精确快照边界见[业务说明](<../【MacOS】配置 Git 动态代理/README.md#usage>)。[commit+push](../【MacOS】commit+push/README.md) 沿用旧开关 `git_empty_commit_push`，提交说明由用户输入。提交回退只读取已有本地远端跟踪快照，不 Fetch、不 Push；目标和模式由终端内 fzf 选择，非根选择按 `←` 返回上一层，`Esc` 取消。soft 保持索引及工作区，hard 舍弃选定工作树的已跟踪改动并保留子仓工作区；行为和限制见[提交回退说明](<../【MacOS】Git 提交回退/README.md>)。安装或注册菜单不会自动执行回退、代理配置、拉取或推送。隔离回归不替代真实 Finder、Terminal 自动化权限和网络业务验收。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
