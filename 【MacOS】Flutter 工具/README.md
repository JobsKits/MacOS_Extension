# [**Flutter**](https://flutter.dev/) 开发、体检、修复与维护

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、固定菜单结构](#menu-structure)
  - [1.1、模拟器与独立示例](#%E6%A8%A1%E6%8B%9F%E5%99%A8%E4%B8%8E%E7%8B%AC%E7%AB%8B%E7%A4%BA%E4%BE%8B)
  - [1.2、工程版本与鸿蒙设备](#%E5%B7%A5%E7%A8%8B%E7%89%88%E6%9C%AC%E4%B8%8E%E9%B8%BF%E8%92%99%E8%AE%BE%E5%A4%87)
  - [1.3、运行设备选择](#%E8%BF%90%E8%A1%8C%E8%AE%BE%E5%A4%87%E9%80%89%E6%8B%A9)
- [二、分层依赖拉取](#dependency-layers)
- [三、资源与组合操作常见问题](#dependency-faq)
- [四、平台依赖与缓存快照](#dependency-archives)
- [五、导入已提取的 Pub 第三方源码](#dependency-import)
- [六、私库便捷迁移](#private-dependency-migration)
  - [6.1、跨电脑底稿需要保存什么](#migration-baseline)
  - [6.2、一键提取与一键导入](#one-click-migration)
  - [6.3、Pub 私库源码快照](#jobs-toc-heading-13)
- [七、一键配置与 Gradle 分发 / 构建插件下载](#project-setup)
- [八、项目 SDK 与 Java 版本管理](#sdk-version-management)
- [九、打包平台与产物](#packaging)
- [十、FVM 与体检](#project-doctor)
  - [10.1、环境检查与组件下载](#%E7%8E%AF%E5%A2%83%E6%A3%80%E6%9F%A5%E4%B8%8E%E7%BB%84%E4%BB%B6%E4%B8%8B%E8%BD%BD)
  - [10.2、设备枚举与运行前检查](#%E8%AE%BE%E5%A4%87%E6%9E%9A%E4%B8%BE%E4%B8%8E%E8%BF%90%E8%A1%8C%E5%89%8D%E6%A3%80%E6%9F%A5)
  - [10.3、终端输出与日志](#%E7%BB%88%E7%AB%AF%E8%BE%93%E5%87%BA%E4%B8%8E%E6%97%A5%E5%BF%97)
- [十一、修复范围与备份](#repair-and-backup)
- [十二、清理维护](#maintenance)
- [十三、迁移](#menu-migration)
- [十四、macOS 安装与验证](#installation-validation)
  - [14.1、面板、安装位置与清理](#%E9%9D%A2%E6%9D%BF%E3%80%81%E5%AE%89%E8%A3%85%E4%BD%8D%E7%BD%AE%E4%B8%8E%E6%B8%85%E7%90%86)
  - [SDK获取前网络检测](#jobs-toc-heading-26)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：344（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

`JobsFlutterTools` 是 Flutter 工程右键菜单的统一入口。

## 一、<span id="menu-structure">固定菜单结构</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```text
🦋 Flutter开发相关辅助工具
├─ 🚀 一键配置 Flutter 项目
├─ ▶️ 从终端运行 Flutter 项目
├─ 📥 拉取Flutter项目工程相关依赖
│  ├─ 📥 拉取 Flutter Pub 依赖
│  ├─ 🤖 拉取 Android 原生依赖
│  ├─ 🥥 拉取 CocoaPods 依赖
│  ├─ 🧬 拉取 Swift Package 依赖
│  ├─ 🕊️ 拉取 OpenHarmony 依赖
│  └─ 🌐 拉取 Web 工程依赖
├─ ⬆️ 升级 Flutter 项目依赖
│  ├─ 🔄 升级全部适用依赖
│  ├─ 📦 升级 Flutter Pub 依赖
│  ├─ 🤖 升级 Android 依赖
│  ├─ 🍏 升级 iOS 依赖
│  ├─ 🍎 升级 macOS 依赖
│  ├─ 🕊️ 升级 OpenHarmony 依赖
│  ├─ 🌐 升级 Web / JavaScript 依赖
│  ├─ 🐧 升级 Linux 依赖
│  ├─ 🪟 升级 Windows 依赖
│  └─ 🧱 升级原生清单依赖
├─ 🧩 提取Flutter项目工程依赖
│  ├─ 🧳 一键提取 Flutter 依赖
│  ├─ 🧩 提取 Flutter Pub 依赖
│  ├─ 🔐 提取Flutter项目工程私库依赖
│  ├─ 🧩 提取 Gradle 分发与依赖缓存
│  ├─ 🧩 提取 CocoaPods 依赖
│  ├─ 🧩 提取 Swift Package 依赖
│  ├─ 🧩 提取 OpenHarmony 依赖
│  ├─ 🧩 提取 原生构建缓存
│  ├─ 🧩 提取 Flutter 平台资源
│  └─ 🧩 提取 Web 依赖
├─ 📤 导入Flutter项目工程依赖
│  ├─ 📥 一键导入 Flutter 依赖
│  ├─ 📤 导入 Flutter Pub 依赖
│  ├─ 📥 导入Flutter项目工程私库依赖
│  ├─ 📤 导入 Gradle 分发与依赖缓存
│  ├─ 📤 导入 CocoaPods 依赖
│  ├─ 📤 导入 Swift Package 依赖
│  ├─ 📤 导入 OpenHarmony 依赖
│  ├─ 📤 导入 原生构建缓存
│  ├─ 📤 导入 Flutter 平台资源
│  └─ 📤 导入 Web 依赖
├─ 🔀 安装/切换Flutter运行环境
│  ├─ 🔀 安装/切换Flutter SDK
│  ├─ 🕊️ 安装/切换Flutter@OpenHarmony SDK
│  └─ ☕ 安装/切换Java SDK
├─ 🧱 Flutter 资源与构建依赖
│  ├─ 📚 下载Gradled分发与构建插件
│  ├─ 🗃️ 下载Flutter平台资源
│  └─ 🧱 准备原生库与构建依赖（组合操作）
├─ 📦 Flutter打包
│  ├─ 🍏 iOS
│  ├─ 🤖 Android
│  └─ 📦 打包鸿蒙（HAP + APP）
├─ ⚙️ Flutter自动化生产代码
├─ 🏥 Flutter项目体检
│  ├─ 🔎 查看当前Flutter项目工程的SDK版本
│  ├─ 🧑‍⚕️ 原生Flutter项目体检
│  ├─ 💓 OpenHarmony Flutter 环境体检
│  ├─ 🤖 Android Flutter 环境体检
│  ├─ 🍏 iOS Flutter 环境体检
│  ├─ 🌐 Web Flutter 环境体检
│  ├─ 💻 macOS Flutter 环境体检
│  ├─ 🪟 Windows Flutter 环境体检
│  └─ 🐧 Linux Flutter 环境体检
├─ 🔧 Flutter项目修复
│  ├─ 🩹 修复 Android SDK / platforms 缺失
│  ├─ 🈶 修复 Flutter 项目中文路径
│  ├─ 🏷️ 修复 Flutter 插件 namespace
│  └─ 🔤 修复 Dart 相对 import 为 package 引用
└─ 🧹 Flutter清理维护
   ├─ 🗑️ 清空全局缓存（flutter pub cache clean）
   ├─ 🧹 清理构建产物（flutter clean）
   ├─ 🍏 清理 iOS 构建产物
   ├─ 🤖 清理 Android 构建产物
   ├─ 🕊️ 清理鸿蒙构建产物
   ├─ 🌐 清理 Web 构建产物
   ├─ 💻 清理 macOS 构建产物
   ├─ 🪟 清理 Windows 构建产物
   ├─ 🐧 清理 Linux 构建产物
   ├─ ♻️ 清理构建产物后拉取依赖（flutter clean → flutter pub get）
   ├─ 📥 刷新依赖（flutter pub get）
   ├─ ⬆️ 升级项目依赖（pub upgrade --major-versions）
   ├─ 🛠️ 修复全局缓存（flutter pub cache repair）
   ├─ 📦 清理 Pub 共享下载缓存（多个项目共用的下载包）
   ├─ 🧱 清理 Gradle 共享缓存（多个项目共用的构建依赖）
   └─ 🧰 清理 FVM SDK 共享缓存（同版本项目共用，含 Dart SDK）
```

<span id="dependency-upgrade"></span>

在 Flutter 工程根目录右键，展开「⬆️ 升级 Flutter 项目依赖」，选择全部或单组。终端先列出清单和执行范围，整行红色加粗提示输入区分大小写的 `YES`。每个成功步骤的 `[完成]` 行和末尾汇总中的已完成数量用绿色加粗显示，工具原始输出实时显示。禁色或重定向时输出纯文本。单组失败后，全部升级会继续处理其它组，并最终返回非零退出码。

Pub 使用工程当前 Flutter SDK，在 `pubspec.yaml` 约束内更新 `pubspec.lock`。Android 使用项目 Gradle Wrapper，解析 Gradle 锁文件并检查可安全识别的直接 Maven 声明。OpenHarmony 使用 OHPM 更新工程和模块。Web 根据 `packageManager` 或锁文件选择 npm、pnpm、Yarn 或 Bun。原生清单按项目实际检测 Bundler、Cargo、vcpkg 和 Conan 2。iOS／macOS 使用 CocoaPods 和 SwiftPM，Xcode 工作区选定共享 Scheme 后暂存原 `Package.resolved` 并重新解算，失败时恢复。固定工具链版本、不能自动解析的声明和验收范围见[双端资产盘点](../../.项目相关报告/Flutter依赖升级资产盘点.md)。

上级[总管理器](../【MacOS】🧩管理Finder扩展.command)会把**63 个安装选项** 分别列为复选框（清理维护的 16 个入口共用原有两个安装选项），管理面板按开发、打包、体检、修复、清理维护展开，支持组内及全局全选 / 全不选。各类依赖可分别安装 / 卸载；打包可分别选择 iOS、Android、鸿蒙；只安装需要的体检或修复也可保留对应父菜单，全部子项关闭的父菜单自动隐藏。安装 / 更新只增加所选动作，保留其它已启用项；卸载只减去所选动作。总管理器中完全不勾选 Flutter 则不改已装配置。

选择保存在当前用户应用支持目录 `JobsFinderExtensions/flutter-tools-features.conf`。Finder 展示、菜单点击及宿主执行前都会检查该配置；直接打开旧 URL 不能绕过关闭的动作。旧安装没有配置时保持全部动作，空配置关闭全部，损坏配置停止显示。本目录唯一管理入口省略范围时管理全部 63 项，指定 `--features` 时仅处理对应动作；最后一项卸载后才注销共享扩展并清理配置。两种模式均不执行 SDK 安装、打包、清理或项目修复。

后续 Flutter 动作应增加到本包的固定动作表和对应分组，不再新增独立的顶层扩展。修复组位于开发辅助组内，排在体检之后、清理维护之前；Finder 顶层只显示一个开发辅助入口。

### 1.1、<span id="模拟器与独立示例">模拟器与独立示例</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**项目模拟器菜单**　单选 Flutter 项目根文件夹后右键，可在「🦋 Flutter开发相关辅助工具」同级新建 iOS、Android 或鸿蒙模拟器，也可检测与修复 Android 或鸿蒙模拟器。到总管理面板的「模拟器工具」中启用[对应操作](../【MacOS】桌面模拟器与文件显示工具/README.md#project-simulators)。右键单个 Dart 文件、侧边栏或文件夹空白处时不显示这些快捷操作。

**独立 Dart Demo：** 在 Finder 中右键 Flutter 工程内单个真实 `.dart` 文件，直接选择当前右键层的“▶️ 从终端运行 Flutter Demo”，不再进入只有这一项的工具分组。菜单组递归检查后仅有一个可执行叶子时沿用原菜单项直接展示，保留图标与原动作目标；多动作目录菜单仍使用原分组。文件菜单只开放已启用的运行功能；最近的 `pubspec.yaml` 必须声明 Flutter SDK，不越过嵌套的其它包。Terminal 确认后沿用现有 FVM、环境体检和设备选择，将选中文件作为 `flutter run -t` 的真实目标；运行前拒绝无可识别 `main()` 的辅助文件。不同项目、设备和入口各自保存后台会话，重新打开同一入口才重连该入口日志。主题由 Finder 跟随系统；新增 Demo 标题支持管理面板的十种语言选择。当前安装与真实运行状态见[Demo 资产盘点](../../.项目相关报告/Flutter-Demo独立运行资产盘点.md#validation)，源码或隔离通过不能代替 Finder 菜单与设备验收。

### 1.2、<span id="工程版本与鸿蒙设备">工程版本与鸿蒙设备</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**普通版与鸿蒙专版**　右键运行 `jobs_flutter_base_config` 项目或其中的 Dart Demo 时，请先确认工程可信。根目录同时有 `pubspec.ohos.yaml` 和 `Scripts/Tools/flutter.rb/flutter.rb` 时，确认后由工程脚本使用官方最新稳定版完成设备发现和首次体检。选中鸿蒙真机、已有或新建的鸿蒙模拟器后，切到工程脚本准备的独立副本，使用鸿蒙推荐的最新适配版复检并运行原设备。其他目标继续在原工程使用官方稳定版。Demo 按相对路径映射到副本中的普通文件，原工程的 FVM 绑定保留。修改原工程后请重新启动鸿蒙运行以同步副本。版本解析、设备核验或插件检查失败就停止。未启用此约定的工程沿用原运行流程。

同一工程下的 `JobsByPubs/JobsRefreshByPub/example` 与 `JobsByPubs/JobsRunnersByPub/example` 也支持上述流程。普通版沿用主工程 FVM，鸿蒙版使用对应示例副本的独立绑定。右键选中的单文件仍是该示例的入口。

**鸿蒙连接可见性：** “目前已有的真实移动端设备”同时读取当前 SDK 的可运行设备、HDC 连接及系统 USB 调试设备。HDC 未安装或当前 SDK／工程尚未适配时，明确列出“鸿蒙 USB 设备 — 已连接，环境未就绪”，选择后在同一运行流程准备缺失的鸿蒙 SDK、配套工具、平台和依赖，复检通过后只等待原设备并继续运行；诊断标识始终不直接作为 Flutter 设备 ID。准备失败、取消、插件不支持或原设备身份变化均停止本轮，不自动改选其它设备。已显示的同一可运行设备按精确身份去重；普通华为外设不冒充鸿蒙设备。

### 1.3、<span id="运行设备选择">运行设备选择</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**从终端运行的设备分组：** 设备选择分为“目前已有的真实移动端设备”“移动端虚拟设备”和“其他运行目标（桌面 / Web）”，另有重新加载入口。设备选择器只显示一列可读名称，不把内部设备 ID、TSV 字段或选择器行标识显示成第二列，也不显示冗余的取消操作行；Esc／Ctrl+C 取消，子层左方向键返回；确认后仍按所选行精确绑定原设备，同名设备不会按名称误连。真实设备组只展示当前已连接的手机及鸿蒙连接诊断，不混入模拟器；桌面、浏览器和自定义平台保留在其他目标中。虚拟设备组按 iOS、Android、Harmony 分别进入子菜单，每组先列已有实例，最后一项为“新建 iOS / Android / Harmony 虚拟设备”（按所在系统显示实际名称）；无已有实例时仍可选择新建，不隐式执行创建。

选定虚拟设备系统后，先在当前流程完成宿主环境体检、兼容正式更新、缺失组件准备与复检，再展示已有实例及新建入口。启动环境不先改工程 SDK、生成 `ohos/` 或检查第三方插件；已有实例、数据及镜像保持原样，运行中的实例直接复用，失败不改选其它设备。新建 iOS、Android 或鸿蒙模拟器时，选好机型和系统镜像后输入名称，直接回车采用提示中的默认名。核对绿色清单中的机型、系统和模拟器名，阅读黄色提示后按回车确认创建并启动。名称无效或已占用时重新输入，已有实例保持原名。命名时按 `←` 返回系统选择，按 `Ctrl+C` 取消。系统及工具链许可按需处理，不要求其它创建扩展已安装，也不要求当前工程已有对应平台目录。创建并启动成功后，通过本轮私有回执承接精确标识：Android 按 AVD 名等待开机后匹配 serial，iOS 按 UDID、Harmony 按实例端口及 HDC 核验同一 Flutter ID；就绪后自动继续原工程预缓存与 `flutter run`，无需二次选择。取消、无有效回执或等待失败均不运行其它设备；工程缺对应平台目录时保留新设备并返回分组。

设备、机型和系统菜单按 `Esc` / `Ctrl+C` 取消，按 `←` 或选择通用的“← 返回上一层”逐层返回；纯文本诊断模式可用 `←` 或 `b` 返回。Android 组件确认也可按 `←` 回到当前设备列表。平台实例列表最后始终为新建项，返回通过按键完成；返回保留本轮已准备并复检的工具。`↑/↓` 移动、回车确认、输入可筛选。SDK 下载上下文的说明为绿色，URL 为蓝色下划线。环境准备与 Flutter 构建运行等阶段标题仍用红色粗体。纯文本环境和落盘日志不含颜色控制码。

## 二、<span id="dependency-layers">分层依赖拉取</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

“拉取Flutter项目工程相关依赖”内的六类包源各有单独右键项；“Flutter 资源与构建依赖”依次提供 Gradle 下载、Flutter 平台资源下载和原生构建组合操作。其中 Pub 入口会在已有工程的版本约束内升级依赖，其它类别沿用锁定版本。单项入口先显示用途并回车确认，仅为所选类别准备必要的 SDK / Pub / Java / 平台工具；失败或取消停止后续步骤，已完成下载和正常缓存保留。

| 右键项 / 动作 | 当前能力与完成边界 |
| --- | --- |
| 📥 拉取 Flutter Pub 依赖 / `pub-get` | 先询问是否删除工程根目录的 `pubspec.lock`，再使用根工程绑定的 SDK，给主包、独立子包和示例升级并拉取最新兼容依赖。保留声明的约束，更新各自的锁文件和包映射。平台二进制依赖另行准备。 |
| 📚 下载Gradled分发与构建插件 / `gradle-download` | 下载工程固定 Wrapper 分发并校验、验证真实 Wrapper 缓存复用，再通过 `Gradle help` 解析 AGP / Kotlin 等配置阶段插件；不编译 App，不包含全部 Maven 编译依赖。 |
| 🤖 拉取 Android 原生依赖 / `android-dependencies` | 准备 Android 工具链与固定 Wrapper，解析各子项目非测试变体的编译、运行类路径和构建脚本所需的外部 Maven AAR / JAR。跳过测试变体，保留真实解析错误。included builds、自定义任务和延迟下载仍以目标构建结果为准。 |
| 🥥 拉取 CocoaPods 依赖 / `pods-dependencies` | 对已有 iOS / macOS 目标执行 `pod install`，沿用 Podfile、锁文件和项目 Gemfile / Bundler；没有 Podfile 明确跳过，不执行 `pod update`。 |
| 🧬 拉取 Swift Package 依赖 / `spm-dependencies` | Flutter 支持 `--config-only` 时先生成 Apple 配置，旧版沿用现有 Xcode 工程。优先选顶层 workspace，确认对应 scheme 后解析 Swift 包与二进制制品。已有 `Package.resolved` 时沿用锁定版本，不切换全局 SPM 开关。 |
| 🕊️ 拉取 OpenHarmony 依赖 / `ohos-dependencies` | 使用已有 `ohos/` 工程运行 `ohpm install` 与工程 Hvigor wrapper 同步；需已配置的适配 SDK、DevEco / OHPM 工具，不替换成全局最新版构建器。 |
| 🧱 准备原生库与构建依赖（组合操作） / `native-dependencies` | 按选中目标解析对应平台依赖，再使用选择的入口、flavor、模式和 defines 实际执行 `flutter build`，触发 FFI Hooks、CMake、插件及延迟二进制下载；会编译并写正常构建产物，不安装或启动 App。 |
| 🗃️ 下载Flutter平台资源 / `flutter-precache` | 只预缓存所选目标的 Flutter 引擎等 SDK 平台资源；不能代替 Android SDK / NDK / CMake、Xcode、DevEco 或项目原生依赖。 |
| 🌐 拉取 Web 工程依赖 / `web-dependencies` | 仅处理项目根或 `web/` 中已有 `package.json` 的额外 JS 工程，要求唯一锁文件，分别使用 `npm ci`、pnpm frozen-lockfile 或 Yarn 对应的锁定安装；无 JS 工程不引入 npm 依赖。安装会运行生命周期脚本，`npm ci` 会重建 `node_modules`。 |

Apple 两项仅 macOS 提供；Windows 对应菜单不提供 CocoaPods / Swift Package 项。原生构建只承诺当前宿主支持的工程目标：Apple 目标须 macOS，Windows 桌面须 Windows，Linux 桌面须 Linux，本包不通过跨平台菜单冒充异宿主构建。私有仓库认证、许可、账号、签名及供应商支持范围继续由工程与本人管理。一次构建成功只覆盖本次 SDK、锁定版本、target、flavor、模式与架构，不保证其它配置或未来构建全部离线。

单项实现及参数见 [Tools 说明](./Scripts/Tools/README.md)。一键配置在 Pub 之后复用目标平台的依赖解析步骤，到此结束。需要实际编译时，另选「准备原生库与构建依赖（组合操作）」。Pub 源码的 `extract` / `import-dependencies` 保持原格式和范围；平台依赖使用独立的配对快照动作，不把两类清单混用。拉取成功不等于快照已经提取，也不等于完整离线构建包。

## 三、<span id="dependency-faq">资源与组合操作常见问题</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

单独打开“下载Flutter平台资源”或“准备原生库与构建依赖（组合操作）”时，Terminal / CMD 会在首次回车确认之前逐行展示本项自述：一行一个要点，命令、资源示例和边界在对应要点下缩进。阅读后空回车继续，非空输入重等，取消时停止；不用先开始下载才能看清范围。

**“下载Flutter平台资源”具体下载什么？**

它运行所选 SDK 的 `flutter precache --<平台>`，把 Flutter 自己的引擎、编译和渲染配套资源放进 SDK 缓存。例如 Android 的引擎制品与 `gen_snapshot` AOT 工具，iOS 的 `Flutter.xcframework`，以及 Web 编译 SDK 和该版本配套的 CanvasKit / Skwasm 等 JS / Wasm 资源；具体文件、架构和 debug / profile / release 组合取决于 SDK 版本及目标。[平台缓存源码](https://github.com/flutter/flutter/blob/master/packages/flutter_tools/lib/src/flutter_cache.dart)、[引擎制品定义](https://github.com/flutter/flutter/blob/master/packages/flutter_tools/lib/src/artifacts.dart)和 [Web 渲染说明](https://docs.flutter.dev/platform-integration/web)给出了这些资源的职责。

Android 的 `--android` 在当前上游实现中还覆盖 Flutter 自身的 `android_maven` 制品，因此不能理解为“完全不碰 Maven”；它不会替工程解析全部 Maven / 第三方包，也不能代替工程 `pub get`、`pod install` 或完整 Android SDK / NDK / CMake、Xcode、DevEco 安装。已有健康缓存通常直接复用。以当前 SDK 的 `flutter precache --help` 和[官方命令实现](https://github.com/flutter/flutter/blob/master/packages/flutter_tools/lib/src/commands/precache.dart)为准。

**“准备原生库与构建依赖（组合操作）”为什么与其它入口有重叠？**

它是当前所选目标的组合流程：先复用或准备 SDK，再正常 `pub get`；Android 准备必要 Java / Android 工具、固定 Gradle 和构建插件，Apple 目标准备 Xcode / CocoaPods；随后调用同一平台依赖内核，分别处理 Android Maven、Apple 的 Pods + SPM、OHPM / Hvigor 或已有 Web JS 工程，最后按同一入口、flavor、模式与 defines 实际执行 `flutter build`。这会触发该目标需要的 FFI build hooks、CMake 或插件延迟下载；不会安装或启动 App，也不会为未选择的平台下载全家桶。独立资源入口负责显式 `precache`，单项 Mac 组合入口没有另加这一资源阶段，实际构建仍可能检查并补齐所需 Flutter 制品。

所以组合操作与单类拉取共享前置和缓存，已有依赖通常复用；需要只处理一个层级时用对应单项。构建钩子是否下载或编译由具体包决定，见 [Dart hooks](https://dart.dev/tools/hooks)。单次成功仅覆盖当前目标、配置和架构；一键配置还会另行确认设备安装 / 启动验收，组合操作本身不做这一步。脚本执行顺序见 [Tools 说明](./Scripts/Tools/README.md#native-combination-faq)。

## 四、<span id="dependency-archives">平台依赖与缓存快照</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

“提取Flutter项目工程依赖”和“导入Flutter项目工程依赖”分别列出本地导出和本地恢复叶子；Pub 源码保留原格式，以下平台类别各有对应配对动作。macOS 共十四个新快照动作；Windows 提供 Gradle、OpenHarmony、原生构建、Flutter 平台资源、Web 的十个动作，不提供 Apple 两类。各项可单独安装或卸载，不增加外层 Flutter 菜单。

| 类别 / 配对动作 | 快照内容与恢复位置 |
| --- | --- |
| `export-gradle-dependencies` / `import-gradle-dependencies` | 在同一菜单内选择 Maven `modules-2` 缓存或工程固定 Wrapper 的分发目录，分别提取 / 导入，兼容键区分组件。`modules-2` 是共享缓存，可能包含其它工程的包；不收集用户认证、全局 Gradle 配置或 daemon 状态。 |
| `export-pods-dependencies` / `import-pods-dependencies` | 已选 iOS / macOS 目标的 Pods 内容，沿用对应 Pod 锁文件与 CocoaPods 版本；不包含完整 Xcode、系统 SDK 或全局 Gem 环境。 |
| `export-spm-dependencies` / `import-spm-dependencies` | SPM 包源码与二进制制品缓存。快照保存在项目 `.jobs/dependencies/spm`；拉取时定位当前 Flutter / Xcode 实际使用的 SourcePackages，并用可迁移相对链接接到该缓存。已有缓存先查冲突、融合并保留原目录备份；冲突不覆盖，无法确认位置时停止。 |
| `export-ohos-dependencies` / `import-ohos-dependencies` | 分别选择 OHPM `oh_modules` 或 Hvigor 缓存组件。源 / 目标位置按本机工具动态解析，必要时明确选实际缓存根，不扫描整个用户目录；不包含完整 DevEco / OpenHarmony SDK。 |
| `export-native-dependencies` / `import-native-dependencies` | 当前宿主、当前目标的 `build` 构建缓存及产物，可能含业务二进制；它不是可跨系统重建的源码包，仍依赖兼容 SDK / 工具链和工程配置。 |
| `export-precache-dependencies` / `import-precache-dependencies` | v2 覆盖 SDK 缓存白名单中的 `artifacts`、`flutter_web_sdk`、缓存引擎包及与载荷配对的 stamp，标记最后恢复；不包含 SDK 源码、Dart runtime 或 Flutter tools。旧 v1 只恢复 `artifacts`，不补造 Web SDK 或就绪标记。仍须目标预缓存 / 构建复验。 |
| `export-web-dependencies` / `import-web-dependencies` | 所定位 JS 工程的 `node_modules`；依赖对应锁文件，可能含本机原生扩展，须匹配宿主系统、架构与 Node 环境，不当作任意平台通用包。 |

提取前需要当前项目已具备可读取的依赖及健康 Flutter / Dart；此入口不替代拉取，不为提取缓存安装另一套 SDK。先阅读自述并回车，选择当前工程目标及适用组件，再输入或拖入输出父目录；这里空输入取消，不沿用 Pub 提取的默认桌面语义。导入选择完整快照目录，先核对宿主、工具版本、组件、工程配置 / 锁文件指纹以及全部文件 hash 和路径；兼容性不符、快照残缺、路径异常或同名不同内容均停止，不覆盖冲突。完整预检通过后精确输入 `YES`，写入前再次检查。

导入只恢复校验通过的文件，不自动执行快照中的脚本、包管理器或构建任务，也不自动安装 SDK、联网修包或修改认证。导入后应运行对应依赖 / 原生构建入口验证可用性。相同文件可复用；取消保留已完成提取、正常缓存及此前工程状态。清单和快照中的本机业务产物、共享包与原始日志在分发前需自行核对。版本、锁指纹和宿主匹配是恢复前提，不是任意跨宿主或任意 flavor / 架构离线构建的保证。

Pods 的 `Manifest.lock` 等功能锁会随内容保留。插件头文件链接到 Pub 源码时，仅允许物化当前 `.dart_tool/package_config.json` 已解析、且普通 `pubspec.yaml` 中包名核验一致的依赖根内文件；工程自身条目不授权读取其它项目文件。未声明、失效、循环或继续越界的链接拒绝提取，不把开发机绝对链接写入快照。

## 五、<span id="dependency-import">导入已提取的 Pub 第三方源码</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在目标 Flutter 工程右键选择“导入Flutter项目工程依赖 → 📤 导入 Flutter Pub 依赖”，在 Terminal 阅读自述并回车，然后输入或拖入“🧩 提取 Flutter Pub 依赖”生成的完整快照目录。目录输入处空回车会继续询问，不退出；`Ctrl+C` 或输入结束可取消。需要同层 `manifest.json`、`packages/`、原始 `pubspec.yaml` 和 `pubspec.lock`，不能只选 `packages/` 或任意源码文件夹。路径支持空格、中文、Terminal 拖入转义和粘贴时外侧的不换行空格；真实存在的原始路径优先保留，不误裁实际文件名中的边界空格，也不执行路径中的命令字符。

入口先只读核对格式与完成状态、包目录、包名、版本、文件数量、依赖关系及目标项目声明；损坏、不完整、链接或路径越界立即停止。校验通过后显示来源、目标、依赖和配置计划，精确输入 `YES` 才写入，其它输入或 EOF 取消。导入使用项目 FVM 的健康原生 Dart，不回退全局 SDK，不下载工具或执行第三方脚本。

快照含提取时的 `warnings` 时，计划显示告警数量及原 `manifest.json` 路径；已跳过的源内容不会由导入补齐。导入目录中的 `source-manifest.json` 原字节保留源清单，便于核对。

依赖原样复制到项目 `vendor/flutter_dependencies/<本次目录>/packages/`，再增量合并 `pubspec_overrides.yaml` 的本地 `path` 覆盖。目标工程应已声明需要恢复的第三方依赖，且直接依赖声明须与快照来源一致；不代写 `pubspec.yaml` 新增依赖。目标 `pubspec.yaml` 中已有覆盖仅在整个原始覆盖区与快照证据完全一致时允许恢复，包含嵌套 Git 的 URL / ref / path；原文件逐字保留，由新覆盖文件指向本地源码。不同声明或目标 `pubspec_overrides.yaml` 已有同名覆盖仍拒绝，避免取代项目的新决定；其它覆盖及配置保留。存在原覆盖文件时，本次目录保留 `pubspec_overrides.yaml.before-import` 原字节备份。当前不接受 Pub workspace（根项目与成员均不支持），避免把覆盖写到无效解析位置。

导入后按终端提示正常执行项目依赖解析，刷新 `.dart_tool/package_config.json`。导入本身不自动执行 `pub get`，不写 Pub 全局缓存，不保证 CocoaPods、Gradle、SDK 或平台构建缓存已具备。备份和具体结果位置会输出到终端；恢复前先核对配置后续是否有其它修改，再恢复原文件，原本不存在时撤去本次覆盖文件。

源码独立运行方式（需保留同目录的两个 Dart 引擎）：

```shell
/bin/zsh ./Scripts/Tools/ImportFlutterDependencies.zsh \
  '/实际 Flutter 项目路径'
```

仅校验可使用项目 Dart 运行 `ImportFlutterDependencies.dart --project <项目> --source <快照> --validate-only`，不创建依赖目录、配置或备份。菜单资源随 App 打包；取得新源码后从管理入口安装 / 更新并勾选本项，重新发起 Finder 请求才会载入新实现。Windows 对应入口见[平行功能说明](../../WindowsOS@Extension/【WindowsOS】Flutter开发相关辅助工具/README.md)。

## 六、<span id="private-dependency-migration">私库便捷迁移</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

### 6.1、<span id="migration-baseline">跨电脑底稿需要保存什么</span>

工程源码、`.gradle` 和 `.pub-cache` 只能覆盖部分迁移材料。[Flutter 有官方版本归档](https://docs.flutter.dev/install/archive)，FVM 固定工程使用的版本；FVM 配置与 jEnv 的版本声明并不包含 SDK / JDK 本体。iOS 的 Pods 可以放在工程内，SPM 包与制品仍可能在工程外，也要分别检查。

| 层次 | 应保留的底稿 | 两个用户缓存目录是否覆盖 |
| --- | --- | --- |
| 工程与版本 | 完整源码、资源、所有锁文件、`.fvmrc`、`.java-version`、Gradle Wrapper 配置，以及工程外 `path` 依赖的实际源码 | 不覆盖 |
| Dart / Flutter 私库 | Git 精确 revision、path 包、自建 hosted 包的源码、资源、许可证及解析证据 | `.pub-cache` 包含已下载的 Git / hosted；工程外 path 包仍要单独收集。参见 [Pub 缓存与解析](https://dart.dev/tools/pub/cmd/pub-get) |
| Android / Java 制品 | Maven AAR / JAR / POM、元数据、Wrapper 分发；使用 Maven 本地库时另查 `.m2/repository` | `.gradle` 仅覆盖实际下载到该 Gradle 用户目录的内容；[Maven 本地库独立配置](https://maven.apache.org/settings.html) |
| CocoaPods | Pods 源码与二进制、锁文件、本地 Pod / podspec、私有 Specs 索引 | 不覆盖；[私有 Specs 仓库](https://guides.cocoapods.org/making/private-cocoapods.html)与下载源码是两层材料 |
| Swift Package | `Package.resolved`、checkouts、二进制 artifacts 与对应解析记录 | 不覆盖；[Apple 要求保留解析锁文件](https://developer.apple.com/documentation/xcode/building-swift-packages-or-apps-that-use-them-in-continuous-integration-workflows) |
| OpenHarmony / Web | OHPM / Hvigor 与 npm / pnpm / Yarn 的声明、锁文件和私有包实体 | 不覆盖；依实际项目使用的包管理器及缓存位置收集 |
| 构建工具链 | 对应 Flutter / Dart、JDK、Android SDK / NDK / CMake、Xcode、Ruby / CocoaPods、DevEco、Node 等版本与安装来源 | 不覆盖；需要离线时另带与目标系统和架构相符的安装材料 |

私库制品和访问私库的认证是不同材料。工具排除已知账户认证配置，目标机器需本人恢复权限；源码、原始清单和锁文件仍按原文保留，分享前应检查其中是否嵌入凭据或私有地址。缓存齐全也不等于任意 target、flavor、架构都可离线构建；[Gradle 缓存还保留仓库来源和版本相关元数据](https://docs.gradle.org/current/userguide/dependency_caching.html)。换机后应使用对应 SDK 重新生成机器相关路径，再验证实际构建。

### 6.2、<span id="one-click-migration">一键提取与一键导入</span>

源工程右键 → **提取Flutter项目工程依赖 → 🧳 一键提取 Flutter 依赖**（`export-all-dependencies`）；目标工程右键 → **导入Flutter项目工程依赖 → 📥 一键导入 Flutter 依赖**（`import-all-dependencies`）。动作标识中的 `all` 表示组合入口，提取范围仍默认私库，必须按终端提示明确选择才能全提取。

| 终端选择 | 直接回车 | 输入任意字符后回车（含空格） |
| --- | --- | --- |
| 提取范围 | 只提取私库候选 | 全提取 |
| 是否生成 ZIP | 打包为 ZIP | 不打包 |
| ZIP 成功后是否删除原提取目录 | 保留原目录 | 删除本次新生成的原目录 |

- 输出父目录默认系统桌面，也可拖入已有普通目录。结果包含 `migration.json`、逐文件 SHA-256、Pub 源码快照、平台制品及告警说明。ZIP 包含隐藏文件，生成并校验成功后才询问删除；冲突、取消或失败保留原提取目录。
- 导入支持完整迁移包、原 Pub 快照、原始 `.gradle` / `.pub-cache`，以及包含它们的父目录；原始缓存按 `caches/modules-2`、`wrapper/dists`、`hosted`、`git` 等内容结构识别，允许目录改名。ZIP 先解压，再选择目录。导入路径空回车持续重问，EOF / Ctrl+C 取消。
- 导入的计划扫描与确认后的校验、备份、合并分别显示已耗时 `HH:mm:ss`；交互终端每秒更新，纯文本及日志每十秒保留等待记录，完成、失败或中断显示阶段总用时。等待用户确认时不刷新，不估算完成百分比或剩余时间。
- 计划显示每类实际目标，普通缓存写入当前 `PUB_CACHE` / `GRADLE_USER_HOME` 对应位置；未设置时使用当前账户的默认缓存。Pub 源码快照仍恢复到工程 vendor 与相对 overrides。普通文件内容冲突先列出并用 fzf 选择“使用导入源的数据（推荐）”或“保留当前环境的数据”。使用导入源时，直接回车备份、任意非空输入不备份；备份父目录可输入／拖入，空输入取系统桌面，独立备份全部校验成功后才覆盖。保留当前环境则只跳过冲突项，继续补齐缺失文件。最终计划仍须精确 `YES`；确认期间来源、目标计划或相关配置变化会停止，链接及目录类型冲突继续拒绝。
- 工程已导入过依赖时，一键入口通过 `import.json`、`source-manifest.json` 和实际包声明识别有效的工具管理覆盖，保留当前版本、源码和原路径，计划逐包显示当前与快照版本；只导入尚无覆盖的快照包及缺失缓存。全部本地包已具备时不新建 vendor 目录、不改覆盖文件。任意自定义覆盖、失效路径、未完成导入和同名不同内容缓存仍停止，不会借此接管。保留既有包不代表修复包内所有缺失或修改的文件。
- 私库候选以已解析 Pub Git / path / 自建源、明确 Maven 私有组、Pod 来源、SPM 锁记录及支持的包源证据为依据；Git 或自建镜像也可能公开。缺失、动态配置、来源未知和不支持的布局进入告警，不能把“提取完成”理解为全部私库已齐备。
- 全提取包含已解析 Pub 与已发现的平台包，Gradle / Maven 共享缓存可能含其它工程制品。SDK / JDK、平台工具链、全局认证、Xcode DerivedData 等仍需独立准备；全提取不是整台机器环境备份。
- 普通 Pub 提取也默认私库并询问 ZIP；专用平台缓存提取先询问范围，回车转入统一私库提取，非空才继续完整提取所选类别。
- 安装 / 更新统一 Flutter 扩展并勾选两个新动作后，从 Finder 重新发起请求。旧驻留终端使用旧资源副本；源码测试通过不代表真实 Finder 菜单与跨机构建已经验收。

### <span id="jobs-toc-heading-13" data-jobs-toc="v2">6.3、Pub 私库源码快照</span><!-- jobs-toc:heading-end -->

源工程右键 → **🧩 提取Flutter项目工程依赖 → 🔐 提取Flutter项目工程私库依赖**（`export-private-dependencies`）。选择输出父目录，生成 `FlutterPrivateDependencies-<项目名>-<时间>-<随机值>/`；把整个目录随工程带到另一台机器。

目标工程右键 → **📤 导入Flutter项目工程依赖 → 📥 导入Flutter项目工程私库依赖**（`import-private-dependencies`）。输入或拖入完整快照目录，预检成功后输入 `YES`。源码写到当前工程的 `vendor/flutter_dependencies/<本次目录>/packages/`，并为全部私库（包括间接依赖）生成相对 `path` overrides。最后单独运行 `flutter pub get` 获取公共包；私库改用工程内的源码，不再访问旧机器路径或私库 Git 服务器。

- 提取范围：锁文件中所有 Git、path、自建 hosted Pub 源的已解析包，包含开发和间接依赖、Git 仓库子目录、插件包内平台源码、资源及许可证。公共 `pub.dev`、`pub.dartlang.org`、`pub.flutter-io.cn`、`pub-web.flutter-io.cn` 的包和 SDK 不复制，也不要求公共缓存仍存在。
- 无法仅凭 Git URL 判断仓库权限，所以 Git 依赖全部收录（包括公开 Git 仓库）；其它自建 Pub 镜像也按私库收录，以免漏包。
- macOS / Windows 使用同一 Dart 引擎与快照格式。提取端须已有 `pubspec.lock`、`.dart_tool/package_config.json` 和完整私库源码；导入端只需工程与健康的项目 FVM Dart，不需要旧私库缓存或 Git 凭据。
- 私库快照带文件级 SHA-256，缺包、内容损坏、包名/版本不符、Git url/ref/path 声明冲突会停止。导入前和发布覆盖文件前都会复检；普通 Pub 快照与私库快照不能混用入口。
- 保留 `pubspec.yaml` 和原锁文件；已有 `pubspec_overrides.yaml` 按字节备份，无关覆盖与注释保留。同名覆盖与来源一致时转换为新本地路径，不一致则拒绝覆盖。完整快照及导入后的 vendor 源码应一起备份；还原时使用本次目录中的配置备份。
- 当前支持独立 Flutter 工程，不支持 Pub workspace。包外 / 失效源码链接跳过并在清单告警，普通源码读取或真实包根错误仍停止。跳过 `.git`、构建产物、生成链接目录；Pub 源码快照不迁移 Git 历史和机器凭据，也不承诺包含独立 CocoaPods / Maven / Gradle 私服中的原生二进制。这些使用一键迁移或各自的平台依赖入口。

`flutter@aito_ie` 原始声明中的 Git / 本地包已纳入候选验证；当前底稿经过先前的完整源码导入后，2026-11-04 只读盘点锁文件为 313 个 path 包及 5 个 SDK 包。path 候选可能包含此前本地化的公共包，当前私库模式会保守保留，不凭目录名推断公开权限或删除源码。

该底稿所附原始缓存的只读预检结果如下（2026-11-04；按允许导入的普通文件逐项校验内容，目标为本账户当时有效缓存，未执行 `--apply`）：

| 原始来源 | 待新增文件 | 相同内容可复用文件 | 结果 |
| --- | --- | --- | --- |
| `.gradle` | 22,971 | 26,951 | 预检通过；只展示计划 |
| `.pub-cache` | 59,112 | 41,544 | 预检通过；有失效插件链接告警，未写入 |

这些数量反映上述源与目标的当前差异，不等于私库数量或完整离线构建验收。迁移引擎的隔离 Git 测试另验证了原仓移走后，导入的原始 Git 缓存仍可 `pub get --offline`；SPM 源码 / 制品保全不等于已重建 Xcode 的全部包解析状态，仍可能需要原仓权限。

## 七、<span id="project-setup">一键配置与 Gradle 分发 / 构建插件下载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

一键配置的 Homebrew 安装器、包索引和 bottle 分别准备了备用来源。通过 RubyGems 或 Bundler 获取 CocoaPods 时，公共源下载失败可切换到清华 RubyGems 镜像。用户自定义源按原配置使用。

右键 Flutter 工程文件夹，在“Flutter 开发相关辅助工具”中选择“🚀 一键配置 Flutter 项目”。这个入口只配置工具链、平台资源和工程依赖。它不探测或选择设备，不选择启动项，也不会编译、签名、安装或启动应用。要验证应用，请另选「从终端运行 Flutter 项目」。

窗口标题和面板标题均为「Flutter 项目配置」。蓝色项目名居中显示在左侧平台列表与右侧操作按钮之间。单击项目名可切换为绝对路径，再次单击切回项目名。悬停可查看完整路径。

每次打开窗口，默认勾选 Android、iOS、MacOS、Web 中已有工程目录的平台。四项齐全时计数为 4。HarmonyOS 和 WindowsOS 可手动加选。点击左上角的「选择需要配置的平台（多选）」可全选当前可选的平台。部分选中时点击补齐全选，全部选中时点击清空。已锁定的平台保持勾选。标题后的数字实时显示已选总数，包含已锁定项。HarmonyOS 可以在本次配置中生成缺少的 `ohos/`。WindowsOS 会检查 `windows/CMakeLists.txt` 并解析 Pub 依赖。缺少工程或需完成 Visual Studio 和 C++ 工具链配置时，结果显示待处理，请在 Windows 主机继续。左侧列表始终可见，显示所选平台的状态和用时。

**勾选平台即可预览。** 点击「开始配置」前，勾选平台会在下方显示该平台的配置步骤，取消勾选会移除对应行。预览期间不执行配置，也不计时。

**不勾选平台也能开始配置。** 点击「开始配置」并在终端按回车。如果始终未选平台，工具只准备公共 Flutter SDK 并保存必要的工程环境记录，跳过 `pub get`、平台工具链和原生依赖。只选 HarmonyOS 时直接准备独立适配版 SDK。

**启动后仍可增减尚未开始的平台。** 等待回车、准备公共 SDK、暂停或配置其他平台时都可以调整选择。每个平台进入自己的配置阶段时才会锁定，此后不能取消勾选。比如，配置 iOS 时可以追加 Android。Android 会排到队尾，在它开始前仍能取消勾选。

点击右上角的圆形按钮开始配置。运行时，按钮中央显示整轮配置的总耗时。点击数字暂停，再点继续图标恢复。等待输入或手动暂停时停止计时。

只有圆形按钮省略多余的前导零。未满一分钟只显示秒数，如 `0`、`9`。满一分钟显示分和秒，如 `1:05`、`30:29`。满一小时显示时、分、秒，如 `1:02:03`。平台和阶段的用时格式保持不变。

任务结束后，圆形按钮保留最终总耗时，时间下方显示本轮结果。所选平台全部成功、部分成功或均未成功，分别对应「全部完成」「部分完成」或「未完成」。取消任务时显示「已取消」。只有未勾选平台时，才按公共 SDK 的配置结果判断是否完成。

调整平台选择时，圆键的位置和大小保持不变。任务运行时，一颗带拖尾的蓝色彗星沿按钮外缘顺时针旋转，等待终端输入时也会继续。启动前、手动暂停、任务结束或系统启用「减少动态效果」时不旋转。

主题可选跟随系统、白天、黑夜或液态玻璃。首次沿用管理面板的主题，此后单独保存本窗口所选主题。液态玻璃跟随系统明暗，MacOS 26 及以上优先使用原生玻璃，旧系统使用毛玻璃。开启减少透明度后显示实色背景。终端保持与当前明暗外观匹配的高对比底色。语言沿用同产品偏好，可跟随系统或切换十种语言。繁体中文选项显示为「🇨🇳 繁體中文」。切换主题时，语言框的尺寸和位置保持不变。

**每个已选平台各占一行。** 每行的首个节点靠近平台名，其余节点按执行顺序向右排列。同序号的节点上下对齐。进度线只连接本行的阶段，阶段较少的行在最后一个节点处结束。行首的平台名比阶段标题大，整个平台配置成功后变绿。名称下方显示该平台的总耗时，未开始时显示「耗时：—」。计时与左侧列表同步，等待输入和手动暂停的时间不计入，平台配置结束后用时固定。

终端按启动时的选择显示说明。进度区随勾选实时更新，正在执行和已经完成的步骤保留各自的状态、明细与用时。公共 Flutter SDK 只在首个使用它的平台行开头显示一次。不勾选平台直接启动时，公共 Flutter SDK 单独成行。HarmonyOS 使用独立的适配版 SDK。

| 单选平台 | 从左到右的配置阶段 |
| --- | --- |
| iOS | Flutter SDK → Xcode · iOS SDK → Flutter Pub → CocoaPods（仅当 `ios/Podfile` 存在时）→ [**Swift Package Manager**](https://www.swift.org/package-manager/) |
| MacOS | Flutter SDK → Xcode · macOS SDK → Flutter Pub → CocoaPods（仅当 `macos/Podfile` 存在时）→ Swift Package Manager |
| Android | Flutter SDK → Java SDK → Android SDK → Gradle 分发 → 依赖与插件 |
| Web | Flutter SDK → Web SDK → Web · Pub / JS |
| HarmonyOS | HarmonyOS SDK → DevEco / CLT → OHPM / Hvigor |

例如，配置 iOS 时追加 Android，iOS 行保留原有进度和用时。下方新增的 Android 行依次显示 Java SDK、Android SDK、Gradle 分发和依赖与插件。Android 开始前取消勾选，只移除 Android 行。

**看连线判断下一步是否已开始。** 每一段线都对应右侧节点。即使左侧阶段已经完成，只要右侧阶段还没开始，两点之间仍是虚线。进入右侧阶段后，连线变为实线。左侧阶段成功时，这段实线显示为蓝色。

标题上方不重复显示运行摘要，关键提示和失败信息在底栏显示。阶段标题未开始时为灰色，运行时变绿，完成后变蓝。失败和待处理保留各自的提示色。未开始的阶段只显示标题和进度节点，进度线下不显示「○ 等待」。

正常运行时和完成后，进度线下第一行只显示用时，如「耗时：00:04」。等待输入、手动暂停、失败和待处理时，底栏显示相应提示。阶段耗时和子步骤各占一行，每行文字连同图标在对应节点正下方居中。子步骤有版本时显示 `名称@版本`，例如 `Java SDK@21.0.13.1`。Dart 和 Flutter 的工具项显示为 `Dart/Flutter SDK`。

平台较多时，可在进度区上下滚动查看其他平台。

进度线下的各列可分别上下滚动。将指针移到要查看的列，滚动时只有该列的耗时与子步骤一起移动。阶段标题、进度线、相邻列和下方终端保持原位。

运行中的节点显示波纹，子步骤的省略号按 0～5 个点循环变化。系统启用减少动态效果时保持静止。等待用户选择或输入时，底栏显示「等待中」，平台与阶段计时同步暂停。恢复运行后继续计时，数字位置固定。点击阶段或子步骤「待处理」左侧的红底白色问号，弹窗指向图标，显示原因、下一步和日志入口。

鸿蒙 SDK 与工程约束不兼容时，Dart 和 Flutter 各用一行列出 SDK 版本及工程范围，× 标出不符项。工程范围来自根目录 `pubspec.yaml` 的 `environment.flutter` 与 `environment.sdk`。终端以红字提示缺少 HAP 构建能力，以绿字提示按回车查询。用 fzf 选定正式适配版。安装优先使用 FVM，必要时回退到当前用户的全局鸿蒙 SDK。配置工具重新检查实际 Flutter、Dart 与 HAP 构建能力，通过后继续准备本平台。若查完整个正式版目录仍无匹配，终端并列显示工程要求与最新正式版的 Flutter、Dart 版本，首项推荐独立安装最高鸿蒙正式版，也可重新查询。回车后核对提交、实际 Dart 与 HAP 能力。若工程版本要求仍未满足，面板显示「鸿蒙 SDK 已就绪 · 工程待适配，已跳过鸿蒙构建」，保留原约束和主线绑定，跳过鸿蒙构建并继续其余平台。

**终端默认显示。** 点击底栏「打开日志」左边的「隐藏终端」，终端和分隔条完全收起，进度区随之扩大。任务继续执行，终端输出和日志持续记录。点击「显示终端」可查看收起期间的输出。

终端收起时，若任务正在等待输入，进度区会显示黄色的「等待终端输入」。终端不会自动展开。点击提示即可打开终端，继续输入或操作菜单。

下方的 PTY 终端使用随包 [xterm.js](https://xtermjs.org/) 处理 ANSI、fzf、光标和窗口大小变化。上下拖动分隔条可调整进度区和终端的高度，终端随之同步行列数。终端可独立滚动，底部为最后一行文字和光标留出边距。底栏右侧保留「打开日志」，悬停可查看随包 `SetupVersion.json` 中的版本与构建号。

开始后在终端阅读说明并按回车。fzf 单选菜单首项为返回且有第二项时，光标默认停在第二项。用 `↑` 或 `↓` 移动，按回车才确认。按 `←` 逐层返回，退到最外层后会提示按回车重新进入菜单，已完成的配置不会重跑。按 `Esc` 或 `Ctrl+C` 可取消。

终端聚焦后按 `⌘A` 全选，按 `⌘C` 复制选区，按 `Ctrl+C` 中断当前任务。上方的阶段进度和下方的完整命令输出可同时查看。

Finder 和 Sourcetree 共用这个窗口。下方终端用绿色显示配置说明和成功信息，红色粗体提示回车确认，警告为黄色，错误为红色。Gradle 和 Flutter 版本详情及 `flutter --version --machine` 的版本 JSON 标绿，URL 优先显示为蓝色下划线。原始日志保留工具输出的内容与格式。

任务运行或暂停时关闭窗口，会弹出带图标的确认框。上方蓝底白字的「最小化到任务栏并后台任务」让任务在后台继续，若已手动暂停则先恢复。下方红底白字的「完全关闭界面并结束任务」会结束本次任务并关闭窗口。中断无响应时，仅对本次 PTY 进程组分步发送 `TERM` 和 `KILL`。已完成的安装和配置会保留，返回上一层也不会撤销安装。

选择后台继续、点击左上角的黄色最小化按钮或按 `⌘M` 后，屏幕顶部菜单栏会出现带齿轮的文件夹图标。悬停可看到项目名，**单击图标即可恢复原窗口**。任务在后台结束后，图标仍会保留，方便查看结果或点击「打开日志」。恢复窗口或退出工具后，图标消失。

| 配置内容 | 当前行为与边界 |
| --- | --- |
| Flutter SDK | 主线目标的 fzf 首项为 FVM 项目 SDK，可复用或进入现有安装 / 切换流程；也可选系统 Flutter，从 PATH、指定本机 SDK 或经确认的 Homebrew 安装取得。验证同一套 Flutter / Dart 实际可运行。HarmonyOS 使用独立适配版 SDK。 |
| Java SDK | Android 可选择项目 jEnv 或系统 JDK。验证 `java`、`javac` 与固定 Gradle 的兼容性。HarmonyOS 复检 DevEco 工具链的实际 Java，iOS、macOS 与 Web 跳过 Java 选择。 |
| 平台工具链 | 按所选平台检查工具，缓存对应 Flutter SDK 的平台资源。Apple 目标检查 Xcode 首次配置及工程要求的 Pods／Bundler 或 SPM。许可证在交互终端中确认。 |
| Gradle 分发 | 读取现有 Android Wrapper 的精确正式版本与 `bin/all` 类型，不根据 Java 自动升级 Gradle 或 AGP。可信 SHA-256 校验后预置真实 Wrapper ZIP 缓存，用当前项目 Wrapper `--version` 核验缓存复用，再解析构建插件。 |
| 依赖与插件 | 用所选 Flutter 执行 `pub get`，沿用项目依赖、锁文件和私有仓库认证。按目标解析 Android Maven、Apple Pods 与 Swift 包、OpenHarmony OHPM／Hvigor 或已有的 Web JS 工程依赖。 |

所选平台按顺序配置，每个平台单独记录结果。某个平台失败时会保留原因，继续配置其余平台。手动取消会停止本轮。`--sdk-only` 准备 SDK、Gradle 和 Pub 后执行 `flutter doctor -v`，缺项时返回 `3`。该模式跳过目标平台依赖解析，不再单独执行 `flutter devices`。

一键配置不读取 VS Code `launch.json` 或 `.run` 中的启动项。Apple 目标仅在支持时调用 `flutter build <平台> --config-only` 生成工程配置，不编译应用。独立的「准备原生库与构建依赖（组合操作）」仍会实际编译，触发依赖具体目标的 FFI、CMake 和插件下载。应用运行、签名和设备安装由单独的运行或打包入口处理。

Android 环节复用随包官方 SDK 内核，优先项目 `sdk.dir`；从工程及所选 Flutter 的真实默认配置解析 `compileSdk`、build-tools、NDK / CMake，无法静态判定时才 fzf 选择。只补缺少的健康组件，SDK Manager 若要求更高的工具 JDK 可临时准备，项目 Gradle 仍使用原先选定的兼容 JDK。许可证保留真实终端供本人阅读确认，`local.properties` 写前留快照并复检并发变化，不把安装 SDK 误当成已验证业务运行。 支持模拟器时，按 Flutter 的 SDK 搜索规则定位 `avdmanager`，复检 Pixel 设备定义、Emulator 与镜像载荷。优先复用宿主同架构的 Google Play 整数 API 镜像，缺项才从官方稳定目录安装。组件留在项目使用的本机 Android SDK，可供 VS Code 的 “Create Android emulator” 调用。设备实例在后续创建或运行时选择。

配置 Web 无需安装浏览器。额外 Web JS 工程按 Node 版本文件、`engines.node` 与 `packageManager` 检查运行时及包管理器，健康版本复用，精确版本可安装到用户缓存并复检；没有 JS 清单时不要求 Node。HarmonyOS 在独立临时工程中解析适配 Flutter，按工程复用已验证的 SDK 与 DevEco／CLT。缺少 `ohos/` 时只向原项目发布该平台目录，已有目录先核对工程声明。随后检查 SDK、OHPM、Hvigor、HDC 和工具链 Java，结果保存在当前用户按工程区分的配置记录中。[工具链模块说明](./Scripts/Tools/【MacOS】工程依赖工具链.zsh/README.md)

主线平台配置保存项目 `.jobs/flutter-environment.json` 中的本机 Flutter / Java 来源和路径，Android 目标还更新 `android/local.properties` 的 `flutter.sdk`；原文件先留快照，写前核对是否被并发修改。系统模式不删除已有 FVM / `.java-version` 声明，不修改全局 PATH、`fvm global`、`jenv global`、Flutter 全局 JDK 配置或系统代理。本流程、后续独立 Pub 拉取及分层依赖入口优先复用本机记录；记录失效明确停止。Gradle 下载优先复用记录的 Java，其余 FVM 专用菜单仍按自身规则运行。设备、签名和业务运行未验证时，不把下载成功或 `Gradle help` 通过当作 App 已可运行。

“📚 下载Gradled分发与构建插件”可独立运行，优先读取上述环境记录，其次项目 `.java-version`，最后当前系统 JDK；失效声明或 Gradle daemon JVM criteria 冲突会停止并说明。这里同时准备 Gradle 分发及配置阶段的 AGP / Kotlin 等构建插件，实际执行 Android 工程 `Gradle help`，会运行该项目构建配置脚本并写正常缓存；不会编译 App，也不承诺所有 App 运行依赖已下载。

Gradle 官方固定 ZIP 默认按出口地区自动选源。仅大陆出口优先腾讯镜像，境外和地区未知时仅在官方地址间重试。连续 20 秒低于 32 KiB/s 时切换备用源，各源分别续传，尝试完一轮再退避重试。自定义 URL 保留项目来源。fzf 也可选仅官方，或明确选择腾讯 Gradle 分发镜像及阿里云 Maven 临时源，退出后即撤回，不写工程或用户全局仓库。连接上限 10 秒，备用源连续 30 秒低于 1 KiB/s 时停止本次传输，单次默认 300 秒。插件解析每次默认 900 秒。可用 `JOBS_GRADLE_DOWNLOAD_TIMEOUT`（10–1800 秒）、`JOBS_GRADLE_TASK_TIMEOUT`（30–7200 秒）设置；Wrapper 版本验证上限 60 秒。摘要优先项目 `distributionSha256Sum`，缺省仅从 Gradle 官方取得，无法取得可信摘要时不执行下载包。分发缓存中的同源片段可续传，已有异常缓存保留并报错。

自动模式在中国大陆优先为 Google Maven、Maven Central 和 Gradle 插件门户的公共工具链依赖添加临时阿里云镜像。境外或地区未知时沿用工程仓库。公共仓库发生临时断连时只重试 `Gradle help`，保留已下载的缓存。允许镜像时与工程原线路交替尝试，默认从 2 秒开始退避，最长间隔 30 秒，可按 `Ctrl+C` 停止。私库、认证、证书和版本错误直接返回。

真实 Wrapper 缓存遵循 `GRADLE_USER_HOME` 与 `distributionBase/distributionPath/zipStoreBase/zipStorePath`，支持标准 `GRADLE_USER_HOME` 和 `PROJECT`（Android 工程）基准及安全相对目录。Java FileLock 与 Wrapper 共用同一个 `.lck`，并发构建、在途 `.part`、链接、硬链接或已有摘要不符 ZIP 不覆盖；不伪造 `.ok`。缺少 `gradle-wrapper.jar`、特殊路径语法或 JVM 参数另改缓存根时明确停止。缓存路径算法及内容校验分别使用 MD5 base36 与 SHA-256，二者用途不同，详见 [Gradle Wrapper 官方说明](https://docs.gradle.org/current/userguide/gradle_wrapper.html)。

GUI 会话目录为系统临时目录 `JobsFlutterSetup-*`：`terminal.raw.log` 原样保存终端输出（含 ANSI），权限仅当前用户读写；`events.jsonl` 保存状态事件。点击「打开日志」查看，分享前核对其中可能的敏感内容。业务日志、下载片段和配置快照另在终端提示的 `JobsFlutterEnvironment.*` 与用户缓存中；临时目录可能被系统清理，需要长期保留时自行复制。恢复配置前先对照快照与当前文件，确认没有后续编辑，再恢复本次涉及的文件；不整份回滚项目。

源码手动运行仍可用终端模式；`--check` 不安装、不联网或写配置，下载入口会检查本机 JDK，配置入口只盘点项目与 Wrapper，不代表完整环境健康：

```shell
/bin/zsh ./Scripts/Tools/SetupFlutterProject.zsh \
  --project '/Flutter 项目绝对路径' \
  --check

/bin/zsh ./Scripts/Tools/DownloadProjectGradle.zsh \
  --project '/Flutter 项目绝对路径' \
  --check
```

下载入口另有 `--java-home <JDK>` 显式指定本次 JDK；`--distribution-only` 只准备并校验分发与 Wrapper，跳过构建插件解析。完整窗口资源、事件协议和本机验证入口见 [Scripts 说明](./Scripts/README.md)；Windows 功能与原生验收边界见[平行包](../../WindowsOS@Extension/【WindowsOS】Flutter开发相关辅助工具/README.md)。

## 八、<span id="sdk-version-management">项目 SDK 与 Java 版本管理</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

工程指定的正式 SDK 缺失时，默认 FVM 源不可达可从清华 Git 镜像获取同一发布提交。终端运行期间遇到公共 CocoaPods CDN 传输错误时，按错误中列出的索引或 podspec 尝试备用来源，已锁定的 podspec 校验摘要后复用。

已打开的终端使用启动时的脚本快照，源码改动不替换当前下载进程；安装 / 更新菜单后重新发起才加载新的上下文展示。版本上下文与重试提示进入本次操作日志，原生机器输出文件及退出码保持原路径。

**SDK 获取策略：** 必需 SDK 的下载、安装中的网络获取及 Flutter 首次启动补齐 Dart / 引擎组件，默认失败自动持续重试，直到成功或用户按 Ctrl+C / 结束进程；不再询问是否重试，也不设次数或总时长上限。退避默认为 2、4、8、16、30 秒；`JOBS_SDK_RETRY_DELAY` / `JOBS_SDK_RETRY_MAX_DELAY` 可配置。保留工具原生进度与已有缓存，每次获取输出追加保存到原日志旁的 `.attempts.log`；版本选择、真正的许可证 / 权限操作及原始入口确认保留。确定的权限、磁盘、架构、参数或不存在版本错误直接说明原因并停止；项目构建与代码生成失败不整体重放。`--check` / `--help` 继续只读。

“安装/切换Flutter@OpenHarmony SDK”使用 [CPF-Flutter 适配仓库](https://gitcode.com/CPF-Flutter/flutter_flutter) 的实际发布标签，先选择版本，再确认下载及项目绑定；不使用原生 Flutter 发布清单。SDK 按远端标签对应的 commit 放入独立 FVM 缓存，并通过当前项目 `.fvmrc` / `.fvm/flutter_sdk` 使用。切换失败恢复原项目绑定，不执行 `pub get`、不设置 `fvm global`。同名入口同时提供在 [Windows 包](../../WindowsOS@Extension/【WindowsOS】Flutter开发相关辅助工具/README.md) 中。

原生 SDK 和 OpenHarmony SDK 是两个明确的选择入口；一个项目同一时刻使用一套 FVM 绑定。切换入口会更改当前项目所选 SDK，不能把两个入口理解为同时绑定两套。需要并行开发时可使用不同工作目录。OpenHarmony 原生构建还需要配套 DevEco / OHOS SDK 和插件适配；此入口只安装及切换 Flutter SDK。iOS / Android 建议使用上游 Flutter，鸿蒙使用对应适配版本，见[适配方升级说明](<https://gitcode.com/CPF-Flutter/flutter_samples/blob/master/ohos/docs/10_appendix/Flutter-OH版本升级指导.md>)。

“安装/切换Java SDK”通过 [jEnv](https://github.com/jenv/jenv) 管理当前项目 `.java-version`，支持复用已安装 JDK，或安装指定主版本后绑定。jEnv 负责版本切换；缺失 JDK 使用现有 Homebrew 安装，不主动升级健康组件。首次确认前说明来源与影响，切换前备份原声明，失败保留或恢复原状态；不会修改 `jenv global`、Shell 启动文件或全局 Flutter JDK 配置。原有 `17` 声明可直接识别。

带 `.java-version` 的右键运行、Android / OpenHarmony打包、体检和 Android SDK 修复会为本次进程解析 Java，设置 `JAVA_HOME` / `PATH`，并用 `GRADLE_OPTS` 固定 Gradle daemon 的 JDK；后台运行会保留这些变量。Flutter 自身仍可能优先采用 Android Studio JDK，`flutter doctor` 显示的 Java 不等于实际 Gradle daemon 的 Java。项目存在 `android/gradle/gradle-daemon-jvm.properties` 时，该 Gradle 配置优先，工具会停止并提示先处理冲突，避免静默使用另一套 JDK。IDE 独立启动及普通终端需自行启用 jEnv 或配置项目 Gradle JDK。查询 SDK、依赖解析、iOS 直达打包和静态操作不强制 Java 环境。JDK 的真实安装路径支持空格和中文，但拒绝各代 Gradle wrapper 解释不一致的美元符、反引号、双引号、反斜杠和控制字符；Flutter 项目路径不受此 JDK 路径限制。

两个新安装入口都无需先有 FVM 绑定。在本包目录只读检查（替换项目路径），不联网、不安装、不写日志或项目配置：

```shell
/bin/zsh ./Scripts/Tools/ManageHarmonyFlutterVersion.zsh \
  --project "/绝对路径/Flutter项目" \
  --check

/bin/zsh ./Scripts/Tools/ManageProjectJava.zsh \
  --project "/绝对路径/Flutter项目" \
  --check
```

## 九、<span id="packaging">打包平台与产物</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

从 `Flutter开发相关辅助工具 → Flutter打包 → iOS / Android / 📦 打包鸿蒙（HAP + APP）` 选择平台。文件夹右键和项目内空白处右键的行为一致。平台通过固定动作 `package-ios`、`package-android`、`package-ohos` 传给分发脚本，再转成 `PackageFlutter.zsh --platform ios|android|ohos`，终端不再询问平台。

iOS 直接构建 IPA，无需 fzf；Android 仍用 fzf 选择 APK / AAB / 两者。鸿蒙菜单一次依次执行 `flutter pub get`、`flutter build hap --release` 和 `flutter build app --release`，不再选择包型，固定 release 且忽略终端遗留的 flavor。两次构建均成功、分别发现非空 HAP 与 APP，且最终复核已记录的两类包仍存在非空才报告整体成功；第二次失败时保留已生成的 HAP 并返回失败。直接调用脚本可用 `--target apk|appbundle|all`、`--ohos-target hap|app|all` 预设产物，全部预设时无需 fzf。未指定 `--platform` 的旧 CLI 调用保留平台选择。非法、缺值或重复的平台参数会在构建前拒绝。

合法 Flutter 根目录在启用 `package-ohos` 后始终显示鸿蒙打包入口。点击时检查普通 `lib/`、`ohos/` 目录及 `ohos/build-profile.json5`、`ohos/oh-package.json5` 两份普通非链接文件；缺少时明确提示先完成鸿蒙适配，不启动构建。宿主与分发器执行前再次核对，纯 ArkTS 项目不进入 Flutter 菜单。沿用 `package-ohos` 及总面板 `flutter-package-ohos` 标识，不产生重复功能或改动其它安装选择。使用项目 `.fvm/flutter_sdk` 的鸿蒙适配 SDK，在依赖解析前同时验证 `build hap --help` 与 `build app --help`；普通官方 SDK、缺失 DevEco / HarmonyOS SDK、Node / npm / OHPM / Hvigor / Java 均明确停止。构建使用工程已有签名和默认 product / target，不修改签名；`-unsigned` 包会警告，产物不代表真机安装或上架验收。

终端保留用途说明、回车确认和日志；构建使用项目 FVM SDK，鸿蒙要求该 SDK 已支持对应构建命令，以及已有 `ohos/` 工程和 DevEco 工具链。菜单选择本身不安装 SDK，不改签名。`fzf` 仍仅用于尚未指定的选择；不自动安装。

## 十、<span id="project-doctor">FVM 与体检</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**体检与维护**　终端先用绿色列出本次操作和影响，空回车继续，非空输入重等，输入结束或中断时停止。缺少 Dart 时先说明要准备的运行环境，转入体检后不重复等待。只读预览保留原调用方式。升级、修复和删除继续使用各自的确认步骤。

在[拉取 Flutter Pub 依赖的终端](./Scripts/Tools/【MacOS】InspectFlutterProject.zsh/README.md)中，蓝色标出当前工程路径和实际使用的 Flutter 命令路径。Flutter 版本 JSON、Dart SDK 版本行和成功步骤显示为绿色。执行中的步骤和当前处理的目录显示为黄色。失败的步骤、对应目录和包含失败项的汇总显示为红色。日志不含颜色控制码。

选择“📥 拉取 Flutter Pub 依赖”并确认自述后，终端用蓝色下划线显示工程根目录的 `pubspec.lock` 路径。**直接回车保留，输入任意字符（含空格）再回车直接删除。** 文件不存在时也会询问，随后提示无需删除。只处理根锁，子包和示例的锁文件交给 Pub 解析。遇到链接、确认期间文件状态变化、删除失败、输入结束或 `Ctrl+C` 就停止。后续 Pub 解析仍可能更新或重新生成锁文件。处理根锁后才检查 SDK，优先读取当前项目 `.jobs/flutter-environment.json` 中明确选择的本机 SDK，并检查同套 Flutter / Dart。记录失效、损坏、来自其它系统或存在异常链接时停止并要求重新配置，不静默切换 SDK。没有记录时才检查项目 `.fvmrc`（或旧 `.fvm/fvm_config.json`）与 `.fvm/flutter_sdk`。未绑定或损坏时，在同一终端进入既有安装 / 切换流程，复检通过后继续。

选中工程内的主包、独立子包及示例各执行一次 `flutter pub upgrade --no-example` 和 `flutter pub get --no-example`。示例单独排队，Pub 工作区由其根统一解析。跳过隐藏目录、链接、嵌套仓库、第三方目录、SDK、构建产物和鸿蒙兼容模板。保留 `pubspec.yaml` 约束、路径依赖和覆盖设置，各包按自己的约束取最新兼容版本。Flutter 可能自动迁移分析配置。单包出错后继续处理其它独立包，最后列出失败目录并返回非零。按 Ctrl+C 停止后续操作，保留已完成的结果。

SDK 选择取消、准备失败或准备后复检失败都会停止本次依赖拉取；不会回退全局 Flutter。SDK 准备沿用版本管理器的配置快照、依赖安装确认和项目级修改范围，独立的“安装/切换Flutter SDK”入口仍只准备 SDK。这里检查的是依赖解析所需的 SDK 运行条件，不要求先具备所有平台的打包环境。

依赖拉取日志为系统临时目录中的 `InspectFlutterProject.log`；按需进入的 SDK 管理流程另保留 `JobsFlutterVersionMgr.*/ManageFlutterVersion.log` 与原配置快照，实际位置均在终端显示。`InspectFlutterProject.zsh --check <项目> pub-get` 只检查文件并显示计划，不调用 SDK、不写日志，也不启动安装 / 切换；SDK 尚未就绪时返回失败并说明实际运行时的准备流程。

兼容动作 `clean-build-artifacts` 和“修复 Dart 相对 import 为 package 引用”是无需 SDK 的静态操作；原生 / OpenHarmony SDK 安装切换与 Java 管理使用各自引导流程。Pub 拉取及各类[分层依赖入口](#dependency-layers)按需准备其前置条件；新单项入口可复用一键配置已保存且仍健康的本机 SDK。其余 SDK 执行入口仍要求项目 `.fvmrc`（或旧 `.fvm/fvm_config.json`）及 `.fvm/flutter_sdk`，缺失时提示先安装/切换项目版本。普通入口不执行 `fvm global`、不把 Flutter 写入全局 PATH 或 Shell 配置；一键配置可显式选择本次使用系统 Flutter，详见[配置说明](#project-setup)。其余体检、修复及依赖缓存维护引擎使用项目 SDK 内的 Dart 3+，无需额外安装 Dart 包。

原生体检检查 FVM、Flutter 版本声明与实际版本、同源 Dart 及 `flutter doctor -v`。基础 doctor 的警告、错误或无法判定的输出都不能算健康。

Harmony 体检先检查同一套 **FVM 管理的 Harmony Flutter SDK 的基础环境**，再检查 `hap` 构建能力、DevEco/CLT、Node、OHPM、Hvigor、HDC、Java、SDK 编译组件、项目 `ohos/` 结构及已解析原生插件的 `ohos` 声明。只有全部通过才报告健康；不会仅凭模拟器已启动就报告项目可运行。静态插件声明检查不能代替实际构建，联邦插件的替代实现需按失败列表核对。

Harmony Flutter 是适配分支，普通 Flutter 安装并不会自动带来 Harmony 构建能力。可按 [FVM 官方自定义 fork 用法](https://github.com/leoafarias/fvm/blob/main/docs/pages/documentation/guides/quick-reference.md) 先注册所需的适配仓库，再在项目中执行 `fvm use <fork>/<版本或分支> --skip-pub-get`；菜单始终读取该项目绑定。版本选择器的官方发布清单用于原生 Flutter，不把原生版本冒充 Harmony 适配版。多套 DevEco/CLT 并存时，补齐流程可选择本次使用的工具，也可提前用 `TOOL_HOME` 或 `DEVECO_STUDIO_HOME` 指定，体检不改全局环境。

### 10.1、<span id="环境检查与组件下载">环境检查与组件下载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**运行前环境体检：** 项目 SDK 与公共缓存准备完成后，先展示 iOS、Android、OpenHarmony 三端状态，再选择设备；仅本次运行平台必须全部通过，其它平台缺项不阻断。检查 SDK 构建能力、当前依赖索引和平台工具链；鸿蒙额外检查 DevEco／HDC／OHPM／Hvigor／Java、`ohos/` 工程结构及原生插件声明。可自动补齐的目标缺项在当前流程准备并复检；检查超时、结果无法解析、体检资源缺失或准备后仍未通过时停止，不进入目标预缓存或后台运行。体检本身不安装工具、不切换 SDK、不生成平台源码；选中鸿蒙连接项或环境未就绪的真实鸿蒙设备后，当前流程会备份配置并直接承接准备，不要求另找入口。准备只执行一次，之后有界重查原设备，不重复获取 SDK 或构建。原始检查输出保存在操作日志旁的 `.preflight.*` 文件。检查通过仍需以实际构建和设备启动结果验收。

公共依赖索引在首次体检前先与本轮选定 SDK 核对；缺失或指向其它 SDK 时，在当前工程使用同一 Flutter 执行 `pub get` 后复检。公共只读探针超时或因信号退出时直接停止并保留退出码，不再执行 `pub get`。索引仍无效就停止，不进入无关 Android 工具或许可证准备；索引有效后才按仍缺失的目标平台组件继续。Android 许可必须是本轮命令退出成功且末尾明确报告全部接受，兼容成功句末有无句点及终端 CR／ANSI 差异，不自动代为接受许可。

**侧边栏：** 收藏的真实本地 Flutter 根文件夹支持同一工具组，沿用 Flutter 清单、平台与功能开关过滤。生成菜单和点击动作都以右键点中的侧边栏文件夹为准，不借用主区域选中项；无有效目录时隐藏。

**下载版本与组件：** 运行器在 SDK 安装 / 首次补齐及选定平台预缓存之前，先展示项目声明 Flutter、实际解析的 SDK 根路径、本地 Git 精确 tag / 提交或本地版本记录、下载宿主架构、目标平台和 Engine 提交；不靠执行 Flutter / Dart 探测版本。Git 查询只读、禁止隐式联网且单次最多 5 秒，无法确认就明确未解析。Darwin 下载架构按物理 ARM 能力识别，兼容 Rosetta。Dart 目标版本只采信 SDK 明确声明，或与目标 Engine 一致的版本 JSON / 当前缓存 stamp；`.old` 和不匹配的缓存不当作本次目标。尚无可信记录时显示“版本尚未解析，待目标 SDK 下载完成后确认”，目标版本展示不代表已经安装验收。

**最新正式版与下载源。** 运行器把项目锁定版本和当前 stable 分开显示。官方存储或 Google API 可达时显示官方发布记录；只能读取 CFUG 镜像时显示镜像来源及查询时间。首次补齐 Dart 和引擎组件时，自动模式对同一版本、架构和对象实测官方、CFUG、上海交大三个来源。显式下载源继续按原设置生效。

### 10.2、<span id="设备枚举与运行前检查">设备枚举与运行前检查</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

设备枚举前先检查所选 SDK 的公共缓存；完整本地 stamp、组件目录及工具依赖均就绪时直接复用，不新增联网前提。否则先执行 `flutter precache --universal`，沿用本次网络选路、真实进度和持续重试，单次窗口为 1800 秒，直到就绪或 `Ctrl+C` 结束；这一步不下载所有目标平台。输出保存到 `<操作日志>.discovery-sdk`；每次尝试结束后，将输出和退出码追加到 `<操作日志>.discovery-sdk.attempts.log`，中断时保留当次日志。公共组件完成后才运行短时 `flutter devices --machine`，避免机器模式下的隐式下载被设备查询超时反复中止。

运行和打包在实际 `run` / `build` 前，先为已选设备 / 打包平台执行对应 `flutter precache --ios|--android|--web|--macos|--ohos`，平台资源获取失败持续重试；不会因此反复构建 App。鸿蒙先检查适配 SDK 是否支持 `--ohos`，不支持时在构建前明确说明。

只有同层 `pubspec.yaml` 声明 Flutter SDK 的工程文件夹才展示菜单；支持选中文件夹或工程内空白处。菜单由单个扩展创建，子菜单顺序固定，不再由多个独立扩展竞争排列。其他软件提供的菜单相对于本组的位置由操作系统决定。

### 10.3、<span id="终端输出与日志">终端输出与日志</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

终端自述开头醒目显示实际项目目录名。独立 Dart Demo 同时显示入口文件名，操作日志与新建后台会话日志以项目名称开头。从 Finder 运行项目时，标题和项目名用绿色粗体，说明用绿色，确认提示用红色粗体。手工指定禁色、使用纯文本模式或重定向时保留原文。

**体检、准备与日志：** 每个平台的缺项逐行显示，合格为绿色勾、失败为红色叉。所选 iOS / Android 环境缺失时直接补齐并复检；所选 Harmony 沿原设备身份准备 SDK、工具、平台和依赖。选用已有目标时，可按“回车后台补齐；任意字符加回车不补”选择是否准备其它未就绪平台；新建目标就绪后直接继续原项目运行，运行日志可输入 `e` 停止经身份复核的本工程后台任务；后台只写隔离缓存和工程草稿，不修改当前运行工程、FVM 或依赖索引；实际选用时再应用项目集成并复检，插件适配、许可和授权不冒充自动完成。SDK 下载上下文对照官网当前最新稳定 SDK、本机环境和工程 FVM 声明／解析结果，官网查询失败明确未知，不自动升级工程绑定。其余 URL 用绿色下划线，错误正文红色，结构日志保留原标签并加 emoji；纯文本及原始日志不含 ANSI。iOS Pod 下载遇到明确网络断流会保留锁及原设备，在本任务内切换 Git HTTP/1.1 并持续重试依赖获取，成功后继续原设备；认证、校验、版本冲突与编译错误不误重试。

## 十一、<span id="repair-and-backup">修复范围与备份</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- **相对 import 转 package**：从“Flutter项目修复 → 修复 Dart 相对 import 为 package 引用”进入。按当前 Dart 文件位置解析相对引用，仅把实际指向本项目 `lib/` 内文件的 `import` URI 转成 `package:<pubspec包名>/...`，例如 `lib/pages/detail.dart` 中的 `../models/user.dart` 转成 `package:demo/models/user.dart`。先预览，再明确确认写入；`package:`、`dart:`、注释、普通字符串、`export` / `part`、生成文件及第三方目录保持原样。此操作不要求 Flutter / FVM，不联网、不修改依赖或 SDK。完整用法见[原脚本说明](<../../../JobsCommand@Flutter/Flutter@MacOS/【MacOS】小工具/【MacOS】⚙️import =＞package💣.command/README.md>)。
- **Android SDK / platforms**：优先使用项目已有 `sdk.dir`，再参考本机 SDK 环境。按工程 `compileSdk`（或 FVM SDK 的默认值）补齐 platform；优先遵循显式 `buildToolsVersion`，否则选稳定 build-tools。补齐所需 Java/官方命令行工具，校验组件，再备份并更新当前项目 `android/local.properties`。不会安装模拟器镜像，不写 `flutter config`，SDK 许可证仍由本人阅读接受。
- **中文路径**：修复 Dart `import` / `export` / `part` URI 中合法的中文 UTF-8 百分号编码。保留 URI 分隔符、注释和普通字符串；跳过构建及缓存目录。此功能不重命名项目文件夹、不升级依赖。
- **namespace**：从当前项目 `.dart_tool/package_config.json` 定位已解析 Flutter 插件，仅在其 Android Gradle 文件缺少 namespace、且 manifest 有明确 package 时修复。支持 Groovy/Kotlin，已有 namespace 不改，无法判断的插件跳过。不会遍历整个 Pub 缓存。插件可能被多个项目共用，确认前会列出具体文件。

相对 import 修复先回车查看计划，再精确输入 `YES` 写入；正常模式必须在可交互终端执行。日志与原始备份位于终端打印的系统临时目录 `jobs-flutter-imports.XXXXXX/`，分别为 `imports.log` 和 `backup/项目内相对路径`。`RepairPackageImports.zsh --project <项目> --check`（或 `--dry-run`）只读，不创建日志、备份或改写项目；转义、插值、百分号编码等无法安全解释的 URI 保留原样。临时目录可能被系统清理，需要长期保留时复制备份。

中文路径与 namespace 两项先预览，输入 `REPAIR` 才写入；备份在项目 `.jobs_flutter_backups/<时间>/`，`manifest.json` 保存每个原路径与唯一备份文件的映射，同名 Gradle/Dart 文件不会相互覆盖。Android 配置备份在 `android/.jobs-sdk-backup*`。取消或预览不改文件。恢复时应先核对目标文件此后是否有其他修改，再从映射取回原文件。

这些能力基于用户指定的 `JobsCommand@Flutter/小工具/` 中 Android SDK 修复、中文路径修复、namespace 修复和清理维护工具的用途接入；重用了本仓库的 SDK 引导，并收紧了全局安装、缓存扫描及备份范围。源工具是 `.command` 目录，namespace 工具目录名还包含一个字面双引号；安装后不依赖这些外部绝对路径。

## 十二、<span id="maintenance">清理维护</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在 Flutter 项目根目录展开「Flutter开发相关辅助工具 → Flutter清理维护」。全部启用时可直接选择 16 项操作。终端以蓝色下划线显示项目和 FVM SDK 路径，禁色时改用纯文本。先按回车查看本次范围，再在 fzf 中按空格执行，回车或 Esc 取消。

| 操作 | 范围与注意事项 |
| --- | --- |
| 清空全局缓存 | 执行 `flutter pub cache clean`，清空当前 Pub 缓存，包括全局激活的工具。核对并确认后才传入 `--force`。多个项目可能需要重新下载依赖。 |
| 清理构建产物 | 只执行项目 SDK 的 `flutter clean`。要继续拉取，选择「清理构建产物后拉取依赖」，仅在清理成功后执行 `flutter pub get`，不主动删除锁文件。 |
| 按平台清理 | iOS、Android、鸿蒙、Web、macOS、Windows、Linux 各有独立入口。只删除列出的当前平台生成目录，保留其他平台产物、根 `.dart_tool`、源码、签名、锁文件和 `oh_modules`。 |
| 刷新或升级依赖 | 刷新执行 `flutter pub get`。升级执行 `flutter pub upgrade --major-versions`，可能改写约束。 |
| 修复全局缓存 | `flutter pub cache repair` 按项目 SDK 的默认范围重新安装缓存包，可能覆盖手工修改。本机 SDK 的 `--help` 显示默认按当前 `pubspec.lock` 修复，菜单不追加 `--all`。 |
| 共享缓存（多个项目共用的下载包或工具文件） | 定向清理 Pub 只删除 `hosted`、`hosted-hashes`、`git`，保留 `bin`。Gradle 只清 `caches`，保留配置与凭据。FVM SDK 清理当前版本的 `bin/cache`，包含 Dart SDK，之后需通过 FVM 恢复。 |

**锁文件**　清空全局缓存、刷新依赖，以及「拉取Flutter项目工程相关依赖 → 拉取 Flutter Pub 依赖」均单独询问项目根部的 `pubspec.lock`。直接回车保留，输入任意字符（含空格）后回车删除。先处理锁文件，再执行对应命令。没有锁文件时继续，遇到链接或文件变化就停止。保留表示不主动删除，后续依赖解析仍可能更新它。

**平台范围**　iOS 清理 `build/ios`、`ios/build`、`ios/Pods`、`ios/.symlinks` 和 `ios/Flutter/ephemeral`。Android 清理 `build/app`、`build/android` 和 `android` 下指定的构建、Gradle、Kotlin 与原生中间目录。鸿蒙清理 `build/ohos` 和 `ohos`、`ohos/entry` 下的 `build`、`.hvigor`、`.cxx`。Web 仅清 `build/web`。桌面端清理各自的 `build/<平台>` 和 Flutter 临时目录，macOS 还清理 `macos/build` 和 `macos/Pods`。请先关闭构建进程。目录直接删除，遇到路径链接或非目录停止。

**终端选择**　旧 `maintenance` 调用使用 fzf 搜索，↑↓ 选择，回车查看，← 返回。新菜单直接进入所选操作的复核。启动前检查终端、fzf 实际路径、版本、菜单参数和管道输入输出。检查失败会停止并提示修复。不会回退到手输编号。

管理器的 `flutter-clean-build-artifacts` 控制单独执行 `flutter clean` 的入口，`flutter-maintenance` 控制其余 15 项。旧 `clean-build-artifacts` URL 仍可调用[静态清理脚本](./Scripts/README.md)，无需 SDK，预览后输入 `CLEAN` 确认。它不占用新的右键菜单位置。

## 十三、<span id="menu-migration">迁移</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

安装本包后停用旧 Flutter 独立菜单，包括 Terminal 的旧 pub-get 项。本包的“清理构建产物（flutter clean）”负责 Flutter 全平台产物；Terminal 的“清理 Android / OpenHarmony 构建产物”同时适用于 Flutter 根目录和两类原生工程，只清对应平台产物。iOS/Xcode 清理位于 iOS 辅助菜单。各 Flutter 单功能管理入口转到本包，只增减对应动作；旧源代码和运行数据保留供实现参考和排查。卸载统一组不会重新启用已停用的旧菜单。

现有运行、依赖提取、SDK 查询/管理、打包和代码生成流程复用本仓库对应工具；这些入口及附带 worker 都约束到项目 FVM。静态产物清理在 FVM 检查前分发，包内 `Tools/CleanBuildArtifacts.zsh` 与 `【MacOS】用终端打开/Scripts/【MacOS】CleanBuildArtifacts.zsh/【MacOS】CleanBuildArtifacts.zsh` 保持逐字节一致，安装后不依赖 Terminal 包或源码仓库。更新这些工具时应同步本包资源并运行回归测试。Mac / Windows 共用的 `FlutterProjectTools.dart` 必须保持逐字节一致。

相对 import 修复由包内 `Tools/RepairPackageImports.zsh` 独立承接，与 `JobsCommand@Flutter/Flutter@MacOS/【MacOS】小工具/【MacOS】⚙️import =＞package💣.command/` 中主脚本保持逐字节一致，随 `Tools` 资源文件夹打包；安装后的菜单不读取外部脚本仓库。动作 `repair-package-imports` 在 FVM 门禁前分发，旧 `repair-imports` 继续只处理中文路径编码。

## 十四、<span id="installation-validation">macOS 安装与验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

菜单安装与卸载统一使用 [图形管理入口](./【MacOS】管理Flutter开发辅助工具Finder扩展.app)。直接打开面板，选择“安装 / 更新”或“卸载”并勾选当前范围内的功能；默认空选，点击操作按钮即确认。功能整行可切换勾选，失败日志入口保留独立动作，拖动、滚动和执行中不误选。每项显示等待、正在安装 / 卸载、成功或失败；底部日志实时滚动，可选择复制或复制全部。运行中锁定选择，关闭直接退到 Dock（程序坞）及系统状态栏，不询问、不打断任务；空闲关闭时选择后台或完全退出，默认后台。状态项可恢复原面板，完成后继续驻留供查看结果与日志。首次打开或面板源码更新后会在后台编译，失败以桌面提示和启动日志说明。

原同名 `.command` 入口保留，终端只负责唤起独立 GUI，随后结束启动脚本；本次启动任务结束后自动关闭对应终端页，安装 / 卸载、进度与实时日志均由 GUI 后台处理。已有交互 Shell 中手工调用时保留原工作会话。内部实现为 `Scripts/【MacOS】ManageExtension.zsh/【MacOS】ManageExtension.zsh`；完整仓内单功能入口使用总面板的受限范围。可独立复制的包须整体保留 `.command`、`.app`、Scripts、工程源码和资源。

启动器按自身位置定位配套文件，不依赖本机固定目录或启动时的工作目录。`.command` 会把当前包目录传给同名 App；直接打开 App 无法定位 `Scripts` 时，按提示选择同时包含同名 App 与 `Scripts/` 的原始目录，取消选择不会执行安装或卸载。

每项失败后，点击红色带下划线的“失败，见日志”，会新建 Terminal 会话并用 `cat` 显示本次完整会话日志；现有任务继续，已有终端保留。“日志文件”按钮仍用于在 Finder 中定位原始日志。

运行本目录管理入口，或在 [总管理面板](../【MacOS】🧩管理Finder扩展.command) 勾选需要的一个或多个 Flutter 叶功能。需要完整 Xcode。扩展已启用后才迁移旧菜单；配置备份保留在当前用户应用支持目录 `JobsTerminalOpener/FlutterMenuMigration.*`。

本包 `--features` 使用动作名，和总面板的 `flutter-` 前缀叶 ID 区分。例如只管理运行和 Android 打包：

```shell
/bin/zsh ./【MacOS】管理Flutter开发辅助工具Finder扩展.command \
  --action install \
  --features run,package-android

/bin/zsh ./【MacOS】管理Flutter开发辅助工具Finder扩展.command \
  --action uninstall \
  --features run,package-android
```

固定动作是 `project-setup`、`run`、`pub-get`、`android-dependencies`、`pods-dependencies`、`spm-dependencies`、`ohos-dependencies`、`native-dependencies`、`flutter-precache`、`web-dependencies`、`extract`、`import-dependencies`、`export-gradle-dependencies`、`import-gradle-dependencies`、`export-pods-dependencies`、`import-pods-dependencies`、`export-spm-dependencies`、`import-spm-dependencies`、`export-ohos-dependencies`、`import-ohos-dependencies`、`export-native-dependencies`、`import-native-dependencies`、`export-precache-dependencies`、`import-precache-dependencies`、`export-web-dependencies`、`import-web-dependencies`、`sdk-version`、`sdk-manage`、`ohos-sdk-manage`、`java-manage`、`gradle-download`、`package-ios`、`package-android`、`package-ohos`、`codegen`、`native-doctor`、`harmony-doctor`、`repair-android`、`repair-imports`、`repair-namespace`、`repair-package-imports`、`clean-build-artifacts`、`maintenance`。省略范围即全部动作，未知值停止。内部 `Scripts/【MacOS】ManageExtension.zsh/【MacOS】ManageExtension.zsh` 的 `--skip-finder-restart` 只把刷新交给外层；`--non-interactive` 仅供面板提交已确认计划并要求明确 `--action`，会实际安装或卸载，公开启动器不接受该开关。

安装日志是系统临时目录的 `JobsFlutterToolsInstall.log`，卸载为管理入口同名 `.log`，具体路径见终端。取消或空选不改变功能配置。

已使用临时项目、假 SDK 和伪终端检查依赖拉取、修复失效绑定、取消与失败传播，未安装真实 SDK 或改动用户工程。

仓库中的 `Tests/FlutterInstallerIntegrationTests.rb` 覆盖安装选择、共享包映射与禁用拦截。真实包源、私库认证、原生构建和设备运行仍须另验。

完整发布时还应核对 Xcode 构建及签名结果。

配置窗口源码、构建入口与成品对应为 `Scripts/Tools/SetupProjectWindow.swift` → [BuildSetupWindow.zsh](./Scripts/【MacOS】BuildSetupWindow.zsh/README.md) → App 内 `Contents/Resources/Tools/JobsFlutterSetup`。工程的构建阶段命令及输入清单共同使用脚本同名包装路径；源码整理后也须保持这三者一致。

Flutter 和 RN 使用同一份窗口源码，各自打包。修改共享文件后，按 [RN 独立包说明](../【MacOS】前端开发相关辅助工具/Scripts/【MacOS】BuildRNSetupWindow.zsh/README.md#sync)同步并校验镜像。

### 14.1、<span id="面板、安装位置与清理">面板、安装位置与清理</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**主题与语言：** 面板右上角可选择“跟随系统 / 黑夜 / 白天 / 液态玻璃”和“简体中文 / 繁体中文 / 英文 / 跟随系统”，默认均为“跟随系统”。主题和语言下拉入口紧凑显示，当前文字居中；窄窗无法与标题同排时，工具组移至标题下一行并保持右对齐。选择后即时更新并保存，下次打开自动恢复；总面板、随包面板及联合 App 内置面板共用当前用户设置。切换保留勾选、安装 / 卸载任务、进度与日志；界面功能名称、状态和对话框按所选语言显示，后台工具原始日志保留原文。系统主题变化随原生外观更新，跟随系统语言在系统区域通知或窗口重新激活时重新读取。

**安装 / 卸载位置：** 面板提供“使用「应用程序」中的联合 App 安装 / 卸载”复选框，首次打开默认勾选，可手动取消。不勾选时沿用本地 `work` 内的构建产物；勾选时将所选功能统一安装到 `/Applications/Jobs自定义右键菜单.app`，面板同时显示这个联合 App 的名字。完整宿主及其扩展收在联合 App 内，不再为本轮所选功能生成其它顶层 App。安装到应用程序后，清理仓库构建输出或移走源码不影响已安装功能；构建目录模式仍须保留正在使用的 App。两种方式都保留各功能自身的工具链依赖。

**安装后清理：** 仅在“安装 / 更新”且勾选应用程序路线时，显示“安装成功后清除此轮构建产物”；首次打开默认勾选，可手动取消。保持勾选时，只有当前模块部署、登记和提交全部成功才清理本轮对应的 DerivedData；卸载模式隐藏但保留当前选择，返回安装时恢复；构建目录路线隐藏并清空该选项。失败安装保留构建产物，清理失败会提示并保留已安装功能；不会整目录清理所有 `work`、其它模块或源码。

卸载按同一复选框选定的位置执行，所选位置没有 App 时保留另一位置及其功能配置；共享宿主仍有未卸载菜单时保留 App，最后一项移除后注销并删除该功能模块；联合 App 的最后一个模块移除后才删除外层 `Jobs自定义右键菜单.app`。切换位置安装会把登记切到新位置，构建目录中的另一份产物保留；所选功能的旧版顶层自有 App 在成功提交后收拢至联合 App，未知 App 不覆盖或删除。完整说明见[App 部署支持库](./Scripts/【MacOS】AppDeployment.zsh/README.md)。


**独立清理与停止：** 安装位置与安装后自动清理两个复选框紧邻排列，窄窗按需换行；红色“🧹 清除构建产物”按钮位于底部主操作按钮右侧，安装 / 更新和卸载两种模式保持一致。应用程序路线显示红底白字的“🧹 清除构建产物”按钮，安装 / 卸载页签均可单独清理当前勾选功能，不要求重新安装；没有勾选或正在执行任务时禁用。“安装成功后清除此轮构建产物”复选框仅在应用程序安装模式出现，首次打开默认勾选，可手动取消。构建目录路线隐藏并清空自动清理复选框，独立清理按钮保持显示但禁用，避免清除正在使用的产物。清理须核验已安装联合 App、精确扩展登记与来源占用，失败保留运行功能，不清理源码或其它模块。

安装中原操作按钮改为“停止安装”。点击只请求完成当前共享 App 安装单元后停止，不终止其编译、签名、登记或回滚；后续单元标记“未执行”，不计失败或已完成百分比。同一共享 App 的叶功能一起提交。清理使用独立计时，不覆盖安装或卸载耗时。

**App 管理授权：** 新版 GUI 从名称固定的 `Jobs右键菜单管理面板.app` 运行。若 macOS 拒绝修改联合 App，面板显示授权入口并停止后续安装；在“系统设置 → 隐私与安全性 → App 管理”中添加 / 启用实际负责的管理面板后重试。此权限用于允许 App 更新或删除其它 App，参见 [Apple 官方说明](https://support.apple.com/en-au/guide/mac-help/mchl211c911f/mac)。普通目录可写不能替代此授权，不使用提权运行整个安装器或修改 TCC 数据库。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>


### <span id="jobs-toc-heading-26" data-jobs-toc="v2">SDK获取前网络检测</span><!-- jobs-toc:heading-end -->

Flutter SDK源码、Dart首次补齐及平台制品获取前，先以目标版本/engine/架构的小Range正文核对来源与现有网络路线；显式源和代理（包含空值）保留。AUTO只在获准的官方/CFUG等价公开对象及当前已配置网络中选择，配置仅传当前SDK子进程，不持久修改Shell、Git或系统代理。健康本地Dart缓存可直接复用；获取失败自动使路线缓存失效并持续退避重测，Ctrl+C结束。构建、运行及项目依赖业务不因SDK网络错误被整段重放。

SDK自举前若精确Dart归档已有写入者，会显示PID与缓存路径并等待其释放；只读句柄不阻塞。Ctrl+C结束当前等待，不杀其它会话、不清理续传缓存。
