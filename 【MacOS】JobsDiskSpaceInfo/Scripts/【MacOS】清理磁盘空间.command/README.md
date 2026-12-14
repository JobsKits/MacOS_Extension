# 磁盘空间右键清理

![Jobs出品，必属精品](https://picsum.photos/1500/400)

[toc]

---

## 🔥 <span id="前言">前言</span>

[主脚本](./【MacOS】清理磁盘空间.command)是随右键 App 打包的独立原生 zsh 实现，参考[终端 clean](../../../../../JobsConfigOS/【MacOS】🌍JobsMacEnvVarConfigs/scripts/【MacOS】clean.command/README.md)，运行时不引用原脚本、外置函数库或 README。业务使用系统原生命令，Xcode 分组选择要求已有健康 fzf；缺失时明确停止阶段，不先扫描或自动安装。Homebrew 与 Xcode 缺失时相应可选能力跳过，不自动升级。

## 一、<span id="flow">顺序与确认</span>

点击 Finder 中的磁盘空间行会经当前扩展实际所属宿主，打开一个独立 Terminal。容量无法读取时同样可以进入；不把右键选中文件／目录作为清理目标。首屏先显示内置自述，包含清理范围、风险与日志信息。直接回车进入阶段选择，输入任意字符后回车、EOF 或 `Ctrl+C` 取消本轮。确认前不会扫描、检查 Xcode 进程或建立清理日志和锁。

1、首屏确认后询问是否进行 Xcode 清理。回车扫描 Device Support、Simulators、SwiftUI Previews、DerivedData、Archives、Caches 六组，输入任意字符后回车跳过。扫描时可以保持 Xcode 和 iOS 模拟器打开。
2、预览分别显示可清理数量和受保护设备数量。正在运行或切换状态的设备按分组列出名称、UUID 和当前状态，由脚本保留。出现这些设备时，默认按回车沿用本次扫描。若要把其中某台列入候选，先手动关闭该设备，再输入 `R` 或 `r` 后回车重新扫描六组。可以重复扫描，脚本不会主动关闭模拟器。

3、每组 fzf 第一行默认聚焦“本组全部清理”，下方可单选或多选具体项目，也可选择“跳过当前组”。用 `↑↓`／`Tab` 移动、`Enter` 勾选、`Space` 确认。没有勾选时确认高亮行，因此停在首行确认即全部。选择器中的 `Esc`／`←` 中止整个运行。全部组选择后展示准确范围，**左方向键 `←` 返回六组重新选择，回车确认清理，任意非空输入加回车跳过整个 Xcode 阶段**。单个设备只在清理前复检仍为关机状态时才处理。六组都没有选中项目时，明确显示本阶段没有执行清理。EOF／`Ctrl+C` 中止整个运行。跳过或未选项目保留。

最终核对页用回车确认、左方向键返回。误按上、下、右方向键时留在核对页。Esc、Ctrl+C、Ctrl+D 或输入结束会显示取消原因。已选 DerivedData 在执行前发生内容或元数据变化时，脚本自动重新核对仍为同一目录的项目。看到最新范围和「继续清理以上 DerivedData？」后，按回车继续清理一次，输入任意字符再按回车则保留。复核期间提前键入的内容不会作为确认。被替换、再次复检仍有变化或选择保留的目录计为未完成。常规清理退出码单独显示。
4、Xcode 阶段完成、跳过或普通失败后，显示原六类清理的准确范围；按回车确认后进入常规清理。任意非空输入（包括空格）、EOF 和无交互环境均取消常规六类。`Ctrl+C` 取消。Xcode 普通失败会记入最终结果，常规成功也仍返回非零；前置阶段不会在常规重试时重跑。
5、确认后才建立本轮日志与互斥锁，再执行常规清理。各步骤失败后继续处理其它步骤，并列出仍可重试的步骤。**按回车重试所列步骤，输入任意字符后回车结束**。前置 Xcode 阶段和已完成步骤结束于各自的原轮次。重试沿用原安全检查、授权及范围。
6、用户缓存重试仅处理已确认的失败候选，并重新核对根目录、项目身份和原确认内容。选中后才出现的替换项和新增内容保留。已确认项目因变化或复检失败而保留时，退出当前重试列表并计为未完成。确已不存在的项目单独计数。若要处理已变化的项目，需重新运行、选择并确认当前范围。首次枚举失败时本轮保留原范围，排障后重新运行。开发 App 移动／注销重试沿用原候选复检，产生新变更后补刷新 Spotlight／Dock。
7、同一日志记录轮次、删除数、已不存在数、保护保留数、可重试失败数及退出码。跨阶段汇总明确标记各阶段的退出码。只在仍有可重试步骤时再次询问。常规确认后仍有项目受保护保留或可重试失败未解决时，返回 `1`。前置阶段普通失败也保留非零退出码。EOF、无交互输入返回 `130`，步骤取消码照原值回传。结束后保留日志路径与结果，重新右键读取最新容量。

`--help` 展示用途。`--scan-developer` 可在终端只读预览工程产物和依赖缓存，输出候选路径、占用量和耗时。实际清理需通过无参数交互入口，并核对所选范围。运行时自述内置。

### <span id="emulator-cleanup">Android 与鸿蒙模拟器</span>

Xcode 阶段之后，检测到 Android AVD 目录或 DevEco Emulator 时分别询问是否扫描。回车扫描，非空输入跳过，EOF／Ctrl+C 中止。fzf 首行默认高亮“跳过本组”，Enter 勾选、Space 确认。选择后核对终端列出的准确文件，回车执行、← 重选、任意非空输入后回车跳过。

长时间清理期间请等待下一条提示。Android、鸿蒙和常规阶段只接收各自提示出现后的输入，提前输入的文字或回车不会触发下一阶段的决定。

- **Android 模拟器**只清理已登记 AVD 目录中的默认 `cache.img` 与 `cache.img.qcow2`。识别 `ANDROID_AVD_HOME`、`ANDROID_USER_HOME`、`ANDROID_EMULATOR_HOME`、旧版 `ANDROID_SDK_HOME` 和默认目录。存在运行中的 Emulator/QEMU、实例运行锁、保存的快照、未知镜像格式或自定义缓存位置时保留。关闭模拟器后再进入本阶段。 [Android Emulator 文件与参数](https://developer.android.com/studio/run/emulator-commandline)
- **鸿蒙模拟器**使用本地 DevEco Emulator 的 `-list -details` 核对实例与停止状态，只接受官方 `logPath` 指向该实例直属的 `log` 或 `logs`，并选择其中的普通日志和轮转日志文件。共享 IDE 日志目录和归属不明确的路径保留。可用 `HARMONY_EMULATOR_BIN` 显式指定工具。检测到多个来源时显示完整路径，允许全选、单选或多选。相同日志只列一次，所选文件由对应工具复检。多个来源报告同一实例信息不一致时保留本组日志。 [DevEco Emulator 命令行](https://developer.huawei.com/consumer/cn/doc/doccenter-deveco-studio/ide-emulator-command-line/)
- 来源和 Android／鸿蒙清理目标的首行为「全选」，第二行是「跳过」。用 `↑↓`／`Tab` 移动、`Enter` 勾选、`Space` 确认，未勾选时确认高亮项。`Esc` 跳过本组，`Ctrl+C` 取消本轮。来源页的 `←` 返回扫描确认，目标页返回实际来源页或扫描确认，文件核对页返回目标列表。最终只在准确文件清单上按回车才执行清理。
- 两组均只删所选文件，保留实例注册、配置、已安装应用、用户数据、快照和 SDK 镜像。操作前后检查运行状态与文件身份，使用原目录内私有隔离目录。并发变动时尝试原位归还；原位置已被占用则保留隔离文件并记录路径。日志在终端公布的 `JobsEmulatorCleanup.*/action.log` 下。专用阶段普通失败后仍可进入常规清理，总退出保留失败状态。

### 1.2、<span id="project-artifacts">工程与依赖缓存</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 看到本阶段提示后，直接回车扫描，输入任意字符后回车跳过，EOF／`Ctrl+C` 取消本轮。默认只在当前用户的 `Documents/GitHub`、`Developer`、`Projects`、`Code`、`src`、`AndroidStudioProjects` 目录内查找，最深七层。用 `JOBS_CLEAN_PROJECT_ROOTS` 指定目录时，每行填一个当前用户目录内的真实绝对路径。
- 识别 Flutter 的 `build`、`.dart_tool` 和各端临时产物，Android／Gradle 的 `build`、`.gradle`、`.cxx` 与 `.externalNativeBuild`，Xcode 工程内的构建产物，以及 SwiftPM 的 `.build`。带依赖锁文件的 React Native／前端工程还可清理 `node_modules`。候选须被 Git 忽略，且没有跟踪文件或独立仓库。
- 依赖缓存覆盖 Gradle、CocoaPods、SwiftPM 的下载仓库和下载产物、npm `_cacache`，以及 Dart 的 `pub.dev` 与旧版 `pub.dartlang.org` 公共缓存。清理前复检正在使用的文件，保留使用中的目录。工具链、SDK、签名、归档、配置、Pods 和私有 hosted 缓存保留。Flutter 构建目录包含 iOS 归档或 IPA 时，只列可重新生成的子目录。选中的缓存可在下次安装依赖时重新下载。

## 二、<span id="legacy">原六类功能映射</span>

| 原 clean 类别 | 本右键实现与保护 |
| --- | --- |
| zsh 历史／会话 | 仅当前用户标准 `.zsh_history` 与 `.zsh_sessions` 的 history/historynew 文件；拒绝链接与并发替换，不采用外部 HISTFILE。其它终端内存中的历史可能再次写回。 |
| Spotlight 开发 App | 仅当前用户、路径符合 Build/Products 或 build 下非 macOS Apple 产物的 App；逐层拒绝链接，校验身份后无覆盖移入私有废纸篓目录；正常 Applications 和模拟器 App 实体保留。 |
| LaunchServices 开发记录 | 先完整读取清单，仅注销当前用户的匹配开发 App；查询失败不以空结果继续回收，不进行全局 `-kill` 重建；按变化刷新用户级 Spotlight、corespotlightd、sharedfilelistd、Dock，界面可能闪烁。 |
| 实体缺失 iOS 模拟器 | 由先行 Simulators 组承接选择，跳过／未选在旧清理中保留。选中的孤儿仅限默认 CoreSimulator 设备集，UUID／状态／精确 dataPath 验证；目录或 device.plist 缺失才处理。残留数据先完整备份并核验，逐次复查后仅注销同一 UUID；仅 data 缺失、仅 Runtime 不可用与共享 Runtime 保留。 |
| Homebrew cleanup | 仅复用健康已有 Homebrew，运行 cleanup；不安装、升级或自动改变 tap 信任策略，错误进入本轮失败状态。 |
| 用户 Library/Caches | 完整枚举实际顶层候选，fzf 默认聚焦首行全选。Space 确认已选集，无勾选时选定当前行；选中后通用预检并确认准确范围。开发依赖／源码标记、只读、链接、异盘或检查不完整的候选保留且不进入失败重试；逐项复核根与候选身份，保留根目录及未选内容。规则不依赖用户名或特定环境目录名。 |

Xcode 分组展示各自的实际路径。Device Support 包含 visionOS／xrOS 的用户设备支持目录。Caches 包含 `CoreSimulator/Caches/dyld`、Xcode 的 `fsCachedData` 与 `TestReport`、ITunesSoftwareService 缓存，以及 `Library/Logs/CoreSimulator` 模拟器日志。常规用户缓存阶段排除由 Xcode 或开发依赖阶段专属管理的目录。活跃应用可能重新生成缓存，实际释放容量以磁盘实时读数为准。

DerivedData 范围是当前用户 `Library/Developer/Xcode/DerivedData` 根内选中的项目。清理前请结束相应工程正在执行的构建或测试。脚本会核对目录身份和内容清单，并在同目录隔离后再次复核。发现候选被替换或内容变化时保留并报告。Xcode 后续使用工程时可能重新生成派生文件。

用户缓存 fzf 使用 `↑↓`／`Tab` 导航、`Enter` 勾选／取消、`Space` 确认已勾选项；没有勾选时选定当前行并确认；首行为“全选用户缓存”（默认焦点），第二行为“跳过用户缓存清理”。确认全选会展开本轮完整候选，搜索过滤不会缩小全选范围；同时勾选跳过时优先跳过，已有勾选不额外加入当前光标项。可移动到第二行按 Space 跳过。搜索无匹配且无勾选时留在菜单。通过预检后展示准确范围。左方向键 `←` 返回缓存列表重新选择，回车删除，非空输入加回车跳过，EOF／取消停止。单候选检查预算为 10,000 项、64 层及操作间 5 秒检查，不承诺中断单次阻塞系统 I/O。识别到 `go.mod`、`package.json`、`pyvenv.cfg`、`package.xml` 等开发标记时整项保留；只逐成员复核并删除原授权快照内容，目录仅在空时移除，新成员不会被整树递归删除。保护是保守判断，仍须核对所选对象用途。

## 三、<span id="state">日志、恢复与生命周期</span>

删除、移动、备份和查询失败的具体系统错误（如 `Permission denied`）同时显示在终端并写入日志，不只给退出码和文件位置。机器输出保持独立，错误文字不混入 JSON／NUL 候选清单；Xcode 动作失败／取消时仅显示该动作新追加的日志，不回放历史错误，同一文件重定向不重复写入。业务失败及取消保留原退出码，日志写入失败也会返回非零状态。

只有已选、预检通过并确认的缓存候选及已确认的历史会直接删除，不经过废纸篓，无法自动恢复。位于 Caches 不等于垃圾：有开发依赖／源码结构或权限保护的候选整体保留，不用提权、改权限或整片强删去绕过。构建 App 进入当前用户废纸篓的 `JobsDiskSpaceCleanup-DevelopmentApps.*`；失效设备残留数据与原清单保存在 `JobsClean-SimulatorOrphans-*`，清空废纸篓前自行核对。脚本不清空废纸篓、不使用 sudo、不修改代理、系统安全设置或正常 App。

Xcode 阶段在扫描前取得当前用户的系统锁，已有任务占用时停止本次扫描。持锁进程正常退出或被强制结束后，系统释放锁，可以重新启动。遇到归属无法确认的旧版遗留锁，脚本保留该锁并在终端显示准确路径。

确认常规清理后，以 `umask 077` 在系统临时目录建立独立的 `JobsDiskSpaceCleanup.*` 日志，仅当前用户可读写。同次运行的失败重试沿用本轮日志。临时目录不可用或日志创建失败时停止常规清理，并显示原因。模拟器 JSON 诊断目录同样打印在日志中。常规阶段从初始化起持有当前用户的临时锁，直至完成、取消或接到可捕获的退出信号。锁已被占用时拒绝进入。SIGKILL 或断电可能遗留锁，后续运行会报告路径并保留。

宿主将完整脚本复制到权限受限的本轮临时目录，Terminal 运行该快照；原 App 更新／卸载不影响已经打开的本次脚本。正常退出回收载体，业务日志与恢复备份保留；强制结束整个进程树不承诺执行退出清理。

## 四、<span id="maintenance">对称维护与验证</span>

原终端 clean 与 macOS／Windows 右键 clean 为对称维护关系；今后原 clean 的增删改须在同一任务同步两端独立实现、参数／交互、脚本内置自述、README、隔离回归及打包运输。保持独立自包含，不通过运行时引用或共享外部代码完成同步。平台能力不同可采用等价功能或明确标注不适用，不能静默漏项。

本入口与 macOS 终端 `clean` 使用相同的扫描和清理规则。启动时显示功能与风险说明，回车进入阶段选择。常规阶段另行回车确认，任意非空输入或输入结束取消。Homebrew tap 信任、日志位置与 Windows 的开发清理映射见[双端资产盘点](../../../../../项目相关报告/磁盘空间信息资产盘点.md)。

[隔离测试](../../Tests/DiskCleanupTests.rb/README.md)使用临时 HOME 与命令替身验证门禁、Android 缓存成对清理、鸿蒙独立日志选择、锁／快照／链接与运行状态变化保护、失败重试与取消传播。真实模拟器清理、安装后 Finder 菜单点击及完整 Finder→Terminal 操作待验。

交互终端把完整询问提示显示为红色粗体，并在读取输入前复位。普通输出中的 URL 显示为绿色下划线。纯文本模式和落盘日志保留可读文字。格式化进程使用 UTF-8，调用者的语言环境照常保留。两份 Mac 源码的[真实 PTY 展示回归](../../../../../JobsConfigOS/【MacOS】🌍JobsMacEnvVarConfigs/scripts/【MacOS】clean.command/Tests/PromptStyleTests.rb/README.md)同时核对输入及 EOF。
