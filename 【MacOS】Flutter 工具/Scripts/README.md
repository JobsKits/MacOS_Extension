# Flutter 菜单实现

## 🔥 <span id="前言">前言</span>

> 当前总行数：51（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

这里实现访达的项目菜单、配置窗口和工具脚本。

菜单、FVM 要求、修复范围与安装流程见 [功能说明](../README.md)。

## 一、<span id="配置窗口与运行前检查">配置窗口与运行前检查</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

配置窗口的构建入口为 [BuildSetupWindow.zsh](./【MacOS】BuildSetupWindow.zsh/README.md)，工程 `Build Setup Window` 阶段和输入清单使用同一包装路径。先复制工具资源，再将 `SetupProjectWindow.swift` 编译成随包 `Tools/JobsFlutterSetup`，最后才进入原扩展登记阶段；构建测试直接执行工程中的真实阶段命令。

RN 的配置窗口复用这里的构建脚本和窗口源码，通过 `--rn` 选择自己的平台及业务脚本。更新共享文件后，[同步 RN 独立包](../../【MacOS】前端开发相关辅助工具/Scripts/【MacOS】BuildRNSetupWindow.zsh/README.md#sync)。

**运行前环境体检：** 项目 SDK 与公共缓存准备完成后，先展示 iOS、Android、OpenHarmony 三端状态，再选择设备；仅本次运行平台必须全部通过，其它平台缺项不阻断。检查 SDK 构建能力、当前依赖索引和平台工具链；鸿蒙额外检查 DevEco／HDC／OHPM／Hvigor／Java、`ohos/` 工程结构及原生插件声明。失败、超时、结果无法解析或体检资源缺失时停止，不进入目标预缓存或后台运行。体检本身不安装工具、不切换 SDK、不生成平台源码；先使用“一键配置 Flutter 项目”及对应平台体检入口处理缺项，再重新运行。原始检查输出保存在操作日志旁的 `.preflight.*` 文件。检查通过仍需以实际构建和设备启动结果验收。

**SDK 获取策略：** 必需 SDK 的下载、安装中的网络获取及 Flutter 首次启动补齐 Dart / 引擎组件，默认失败自动持续重试，直到成功或用户按 Ctrl+C / 结束进程；不再询问是否重试，也不设次数或总时长上限。退避默认为 2、4、8、16、30 秒；`JOBS_SDK_RETRY_DELAY` / `JOBS_SDK_RETRY_MAX_DELAY` 可配置。保留工具原生进度与已有缓存，每次获取输出追加保存到原日志旁的 `.attempts.log`；版本选择、真正的许可证 / 权限操作及原始入口确认保留。确定的权限、磁盘、架构、参数或不存在版本错误直接说明原因并停止；项目构建与代码生成失败不整体重放。`--check` / `--help` 继续只读。

## 二、<span id="菜单分组与安装清单">菜单分组与安装清单</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

Finder 直属分组为“拉取Flutter项目工程相关依赖”“提取Flutter项目工程依赖”“导入Flutter项目工程依赖”“安装/切换Flutter运行环境”“Flutter 资源与构建依赖”；只改变显示层级，各动作继续受对应安装开关控制。`native-dependencies` 显示为资源与构建依赖组内的“准备原生库与构建依赖（组合操作）”；`sdk-version` 位于“Flutter项目体检”首项。环境组含 Flutter SDK、Flutter@OpenHarmony SDK、Java SDK；资源与构建依赖组按“下载Gradled分发与构建插件”“下载Flutter平台资源”“准备原生库与构建依赖（组合操作）”顺序显示。菜单树及 FAQ 见[功能说明](../README.md#dependency-faq)。

`import-dependencies` 调用 `./Tools/【MacOS】ImportFlutterDependencies.zsh/【MacOS】ImportFlutterDependencies.zsh`：终端输入或拖入完整导出目录，先由 `ImportFlutterDependencies.dart --validate-only` 只读验证并显示计划，通过后精确输入 `YES` 才写入项目本地依赖与 `pubspec_overrides.yaml`。原覆盖文件备份后保留；目标 pubspec 原始覆盖区与快照完整原文一致时可恢复为本地依赖，其它同名覆盖冲突停止；不自动 `pub get`。引擎复用同目录 `ExtractFlutterDependencies.dart` 的解析器，两个 Dart 文件必须一并打包。使用边界与恢复方法见[导入说明](../README.md#dependency-import)。

`import-all-dependencies` 的一键导入由 `Tools/【MacOS】一键迁移Flutter依赖.zsh/` 承接：计划扫描和确认后的校验、备份、合并各自显示 `HH:mm:ss` 已耗时，交互每秒刷新、纯文本和日志每十秒记录，结束显示阶段总用时；等待用户选择或输入时停止刷新。详细确认与冲突策略见[一键迁移入口说明](./Tools/【MacOS】一键迁移Flutter依赖.zsh/README.md)。

安装器的子功能清单位于当前用户应用支持目录 `JobsFinderExtensions/flutter-tools-features.conf`：总管理器安装只增加所选动作、卸载只减去所选动作；本包管理入口通过 `--features` 指定动作，省略时处理全部 45 项（2026-10-30，按共享 `FlutterToolsAction` 的可执行叶动作计数）。各类依赖分别勾选，仍有动作时保留共享 App 与配置，最后一项才注销并清除清单。脚本资源仍统一打包到 App，禁用动作由 Finder 与宿主在派发前拦截。

## 三、<span id="配置任务与窗口交互">配置任务与窗口交互</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

`project-setup` 通过 `./Tools/【MacOS】OpenSetupWindow.zsh/【MacOS】OpenSetupWindow.zsh` 启动原生窗口。Xcode 宿主复制 Tools 后、最终签名前，由 [BuildSetupWindow.zsh](./【MacOS】BuildSetupWindow.zsh/【MacOS】BuildSetupWindow.zsh) 按目标架构与最低系统编译 `SetupProjectWindow.swift`，成品写到构建产物 `Resources/Tools/JobsFlutterSetup`，源码目录和 Git 中不保存二进制。启动器优先使用随包可执行文件，目标电脑无需安装 CLT 或 Swift 编译器。只有源码入口缺少二进制时才调用本机编译器，若缺少 CLT 会提示安装或使用完整构建包。跳过 Finder 登记的环境变量仅控制登记阶段。宿主先复制私有 Tools 载体，窗口通过 `forkpty` 在真实终端中运行 `SetupFlutterProject.zsh`。

平台列表始终可见。Flutter 窗口默认勾选工程中已有的 Android、iOS、MacOS、Web，RN 窗口仍默认空选。点击「选择需要配置的平台（多选）」全选可选项，再点清空。部分选中时点击补齐全选。单项和批量勾选都会更新标题后的已选数量。已锁定的平台保持勾选并计入总数。不选平台也可启动，只准备公共 Flutter SDK 并保存工程环境。每个平台进入专属配置时才锁定。运行或暂停时，尚未开始的平台仍可增减。蓝色项目名居中显示在左侧控件和右上角的大号正圆按钮之间，点击可切换为绝对路径。

点击圆形按钮启动。运行时，按钮中央显示整轮配置的总耗时，省略多余的前导零，如 `1:05`。点击数字暂停，再点继续图标恢复。等待输入和手动暂停的时间不计入。调整平台选择时，圆键位置和直径保持不变。运行时，一颗带拖尾的蓝色彗星沿按钮外缘顺时针旋转。等待输入期间继续旋转，启动前、手动暂停、结束或启用「减少动态效果」时不旋转。任务尚未结束时，关闭窗口可选择后台继续或结束任务。最小化后，单击屏幕顶部菜单栏里的配置图标即可恢复窗口。

任务结束后，圆形按钮保留最终总耗时，时间下方显示「全部完成」「部分完成」「未完成」或「已取消」。只统计本轮勾选的平台。未勾选平台时，按公共 SDK 的配置结果判断。交互细节见[一键配置](../README.md#project-setup)。

`NSSplitView` 上半区按平台分行。启动前勾选或取消勾选即可增减预览行，不启动配置或计时。各行首个节点靠近平台名，同序号节点上下对齐，进度线只连接本行的节点。行首用大号字显示平台名，平台配置成功后变绿。名称下方的总耗时与左侧平台列表共用计时，等待输入和手动暂停时停表。

Flutter 和 RN 的每段连线都由右侧节点决定虚实。右侧仍为 `pending` 时画虚线，离开 `pending` 后画实线。只有左侧已成功且右侧已开始时，该段连线才变蓝。

公共 Flutter SDK 放在首个使用它的平台行开头，不勾选平台直接启动时单独成行。HarmonyOS 行使用独立的适配版 SDK。调整选择时保留已开始步骤的进度和用时。平台较多时可上下滚动查看。每个阶段的耗时和子步骤仍在本列内独立滚动。

## 四、<span id="终端日志和进度">终端日志和进度</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

终端默认显示。点击「打开日志」左侧的「隐藏终端」可完全收起终端和分隔条，PTY 继续接收输出并记录日志。收起后若任务等待输入，进度区显示黄色的「等待终端输入」。终端保持收起，点击提示可展开。点击「显示终端」可查看此前输出、继续输入，并可上下拖动分隔条调整高度。WebKit 尺寸改变时，xterm Fit 按内侧可用空间计算完整行列，窗口通过 `TIOCSWINSZ` 同步给 PTY。下半部 WebKit 只加载随包 `SetupGUIAssets/terminal.html`、固定 xterm / Fit 资源，将按键和尺寸变化发回 PTY。WebKit 不访问远程网页。URL 以蓝色下划线显示，Gradle 版本详情字段整行以及 `flutter --version --machine` 的版本 JSON 显示为绿色，内含的 URL 保留蓝色下划线。显示配色不写回原始日志。退出前排空剩余输出，原始 ANSI 日志完整保存在独立私有会话目录。只有此动作使用新窗口，其余动作沿用现有 Terminal 派发。

里程碑通过 `JOBS_FLUTTER_SETUP_EVENTS` 指向本次 `events.jsonl`，每行包含 `id`、`parent`、`title`、`state`、`message`，可选 `version` 为后端实际检测版本（`pe_event` 第六参数）。阶段耗时和子步骤各占一行，文字和图标作为整体在对应节点下方居中。子步骤有版本时显示为 `名称@版本`，例如 `Java SDK@21.0.13.1`。Dart 和 Flutter 的工具项使用 `Dart/Flutter SDK`。后续事件省略版本时保留最近实测值，悬停可查看完整信息。窗口工具版本及构建号读取唯一随包 `Tools/SetupVersion.json`，不与源码重复写死。子节点以点分段，例如 `platforms.android.sdk`。Apple 平台将 `pub.flutter` 和 `pub.spm` 分列显示，有 `Podfile` 时另显示 `pub.pods`。

`pending` 的标题为灰色，进度线下隐藏整行「○ 等待」。`running` 的标题为绿色，`succeeded` 的标题为蓝色。阶段正常运行时和完成后，进度线下首行只显示用时，如「耗时：00:04」。标题上方省略重复摘要。手动暂停、`failed` 和 `attention` 的提示在底栏显示。`setup.input` 报告实际等待时，底栏显示「等待中」。显示消息不替代原始终端日志，未知事件不执行命令。GUI 只记录 PTY master 输出，不额外记录键盘输入。密码是否回显仍由真实终端程序控制。

`gradle-download` 在通用 FVM 门禁前交给 `DownloadProjectGradle.zsh`，共享 `ProjectEnvironment.zsh` 读取本机选择并记录日志。`WrapperDistributionCache.zsh` 依据官方 URL 散列计算实际 ZIP / 解压目录，用所选 JDK 的 `javac` 在本次临时目录编译小型缓存助手，通过 Wrapper 同名 `.lck` 的 Java FileLock 原子发布已验 SHA-256 的 ZIP；不会伪造完成标记或替换已有在途文件。随后实际 Wrapper 有界 `--version` 验证本地复用，插件预热才进入 `Gradle help`。完整行为、超时、恢复与平台限制见[配置与下载说明](../README.md#project-setup)。

已启用的鸿蒙打包入口对所有合法 Flutter 根目录可见；点击后检查 `ohos/` 及两份清单，未适配时明确提示并停止。`./Tools/【MacOS】DispatchFlutterTools.zsh/【MacOS】DispatchFlutterTools.zsh` 是唯一分发入口；`Tools/FlutterProjectTools.dart` 处理双层体检、两类代码修复与维护；`RepairAndroidSdk.zsh` 复用 `AndroidSdkSupport.zsh` 的组件引导。`RetireLegacyFlutterMenus.zsh` 只在统一扩展已启用后停用旧 Flutter 入口。

## 五、<span id="依赖准备与源码提取">依赖准备与源码提取</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

`pub-get` 在通用 FVM 门禁前交给 `Tools/【MacOS】InspectFlutterProject.zsh/【MacOS】InspectFlutterProject.zsh <项目> pub-get`。自述与确认后优先读取项目 `.jobs/flutter-environment.json` 中明确选择的本机 SDK，检查同套 Flutter / Dart；记录失效、损坏、跨系统或路径异常时停止，不切换到另一套 SDK。无记录时保留原 FVM 声明检查与包内 `Tools/【MacOS】ManageFlutterVersion.zsh/【MacOS】ManageFlutterVersion.zsh --project <项目>` 的安装 / 切换、复检流程。取消或失败不拉取，不任取全局 SDK，其它动作的 FVM 门禁保留。日志为系统临时目录 `InspectFlutterProject.log`，SDK 管理日志与快照另存 `JobsFlutterVersionMgr.*`。`--check` 只核对文件和计划，不启动管理器、调用 SDK 或写日志。

`android-dependencies`、`pods-dependencies`、`spm-dependencies`、`ohos-dependencies`、`native-dependencies`、`flutter-precache`、`web-dependencies` 同样在通用门禁前交给 [FetchProjectDependencies.zsh](./Tools/【MacOS】FetchProjectDependencies.zsh/【MacOS】FetchProjectDependencies.zsh)，固定映射到 `--kind android|pods|spm|ohos|native|precache|web`，复用 [ProjectDependencies.zsh](./Tools/【MacOS】ProjectDependencies.zsh/【MacOS】ProjectDependencies.zsh) 的目标依赖内核。确认后可按需准备本项目 SDK / Pub / 平台工具；本机环境记录失效时停止并提示重新配置。单项入口支持 `--project`、`--kind`、可选 `--platform` 与 `--check`；只读检查不启动 SDK、下载、工程构建或创建日志。独立安装 / 卸载按动作过滤菜单，不新增顶层 Flutter 组或额外 App。

独立 `flutter-precache` / `native-dependencies` 首屏在回车确认前逐行说明命令、制品示例、平台包与实际构建边界，子项缩进；自述不启动下载。资源与组合步骤见 [FAQ](../README.md#dependency-faq)。

WindowsOS 在 Mac 上预检桌面工程，解析 Pub 后提示到 Windows 完成工具链配置。其他平台的一键配置在 Pub 之后按需解析 Android Maven、Apple Pods 和 Swift 包、OpenHarmony OHPM／Hvigor 或 Web 锁定依赖。完成后返回配置结果，不探测设备、不选择启动项，也不编译、安装或启动应用。要触发 FFI、CMake 或插件延迟下载，可使用独立的 `native-dependencies` 构建入口。`flutter-precache` 只缓存同套 Flutter 的平台资源，不等于 Android SDK / NDK / CMake 等系统工具，也不代替原生依赖；完整能力矩阵和编译、宿主、离线边界见[分层依赖说明](../README.md#dependency-layers)。

Apple 的依赖配置只生成必要的工程文件并解析包。[工程依赖工具链模块](./Tools/【MacOS】工程依赖工具链.zsh/README.md)随 `Tools` 文件夹完整打包，处理 Node / 固定包管理器准备、鸿蒙环境激活复检与 SPM 实际缓存桥接；Web / Apple 不强制 JDK。平台快照 v2 补齐 Web SDK、缓存引擎包和配对 stamp，兼容旧 artifacts 快照，详见[平台快照](./Tools/README.md#platform-archives)。隔离回归覆盖配置参数、实际缓存消费、工具版本、缺失修复、取消和导入冲突。

`extract` 使用包内 `./Tools/【MacOS】ExtractFlutterDependencies.zsh/【MacOS】ExtractFlutterDependencies.zsh` 与同目录 Dart 引擎，只读提取已解析的 Pub 源码。排除 `.plugin_symlinks` 和包内、嵌套示例中的 `linux/flutter/ephemeral`、`windows/flutter/ephemeral`、`macos/Flutter/ephemeral` 生成目录，其余平台源码保留；失效、包外或循环链接跳过，终端及 `manifest.json` 的 `warnings` 记录包名、相对路径和原因，真实包根或普通源码缺失仍报错。详细范围见 [依赖提取说明](<../../【MacOS】提取 Flutter Pub 依赖/README.md>)。在目标 Mac 取得当前源码后，通过管理入口重新“安装 / 更新”以载入 App 资源，再从 Finder 发起新请求；旧临时目录的 `launch.zsh` 不会刷新资源。

Pub 的 `extract` / `import-dependencies` 仍只处理原格式的包源码、许可证和清单。平台缓存另由 `export-{kind}-dependencies` / `import-{kind}-dependencies` 配对动作处理，`kind` 为 `gradle|pods|spm|ohos|native|precache|web`；export 动作位于“提取Flutter项目工程依赖”，import 动作位于“导入Flutter项目工程依赖”，逐项开关由同一共享包管理。分发给 `Tools/【MacOS】ArchiveProjectDependencies.zsh/【MacOS】ArchiveProjectDependencies.zsh --mode export|import --kind <类别> --project <项目>`，复用包内 `NativeDependencyArchive.dart`；不执行归档内脚本、不自动联网补齐。导入先完整校验宿主、工具版本、工程锁指纹、逐文件 hash 与冲突，再精确 `YES` 确认并复检；同名不同内容拒绝覆盖。范围、共享缓存与跨机边界见[平台快照说明](../README.md#dependency-archives)。

## 六、<span id="工具链、打包和项目清理">工具链、打包和项目清理</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

`ohos-sdk-manage` 在 FVM 门禁前交给 `Tools/【MacOS】ManageHarmonyFlutterVersion.zsh/【MacOS】ManageHarmonyFlutterVersion.zsh --project <目录>`，从 CPF-Flutter 源查询发布标签，下载到独立缓存后固定项目 FVM；`java-manage` 同样在门禁前交给 `Tools/【MacOS】ManageProjectJava.zsh/【MacOS】ManageProjectJava.zsh --project <目录>`，管理 jEnv 与 `.java-version`。两个脚本均支持 `--check` 只读模式，安装后使用 App 内自包含资源。存在项目 Java 声明时，分发器通过 `pj_bind_project_java` 为普通工具注入本次 `JAVA_HOME`、`PATH` 和 Gradle daemon 参数，失败即停止；静态清理、静态 import 修复和版本管理不依赖 Java 绑定。

打包子菜单用 `package-ios` / `package-android` / `package-ohos` 固定动作传递平台，分发为 `PackageFlutter.zsh --project <目录> --platform ios|android|ohos`。其中 `package-ohos` 对应“📦 打包鸿蒙（HAP + APP）”，清空本次子进程的 `FLAVOR`，固定追加 `--ohos-target all --mode release`，一次构建并核对两种产物；仅已具备普通 `ohos/` 及两清单的 Flutter 项目可执行，不再弹包型选择。原 `package` 动作保留兼容旧请求。`--platform` 跳过平台选择；fzf 仅在还需选择平台或产物时检查。

旧 URL 兼容动作 `clean-build-artifacts`在 FVM 门禁前分发：用包内 `CleanBuildArtifacts.zsh --detect` 再次确认 Flutter 根目录，然后进入该脚本的路径预览和 `CLEAN` 确认。包内脚本与 `【MacOS】用终端打开/Scripts/【MacOS】CleanBuildArtifacts.zsh/【MacOS】CleanBuildArtifacts.zsh` 保持逐字节一致，通过 `Tools` 文件夹资源随 App 打包；不要求安装 Terminal 包或存在源码仓库。静态清理不运行 `flutter clean` / `pub get`，也不删除共享缓存。

清理脚本用系统 Perl 及其标准模块 `Encode` / `JSON::PP` 保守解析 `dependencies.flutter.sdk`：支持常见缩进块、单行 flow、单双引号和 UTF-8 BOM；拒绝重复依赖段、重复 Flutter/SDK 键，以及环境、开发依赖或说明正文里的误导声明。静态清理与统一菜单一样只要求合法 Flutter 依赖声明，不要求存在 `lib/`；其余旧动作保留原有目录检查。清单仅按 UTF-8 文本读取，最大 1 MiB；不执行 YAML 标签、工程脚本或安装额外解释器。

[Flutter清理维护](../README.md#maintenance) 的 16 个 `maint-*` 动作使用项目 FVM，直接进入所选操作的 fzf 复核。兼容动作 `maintenance` 先用 fzf 选择操作。清空 Pub 全局缓存和刷新依赖在复核后单独处理项目锁文件。

`Flutter项目修复` 下的 `repair-package-imports` 动作同样在 FVM 门禁前执行：先用 `CleanBuildArtifacts.zsh --detect` 核验当前层 Flutter 声明，再把选中的绝对路径作为 `--project` 参数传给包内 `RepairPackageImports.zsh`。该脚本仅使用系统 zsh / Perl，按引用文件位置解析到本项目 `lib/` 的相对 import，预览并确认后备份和写入，不调用 Flutter / Dart / FVM。与 `JobsCommand@Flutter/Flutter@MacOS/小工具/【MacOS】⚙️import =＞package💣.command/` 的主脚本保持逐字节一致；`Tools` 为 Xcode 文件夹资源，新脚本自动随 App 打包。原 `repair-imports` 动作及 Dart 引擎继续处理中文 URI 编码，两项互不替代。

## 七、<span id="扩展管理与验收">扩展管理与验收</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[ManageExtension.zsh](./【MacOS】ManageExtension.zsh/【MacOS】ManageExtension.zsh) 是本功能的内部管理器，由上级 `.command` 启动器唤起的独立 App 调用；启动器结束后，安装 / 卸载确认、逐项状态和实时日志都在 GUI 内处理。正常使用从上级管理入口进入，后台非交互参数仅由面板提交已确认的计划。

本目录的 [ManagementPanel.swift](./ManagementPanel.swift) 与 [FinderManagerGUI.zsh](./【MacOS】FinderManagerGUI.zsh/【MacOS】FinderManagerGUI.zsh) 负责随包面板和编译缓存。总进度按已处理项 / 本次所选项显示计数和百分比；成功与失败计入已处理，等待中和执行中不计入，100% 表示全部处理完毕，结果以成功 / 失败汇总为准。安装 / 更新和卸载分别计时；点击时只清零并启动当前操作计时，后台全部结束或启动失败时只冻结当前耗时。右上角以绿色大号数字显示“安装用时”或“卸载用时”，每秒刷新，结束后显示对应的总用时。用时按秒、分秒或时分秒显示，如 `9`、`31:29`、`25:01:01`，小时持续累计。底部保留进度和结果。两份耗时只在当前面板会话内独立保留。状态图标与活动指示器共用固定列并垂直居中，状态文字始终从同一位置开始；安装成功以独立绿色对勾图标和绿色“安装成功”文字显示。切换操作会显示该操作已有的耗时。支持独立复制时须连同上级 App、启动脚本、源码及资源整体保留。

真实平台安装、签名与 App 启动须单独验收。

## 八、<span id="私库迁移与设备分组">私库迁移与设备分组</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

私库配对动作 `export-private-dependencies` / `import-private-dependencies` 复用现有 zsh 包装器的 `--private-only` 模式与 Dart 引擎。范围及迁移步骤见[私库迁移](../README.md#private-dependency-migration)。

组合动作 `export-all-dependencies` / `import-all-dependencies` 在分发器的 FVM 门禁前转交 [一键迁移入口](./Tools/【MacOS】一键迁移Flutter依赖.zsh/README.md)；`FlutterDependencyMigration.dart` 与两个 Pub 引擎、包装器均由构建阶段和终端请求副本完整携带。提取默认私库、默认 ZIP、默认保留原目录；导入按结构识别原始缓存和改名目录，预检并精确 `YES` 后合并。普通 Pub 提取遵循相同范围与 ZIP 交互，专用平台提取回车转统一私库识别，非空才全取所选层。


**从终端运行的设备分组：** 设备选择分为“目前已有的真实移动端设备”“移动端虚拟设备”和“其他运行目标（桌面 / Web）”，另有重新加载入口。移动端虚拟设备按 iOS、Android、Harmony 查看各平台已有实例和列表末尾的新建入口。机型和系统选定后输入名称或直接回车采用默认名，名称有效即创建，按新实例的精确标识等待 Flutter 识别，再运行原工程和所选 Dart 入口。子层按 ← 返回，Esc / Ctrl+C 取消。工程缺少对应平台目录时保留新实例并返回选择。

## 九、<span id="独立面板与安装参数">独立面板与安装参数</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**面板与状态：** 主标题为“自定义Finder右键菜单”（繁体：自定義Finder右鍵菜單；英文：Customize Finder Context Menu）。安装 / 更新与卸载之间切换保留当前全部功能勾选；状态图标与活动指示器居中共用固定列，状态文字保持同一左边界。 功能分组支持按住标题拖动排序及跨列移动，布局保存在当前用户偏好中；默认右列仅放 Flutter，其余分组在左列。拖动和切换主题、语言或操作模式保留功能勾选、执行状态和日志；窄窗按布局顺序显示为单列。

**主题与语言：** 面板右上角可选择“跟随系统 / 黑夜 / 白天 / 液态玻璃”和“简体中文 / 繁体中文 / 藏文 / 英文 / 日文 / 法文 / 西班牙文 / 德文 / 俄罗斯文 / 韩文 / 跟随系统”，默认均为“跟随系统”。主题和语言下拉入口紧凑显示，当前文字居中；窄窗无法与标题同排时，工具组移至标题下一行并保持右对齐。选择后即时更新并保存，下次打开自动恢复；总面板、随包面板及联合 App 内置面板共用当前用户设置。切换保留勾选、安装 / 卸载任务、进度与日志；界面功能名称、状态和对话框按所选语言显示，后台工具原始日志保留原文。系统主题变化随原生外观更新，跟随系统语言在系统区域通知或窗口重新激活时重新读取。 偏好保存在当前用户的 `com.jobs.finderextensions.managementpanel.preferences` 域：`theme` 为 `system` / `dark` / `light` / `liquidGlass`，`language` 为 `system` / `zh-Hans` / `zh-Hant` / `bo` / `en` / `ja` / `fr` / `es` / `de` / `ru` / `ko`；不会写入工程或修改系统主题与语言。

**安装位置参数：** 总 worker 与单功能 worker 接受 `--install-location build|applications`，非交互调用默认 `build`。GUI 首次打开默认使用应用程序中的联合 App，并勾选安装成功后清理；显式参数或环境设置优先，用户可在面板手动取消。GUI 将“使用「应用程序」文件夹安装 / 卸载”的勾选状态作为明确参数传入，执行期间锁定该选择。不勾选时登记本地构建目录，勾选后通过[部署库](./【MacOS】AppDeployment.zsh/README.md)将完整签名功能模块收进 `/Applications/Jobs自定义右键菜单.app` 再登记；构建器始终写原来的构建目录。缺少目录写权限、同名 App 身份不符、复制或签名校验失败均报告失败，不隐式切回另一位置。

可选布尔参数 `--cleanup-build-products` 仅接受 `--action install --install-location applications`，其它组合在业务前报错。非交互 worker 默认不清理；GUI 首次打开默认勾选应用程序路线与安装成功后清理，用户可手动取消。UI 仅在应用程序安装模式显示自动清理选项，切换到卸载时隐藏但保留当前清理选择，返回安装时恢复；切换至构建目录才清空，切回应用程序路线不恢复旧勾选。成功提交之后才核验并清理该模块本轮 DerivedData，清理错误进入日志而不回滚已成功安装的联合 App。

安装 / 更新切换登记位置而保留其它位置文件；卸载只处理本次位置，缺失副本不改另一位置的功能配置。共享宿主最后一叶移除后才注销并删除该模块，联合 App 中最后一个模块移除后才删除 `Jobs自定义右键菜单.app`。原有 SDK、业务文件与源码不删除。未使用 `--manager` 的旧选择预览模式保持原计划格式，不提供位置复选框。


**独立清理与停止：** 安装位置与安装后自动清理两个复选框紧邻排列，窄窗按需换行；红色“🧹 清除构建产物”按钮位于底部主操作按钮右侧，安装 / 更新和卸载两种模式保持一致。应用程序路线显示红底白字的“🧹 清除构建产物”按钮，安装 / 卸载页签均可单独清理当前勾选功能，不要求重新安装；没有勾选或正在执行任务时禁用。“安装成功后清除此轮构建产物”复选框仅在应用程序安装模式出现，首次打开默认勾选，可手动取消。构建目录路线隐藏并清空自动清理复选框，独立清理按钮保持显示但禁用，避免清除正在使用的产物。清理须核验已安装联合 App、精确扩展登记与来源占用，失败保留运行功能，不清理源码或其它模块。

安装中原操作按钮改为“停止安装”。点击只请求完成当前共享 App 安装单元后停止，不终止其编译、签名、登记或回滚；后续单元标记“未执行”，不计失败或已完成百分比。同一共享 App 的叶功能一起提交。清理使用独立计时，不覆盖安装或卸载耗时。

**App 管理授权：** 新版 GUI 从名称固定的 `Jobs右键菜单管理面板.app` 运行。若 macOS 拒绝修改联合 App，面板显示授权入口并停止后续安装；在“系统设置 → 隐私与安全性 → App 管理”中添加 / 启用实际负责的管理面板后重试。此权限用于允许 App 更新或删除其它 App，参见 [Apple 官方说明](https://support.apple.com/en-au/guide/mac-help/mchl211c911f/mac)。普通目录可写不能替代此授权，不使用提权运行整个安装器或修改 TCC 数据库。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
