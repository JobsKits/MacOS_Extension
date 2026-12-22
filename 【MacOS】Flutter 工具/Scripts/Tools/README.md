# Flutter 项目配置与运行工具

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、入口与执行顺序](#jobs-toc-heading-2)
  - [1.1、一键迁移与导入](#%E4%B8%80%E9%94%AE%E8%BF%81%E7%A7%BB%E4%B8%8E%E5%AF%BC%E5%85%A5)
- [二、SDK、配置与交互](#jobs-toc-heading-4)
  - [2.1、环境体检与下载策略](#%E7%8E%AF%E5%A2%83%E4%BD%93%E6%A3%80%E4%B8%8E%E4%B8%8B%E8%BD%BD%E7%AD%96%E7%95%A5)
- [三、Gradle 下载与分层依赖边界](#jobs-toc-heading-6)
  - [3.1、平台快照提取与导入](#platform-archives)
  - [3.2、Flutter 平台资源具体包含什么](#precache-faq)
  - [3.3、原生库组合操作的实际调用链与重叠](#native-combination-faq)
- [四、平台准备、设备与实际运行](#jobs-toc-heading-10)
  - [4.1、运行入口与鸿蒙设备](#%E8%BF%90%E8%A1%8C%E5%85%A5%E5%8F%A3%E4%B8%8E%E9%B8%BF%E8%92%99%E8%AE%BE%E5%A4%87)
  - [4.2、设备切换与工具检查](#%E8%AE%BE%E5%A4%87%E5%88%87%E6%8D%A2%E4%B8%8E%E5%B7%A5%E5%85%B7%E6%A3%80%E6%9F%A5)
  - [4.3、虚拟设备选择](#%E8%99%9A%E6%8B%9F%E8%AE%BE%E5%A4%87%E9%80%89%E6%8B%A9)
- [五、里程碑、日志与退出码](#jobs-toc-heading-14)
- [六、验证范围](#jobs-toc-heading-15)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：127（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

> 本目录为 Flutter 右键菜单提供工具链配置、依赖解析、构建与运行模块。「一键配置 Flutter 项目」只准备所选平台的环境与依赖。应用构建和设备运行各有独立入口。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、入口与执行顺序 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

「Flutter清理维护」的 16 项操作可从 Finder 直接选择。项目 FVM 启动 [FlutterProjectTools.dart](./FlutterProjectTools.dart) 后，先用实际的 fzf 路径、版本和两组菜单参数检查管道，再显示项目和 SDK 路径，按空格执行，回车或 Esc 取消。详见[清理范围和锁文件处理](../../README.md#maintenance)。

「升级 Flutter 项目依赖」由分发器调用 [Dart 升级脚本](./DependencyUpgrade/FlutterDependencyUpgrade.dart)，复用项目已就绪的 Flutter SDK。支持样式的交互终端用整行红色加粗显示确认提示，用整行绿色加粗显示成功步骤。包管理器输出实时透传，禁色或重定向时脚本状态以纯文本显示。[Android 升级模块](./DependencyUpgrade/AndroidDependencyUpgrade.dart)负责 Gradle 解算和回滚。

Finder 的“🚀 一键配置 Flutter 项目”由 [SetupFlutterProject.zsh](./【MacOS】SetupFlutterProject.zsh/【MacOS】SetupFlutterProject.zsh) 承接。新窗口默认勾选工程中已有的 Android、iOS、MacOS、Web，可手动加选 HarmonyOS 和 WindowsOS。WindowsOS 会检查 `windows/CMakeLists.txt` 并解析 Pub 依赖。缺少工程或需完成 Visual Studio 和 C++ 工具链配置时，结果显示待处理，请在 Windows 主机继续。HarmonyOS 使用适配版 Flutter，必要时可补建 `ohos/`。主线 Flutter 来源可选 FVM 或系统 SDK，Android 选择项目 jEnv 或系统 JDK，鸿蒙核验 DevEco 工具链所用的 Java。其它目标跳过 JDK 选择。

启动前勾选平台，[进度区](../../README.md#project-setup)立即显示该平台的预览行，取消勾选后移除。预览期间不执行配置、不计时。各行首个节点靠近平台名，同序号的节点上下对齐，进度线只连接本行的阶段。右侧节点尚未开始时用虚线，进入该步骤后改用实线。终端说明按启动时的选择生成。启动后增减尚未开始的平台时，进度区同步更新，已开始的步骤保留各自的状态、明细和用时。

公共 Flutter SDK 只显示一次，HarmonyOS 的适配版 SDK 单独显示。只选 iOS 时，窗口显示 Flutter SDK、Xcode 与 iOS SDK、Flutter Pub 及 Swift Package Manager，存在 `ios/Podfile` 时还显示 CocoaPods。独立的 Java SDK 和 Gradle 分发列仅用于 Android。

窗口允许空选启动。若始终空选，只准备公共 Flutter SDK 并保存工程环境，跳过 `pub get` 和平台依赖。只选 HarmonyOS 时使用独立适配流程。等待输入、准备公共 SDK、暂停或执行其他平台时，都可以增减尚未开始的平台。每个平台进入专属配置时才锁定，后加的平台排队执行。配置过程不探测设备、不选择启动项，也不会编译、签名、安装或启动应用。

Web / 鸿蒙工具准备由 [工程依赖工具链模块](./【MacOS】工程依赖工具链.zsh/README.md) 承接。额外 JS 工程检查 Node 版本文件、`engines.node` 与锁定包管理器，复用健康候选，缺失时提供安装 / 选择并复检；没有 `package.json` 时不要求 Node。鸿蒙发现 DevEco / CLT 并在本进程激活和核验 SDK、Node、OHPM、Hvigor、HDC、Java；缺少专有组件时打开官方安装 / SDK Manager，完成后可在本流程复检，不把目录存在或平台预缓存成功视为工具链完成。

“📚 下载Gradled分发与构建插件”由 [DownloadProjectGradle.zsh](./【MacOS】DownloadProjectGradle.zsh/【MacOS】DownloadProjectGradle.zsh) 承接，只准备 Android 项目固定 Wrapper 版本和配置阶段构建插件。它优先读取本机环境记录中的 Java，其次解析 `.java-version`，均未配置时才使用当前系统 JDK。

“拉取Flutter项目工程相关依赖”包含六类包源；“提取Flutter项目工程依赖”和“导入Flutter项目工程依赖”处理本地快照。“安装/切换Flutter运行环境”统一三类 SDK 切换；“Flutter 资源与构建依赖”依次提供 Gradle 下载、Flutter 平台资源下载和“准备原生库与构建依赖（组合操作）”。各类依赖独立入口由 [FetchProjectDependencies.zsh](./【MacOS】FetchProjectDependencies.zsh/【MacOS】FetchProjectDependencies.zsh) 承接，与一键配置共用 [ProjectDependencies.zsh](./【MacOS】ProjectDependencies.zsh/【MacOS】ProjectDependencies.zsh)。`--kind android|pods|spm|ohos|native|precache|web` 固定对应菜单动作，`--platform` 可预先指定适用目标；未指定且存在多个适用目录时使用 fzf 选择。只为所选类别准备必要前置条件，现存健康本机环境记录可复用，失效记录停止并提示重新一键配置。Web 额外 JS 安装不要求 Flutter SDK，其他类别按需校验或准备项目 SDK。

```shell
/bin/zsh ./SetupFlutterProject.zsh \
  --project /绝对路径/Flutter项目

/bin/zsh ./SetupFlutterProject.zsh \
  --project /绝对路径/Flutter项目 \
  --sdk-only

/bin/zsh ./DownloadProjectGradle.zsh \
  --project /绝对路径/Flutter项目 \
  --java-home /绝对路径/JDK

/bin/zsh ./FetchProjectDependencies.zsh \
  --project /绝对路径/Flutter项目 \
  --kind native \
  --platform android
```

三个入口均支持 `--check`，只读、不联网、不安装、不写日志。配置与单类依赖入口的检查仅盘点工程、文件边界和计划，不代表 SDK、原生依赖、签名或设备已经健康。`--sdk-only` 仅准备 SDK、Gradle 和 Pub，保留 `flutter doctor -v` 诊断，跳过目标平台依赖解析和 `flutter devices`。`--distribution-only` 使 Gradle 下载入口只准备分发包和 Wrapper 缓存，尚不解析插件。

### 1.1、<span id="一键迁移与导入">一键迁移与导入</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

一键迁移由 [【MacOS】一键迁移Flutter依赖.zsh](./【MacOS】一键迁移Flutter依赖.zsh/README.md) 和同目录 [FlutterDependencyMigration.dart](./FlutterDependencyMigration.dart) 承接，保留同目录 Pub 提取 / 导入引擎。`export-all-dependencies` / `import-all-dependencies` 在分发器的 SDK 绑定门禁前进入文件迁移；可复用项目 Dart 或本机已有原生 Dart，不下载 SDK、不改变工程绑定。按内容识别迁移目录或原始 Pub / Gradle 缓存，支持目录改名与父目录组合；导入先预检；普通文件冲突由 fzf 选择导入源（推荐）或保留本机。使用导入源时回车默认备份，非空选择不备份，备份父目录为空取系统桌面；备份校验通过后才覆盖。保留本机只跳过冲突。最终计划精确 `YES` 后才写入；链接和目录类型冲突继续停止。提取默认私库，非空才全提取，ZIP 和删除默认值见入口自述；完整材料范围见[一键迁移与底稿](../../README.md#one-click-migration)。

一键入口保留已通过工具导入且实体有效的本地包覆盖，显示当前版本和快照版本，只新增未覆盖的包及缺失缓存；全部本地包可保留时不会生成空 vendor 导入目录或重写配置。普通 Pub 导入入口仅在工具记录有效且完整源码逐文件相同时允许重新定位覆盖，原覆盖文件精确备份、旧源码保留；自定义路径和真实内容冲突继续拒绝。

一键导入的计划扫描和确认后的校验、备份与合并分别显示已耗时 `HH:mm:ss`：交互终端每秒更新单行，纯文本和日志每十秒记录一次等待，结束显示阶段总用时。等待用户选择或输入时停止刷新；不估算百分比或剩余时间，Ctrl+C 继续取消本轮操作。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">二、SDK、配置与交互 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

SDK 安装 / 切换的最终版本核验和 SDK 查看器的候选探针同样显示首次缓存下载输出，并单独保留供解析的版本 JSON；不会把终端展示文案塞入机器结果。鸿蒙 Flutter 的 Git 克隆显式启用原生进度，在日志管道中也显示接收对象、百分比等信息。项目体检、Pub 拉取和代码生成按字节流过滤颜色，工具仅用回车刷新时不必等待换行。

一键配置、目标平台预缓存和实际构建沿用既有实时输出通道；直接 SDK 归档下载、FVM 安装、鸿蒙克隆及首次调用补齐组件的详情均在终端或配置面板中可见，同时保留原始日志。百分比、速度及剩余时间仅展示工具实际提供的值；工具没有输出时不估造。未重新安装菜单的旧 App 资源、已打开的旧终端和既有后台会话保持其启动时的实现。

- Flutter 默认 FVM，可复用健康项目 SDK，或调用现有安装 / 切换工具；选择系统模式时可以复用 PATH、指定本机 SDK 或通过 Homebrew 安装 Flutter。Java 默认 jEnv，可选择健康本机 JDK 或安装指定主版本；系统模式保持原 `.java-version` 不变，不读取其损坏的 jEnv 声明。
- 单选菜单使用 fzf。按 `Enter` 确认，按 `←` 逐层返回，按 `Esc` 或 `Ctrl+C` 取消。来源选择阶段取消不修改项目，后续已完成的安装或绑定不会因返回或取消而撤销。
- 一键配置中，若首项是返回且有第二项，光标默认定位第二项，等待手动确认。连续返回到最外层时，终端提示按回车重新进入菜单。此时保留本轮会话和已完成的配置，不会把返回当成取消（退出码 `130`），也不会重跑已完成的步骤。
- 缺少 fzf 时可确认通过健康 Homebrew 安装。Homebrew 也缺失时由 [SetupHomebrew.zsh](./【MacOS】SetupHomebrew.zsh/【MacOS】SetupHomebrew.zsh) 复用原安装内核，精确 `YES` 选择系统标准目录，其它输入选择用户目录，安装失败不改走其它位置。缺 CLT 时自动打开 Apple 官方界面并每 10 秒复检，安装和本人许可完成后自动继续，全程不写 Shell 启动文件。
- 本机选择保存在工程 `.jobs/flutter-environment.json`，字段为 `Platform`、`FlutterMode`、`FlutterPath`、`JavaMode`、`JavaHome`。系统模式作用于本流程、后续 Gradle 下载和单类依赖入口；其它原有运行 / 打包菜单仍遵循各自 FVM / jEnv 规则，已有终端与 IDE 不会切换。
- Android `local.properties` 只更新本机 `flutter.sdk`，平台模块再合并 `sdk.dir`；原有其它字段保留。环境记录与本机配置写前留快照并检查并发、链接、硬链接及异常文件；不改全局 Flutter、jEnv global、Shell 启动文件或系统代理。
- 跨电脑或跨系统路径失效时停止使用旧环境；重跑配置可以重新选择本机 SDK，并先保存旧配置。取消、失败与后续诊断不回滚已完成的安装和依赖解析；恢复文件前请核对快照和当前内容，保留并发修改。

### 2.1、<span id="环境体检与下载策略">环境体检与下载策略</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**运行前环境体检：** 项目 SDK 与公共缓存准备完成后，先展示 iOS、Android、OpenHarmony 三端状态，再选择设备；仅本次运行平台必须全部通过，其它平台缺项不阻断。检查 SDK 构建能力、当前依赖索引和平台工具链；鸿蒙额外检查 DevEco／HDC／OHPM／Hvigor／Java、`ohos/` 工程结构及原生插件声明。失败、超时、结果无法解析或体检资源缺失时停止，不进入目标预缓存或后台运行。体检本身不安装工具、不切换 SDK、不生成平台源码；先使用“一键配置 Flutter 项目”及对应平台体检入口处理缺项，再重新运行。原始检查输出保存在操作日志旁的 `.preflight.*` 文件。检查通过仍需以实际构建和设备启动结果验收。

**下载版本与组件：** 运行器在 SDK 安装 / 首次补齐及选定平台预缓存之前，先展示项目声明 Flutter、实际解析的 SDK 根路径、本地 Git 精确 tag / 提交或本地版本记录、下载宿主架构、目标平台和 Engine 提交；不靠执行 Flutter / Dart 探测版本。Git 查询只读、禁止隐式联网且单次最多 5 秒，无法确认就明确未解析。Darwin 下载架构按物理 ARM 能力识别，兼容 Rosetta。Dart 目标版本只采信 SDK 明确声明，或与目标 Engine 一致的版本 JSON / 当前缓存 stamp；`.old` 和不匹配的缓存不当作本次目标。尚无可信记录时显示“版本尚未解析，待目标 SDK 下载完成后确认”，目标版本展示不代表已经安装验收。

已打开的终端使用启动时的脚本快照，源码改动不替换当前下载进程；安装 / 更新菜单后重新发起才加载新的上下文展示。版本上下文与重试提示进入本次操作日志，原生机器输出文件及退出码保持原路径。

**SDK 获取策略：** 必需 SDK 的下载、安装中的网络获取及 Flutter 首次启动补齐 Dart / 引擎组件，默认失败自动持续重试，直到成功或用户按 Ctrl+C / 结束进程；不再询问是否重试，也不设次数或总时长上限。退避默认为 2、4、8、16、30 秒；`JOBS_SDK_RETRY_DELAY` / `JOBS_SDK_RETRY_MAX_DELAY` 可配置。保留工具原生进度与已有缓存，每次获取输出追加保存到原日志旁的 `.attempts.log`；版本选择、真正的许可证 / 权限操作及原始入口确认保留。确定的权限、磁盘、架构、参数或不存在版本错误直接说明原因并停止；项目构建与代码生成失败不整体重放。`--check` / `--help` 继续只读。

## <span id="jobs-toc-heading-6" data-jobs-toc="v2">三、Gradle 下载与分层依赖边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

版本来自 `android/gradle/wrapper/gradle-wrapper.properties` 中固定的正式 `x.y[.z]-bin/all.zip`，不因 Java 版本自动升级 Gradle 或 AGP。按 [Gradle 官方运行时兼容矩阵](https://docs.gradle.org/current/userguide/compatibility.html) 检查 Java 8–27；Gradle 9 及以上须 Java 17 或更新版本。项目 daemon JVM criteria 冲突明确停止。

采用 Wrapper 已固定的 SHA256；未配置摘要时只从 Gradle 官方端点取摘要，不能以镜像自身摘要替代信任根。Gradle 官方公开 ZIP 默认按公网出口选源。仅大陆出口优先腾讯镜像，境外或地区未知时只在官方地址间切换。每个来源分别保留断点片段，全部候选尝试后才退避。自定义 URL 固定按项目访问。自动模式在中国大陆优先为 Google Maven、Maven Central 和 Gradle 插件门户的公共工具链依赖添加临时阿里云镜像。境外或地区未知时沿用工程仓库。也可手选仅官方或显式优先镜像。镜像线路可用性取决于当前网络，脚本不修改用户仓库配置或系统代理。

分发下载连接超时 10 秒、低速 30 秒停止，每轮同源最多两次后自动继续下一轮，单次默认 300 秒，无总尝试上限。插件解析单次默认 900 秒，HTTP 连接和读取分别限时 15 秒和 30 秒。公共仓库发生临时断连时只重试 `Gradle help`，保留已下载的缓存。允许镜像时与工程原线路交替尝试，默认从 2 秒开始退避，最长间隔 30 秒，可按 `Ctrl+C` 停止。私库、认证、证书和版本错误直接返回。Pub 同样默认 900 秒，仅明确网络异常重试一次，不执行 `pub upgrade`。

| 环境变量 | 默认 | 允许范围 |
| --- | --- | --- |
| `JOBS_GRADLE_DOWNLOAD_TIMEOUT` | 300 秒 | 10–1800 秒 |
| `JOBS_GRADLE_TASK_TIMEOUT` | 900 秒 | 30–7200 秒 |
| `JOBS_PUB_GET_TIMEOUT` | 900 秒 | 30–7200 秒 |
| `JOBS_FLUTTER_RUN_TIMEOUT` | 1800 秒 | 30–7200 秒 |

已验分发包保存在用户 Library 的 `Caches/JobsFlutterTools/gradle`，随后由 [WrapperDistributionCache.zsh](./【MacOS】WrapperDistributionCache.zsh/【MacOS】WrapperDistributionCache.zsh) 按 Wrapper URL 散列、`distributionBase/path`、`zipStoreBase/path` 和有效 `GRADLE_USER_HOME` 安全预置到真实 Wrapper ZIP 缓存。它使用与 Wrapper 相同的 Java 文件锁，不覆盖在途或摘要不同的缓存，不伪造 `.ok`；再用所选 Java 启动项目实际 Wrapper `--version`，60 秒内核对版本与本地缓存复用。

Gradle `help` 会执行当前工程构建配置，下载 / 解析 AGP、Kotlin 等配置阶段插件并写正常缓存。成功不代表全部 App 编译依赖、所有 flavor、签名、安装或业务功能通过。新工程先准备分发包，再 `pub get`，最后预热插件，避免 Flutter 插件索引尚未生成导致误报。独立下载入口若缺少 Android SDK、Flutter 本机配置或 Pub 索引，会返回真实失败并提示先一键配置。

| `--kind` / 对应模块 | 执行内容、前提与输出 |
| --- | --- |
| `android` / `pd_android_dependencies` | Android SDK、Java 与固定 Wrapper 就绪后，临时 Gradle 初始化脚本为各子项目注册依赖解析任务。仅解析非测试变体的编译和运行类路径以及构建脚本中的外部 Maven 依赖。测试变体和本地工程产物不参与下载，外部组件缺失仍报错。AAR／JAR 进入 Gradle 缓存。included builds、自定义任务和延迟下载仍需单独构建验证。 |
| `pods` / `pd_pods_dependencies` | 仅已有 iOS / macOS 目录，沿用 Podfile、锁文件、Gemfile / Bundler 执行 `pod install`，缺 Podfile 明确跳过。输出为目标 Pods 与正常 CocoaPods 缓存，不执行 `pod update`。 |
| `spm` / `pd_spm_dependencies` | 识别 Flutter 帮助中的 `--config-only` 与 `--[no-]config-only`，支持时只生成工程配置，旧版沿用现有工程。优先选顶层 workspace，多容器时明确选择。workspace 优先匹配 `Runner`，指定 flavor 时匹配同名 scheme，无法唯一确定时停止并提示。用 `xcodebuild -resolvePackageDependencies` 解析 Swift 包，沿用 `Package.resolved` 的锁定版本和 Flutter 的实际缓存目录，保留项目 `.jobs/dependencies/spm` 供归档与还原，不修改全局 SPM 开关。 |
| `ohos` / `pd_ohos_dependencies` | 要求 `oh-package.json5`、健康 OHPM 和工程 `hvigorw`，执行 `ohpm install` 后同步 Hvigor；沿用工程声明与锁文件，不安装全局最新版 Hvigor。 |
| `native` / `pd_run_target_dependencies` | 先复用当前目标对应平台依赖步骤，再用所选 SDK 和启动参数真实 `flutter build`：Android 为 APK，iOS 加 `--no-codesign`，macOS / Web 使用对应构建目标，OpenHarmony 为 HAP。会编译并触发 FFI Hooks / CMake / 插件延迟下载，不安装或启动 App。 |
| `precache` / `sr_precache_target` | 下载同套 Flutter 的目标平台资源；这是 Flutter 引擎缓存，不代替 Android SDK / NDK / CMake、Apple 或 OpenHarmony 工具链。 |
| `web` / `pd_web_dependencies` | 只处理根目录或 `web/` 下已有 `package.json` 的 JS 工程；唯一锁文件决定 npm / pnpm / Yarn 及锁定安装参数，缺锁或多锁停止。无 `package.json` 明确跳过，不添加 JS 依赖；生命周期脚本会执行，`npm ci` 会重建 `node_modules`。 |

一键配置在 Pub 之后只复用目标平台的包解析步骤。需要准备编译时才会触发的原生库和插件资源时，另选 `native` 组合操作。只解析依赖树、`Gradle help` 或 SDK 下载完成不能代替这个构建结果。Apple 构建仅 macOS，Windows 桌面仅 Windows，Linux 桌面须在 Linux 宿主；当前 Mac 单项选择器不提供 Windows / Linux 原生目标。版本、target、flavor、模式与架构共同限定成功范围，不能据此保证其它配置或未来构建全部离线。私有仓库认证、许可、签名及供应商二进制支持范围仍需本人处理。

原生依赖日志按阶段保存到本次 `JobsFlutterEnvironment.*`，`JOBS_NATIVE_DEPENDENCY_TIMEOUT` 可控制实际原生构建上限，默认 3600 秒。失败或取消停止下游流程，已经下载的正常缓存及已完成的工程改动保留。Pub 的原有快照格式仍只处理包源码、许可证与清单；平台缓存使用下面的独立配对快照，不与 Pub 格式混用。

### 3.1、<span id="platform-archives">平台快照提取与导入</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[ArchiveProjectDependencies.zsh](./【MacOS】ArchiveProjectDependencies.zsh/【MacOS】ArchiveProjectDependencies.zsh) 接收 `--mode export|import`、`--kind gradle|pods|spm|ohos|native|precache|web`、`--project`，可用 `--platform` 指定当前工程适用目标，`--directory` 指定已存在的输出父目录或完整输入快照；缺少目录参数时在终端输入 / 拖入，空输入取消。`--check` 只展示静态计划，不调用 SDK、联网、写日志或复制文件。运行时复用本机环境记录或项目 FVM 的健康 Flutter / Dart，不在此入口安装另一套 SDK。

```shell
/bin/zsh ./ArchiveProjectDependencies.zsh \
  --project /绝对路径/Flutter项目 \
  --mode export \
  --kind gradle \
  --directory /已存在的输出父目录

/bin/zsh ./ArchiveProjectDependencies.zsh \
  --project /绝对路径/Flutter项目 \
  --mode import \
  --kind gradle \
  --directory /完整快照目录
```

Gradle 在 Maven `modules-2` 与固定 Wrapper 分发间选择组件；OHOS 在 OHPM `oh_modules` 与 Hvigor 缓存间选择，分别建立兼容键和快照。共享缓存可能含其它工程或平台的包，终端明确显示来源与目标；不提取认证、全局配置、daemon、Flutter SDK 源码或 Dart runtime。SPM 快照仍使用项目 `.jobs/dependencies/spm`，拉取时定位当前 Flutter / Xcode 的实际 SourcePackages，并通过相对链接让配置生成和实际构建消费同一缓存；已有构建缓存先查冲突再融合，原目录留备份。平台资源 v2 只收 `bin/cache` 白名单中的 artifacts、Web SDK、缓存引擎包和配对 stamp，载荷完成后最后写标记；旧 v1 只还原 artifacts，不补造 Web SDK 或标记。Web 为 `node_modules`，原生扩展要求同宿主 / Node 环境；native 为当前目标构建缓存，可能包含业务二进制。逐类范围见[快照矩阵](../../README.md#dependency-archives)。

内核保留 `Manifest.lock`、Cargo / Yarn 等功能锁，只排除明确的瞬时锁与日志。Pods 的插件头链接可物化到已核验的解析 Pub 包根：包配置、普通包清单名称、最终链接边界与导出前后状态均需一致；不会放开任意外部路径。其它层仍只物化来源根内的有效链接，清单不保留原机器绝对路径。

包内 [NativeDependencyArchive.dart](./NativeDependencyArchive.dart) 是双端共用的数据内核：校验宿主 / 工具版本、组件、工程配置与锁指纹、目录边界及逐文件 hash；导入先完整预检，再精确 `YES` 并复检后写入。同名不同内容拒绝覆盖，不执行归档中的脚本，不自动联网或启动包管理器。恢复完成后仍须由对应拉取 / 构建入口验证，不能保证任意跨宿主、flavor、架构或未来版本全部离线。

### 3.2、<span id="precache-faq">Flutter 平台资源具体包含什么</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

`precache` 把选中 Flutter SDK 的平台制品写入其 `bin/cache`，具体子目录随版本变化。Android 包含引擎制品与 `gen_snapshot` 等编译工具；`libflutter.so` 是 Android Flutter 引擎的原生库形态，见 [Android 官方说明](https://docs.flutter.dev/deployment/android)。Apple 制品可包含 `Flutter.xcframework` / 桌面框架，Web 包含编译 SDK 及配套 JS / Wasm 渲染资源；参见[上游缓存清单](https://github.com/flutter/flutter/blob/master/packages/flutter_tools/lib/src/flutter_cache.dart)、[制品名](https://github.com/flutter/flutter/blob/master/packages/flutter_tools/lib/src/artifacts.dart)与 [Web 渲染说明](https://docs.flutter.dev/platform-integration/web)。这些是资源类别示例，不是所有 SDK 版本共同固定的文件列表。

[当前 `PrecacheCommand`](https://github.com/flutter/flutter/blob/master/packages/flutter_tools/lib/src/commands/precache.dart)将 `--android` 扩展为 `android_gen_snapshot`、`android_maven`、`android_internal_build`；后者是 Flutter 自身制品，不等于解析工程所有 Maven 依赖。该动作也不代替工程 Pub / Pods、完整 Android SDK / NDK / CMake、Xcode 或 DevEco。`sr_precache_target` 只为所选目标调用此命令，已经就绪的缓存由 Flutter 自己判断是否复用。

### 3.3、<span id="native-combination-faq">原生库组合操作的实际调用链与重叠</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

`fd_describe_dependency_kind` 在首次确认之前按行展示 `precache` / `native` 的真实命令、示例、写入位置和完成边界；子项缩进，一行一个要点。只负责自述，不执行 SDK 或下载。

单项 `FetchProjectDependencies.zsh --kind native` 的真实链为 `fd_run`：选择一个已有目标 → `fd_prepare_flutter` 校验 / 准备 SDK → `sf_fetch_dependencies` 运行 Pub → Android 的 `fd_prepare_android` 或 Apple 的工具链检查 → `pd_run_target_dependencies`。后者先调用该目标的 Maven、Pods + SPM、OHPM / Hvigor 或 Web JS 单类内核，再进入 `pd_native_dependencies` 的实际 `flutter build`。Mac 对 Android 构建 APK、iOS 添加 `--no-codesign`、macOS / Web 使用相应目标、OpenHarmony 构建 HAP；保留选中的入口 / flavor / 模式 / defines。

[FFI build / link hooks](https://dart.dev/tools/hooks)、CMake、NuGet 或其它延迟依赖只有在工程及该目标的构建链需要时才会触发；NuGet 常见于 Windows 桌面，不能理解为 Mac 每次都下载 NuGet。Mac 这个单项链没有显式 `sr_precache_target` 步骤，Windows `native-dependencies` 则在构建前显式执行所选目标 `precache`。Flutter 构建本身还可能检查 Pub 和引擎缓存，所以与单类入口有前置重叠；已有缓存通常复用，不能据此承诺永不重新请求网络。

一键配置在平台阶段预缓存 Flutter 资源，Pub 完成后继续解析目标平台依赖。Apple 的 `--config-only` 仅生成工程配置。独立的原生库组合操作会继续编译所选目标，不安装或启动应用，也不保证其它配置全部离线。

## <span id="jobs-toc-heading-10" data-jobs-toc="v2">四、平台准备、设备与实际运行 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

运行和打包在实际 `run` / `build` 前，先为已选设备 / 打包平台执行对应 `flutter precache --ios|--android|--web|--macos|--ohos`，平台资源获取失败持续重试；不会因此反复构建 App。鸿蒙先检查适配 SDK 是否支持 `--ohos`，不支持时在构建前明确说明。

[SetupFlutterPlatform.zsh](./【MacOS】SetupFlutterPlatform.zsh/【MacOS】SetupFlutterPlatform.zsh) 组合现有 Android 完整工具内核，准备 SDK / 命令行工具、读取项目和 Flutter 默认的 compileSdk / NDK / CMake 需求，再精确安装所需组件。Android 模拟器工具和镜像属于 SDK 组件，安装这些组件不会创建或启动模拟器。许可证由本人阅读选择，未确认全部许可接受不标记完成。工具所需临时 Java 不覆盖构建选择的 Java。

[SetupFlutterRun.zsh](./【MacOS】SetupFlutterRun.zsh/【MacOS】SetupFlutterRun.zsh) 为 Apple 平台发现完整 Xcode，必要时选择其它安装或打开 Mac App Store；`DEVELOPER_DIR` 仅对本流程生效。首次组件与许可必须本人在 Xcode 完成。存在 Podfile 时准备 CocoaPods，再在 Pub 之后执行 `pod install`；优先平台目录的 Gemfile，其次工程根 Gemfile，存在固定 CocoaPods 的声明时沿用 Bundler。缺少 Bundler 时依 `Gemfile.lock` 的 `BUNDLED WITH` 补齐对应版本到当前 Ruby 的用户级 Gem 目录，安装后复检，不忽略锁定版本。安装复用原 Jobs CocoaPods 脚本的“Homebrew 优先 → Homebrew Ruby 用户级 Gem 兜底 → pod 二次复检”核心，健康组件不升级，不自动按 IP 改全局 Gem 源，不写 Shell 配置。

Web 配置只准备 Flutter SDK、平台资源和项目依赖。额外的 JS 工程按锁文件安装依赖，无需检查或安装 Chrome、Edge 等浏览器。

组合内核与来源对应如下；随包功能运行时只依赖本目录资源，不依赖参考仓库的绝对路径。

| 组合模块 | 复用来源与边界 |
| --- | --- |
| [SetupHomebrew.zsh](./【MacOS】SetupHomebrew.zsh/【MacOS】SetupHomebrew.zsh) | 复用用户指定 [CocoaPods 安装脚本](../../../../../JobsCommand@iOS/【MacOS】Cocoapods/【MacOS】⚙️双击安装Cocoapods.command/【MacOS】⚙️双击安装Cocoapods.command) 的健康检测、官方安装及复检核心；精确 `YES` 为系统目录，其它输入为用户目录；CLT 由 Apple 官方界面处理，每 10 秒自动复检后继续；仅当前进程激活 PATH，不写 profile。fzf 已健康但后续 jEnv/JDK、系统 Flutter、CocoaPods 缺 Brew 时同样进入该引导。 |
| Apple 平台 / CocoaPods | 同一原脚本的 Homebrew 优先、Homebrew Ruby / 用户级 Gem 兜底及安装后复检；按工程 Ruby 与锁定 Bundler 版本检查兼容，保留项目 Pod 锁定策略。 |
| Android 工具链与 AVD | [AndroidSdkSupport.zsh](./【MacOS】AndroidSdkSupport.zsh/【MacOS】AndroidSdkSupport.zsh) 按工程和所选 Flutter 准备 SDK、Java、命令行工具和模拟器组件。AVD 新建与启动由单独入口处理。 |
| iOS 模拟器 | [现用完整模拟器脚本](<../../../【MacOS】新建 iOS 模拟器/Scripts/【MacOS】CreateIOSSimulator.zsh/【MacOS】CreateIOSSimulator.zsh>) 的 Flutter 随包版本，用于独立运行流程。选定型号和 Runtime 后输入可选名称，回车创建并启动。 |

选择「从终端运行 Flutter 项目」后可按平台选择设备或新建模拟器。iOS 由随包 [SetupCreateIOSSimulator.zsh](./【MacOS】SetupCreateIOSSimulator.zsh/【MacOS】SetupCreateIOSSimulator.zsh) 提供完整型号、Runtime、创建与启动交互。Android 的 [SetupCreateAndroidSimulator.zsh](./【MacOS】SetupCreateAndroidSimulator.zsh/【MacOS】SetupCreateAndroidSimulator.zsh) 显式展示自述后执行 [AndroidSdkSupport.zsh](./【MacOS】AndroidSdkSupport.zsh/【MacOS】AndroidSdkSupport.zsh) 的完整已有 AVD / 新建流程，不以只加载函数冒充已创建设备，不依赖其它仓库绝对路径。

独立的启动参数解析工具 [SetupFlutterRun.jxa](./SetupFlutterRun.jxa/SetupFlutterRun.jxa) 读取 `.vscode/launch.json` 的 JSONC 和 `.run/*.run.xml`，只解析 `target`、`flavor`、debug / profile / release、dart-define 及 verbose / no-pub 白名单数据；不执行 tasks、Shell、命令替换或 XML 外部实体。入口及 define 文件必须为工程内普通文件。这些参数只供需要启动配置的入口使用。一键配置不读取或要求填写启动参数。

「从终端运行 Flutter 项目」负责运行前体检、目标设备选择与实际运行。检查超时、结果无法解析或所选平台仍缺少必要工具时，运行流程会停止。应用是否真正启动需以相应运行工具的结果为准。签名、描述文件、设备资格、许可、供应商模拟器切片及私有仓库权限仍由本人和工程管理。

### 4.1、<span id="运行入口与鸿蒙设备">运行入口与鸿蒙设备</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**独立 Dart Demo：** 在 Finder 中右键 Flutter 工程内单个真实 `.dart` 文件，选择“🦋 Flutter开发相关辅助工具 → ▶️ 从终端运行 Flutter Demo”。文件菜单只开放已启用的运行功能；最近的 `pubspec.yaml` 必须声明 Flutter SDK，不越过嵌套的其它包。Terminal 确认后沿用现有 FVM、环境体检和设备选择，将选中文件作为 `flutter run -t` 的真实目标；运行前拒绝无可识别 `main()` 的辅助文件。不同项目、设备和入口各自保存后台会话，重新打开同一入口才重连该入口日志。主题由 Finder 跟随系统；新增 Demo 标题支持管理面板的十种语言选择。源码与隔离验证通过不代表当前已安装菜单已更新。

**鸿蒙连接可见性：** “目前已有的真实移动端设备”同时读取当前 SDK 的可运行设备、HDC 连接及系统 USB 调试设备。HDC 未安装或当前 SDK／工程尚未适配时，明确列出“鸿蒙 USB 设备 — 已连接，环境未就绪”，选择后在同一运行流程准备缺失的鸿蒙 SDK、配套工具、平台和依赖，复检通过后只等待原设备并继续运行；诊断标识始终不直接作为 Flutter 设备 ID。准备失败、取消、插件不支持或原设备身份变化均停止本轮，不自动改选其它设备。已显示的同一可运行设备按精确身份去重；普通华为外设不冒充鸿蒙设备。

### 4.2、<span id="设备切换与工具检查">设备切换与工具检查</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

运行器的设备、型号和系统选择使用 fzf 全屏临时界面，退出后恢复原日志，避免 Terminal 内嵌高度模式重绘时留下重复菜单。iOS 列表来自当前 Xcode 的 CoreSimulator，包含已关闭的模拟器；Device Hub 看不到时，检查过滤器是否为 `All Devices` / `Simulators`，并展开 `Available` 分组。历史测试设备需要按 UUID 注销，不能直接删除设备目录或共享 Runtime。

“从终端运行 Flutter 项目”由 [RunFlutterProject.zsh](./【MacOS】RunFlutterProject.zsh/【MacOS】RunFlutterProject.zsh) 承接。项目 FVM SDK 缺失或断链时，自动用本机 [**fvm**](https://fvm.app) 下载 / 初始化并绑定声明版本；安装与绑定前显示版本、FVM 路径和完整日志路径。工具原始输出约每秒显示到终端，保留工具提供的下载百分比、速度、剩余时间及回车刷新，同时分别落盘到 `<操作日志>.fvminstall` / `<操作日志>.fvmuse`。已有 SDK 的首次版本检查可能补下载 Dart / SDK 组件，同样显示并保存到 `<操作日志>.version`；后台日志按回车 / 换行分帧，下载进度不必等任务结束。工具没有输出时不伪造进度。安装 / 初始化、绑定与版本首启的单次窗口均为 1800 秒；超时结束当次后自动继续重试，

设备枚举前先检查所选 SDK 的公共缓存；完整本地 stamp、组件目录及工具依赖均就绪时直接复用，不新增联网前提。否则先执行 `flutter precache --universal`，沿用本次网络选路、真实进度和持续重试，单次窗口为 1800 秒，直到就绪或 `Ctrl+C` 结束；这一步不下载所有目标平台。输出保存到 `<操作日志>.discovery-sdk`；每次尝试结束后，将输出和退出码追加到 `<操作日志>.discovery-sdk.attempts.log`，中断时保留当次日志。公共组件完成后才运行短时 `flutter devices --machine`，避免机器模式下的隐式下载被设备查询超时反复中止。设备 JSON 查询仍只写机器输出文件，不将下载进度混入 JSON。已打开终端不会更新脚本副本；菜单安装 / 更新后重新发起才加载修改，已有下载可在另一终端执行 `tail -f '<本次操作日志>.fvminstall'` 查看，`Ctrl+C` 仅退出该查看窗口。

### 4.3、<span id="虚拟设备选择">虚拟设备选择</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**从终端运行的设备分组：** 设备选择分为“目前已有的真实移动端设备”“移动端虚拟设备”和“其他运行目标（桌面 / Web）”，另有重新加载入口。真实设备组只展示当前已连接的手机及鸿蒙连接诊断，不混入模拟器；桌面、浏览器和自定义平台保留在其他目标中。虚拟设备组按 iOS、Android、Harmony 分别进入子菜单，每组先列已有实例，最后一项为“新建 iOS / Android / Harmony 虚拟设备”（按所在系统显示实际名称）；无已有实例时仍可选择新建，不隐式执行创建。

选定虚拟设备系统后，先在当前流程完成宿主环境体检、兼容正式更新、缺失组件准备与复检，再展示已有实例及新建入口。启动环境不先改工程 SDK、生成 `ohos/` 或检查第三方插件；已有实例、数据及镜像保持原样，运行中的实例直接复用，失败不改选其它设备。新建 iOS、Android 或鸿蒙模拟器时，选好机型和系统镜像后输入名称，直接回车采用提示中的默认名。核对绿色清单中的机型、系统和模拟器名，阅读黄色提示后按回车确认创建并启动。名称无效或已占用时重新输入，已有实例保持原名。系统及工具链许可按需处理，不要求其它创建扩展已安装，也不要求当前工程已有对应平台目录。创建并启动成功后，通过本轮私有回执承接精确标识：Android 按 AVD 名等待开机后匹配 serial，iOS 按 UDID、Harmony 按实例端口及 HDC 核验同一 Flutter ID；就绪后自动继续原工程预缓存与 `flutter run`，无需二次选择。取消、无有效回执或等待失败均不运行其它设备；工程缺对应平台目录时保留新设备并返回分组。

设备、机型和系统菜单按 `Esc` / `Ctrl+C` 取消，按 `←` 或选择通用的“← 返回上一层”逐层返回；纯文本模式用 `b` 返回。平台实例列表最后始终为新建项，返回通过按键完成；返回保留本轮已准备并复检的工具。`↑/↓` 移动、回车确认、输入可筛选。SDK 下载上下文的说明为绿色，URL 为蓝色下划线。环境准备与 Flutter 构建运行等阶段标题仍用红色粗体。纯文本环境和落盘日志不含颜色控制码。

## <span id="jobs-toc-heading-14" data-jobs-toc="v2">五、里程碑、日志与退出码 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

**体检、准备与日志：** 每个平台的缺项逐行显示，合格为绿色勾、失败为红色叉。所选 iOS / Android 环境缺失时直接补齐并复检；所选 Harmony 沿原设备身份准备 SDK、工具、平台和依赖。选用已有目标时，可按“回车后台补齐；任意字符加回车不补”选择是否准备其它未就绪平台；新建目标就绪后直接继续原项目运行，运行日志可输入 `e` 停止经身份复核的本工程后台任务；后台只写隔离缓存和工程草稿，不修改当前运行工程、FVM 或依赖索引；实际选用时再应用项目集成并复检，插件适配、许可和授权不冒充自动完成。SDK 下载上下文对照官网当前最新稳定 SDK、本机环境和工程 FVM 声明／解析结果，官网查询失败明确未知，不自动升级工程绑定。其余 URL 用绿色下划线，错误正文红色，结构日志保留原标签并加 emoji；纯文本及原始日志不含 ANSI。iOS Pod 下载遇到明确网络断流会保留锁及原设备，在本任务内切换 Git HTTP/1.1 并持续重试依赖获取，成功后继续原设备；认证、校验、版本冲突与编译错误不误重试。

GUI 通过 `JOBS_FLUTTER_SETUP_EVENTS` 指定私有 JSONL 文件；[ProjectEnvironment.zsh](./【MacOS】ProjectEnvironment.zsh/【MacOS】ProjectEnvironment.zsh) 写 `id/parent/title/state/message/version` 事件。窗口按当前目标显示对应的阶段和子步骤。成功节点的可见版本来自所选工具真实输出或已核对元数据，包括 Flutter / Dart、FVM、Java / jEnv、实际 Wrapper、静态 AGP、Xcode Build、实际执行的 CocoaPods / Bundler 及同套 Flutter 平台资源；未检测到的版本保持空值，不猜数字。后续父阶段完成事件保留已检测版本。没有该变量时仍可直接在终端运行。fzf、输入、许可证及原始日志由同一终端会话处理。

[SetupProjectWindow.swift](./SetupProjectWindow.swift) 在左侧列表中显示目标、状态与用时。平台列表始终可见。点击「选择需要配置的平台（多选）」全选可选项，再点清空。部分选中时点击补齐全选。单项和批量勾选都会更新标题后的已选数量。已锁定的平台保持勾选并计入总数。系统标题栏和面板标题只显示「Flutter 项目配置」。蓝色项目名与左右两侧控件同排居中，点击可在项目名和绝对路径之间切换，悬停可查看完整路径。右上角的大号正圆按钮用于启动、暂停和继续执行，位置与尺寸不随勾选变化。切换主题时语言框保持原位和原尺寸。语言菜单中的繁体中文选项显示为「🇨🇳 繁體中文」。

终端默认显示。点击底栏「打开日志」左侧的「隐藏终端」可完全收起终端和分隔条，终端输出仍会写入日志。终端收起后，只有任务需要输入时，进度区才显示黄色的「等待终端输入」。终端不会自动展开，点击提示即可打开。点击「显示终端」可查看收起期间的输出、继续输入和上下拖动分隔条。

任务运行或暂停时关闭窗口，会弹出带图标的确认框。上方蓝色按钮「最小化到任务栏并后台任务」让任务在后台继续，若已手动暂停则先恢复。下方红色按钮「完全关闭界面并结束任务」会结束本次任务并关闭窗口。

选择后台继续或点击黄色最小化按钮后，屏幕顶部菜单栏显示配置图标。任务结束后仍可单击图标恢复窗口，查看结果和日志。窗口恢复或工具退出时移除图标。

运行时，圆形按钮中央显示整轮配置的总耗时，如 `9`、`1:05`、`1:02:03`。仅在按钮上省略多余的前导零。点击数字暂停，再点继续图标恢复。等待输入和手动暂停的时间不计入。

任务结束后，圆形按钮内保留最终总耗时，下方显示「全部完成」「部分完成」「未完成」或「已取消」。结果按本轮所选平台统计，公共 SDK 不计入成功的平台数。空选时按公共 SDK 结果判断。

任务运行时，一颗带拖尾的蓝色彗星沿右上角圆形按钮外缘顺时针旋转。等待用户选择或输入时，底栏显示「等待中」，平台与阶段计时同步暂停。等待输入时彗星仍旋转，手动暂停时停止。启动前、任务结束或系统启用「减少动态效果」时不旋转。状态事件 `setup.input` 只记录等待与恢复，不写入用户输入。手动暂停和等待输入可以同时存在，两者都解除后才恢复计时。

行首的平台名比阶段标题大，只有整个平台配置成功后才变绿。平台名下方显示该平台的总耗时，与左侧列表同步。平台未开始时显示「耗时：—」，结束后保留最终用时。

阶段标题未开始时为灰色，进行中为绿色，完成后为蓝色。失败和待处理分别保留各自的提示色。未开始的阶段隐藏进度线下的整行「○ 等待」。标题上方不重复显示运行摘要。正常运行时和完成后，进度线下首行只显示用时，如「耗时：00:04」。实际等待输入、手动暂停、失败和待处理时，底栏显示相应提示。子步骤采用 `名称@版本`，例如 `Java SDK@21.0.13.1`，无版本时省去 `@`。Dart 和 Flutter 的工具项显示为 `Dart/Flutter SDK`。

阶段耗时和子步骤各占一行，文字和图标作为整体在对应节点下方居中。运行中的子步骤循环显示 0～5 个点，预留宽度保持布局稳定。子步骤停止运行或任务结束时清除圆点。平台较多时，可在进度区上下滚动查看其他平台。某列内容超出可用高度时，可单独滚动该列的耗时和子步骤。拖动分隔条后沿用手动高度并同步 PTY 行列数。

从 Finder 或 Sourcetree 打开时，配置终端用绿色显示自述和成功信息，红色粗体提示确认，警告为黄色，错误为红色。Gradle 和 Flutter 版本详情及 `flutter --version --machine` 的版本 JSON 标绿，URL 优先显示为蓝色下划线。[显示配色](./SetupGUIAssets/README.md)不改变原始日志。

日志与配置快照保存在系统临时目录 `JobsFlutterEnvironment.*`，路径会在确认后显示。外部工具的完整输出实时显示在配置终端中。原始日志保存在私有运行目录，目录权限 700、文件按 600 创建。`environment.log` 是独立脱敏审计分支，过滤 ANSI、URL 凭据与查询参数，不回写或破坏原日志。分享原始日志前需本人检查凭据与业务信息。Flutter 版本首启单次 1800 秒且自动重试，Wrapper 版本检查 60 秒。超时先终止本次子树，2 秒后强制结束仍未退出的本次子进程，不终止其它 Java / Gradle 会话。

`0` 表示所选配置步骤已完成，`3` 表示仍需处理（包括 `--sdk-only` 的诊断缺项），`124` 为任务超时，`130` 为取消。鸿蒙 SDK 验证通过但工程仍需适配时，窗口保留待处理提示并继续其余平台。只有约束冲突报告、缺少已就绪凭据时，仍按 `65` 记录该目标的结果。其它失败尽量保留工具的真实退出码。配置结果只覆盖本次环境和依赖范围，应用构建和设备运行需单独验证。

## <span id="jobs-toc-heading-15" data-jobs-toc="v2">六、验证范围 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

配置回归使用临时工程、假 SDK、假网络、假 Wrapper 和 PTY 核对步骤顺序、取消、SHA-256、官方回退、兼容性和 Pub 失败停止。Wrapper 缓存另有真实本机 Java 文件锁回归。启动配置解析和应用启动事件属于独立用例。没有通过本次源码测试安装真实 SDK、接受许可、修改业务工程配置、构建安装真实 App 或验证 Windows 桌面菜单。平台工具和真实设备最终以目标机器执行结果为准。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>

SDK 获取公共逻辑位于[同名包装函数库](./【MacOS】SDK获取重试.zsh/README.md)，业务脚本内嵌同一实现以支持仅复制单脚本的终端启动器。

[工程依赖工具链](./【MacOS】工程依赖工具链.zsh/README.md)负责必需 Node SDK、锁定包管理器、鸿蒙已有工具定位与 Apple SPM 构建缓存桥接。SDK 分发摘要校验失败时保留本次私有坏片段并重取；安装器返回成功但缺少 Flutter 入口时继续获取。Apple 官方 CLT 下载由系统界面管理，脚本自动复检，不代签许可。

SDK自举前若精确Dart归档已有写入者，会显示PID与缓存路径并等待其释放；只读句柄不阻塞。Ctrl+C结束当前等待，不杀其它会话、不清理续传缓存。
