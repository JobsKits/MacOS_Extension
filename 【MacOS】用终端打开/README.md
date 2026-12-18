# `JobsTerminalOpener`

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、适用场景](#jobs-toc-heading-2)
  - [1.1、文件拆分与分卷合并](#file-volumes)
- [二、环境先决条件](#jobs-toc-heading-4)
- [三、运行方式](#jobs-toc-heading-5)
  - [3.1、原生 UI 勾选安装](#jobs-toc-heading-6)
  - [3.2、App 内查看和修改功能](#jobs-toc-heading-7)
  - [3.3、Xcode 手动运行](#jobs-toc-heading-8)
- [四、实现边界](#jobs-toc-heading-9)
  - [4.1、直接执行 pod install](#jobs-toc-heading-10)
  - [4.2、代码地图更新与缺失组件安装](#jobs-toc-heading-11)
- [五、排查说明](#jobs-toc-heading-12)
- [六、安装与卸载](#install-uninstall)
  - [【MacOS】管理用终端打开Finder扩展.command](#jobs-toc-heading-14)
- [七、本仓目录与脚本入口](#repository-layout-and-entrypoints)
  - [EnableFinderExtension.zsh](#jobs-toc-heading-16)
  - [清理构建产物](#jobs-toc-heading-17)
    - [菜单标题与工程识别](#jobs-toc-heading-18)
    - [清理范围](#jobs-toc-heading-19)
    - [为未来工程类型保留的扩展接口](#jobs-toc-heading-20)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 <font id=前言>前言</font></span><!-- jobs-toc:heading-end -->

**侧边栏：** 收藏的真实本地文件夹也可使用“用终端打开”；工程符合条件时提供构建清理及代码地图。菜单与点击都只读取右键目标，不使用主区域选中项。文件内容、拆分与合并仍按普通文件选择提供。

> **本工程提供 6 个 Finder 菜单功能：`用终端打开`｜`用终端查看文件内容`｜`合并分卷`｜`拆分文件`｜`清理 Android / OpenHarmony 构建产物`｜`更新代码地图（.codegraph）`。** `Pod Install` 和 iOS 构建清理进入 [JobsIOSTools](<../【MacOS】iOS 开发辅助工具/README.md>) 子菜单，空白 Commit 并 Push 进入 [JobsProjectTools](<../【MacOS】IDE 项目工具 ／ Git操作/README.md>) 的“Git操作”；Flutter 完整工程清理由 [JobsFlutterTools](<../【MacOS】Flutter 工具/README.md>) 提供。宿主提供九项配置，含原六项动作兼容。

![image-20260628203344107](./assets/image-20260628203344107.png)

`JobsTerminalOpener` 是一个 [**Swift**](https://www.swift.org/) macOS App + Finder Sync Extension 工程。六个现行菜单共用一个扩展，首次安装时可以逐项勾选；App 保留九项配置供原动作兼容，修改本包当前功能后不需要重新编译。

本工程源码、文档与版本由 [MacOS@Extension](../README.md) 统一管理，工程目录随总仓一起取得，保留独立构建、安装与卸载能力。


**主题与语言：** 面板右上角可选择“跟随系统 / 黑夜 / 白天 / 液态玻璃”和“简体中文 / 繁体中文 / 英文 / 跟随系统”，默认均为“跟随系统”。主题和语言下拉入口紧凑显示，当前文字居中；窄窗无法与标题同排时，工具组移至标题下一行并保持右对齐。选择后即时更新并保存，下次打开自动恢复；总面板、随包面板及联合 App 内置面板共用当前用户设置。切换保留勾选、安装 / 卸载任务、进度与日志；界面功能名称、状态和对话框按所选语言显示，后台工具原始日志保留原文。系统主题变化随原生外观更新，跟随系统语言在系统区域通知或窗口重新激活时重新读取。

**安装 / 卸载位置：** 面板提供“使用「应用程序」中的联合 App 安装 / 卸载”复选框，首次打开默认勾选，可手动取消。不勾选时沿用本地 `work` 内的构建产物；勾选时将所选功能统一安装到 `/Applications/Jobs自定义右键菜单.app`，面板同时显示这个联合 App 的名字。完整宿主及其扩展收在联合 App 内，不再为本轮所选功能生成其它顶层 App。安装到应用程序后，清理仓库构建输出或移走源码不影响已安装功能；构建目录模式仍须保留正在使用的 App。两种方式都保留各功能自身的工具链依赖。

**安装后清理：** 仅在“安装 / 更新”且勾选应用程序路线时，显示“安装成功后清除此轮构建产物”；首次打开默认勾选，可手动取消。保持勾选时，只有当前模块部署、登记和提交全部成功才清理本轮对应的 DerivedData；卸载模式隐藏但保留当前选择，返回安装时恢复；构建目录路线隐藏并清空该选项。失败安装保留构建产物，清理失败会提示并保留已安装功能；不会整目录清理所有 `work`、其它模块或源码。

卸载按同一复选框选定的位置执行，所选位置没有 App 时保留另一位置及其功能配置；共享宿主仍有未卸载菜单时保留 App，最后一项移除后注销并删除该功能模块；联合 App 的最后一个模块移除后才删除外层 `Jobs自定义右键菜单.app`。切换位置安装会把登记切到新位置，构建目录中的另一份产物保留；所选功能的旧版顶层自有 App 在成功提交后收拢至联合 App，未知 App 不覆盖或删除。完整说明见[App 部署支持库](./Scripts/【MacOS】AppDeployment.zsh/README.md)。


**独立清理与停止：** 安装位置与安装后自动清理两个复选框紧邻排列，窄窗按需换行；红色“🧹 清除构建产物”按钮位于底部主操作按钮右侧，安装 / 更新和卸载两种模式保持一致。应用程序路线显示红底白字的“🧹 清除构建产物”按钮，安装 / 卸载页签均可单独清理当前勾选功能，不要求重新安装；没有勾选或正在执行任务时禁用。“安装成功后清除此轮构建产物”复选框仅在应用程序安装模式出现，首次打开默认勾选，可手动取消。构建目录路线隐藏并清空自动清理复选框，独立清理按钮保持显示但禁用，避免清除正在使用的产物。清理须核验已安装联合 App、精确扩展登记与来源占用，失败保留运行功能，不清理源码或其它模块。

安装中原操作按钮改为“停止安装”。点击只请求完成当前共享 App 安装单元后停止，不终止其编译、签名、登记或回滚；后续单元标记“未执行”，不计失败或已完成百分比。同一共享 App 的叶功能一起提交。清理使用独立计时，不覆盖安装或卸载耗时。

**App 管理授权：** 新版 GUI 从名称固定的 `Jobs右键菜单管理面板.app` 运行。若 macOS 拒绝修改联合 App，面板显示授权入口并停止后续安装；在“系统设置 → 隐私与安全性 → App 管理”中添加 / 启用实际负责的管理面板后重试。此权限用于允许 App 更新或删除其它 App，参见 [Apple 官方说明](https://support.apple.com/en-au/guide/mac-help/mchl211c911f/mac)。普通目录可写不能替代此授权，不使用提权运行整个安装器或修改 TCC 数据库。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、适用场景 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 在 Finder 中右键任意一个本地文件或文件夹。
- 点击一级右键菜单里的 `用终端打开`。
- 如果选中项是普通文件夹，会让系统 `Terminal.app` 新开窗口并 `cd` 到该文件夹。
- 如果选中项是文件或包文件，会让系统 `Terminal.app` 新开窗口并 `cd` 到它所在的父目录。
- 右键单个可读取的普通文件，点击 `📄 用终端查看文件内容`，在新终端阅读绿色自述，按空回车后只读显示正文；文件夹、多选、链接、替身和特殊文件不提供此项。默认超过 `1 MiB`（`1048576` 字节）先显示大小与阈值，精确输入 `YES` 才读取，回车或输入结束取消；`Ctrl+C` 中止。
- `Pod Install` 位于 `iOS / CocoaPods 辅助工具` 子菜单；目标同层须有普通 `Podfile` 和 `*.xcodeproj`，无需已有 `*.xcworkspace`。本包不加入外层 Pod 入口，下面的实现说明用于原动作与传输兼容。
- Flutter 根目录的依赖和完整清理操作进入 `Flutter开发相关辅助工具`；本扩展提供单独的 Android / OpenHarmony 两平台清理。
- 右键 Flutter、Android 或 OpenHarmony 工程文件夹，或在这些工程根目录内部空白处右键时，显示 `清理 Android / OpenHarmony 构建产物`。Flutter 入口只清两平台产物，保留 iOS、桌面平台与 Flutter 共享缓存；iOS 原生清理位于 iOS 辅助子菜单。点击后预览，输入 `CLEAN` 才删除对应产物。
- 右键普通文件夹时，选择 `更新代码地图（.codegraph）`，在新终端阅读绿色说明，空回车开始更新。输入文字或空格后重新等待，缺失组件另行确认安装。
- `在终端创建空白 Commit 并 Push` 位于 `Git操作` 子菜单，只对有效 Git 普通文件夹显示。统一包复用本工程的终端实现，执行前继续校验工作树、分支、暂存区和推送远程。
- 依赖操作不会向父目录或子目录递归查找工程；右键位置不是对应工程的标准根目录时，不显示相关入口。
- 除“合并分卷”要求完整多选外，其余入口只处理单个选中项；混组、缺卷或多选普通文件不显示合并。

### 1.1、<span id="file-volumes">文件拆分与分卷合并</span>

| 菜单 | 显示条件与输入 | 输出 |
| --- | --- | --- |
| 🧩 合并分卷 | 同目录完整选中同名、同总数的至少两个非空普通分卷；`@1of2` 与 `@01of2` 视为同一卷号；缺卷、重复、混组、目录、链接、多选夹杂普通文件均隐藏 | 所选分卷目录下的完整原文件名 |
| ✂️ 拆分文件 | 仅一个可读普通文件；文件夹、链接、替身和多选隐藏 | `完整原文件名.chunks/完整原文件名@序号of总数` |

两项在总管理器“文件与通用工具”组分别勾选，ID 为 `file_merge` / `file_split`，包内动作 `file-merge` / `file-split`。它们复用本包宿主、终端与持久化配置；安装或移除一个动作保留其它已启用功能，最后一项移除后才卸载整个包。已有配置不自动开启新动作。

点击后在 Terminal 展示固定自述，回车继续、Ctrl+C 取消。拆分使用 fzf 选择 50 / 100 / 1900 MiB 或自定义正整数 MiB；自定义数值页按 `←` 或空回车返回标准选择，标准选择中按 Esc 取消。文件未超过所选上限时提示并跳过。块数先按上限求整，块大小再均衡分配，单卷不超过上限；编号按总数补零。拆分生成 `.chunks` 目录，便于避免不同扩展名相撞。合并只处理明确选中的分卷，按数值卷号排序，不扫描或加入邻近文件；兼容原 `merge.command` / `split.command` 的分卷格式。

大小、SHA-256 以及源文件状态校验通过后才发布；两个动作始终保留原文件和全部原分卷，没有删除提示。已有目标（包括空目录、符号链接）拒绝覆盖；系统 JXA 调用 Darwin `renamex_np(RENAME_EXCL)` 独占发布完整文件或目录，文件系统不支持时保留候选并报错，不执行普通移动回退。临时候选在同一父目录，失败或中断时保留，日志为系统临时目录 `JobsFileVolumes.log.*`。路径以参数逐项传递，私有载体权限 0600、目录 0700，终端输入只包含一条短命令；控制字符路径拒绝，空格、中文、引号与 Shell 元字符保持字面量。

也可在交互终端显式运行：

```shell
/bin/zsh ./Scripts/FileVolumes.zsh \
  split \
  "/实际路径/镜像.iso"

/bin/zsh ./Scripts/FileVolumes.zsh \
  merge \
  "/实际路径/镜像.iso@1of2" \
  "/实际路径/镜像.iso@2of2"
```

`split <文件路径> --limit-bytes <正整数字节>` 可直接指定上限，仍保留首屏回车确认，用于命令行和隔离回归。无交互终端拒绝运行；不会安装或升级依赖，也不会修改 Shell 配置。部署前可运行 `ruby Tests/FileVolumesTests.rb/FileVolumesTests.rb`：只使用临时夹具检查真实流式往返、完整组资格、源件保留、独占发布冲突及 Swift 私有载体。当前已完成源码类型检查与隔离回归，真实 Finder 菜单须重新管理安装后验收。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">二、环境先决条件 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 检查项 | 要求 | 说明 |
| --- | --- | --- |
| 系统版本 | macOS `12.0` 及以上 | 工程 `MACOSX_DEPLOYMENT_TARGET` 为 `12.0`，功能依赖 Finder Sync Extension。 |
| 开发工具 | [**Xcode**](https://developer.apple.com/xcode) + `xcodebuild` | 手动运行用 Xcode；根目录批量安装脚本会调用 `xcodebuild` 构建主 App 和扩展。 |
| Finder 扩展 | 系统设置中启用 `用终端打开` | 构建阶段会注册并尝试启用扩展；如果菜单未出现，先确认系统设置里的 Finder 扩展开关。 |
| 终端程序 | 系统 `Terminal.app` | 宿主 App 会请求 Terminal 新开窗口并执行 `cd` 到目标目录；首次使用可能需要允许自动化控制 Terminal。 |
| [**CocoaPods**](https://cocoapods.org/) | 终端环境可执行 `pod install` | 菜单直接使用 Terminal 的现有交互 Shell 环境；工具缺失或安装失败时显示原生错误。 |
| [**Flutter**](https://flutter.dev/) | 终端环境可执行 `flutter` | 只有使用 `flutter pub get` 入口时需要；命令不可用时，Terminal 会直接显示错误。 |
| [**CodeGraph**](https://github.com/colbymchenry/codegraph) | 健康 CLI；需要安装时还检查实际上游依赖 | 健康 CLI 直接复用；缺失时经 [**Homebrew**](https://brew.sh/) 准备 Node/npm，再将官方 npm 包安装到用户独立目录。终端回车确认安装；Homebrew 自身缺失时另选系统或用户目录。 |
| Git 空白推送 | 终端环境可执行 `git` | 当前文件夹必须在 Git 工作树内，当前分支可推送，且暂存区必须为空。 |
| 本地文件目标 | 合并完整选中同组分卷，其余动作只选单个本地项目 | 不支持的选择、网络挂载异常或权限受限会隐藏菜单或报错。 |

建议运行前先做基础自检：

```shell
xcode-select -p
xcodebuild -version
pluginkit -m -p com.apple.FinderSync -A -v | grep JobsTerminalOpener
pod --version
flutter --version
brew --version
node --version
npm --version
codegraph --version
git --version
```

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">三、运行方式 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

### <span id="jobs-toc-heading-6" data-jobs-toc="v2">3.1、原生 UI 勾选安装 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

1、双击上级目录的 `../【MacOS】🧩管理Finder扩展.command`。

2、阅读脚本自述并按回车，随后在 macOS 原生复选框窗口中逐项选择右键菜单功能，或全选后点击“安装 / 更新”。

3、`JobsTerminalOpener` 当前六项归并为一次工程构建；iOS 和 Git 子菜单分别构建对应统一包。

4、需要更换功能组合时，可以重新运行安装脚本，也可以直接在已安装 App 内修改。

### <span id="jobs-toc-heading-7" data-jobs-toc="v2">3.2、App 内查看和修改功能 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

1、打开 `JobsTerminalOpener` App，窗口中的“可选功能”区域会把九项功能各列一行。

2、复选框会显示当前生效状态；可以逐项勾选，也可以点击“全部选择”或“全部取消”。

3、点击“保存功能选择”。Finder 扩展会在下一次生成右键菜单时读取新配置，关闭当前菜单并重新右键即可生效。

4、原六项记录保留，但本包菜单只使用当前六项；Pod、Flutter 和空白 Commit 的旧勾选不会恢复外层入口。对应子菜单的功能选择使用各自包配置，仍受项目条件校验。

### <span id="jobs-toc-heading-8" data-jobs-toc="v2">3.3、Xcode 手动运行 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

1、用 [**Xcode**](https://developer.apple.com/xcode) 打开 `JobsTerminalOpener.xcodeproj`。

2、选择 `JobsTerminalOpener` Scheme，直接运行主 App。

3、Xcode 构建阶段会自动注册宿主 App 的 `jobsterminalopener://` URL Scheme，停止旧的宿主 App / Finder Sync 扩展进程，注册并启用 `com.jobs.JobsTerminalOpener.FinderSyncExtension`，成功后会重启 Finder 刷新右键菜单缓存。

4、如果本机还没有保存过功能选择，手动构建默认启用全部九项功能；已有保存记录时继续沿用 App 中的选择。回到 Finder，右键任意文件或文件夹即可使用符合当前目录条件的菜单入口。

5、首次重新安装后，构建阶段可能会等待几十秒，用来等 `pluginkit` 从空状态异步登记到可启用状态。

## <span id="jobs-toc-heading-9" data-jobs-toc="v2">四、实现边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- Finder Sync Extension 可以进入 Finder 右键一级菜单区域，但最终位置由 macOS 决定，不能保证排在系统菜单项前面。
- 本包当前六项共用一个宿主 App 和一个 Finder Sync Extension；宿主界面保留九项记录兼容，根安装 UI 按现行归属分别选择 Terminal、iOS 和 Git 功能。
- 文件内容动作 `file-content` 在 Finder、宿主和终端重复检查目标；终端用系统 [**Perl**](https://www.perl.org/) 安全打开同一个只读文件句柄。大小门禁前不采样正文；确认后最多采样 `8 KiB`。ASCII / UTF-8 文本分块显示，保留中文并将终端控制字符转义；二进制、其它编码或无法确认为文本时另行询问，确认后显示十六进制，不执行文件。每次最多读取打开时的文件长度，后续追加内容留给下次查看，原文件不写入，不复制正文到日志。
- `JOBS_FILE_VIEWER_MAX_BYTES` 可覆盖确认阈值，单位为字节，取值是 `1` 到 `9223372036854775807` 的十进制整数；空值、负数、小数、前导零或越界值报错停止。Finder 启动的终端继承新窗口 Shell 的环境，可在自己的终端配置中设置；也可直接运行下面的只读命令验证。此变量只控制大文件询问，不绕过二进制确认。

  ```shell
  JOBS_FILE_VIEWER_MAX_BYTES=2097152 /bin/zsh \
    ./Scripts/ViewFileContent.zsh \
    "/实际文件路径/说明.txt"
  ```

- `JobsTerminalEnabledFeatures` 提供首次运行的构建默认值；安装器或 App 保存过选择后，Finder 扩展每次生成右键菜单都会优先读取本机配置，因此后续修改不需要重新构建。
- 扩展默认监控 `/`，用于覆盖 Finder 中任意位置的文件和文件夹右键菜单。
- 扩展读取 Finder 传入的本地 `file://` URL 和工程标记文件，以确定菜单资格及工程类型；不执行工程脚本。点击后通过 `jobsterminalopener://open` 把路径和动作类型交给宿主 App 处理。
- Finder 扩展和宿主 App 对 CocoaPods、Flutter 和 CodeGraph 共用目标类型校验；Git 管理状态、暂存区和远程信息则按“所有走终端”的边界，在 Terminal 内执行前现场校验。
- CocoaPods iOS 工程只认当前目录同层的普通文件 `Podfile` 和 `*.xcodeproj` 目录包；不递归补齐，不要求已有 `*.xcworkspace`。Flutter 工程只认当前目录直接存在的 `pubspec.yaml`、`lib/` 和清单中的 `sdk: flutter` 声明。
- CodeGraph 入口只对普通文件夹显示并执行；文件、Finder 包文件和其它非目录目标不显示入口，宿主 App 执行前也会再次拒绝。
- 空白 Commit 的现行 Git 子菜单先检查 Git 管理状态；点击后复核，Terminal 再运行 `git rev-parse --is-inside-work-tree` 校验当前文件夹，非 Git 目录停止。本工程保留原 URL 动作，但不生成对应外层项。
- 宿主 App 计算目标目录后，通过 `/usr/bin/osascript` 请求 `Terminal.app` 新开窗口；普通入口执行 `cd 目标目录`，Pod 入口直接发送单行 `cd -- <安全引用的目标路径> && pod install`，Flutter 依赖入口执行 `cd 目标目录 && flutter pub get`。
- 空白 Commit 入口会先确认 Git 命令健康、当前目录在工作树内、当前处于正常分支、暂存区为空，并能确定上游或唯一推送远程。然后执行 `git commit --allow-empty -m 'chore: empty commit'` 和 `git push`；无上游时优先使用 `origin`，否则只在存在唯一远程时为当前分支建立上游。Push 失败时空白 Commit 保留在本地，Terminal 会打印提交哈希。
- CodeGraph 入口先检查现有 CLI。启动失败时，在本次进程中用已安装的 Node.js 逐个复检。CLI 仍不可用时，经用户回车确认后检查 `CodeGraph → npm/Node.js → Homebrew → bash/curl/Command Line Tools` 的安装依赖。没有可用 Node/npm 时，通过 Homebrew 安装或修复当前 `node` 公式。Homebrew 缺失时先选择安装路径，精确输入 `YES` 使用官方系统安装器，其它输入或回车选择用户目录。安装和修复各尝试一次，复检失败即停止。
- 已有地图默认执行 `codegraph sync`，CLI 报告索引过旧或未完成时执行 `codegraph index`，首次执行 `codegraph init --yes`。完成后用 `codegraph status --json` 核验项目路径、输出路径及索引状态。
- 代码地图和空白 Commit 的多行脚本使用每次独立的私有 `.zsh` 载体，Terminal 只接收一条短启动命令，避免源码逐行回显为 `quote>`。载体在脚本结束时清理，不生成自动关闭窗口的 `.command ; exit;`；Pod 入口直接发送单行命令。
- 新窗口由 `Terminal.app` 自己创建并加载用户终端配置。普通“用终端打开”和 `pod install` 会进入目标目录；代码地图和空白 Commit 命令在各自子进程内以目标目录工作，结束后不改父交互 Shell 的目录。
- 不复用正在执行任务的既有 Terminal 窗口；每次点击都会由 Terminal 新开一个窗口执行 `cd`。
- 宿主 App 通过 URL Scheme 被 Finder 扩展唤起时只处理打开目录请求，不再展示主窗口。
- Finder Sync Extension 保留 App Sandbox；本机自用版通过 `com.apple.security.temporary-exception.files.absolute-path.read-only` 给 `/` 增加只读例外。
- 菜单入口只在 Finder 选中单个本地项目时出现。

### <span id="jobs-toc-heading-10" data-jobs-toc="v2">4.1、直接执行 `pod install` <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

现行菜单位于 `iOS / CocoaPods 辅助工具 → Pod Install`，总安装面板中与 `Pod Update` 相邻，UI 标识仍为 `pod_install`；iOS 包的固定动作是 `ios-pod-install`。本工程保留原 URL 动作 `pod-install` 供兼容与传输验证，实际终端命令仍为 `pod install`。

Finder 和宿主 App 只校验目标同层同时存在普通文件 `Podfile` 与至少一个 `*.xcodeproj` 目录包。点击后，在 Terminal 的交互 Shell 中直接执行一条命令；实际目标路径由宿主安全引用：

```shell
cd -- '/path/to/iOS project' && pod install
```

入口只负责发送命令，后续选源、输入提示、安装结果和错误均由 `pod` / `Podfile` 原生处理，使用 Terminal 现有环境；已有 Gem 环境也由终端本身处理。需要中止时按 `Ctrl+C`。

传输回归编译真实 Swift 实现，使用注入调度器和交互 zsh 伪终端，验证 Pod 直接发送单行命令、特殊路径与原生交互；代码地图及空白 Commit 继续验证私有载体权限、调度失败与受控中断清理。不会打开真实 Terminal 或执行真实 Pod 操作：

```shell
ruby Tests/TerminalRequestTransportTests.rb/TerminalRequestTransportTests.rb
```

`./Tests/DependencyProjectValidatorTests.swift` 与共享验证器一起编译，可独立核对 `Podfile` 普通文件与 `*.xcodeproj` 目录包两个条件的存在组合、大小写、类型和同层限制，以及不要求已有 workspace：

```shell
swiftc \
  ./JobsTerminalShared/DependencyProjectValidator.swift \
  ./Tests/DependencyProjectValidatorTests.swift \
  -o "${TMPDIR:-/tmp/}JobsTerminalProjectValidatorTests"
"${TMPDIR:-/tmp/}JobsTerminalProjectValidatorTests"
```

### <span id="jobs-toc-heading-11" data-jobs-toc="v2">4.2、代码地图更新与缺失组件安装 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

菜单与功能开关各占一项，沿用 `codegraph-bootstrap` 标识。点击后在新 Terminal 窗口展示目标和影响范围。按空回车更新，非空输入重新等待。Ctrl+C 或输入结束取消。缺少 CLI 时另行确认安装。

```text
ℹ CodeGraph 上游仓库：https://github.com/colbymchenry/codegraph
```

| 当前状态 | 执行动作 |
| --- | --- |
| CodeGraph 健康且目标有有效地图 | 体检工具链并核对项目身份，执行 `sync`，校验通过后显示一次最终状态。 |
| 索引由旧引擎生成或索引未完成 | 核对项目身份后用当前 CLI 执行 `index` 全量重建。目标正在重建时，请等待结束后重试。 |
| CodeGraph 健康且目标没有地图 | 体检工具链，执行 `init --yes` 创建该目录的 `.codegraph`，校验通过后显示一次最终状态。 |
| CLI 缺失或损坏 | 用户确认后检查安装链，复用健康组件、修复缺失组件，再次验证 CLI 后才更新地图。 |
| 依赖修复失败、地图属于其它目标或最终核验失败 | 停止并显示具体原因及日志路径。 |

- 官方现有安装说明提供 standalone / npm，尚无可确认的官方 Homebrew formula；[官方仓库](https://github.com/colbymchenry/codegraph) 和 [Homebrew 支持提案](https://github.com/colbymchenry/codegraph/issues/689) 可核对。因此实际通道为 Homebrew 管理 Node/npm，再由 npm 安装 `@colbymchenry/codegraph@latest`，并在执行前显示来源。
- npm 包安装到当前用户的独立 `jobs-codegraph` 前缀，沿用本机独立安装器的目录约定。只为本次子进程刷新 PATH，不修改 Shell 启动配置；已有健康 CodeGraph、Node/npm 和 Homebrew 直接复用。
- 每次运行均检查 zsh、SQLite、plutil JSON 解析、CodeGraph 版本与所需子命令，以及 bash、curl、Git、Command Line Tools、Homebrew 版本 / 前缀 / 配置 / doctor、Node 实际执行 JavaScript 和 npm 版本 / 前缀 / 全局目录。支持颜色的交互 Terminal 将健康 `✔` 显示为绿色、非阻断诊断 `⚠` 显示为黄色、真正的体检失败 `✖` 显示为红色；`NO_COLOR`、非 TTY、`TERM=dumb` 和既有纯文本模式保持无 ANSI 的原文输出。即使 CLI 已健康，也不跳过安装上游的只读体检。
- Node.js 候选来自当前 `PATH`、Homebrew 的活动 `node` 公式和已安装的版本化 Node 公式。脚本以实际 JavaScript 和 CodeGraph 子命令的运行结果选择运行时，不设 Node 主版本上限。通过复检的运行时也用于后续地图更新。
- 已通过复检的 CodeGraph 可继续更新地图，npm 等安装上游异常只报告诊断。需要安装时，系统工具和实际 Node/npm 命令须通过检查，Registry 先 `ping`，包兼容性由 `npm --engine-strict` 按官方包元数据校验。Homebrew doctor 的非零结果只显示为维护诊断。
- macOS 与平行 Windows 扩展使用各自系统原生工具链。[Homebrew 官方支持 Windows 的范围是 WSL](https://docs.brew.sh/Installation#linux-or-windows-10-subsystem-for-linux)；Windows 资源管理器入口不会调用 WSL 的 brew 去安装原生 CLI，具体见 [Windows CodeGraph 包说明](../../WindowsOS@Extension/【WindowsOS】更新代码地图（.codegraph）/README.md)。
- 项目路径作为参数传给内置 zsh 命令，兼容中文、空格及引号；将输出位置固定为目标自身 `.codegraph`，拒绝地图目录及直属条目的符号链接。系统 SQLite 以只读模式前检数据库结构，禁用用户 `.sqliterc`，防止异常地图触发 CLI 回退到上级项目；无 `-wal`、`-shm`、`-journal` sidecar 的 WAL 文件若无法被普通只读句柄打开，会先通过 `quick_check`，再以 `immutable=1` URI 静态核对 `nodes` 表；存在 sidecar 时不忽略事务数据，停止并提示稍后重试。更新前核对项目身份，更新后核对完整索引状态。
- 本入口调用地图相关的 `init` / `index` / `sync` / `status`，关闭遥测和 shim 自动下载，并避开会自动安装 Git hooks 的禁监听分支。重建和同步从空输入读取，避免更新时临时写入项目根目录配置。
- 日志位于系统临时目录中的 `JobsTerminalOpener-CodeGraph.*`。上游仓库地址同时显示在终端并写入纯文本日志。更新前的项目身份和更新后的最终状态各有独立的原始 JSON 日志标记。最终索引必须为完整状态且没有待处理变更；个别文件解析失败会提示数量和 `codegraph files --json` 查询方法。安装、地图命令和日志写入失败均返回非零状态。

隔离回归从 Swift 中提取真实命令，用伪终端和临时假工具检查确认、安装链、特殊路径、失败停止及地图状态；不会执行真实安装或给用户项目建图：

```shell
ruby Tests/CodeGraphDependencyCommandTests.rb/CodeGraphDependencyCommandTests.rb
```

## <span id="jobs-toc-heading-12" data-jobs-toc="v2">五、排查说明 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 右键菜单未出现：
  - 确认 `JobsTerminalFinderSync.entitlements` 保留了 `com.apple.security.app-sandbox`；Finder Sync Extension 去掉 sandbox 后可能无法被 `pluginkit` 登记出来。
  - 确认系统设置中 Finder 扩展已经启用，或点击 App 内的 `重新启用扩展`。
  - 重新打开 Finder 窗口。
  - 重新编译后构建阶段会重新启用扩展，并自动重启 Finder。
  - 也可以执行下面命令确认扩展已启用，输出行前面有 `+` 表示启用：

    ```shell
    pluginkit -m -p com.apple.FinderSync -A -v | grep JobsTerminalOpener
    ```

  - 如果已经注册但没有 `+`，执行下面命令启用：

    ```shell
    pluginkit -e use -i com.jobs.JobsTerminalOpener.FinderSyncExtension
    ```

- 点击后没有打开 Terminal：
  - `pod install` 入口要求同层同时存在普通文件 `Podfile` 与 `*.xcodeproj` 目录包；缺任一项时不会打开 Terminal。
  - 确认 Finder 中只选中了一个本地文件或文件夹。
  - 确认系统存在 `Terminal.app`。
  - 确认 `JobsTerminalFinderSync.entitlements` 里有 `com.apple.security.temporary-exception.files.absolute-path.read-only`，并包含 `/`。
  - 修改 entitlements 后必须重新运行 `JobsTerminalOpener.xcodeproj` 主 App，让扩展重新签名、注册并启用。
  - 确认菜单来自 `JobsTerminalOpener`，不是旧服务或其它同名工具。
  - 如果扩展日志里没有 `request terminal open via`，说明当前点击没有进入新版扩展；重新构建并确认 `pluginkit` 指向最新 `JobsTerminalFinderSync.appex`。
  - 如果扩展日志里已经有 `delegate terminal open request accepted`，但 `/tmp/JobsTerminalOpener.log` 没有 `application open urls=`，说明 URL Scheme 没有被当前宿主 App 接管；重新运行主 App 或重新构建。
  - 如果系统临时目录中的 `JobsTerminalOpener.log` 已经出现 `terminal command exit=0`，但新窗口停在错误目录，优先确认正在运行的是新版构建，并检查 Finder 选中项是否为目标文件或文件夹。
  - 如果新窗口仍显示临时 `.command ; exit;`，说明 Finder 仍在调用旧版构建产物；重新构建、注册并重启 Finder。
  - 重新点击 App 内的 `重新启用扩展`，再重启 Finder。

- 新窗口出现大量 `quote>`：
  - 这是交互 zsh 解析多行引号时的续行提示。新版 Pod 直接发送单行 `cd -- <安全引用的目标路径> && pod install`；代码地图和空白 Commit 发送单行启动命令，由子进程读取私有 `.zsh` 文件。
  - 更新已经安装的 `JobsTerminalOpener` 构建后重新右键启动；代码地图和空白 Commit 的载体会在结束、失败或受控中断时清理，终端窗口保留。

- 依赖操作没有出现在右键菜单：
  - 先打开 `JobsTerminalOpener` App，确认对应功能已勾选并点击“保存功能选择”；也可以重新运行上级安装脚本改变初始组合。
  - `pod install`：确认右键的当前文件夹同层同时包含普通文件 `Podfile` 和至少一个 `*.xcodeproj` 目录包；点击后直接在 Terminal 执行安装。
  - `flutter pub get`：确认右键的当前文件夹直接包含 `pubspec.yaml`、`lib/`，并且 `pubspec.yaml` 中存在有效的 `sdk: flutter` 声明。
  - Finder 菜单打开后才补齐文件不会实时刷新当前菜单；关闭菜单后重新右键。

- CodeGraph 操作没有出现在右键菜单：
  - 确认右键目标是普通文件夹，不是文件、`*.xcodeproj` 等 Finder 包文件或多选目标。
  - 首次缺失 CLI 时会先等待回车确认安装，再检查并补齐所需 Node/npm 和 Homebrew；如果新装 Homebrew，还会询问安装路径，精确输入 `YES` 选择系统目录，其它输入或回车选择用户目录。
  - `/bin/bash` 或系统 `curl` 属于自动引导的最上游条件；它们不可用时，Terminal 会打印具体错误并停止，不会继续初始化项目。
  - 查看 `JobsTerminalOpener-CodeGraph.*` 日志。安装失败或修复后仍不健康时停止地图操作；已有健康工具直接使用，菜单不主动执行全局升级。

- `pod install` 失败或等待输入：
  - 查看 Terminal 中 `pod` / `Podfile` 的原生提示，按目标项目要求处理环境、来源或网络问题；需要中止时按 `Ctrl+C`。
  - 如果仍出现旧版确认、升级或自检界面，重新构建并安装 `JobsTerminalOpener`，再重新右键启动；已打开的旧终端任务不会自动更新。

- 空白 Commit 并 Push 失败：
  - 确认右键目标是普通文件夹，且当前文件夹位于 Git 工作树内。
  - 暂存区有内容时会主动停止，避免把文件变更带入空白 Commit；先处理或取消暂存内容后再执行。
  - detached HEAD、无上游且远程不唯一、Git 用户信息未配置或网络鉴权失败都会保留明确的 Terminal 输出。
  - Commit 已创建但 Push 失败时，不自动回滚本地历史；根据 Terminal 打印的哈希修复远程或鉴权后重新 Push。

- 查看扩展调试日志：

  ```shell
  log stream --predicate 'process == "JobsTerminalFinderSync"' --style compact
  ```

  ```shell
  tail -n 200 "$HOME/Library/Containers/com.jobs.JobsTerminalOpener.FinderSyncExtension/Data/Library/Application Support/JobsTerminalFinderSync/FinderSync.log"
  ```

  ```shell
  tail -n 200 "/tmp/JobsTerminalOpener.log"
  ```

  扩展日志重点看 `action=`、`request terminal open via` 和 `delegate terminal open request accepted`；宿主 App 日志重点看 `application open urls=`、`terminal action=`、`terminal command exit=` 和 `terminal activate attempt=`。

## 六、<span id="install-uninstall">安装与卸载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

菜单安装与卸载统一使用 [图形管理入口](./【MacOS】管理用终端打开Finder扩展.app)。直接打开面板，选择“安装 / 更新”或“卸载”并勾选当前范围内的功能；默认空选，点击操作按钮即确认。功能整行可切换勾选，失败日志入口保留独立动作，拖动、滚动和执行中不误选。每项显示等待、正在安装 / 卸载、成功或失败；底部日志实时滚动，可选择复制或复制全部。运行中锁定选择，关闭直接退到 Dock（程序坞）及系统状态栏，不询问、不打断任务；空闲关闭时选择后台或完全退出，默认后台。状态项可恢复原面板，完成后继续驻留供查看结果与日志。首次打开或面板源码更新后会在后台编译，失败以桌面提示和启动日志说明。

原同名 `.command` 入口保留，终端只负责唤起独立 GUI，随后结束启动脚本；本次启动任务结束后自动关闭对应终端页，安装 / 卸载、进度与实时日志均由 GUI 后台处理。已有交互 Shell 中手工调用时保留原工作会话。内部实现为 `Scripts/【MacOS】ManageExtension.zsh/【MacOS】ManageExtension.zsh`；完整仓内单功能入口使用总面板的受限范围。可独立复制的包须整体保留 `.command`、`.app`、Scripts、工程源码和资源。

启动器按自身位置定位配套文件，不依赖本机固定目录或启动时的工作目录。`.command` 会把当前包目录传给同名 App；直接打开 App 无法定位 `Scripts` 时，按提示选择同时包含同名 App 与 `Scripts/` 的原始目录，取消选择不会执行安装或卸载。

每项失败后，点击红色带下划线的“失败，见日志”，会新建 Terminal 会话并用 `cat` 显示本次完整会话日志；现有任务继续，已有终端保留。“日志文件”按钮仍用于在 Finder 中定位原始日志。

本目录只保留一个裸露的管理脚本，与本 README 平级，统一提供安装 / 更新和卸载。原有独立构建能力仍保留。

### <span id="jobs-toc-heading-14" data-jobs-toc="v2">[【MacOS】管理用终端打开Finder扩展.command](./【MacOS】管理用终端打开Finder扩展.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 独立构建、注册并启用本工程的“用终端打开”等九项功能 Finder 扩展。

- 先决条件是完整 [**Xcode**](https://developer.apple.com/xcode)：脚本体检 `xcodebuild`、macOS SDK、`pluginkit` 等系统命令与工具链健康，缺失时明确停止，不自动改 `xcode-select`。
- 选择安装模式后立即执行，无需终端二次确认；构建产物固定在 `./work/DerivedData/Build/Products/Debug/`，注册后打开宿主 App 并重启 Finder。
- 九项功能的勾选默认值由宿主 App 提供，可在其主窗口调整后即时生效。日志为系统临时目录中的 `JobsTerminalOpenerInstall.log`。
- 总面板功能 ID 为 `file_content`，对应本包动作 `file-content`。独立管理器显式传入 `--features file-content` 安装时与已有选择取并集；卸载同一动作时保留兄弟功能，最后一项关闭后才卸载整个扩展。旧产物缺少默认值元数据时仍按旧六项恢复，不自动把新增入口视为已开启。

**卸载模式：**

> **目的：** 卸载 JobsTerminalOpener 的 Finder 扩展，移除对应右键菜单入口并保留工程源码。

- 阅读自述并回车，检查系统工具，显示当前扩展注册状态与待处理路径。
- 停用扩展，停止宿主 APP 和扩展进程，再注销相应 Finder Sync 注册；选择卸载即执行，无需终端二次确认。
- 清理对应构建 APP、运行标记、旧日志及 Automator 服务残留；源码目录保留，结束时重启 Finder。
- 日志为系统临时目录中的 管理入口同名 `.log`（以面板底部日志为准）。

## 七、<span id="repository-layout-and-entrypoints">本仓目录与脚本入口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

以下为本工程源码与维护入口；依赖环境、Git 元数据、构建缓存和生成产物略去。

```text
.
├── 【MacOS】管理用终端打开Finder扩展.command
├── assets/
├── icon.png
├── JobsTerminalFinderSync/
│   ├── FinderSync.swift
│   ├── Info.plist
│   ├── JobsTerminalFinderSync.entitlements
│   └── TerminalOpener.swift
├── JobsTerminalOpener/
│   ├── AppDelegate.swift
│   ├── Info.plist
│   ├── JobsTerminalOpener.entitlements
│   ├── main.swift
│   └── MainViewController.swift
├── JobsTerminalOpener.xcodeproj/
├── JobsTerminalShared/
│   ├── DependencyProjectValidator.swift
│   └── FinderMenuFeatureConfiguration.swift
├── README.md
├── Tests/
│   ├── DependencyProjectValidatorTests.swift
│   ├── CodeGraphDependencyCommandTests.rb
│   ├── TerminalRequestTransportFixture.swift
│   ├── FileVolumesTests.rb
│   ├── FileContentViewerTests.rb
│   └── TerminalRequestTransportTests.rb
└── Scripts/
    ├── CleanBuildArtifacts.zsh
    ├── FileVolumes.zsh
    ├── ViewFileContent.zsh
    └── 【MacOS@Xcode】EnableFinderExtension.zsh/【MacOS@Xcode】EnableFinderExtension.zsh
```

* `JobsTerminalOpener/` 保存宿主 APP；`JobsTerminalFinderSync/` 保存 Finder 扩展与菜单逻辑；`JobsTerminalOpener.xcodeproj/` 保存工程和构建阶段配置。
* `JobsTerminalShared/` 保存九项功能选择与依赖项目识别的共享实现。
* `Scripts/` 保存构建后自动注册入口；工程根只保留一个裸露管理脚本，统一提供独立安装 / 更新与卸载。

### <span id="jobs-toc-heading-16" data-jobs-toc="v2">[EnableFinderExtension.zsh](./Scripts/【MacOS@Xcode】EnableFinderExtension.zsh/【MacOS@Xcode】EnableFinderExtension.zsh)</span><!-- jobs-toc:heading-end -->

> **目的：** 在 Xcode 构建后注册、启用 JobsTerminalOpener 扩展并刷新 Finder。

* 由 Xcode Build Phase 传入构建目录和 APP 名称后自动调用，日志写入系统临时目录。
  * 外层安装器设置 `JOBS_SKIP_FINDER_EXTENSION_BUILD_PHASE=1`：跳过，由外层统一处理。
* 读取扩展状态并停止旧宿主进程，定位本次构建 APP 内的扩展。
  * 扩展目录缺失：保留刷新标记，交给后续 APP 启动处理。
* 注册并请求启用扩展，轮询系统状态；成功后重启 Finder 并清理标记。
  * 未确认启用：保留标记和日志；该构建阶段入口最终返回成功，不把它视作菜单已生效的证明。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>

<a id="build-artifacts"></a>
### <span id="jobs-toc-heading-17" data-jobs-toc="v2">清理构建产物</span><!-- jobs-toc:heading-end -->

总管理器中勾选“清理 Android / OpenHarmony 构建产物”，沿用 `clean_build_artifacts` 安装标识与 `clean-build-artifacts` 功能 / URL 动作。选中一个已识别的 Flutter、Android 或 OpenHarmony 工程文件夹，或在对应工程根目录内部空白处右键时，显示同名入口。空白菜单只提供此清理功能，点击时重新读取当前目录，忽略残留选中项。未知目录、文件、目录包、多选及普通桌面空白隐藏；iOS 清理位于 `iOS / CocoaPods 辅助工具 → 清理 iOS/Xcode 构建产物`。Flutter 完整清理使用 `Flutter开发相关辅助工具 → Flutter清理维护工具 → 清理当前Flutter项目构建产物`。安装和菜单识别本身不会清理工程。

#### <span id="jobs-toc-heading-18" data-jobs-toc="v2">菜单标题与工程识别</span><!-- jobs-toc:heading-end -->

Finder 与宿主使用共享的 `buildArtifactProjectKind(at:)` 识别，终端脚本执行时再次检测。只以所选目录为根，不向父目录借用工程标记，也不会把包含多个项目的普通父目录当成批量清理入口。识别优先级为 **Flutter → OpenHarmony → Android → iOS/Xcode**；Flutter 即使混有同层原生工程标记，也继续按 Flutter 根目录的两平台范围处理：

| Finder 标题 | 当前目录的识别依据 |
| --- | --- |
| `清理 Android / OpenHarmony 构建产物`（Flutter） | 当前层普通 `pubspec.yaml` 的 `dependencies.flutter.sdk` 声明 Flutter；支持常见块映射、单行 flow 与引号，不要求已经创建 `lib/`。尚无可识别的平台目录时仍显示，执行后提示没有可清理产物。 |
| `清理 Android / OpenHarmony 构建产物`（OpenHarmony） | Hvigor 工程或模块：同时有 `hvigorfile.ts` / `hvigorfile.js`、`build-profile.json5`、`oh-package.json5`，以及 `AppScope/app.json5` 或 `src/main/module.json5`。覆盖原生工程，以及单独选中的 Flutter `ohos/` 平台工程。仅文件夹名叫 `ohos` 不算识别成功。 |
| `清理 Android / OpenHarmony 构建产物`（Android） | 当前层有 Gradle 构建或 settings 文件，且本构建内有 Android 插件声明或带 Gradle 配置的模块 `src/main/AndroidManifest.xml`。 |
| iOS 子菜单中的 `清理 iOS/Xcode 构建产物` | 同层 `*.xcodeproj/project.pbxproj` 中有 iOS SDK、iOS 部署目标或 iPhone 平台配置。当前仅支持 iOS Xcode 工程，不代表所有 Xcode 平台；本包外层隐藏该项。 |

#### <span id="jobs-toc-heading-19" data-jobs-toc="v2">清理范围</span><!-- jobs-toc:heading-end -->

| 工程 | 清理白名单 |
| --- | --- |
| Flutter 两平台入口 | 经单独识别的 `android/`、`ohos/` 平台白名单；对应平台存在时清理根目录的 `build/app/`、`build/ohos/`。保留 `build/ios/`、其它共享或自定义输出、`.dart_tool/`、iOS DerivedData 和桌面 ephemeral。 |
| Flutter 完整清理（Flutter 子菜单） | 默认模式清理 `build/`、`.dart_tool/`；经单独识别的 `android/`、`ios/`、`ohos/` 平台产物；桌面平台 Flutter ephemeral 目录。 |
| OpenHarmony | 当前根目录 `build/`、`.hvigor/`；本工程内同时有 `build-profile.json5` 和 `src/main/module.json5` 的模块，其 `build/`、`.hvigor/`。包括默认构建目录内的 HAP / APP / HAR 等产物，不按扩展名扫描删除其它位置的包。 |
| Android | 当前 Gradle 根目录 `build/`、`.gradle/`、`.kotlin/`；本构建内有 Gradle 配置的模块 `build/`、`.cxx/`、`.externalNativeBuild/`。 |
| iOS/Xcode | 当前工程 `build/`、`DerivedData/`；Xcode 默认 DerivedData 中，只有 `info.plist` 的 `WorkspacePath` 精确指向当前层工程 / 工作区的 `Build/` 才会清理；Flutter iOS 还清理 `Flutter/ephemeral/`。 |

选中 Flutter 根目录时，两平台入口始终传入 `--android-openharmony`；统一子菜单的 `清理当前Flutter项目构建产物` 保持默认完整模式。只选中 `ohos/` 时，清理范围限于该目录，不向上删除 Flutter 根目录的产物。Android / OpenHarmony 的自定义输出、根 `build/` 内无法明确归属两平台的其它目录保留，可用 Flutter 完整清理处理。

执行前列出识别类型、工程路径和实际存在的产物，输入 `CLEAN` 才删除；其它输入取消。请先停止构建。保留源码、锁文件、Pods、`oh_modules`、`node_modules`、`entry/libs/flutter.har` 等依赖包、Gradle / Hvigor 工具配置、FVM SDK、签名、其它工程的 DerivedData 和全局共享缓存。自定义输出路径不推断、不删除；扫描模块时不进入依赖目录及嵌套独立 Gradle / Git / Flutter / 鸿蒙应用工程。清理目标或父路径是链接时停止，产物内部的符号链接只移除链接本身。

可单独运行 `zsh Scripts/【MacOS】CleanBuildArtifacts.zsh/【MacOS】CleanBuildArtifacts.zsh /工程路径 --detect` 获取工程类型（未知类型返回非零退出码）；`--dry-run` 只预览；省略选项进入确认；`--yes` 供明确授权的无人值守调用。追加 `--android-openharmony` 限定两平台范围，可与前述任一模式组合；该范围拒绝原生 iOS 工程。无需安装 Flutter / Gradle / CocoaPods / DevEco Studio，不执行项目提供的脚本。

鸿蒙工程标记参考华为的[工程级 build-profile.json5](https://developer.huawei.com/consumer/cn/doc/doccenter-deveco-studio/ide-hmos-hvigor-build-profile-app)，构建命令与目录边界参考 [Hvigor 命令行](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/ide-hvigor-commandline)。本功能使用保守目录白名单，不调用 Hvigor。

#### <span id="jobs-toc-heading-20" data-jobs-toc="v2">为未来工程类型保留的扩展接口</span><!-- jobs-toc:heading-end -->

当前只支持上面四类；普通 Dart、Java Gradle、纯 macOS Xcode、旧式鸿蒙 Gradle 或无法识别的目录均不显示入口，也不做通用 `build/` 删除。新增工程支持应按以下接口接入，不能只新增一个菜单标题：

1. 在 `JobsTerminalShared/DependencyProjectValidator.swift` 的 `BuildArtifactProjectKind` 增加类型和 `menuTitle`，在 `buildArtifactProjectKind(at:)` 增加只读识别规则，明确当前层标记和识别优先级。该接口返回 `nil` 即隐藏入口，同时让宿主拒绝执行。
2. 在 `./Scripts/【MacOS】CleanBuildArtifacts.zsh/【MacOS】CleanBuildArtifacts.zsh` 增加对应 `jobs_clean_<类型>` 检测与候选目录收集函数，接入 `jobs_clean_main` 的类型分支和删除前复检。候选路径统一进入 `candidates`，继续使用 `jobs_clean_validate`、预览和 `CLEAN` 确认；禁止未知类型兜底和猜测全局缓存归属。`--detect` 返回值必须与 Swift 类型的 `rawValue` 一致。
3. 补充菜单标题、检测一致性、清理范围、依赖保留、嵌套工程和符号链接测试，再更新此处识别依据及白名单。若新增 Flutter 平台，还需说明“Flutter 根目录整体清理”和“平台目录单独清理”的区别。

回归：`ruby Tests/BuildArtifactCleanerTests.rb/BuildArtifactCleanerTests.rb`（包含真实 Swift 检测器与脚本的一致性检查）、`ruby Tests/TerminalRequestTransportTests.rb/TerminalRequestTransportTests.rb`，以及仓库根目录的 `ruby Tests/DesktopFinderMenuTests.rb`。测试只操作临时夹具，覆盖三种工程的统一标题、Flutter 两平台与完整清理范围、OpenHarmony 原生 / Flutter 平台、多模块、类型优先级、未知工程隐藏、iOS 保护、取消、特殊路径、链接保护和重复执行。清理脚本支持四类工程，自包含副本打包到统一工具内。
