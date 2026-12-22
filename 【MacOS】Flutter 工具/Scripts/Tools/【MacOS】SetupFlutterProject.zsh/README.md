# 【MacOS】SetupFlutterProject.zsh

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行与资源](#jobs-toc-heading-2)
  - [1.1、平台选择与工具准备](#%E5%B9%B3%E5%8F%B0%E9%80%89%E6%8B%A9%E4%B8%8E%E5%B7%A5%E5%85%B7%E5%87%86%E5%A4%87)
  - [1.2、参数、授权与下载](#%E5%8F%82%E6%95%B0%E3%80%81%E6%8E%88%E6%9D%83%E4%B8%8E%E4%B8%8B%E8%BD%BD)
- [二、路径、风险和验证](#jobs-toc-heading-5)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：26（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

脚本名称：SetupFlutterProject.zsh。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、运行与资源 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

配置窗口通过 `JOBS_SETUP_TARGETS` 传入初始选择，终端据此显示说明。窗口启用 `JOBS_SETUP_LIVE=1` 后，脚本在回车确认及每轮处理结束时向窗口取得下一项。直接从终端运行时沿用原有选择方式。

实际源码：[./【MacOS】SetupFlutterProject.zsh](./【MacOS】SetupFlutterProject.zsh)。保留完整上级功能包，先阅读上级说明中的模式、参数、依赖及影响范围；本说明不把源码整理等同于已安装或已部署。

解释器为系统 `/bin/zsh`。独立交互入口保留原自述、确认和日志；后台 worker、转发器和 source 库遵守其原调用协议。需要 SDK、Xcode、Dart 或其它工具的能力继续按原入口检查，目录包装不新增 Python / Node / Ruby 业务依赖。

仅检查语法：

```shell
/bin/zsh -n "./【MacOS】SetupFlutterProject.zsh"
```

### 1.1、<span id="平台选择与工具准备">平台选择与工具准备</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

不勾选平台也能启动。若全程空选，只准备公共 Flutter SDK、保存必要的工程环境记录，跳过 `pub get` 和所有平台步骤。只选 HarmonyOS 时使用独立适配版 SDK。等待回车、准备公共 SDK、手动暂停或执行其他平台时，可增减尚未开始的平台。进入专属配置后锁定该平台，后加的平台排队处理。

- iOS 与 MacOS 检查 Xcode 和对应平台的 SDK，解析 Swift 包。目标目录有 `Podfile` 时才处理 CocoaPods。只选 iOS 无需 Java 或 Gradle。
- Android 准备 Java、项目固定版本的 Gradle 和构建插件，解析 Maven 依赖。公共仓库临时断连时仅重试插件解析，保留 Pub 结果。选路规则见[分发与插件下载](<../【MacOS】DownloadProjectGradle.zsh/README.md>)。
- HarmonyOS 核验 DevEco 工具链使用的 Java，同步 OHPM 和 Hvigor。
- Web 按工程锁文件安装 JS 依赖，无需浏览器。
- WindowsOS 会检查 `windows/CMakeLists.txt` 并解析 Pub 依赖。缺少工程或需完成 Visual Studio 和 C++ 工具链配置时，结果显示待处理，请在 Windows 主机继续。

### 1.2、<span id="参数、授权与下载">参数、授权与下载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

命令行参数 `--sdk-only` 另有用途。它准备 SDK、适用的 Gradle 和 Pub，再执行 `flutter doctor -v`，跳过平台依赖解析和 `flutter devices`。诊断缺项时返回 `3`。

确认后可安装缺失的工具，更新工程 `.jobs` 环境记录并写入缓存。从配置窗口启动时，只有 Android 目标会更新 `android/local.properties`。保留全局 SDK 与代理设置。配置过程不探测设备、不选择启动项，也不编译、安装或启动应用。需要构建或运行时，另用原生库组合操作或运行入口。

支持颜色的终端会用绿色显示本轮所选平台及配置说明，红色粗体提示回车确认。重定向或禁色时输出纯文本。回车选择，按 ← 返回，按 Esc 取消。已完成阶段不自动撤销，原配置快照留在临时目录。

配置窗口的 Flutter、Java 和下载线路菜单默认指向「返回上一层」下方的第一个选项，按回车才确认。连续返回到终端时，按回车即可重新打开当前步骤的根菜单。已完成的平台和步骤不会重新执行。

面板右上角按钮负责启动、暂停和继续执行。运行中点击关闭，选择最小化并在后台继续，或关闭界面并结束本次任务。最小化后可单击屏幕顶部菜单栏里的配置图标恢复窗口。选择器、回车提示等待输入期间暂停计时。鸿蒙 SDK 已核验但版本不满足工程时保留原绑定，跳过鸿蒙构建，仅继续其余目标。

自动获取公开 Flutter SDK 时，按当前网络出口选择已验证的路线。只有中国大陆出口优先使用可信大陆镜像。境外和地区未知时只测官方线路，慢速和失败重试也遵守地区限制。显式源、代理及空值保持原样。

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">二、路径、风险和验证 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

源码采用同名目录；Bundle、后台会话和旧状态清单中的原资源名称由发布复制阶段保留。实际自身文件与逻辑资源目录分别解析，支持目录整体搬迁、中文和空格路径及工程外启动目录。

安装、依赖获取、构建、清理、授权或配置写入均沿用原功能的保护与取消边界；不因为测试或路径迁移自动执行。日志保留原脚本或上级面板的位置与纯文本内容，详细模式见源码和上级功能说明。

已核对原解释器语法、源码及旧发布路径的隔离寻址和受影响测试；真实 SDK 获取、应用构建、设备和安装后菜单另验。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
