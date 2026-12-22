# `JobsHiddenFilesToggler / Scripts`

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、编译后启用](#build-helper)
- [二、跳过开关、日志与失败](#skip-and-logs)
- [三、安装与验证入口](#entrypoints)
- [四、安装位置、清理与权限](#%E5%AE%89%E8%A3%85%E4%BD%8D%E7%BD%AE%E3%80%81%E6%B8%85%E7%90%86%E4%B8%8E%E6%9D%83%E9%99%90)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：26（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

> 本目录只承载 [**Xcode**](https://developer.apple.com/xcode) 编译后的扩展启用脚本。实际隐藏文件偏好切换在 [后台宿主源码](../JobsHiddenFilesToggler/) 内实现，不依赖外部业务脚本。

## 一、<span id="build-helper">编译后启用</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[ManageExtension.zsh](./【MacOS】ManageExtension.zsh/【MacOS】ManageExtension.zsh) 是本功能的内部管理器，由上级 `.command` 启动器唤起的独立 App 调用；启动器结束后，安装 / 卸载确认、逐项状态和实时日志都在 GUI 内处理。正常使用从上级管理入口进入，后台非交互参数仅由面板提交已确认的计划。

`./【MacOS@Xcode】EnableFinderExtension.zsh/【MacOS@Xcode】EnableFinderExtension.zsh` 由工程的 `Enable Finder Extension` 编译阶段调用，利用 `TARGET_BUILD_DIR` 与 `WRAPPER_NAME` 定位当前 `JobsHiddenFilesToggler.app` 和其中的 `JobsHiddenFilesFinderSync.appex`。

脚本先输出内置自述，核验构建上下文，再停止当前用户的旧宿主、注册并启用固定 ID `com.jobs.hiddenfilestoggler.findersync`。只有状态查询确认当前产物路径已启用，才刷新当前用户 [**Finder**](https://support.apple.com/guide/mac-help/welcome/mac)。注册、启用或刷新失败时保留待刷新标记并记录诊断，不自动操作隐藏文件偏好。

脚本没有完整构建上下文时拒绝修改扩展，不支持把任意 App 路径作为参数传入。

## 二、<span id="skip-and-logs">跳过开关、日志与失败</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 配置 / 文件 | 行为 |
| --- | --- |
| `JOBS_SKIP_FINDER_EXTENSION_BUILD_PHASE=1` | 跳过编译后注册、启用与 Finder 刷新；独立和总管理器负责后续注册 |
| `JobsHiddenFilesTogglerBuildPhase.log` | 系统临时目录中的构建后启用日志 |
| `JobsHiddenFilesTogglerNeedsFinderRestart` | 系统临时目录中的初始化未完成标记 |

启用失败不阻断源码编译；构建成功与扩展已启用必须分别核对。后台宿主收到 `--initialize-finder-extension` 后只核验并初始化扩展，不切换显示偏好；外层安装器统一负责刷新 Finder。

即使设置跳过开关，Xcode 自身仍可能临时登记构建 App。隔离构建验证应按本次精确产物路径清理临时系统登记，不能据跳过脚本推断系统登记必然没有变化。

## 三、<span id="entrypoints">安装与验证入口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

日常安装与卸载统一使用 [独立管理入口](../【MacOS】管理显示隐藏文件Finder扩展.command)，与功能 [README](../README.md) 平级。终端只唤起 GUI 后结束，在面板选定安装 / 更新或卸载并点击按钮执行，不要求终端二次确认。

在功能根目录运行隔离测试，不会真实注册或刷新：

```shell
/bin/zsh ./Tests/run.zsh
```

## 四、<span id="安装位置、清理与权限">安装位置、清理与权限</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**安装位置参数：** 总 worker 与单功能 worker 接受 `--install-location build|applications`，非交互调用默认 `build`。GUI 首次打开默认使用应用程序中的联合 App，并勾选安装成功后清理；显式参数或环境设置优先，用户可在面板手动取消。GUI 将“使用「应用程序」文件夹安装 / 卸载”的勾选状态作为明确参数传入，执行期间锁定该选择。不勾选时登记本地构建目录，勾选后通过[部署库](./【MacOS】AppDeployment.zsh/README.md)将完整签名功能模块收进 `/Applications/Jobs自定义右键菜单.app` 再登记；构建器始终写原来的构建目录。缺少目录写权限、同名 App 身份不符、复制或签名校验失败均报告失败，不隐式切回另一位置。

可选布尔参数 `--cleanup-build-products` 仅接受 `--action install --install-location applications`，其它组合在业务前报错。非交互 worker 默认不清理；GUI 首次打开默认勾选应用程序路线与安装成功后清理，用户可手动取消。UI 仅在应用程序安装模式显示自动清理选项，切换到卸载时隐藏但保留当前清理选择，返回安装时恢复；切换至构建目录才清空，切回应用程序路线不恢复旧勾选。成功提交之后才核验并清理该模块本轮 DerivedData，清理错误进入日志而不回滚已成功安装的联合 App。

安装 / 更新切换登记位置而保留其它位置文件；卸载只处理本次位置，缺失副本不改另一位置的功能配置。共享宿主最后一叶移除后才注销并删除该模块，联合 App 中最后一个模块移除后才删除 `Jobs自定义右键菜单.app`。原有 SDK、业务文件与源码不删除。未使用 `--manager` 的旧选择预览模式保持原计划格式，不提供位置复选框。


**独立清理与停止：** 安装位置与安装后自动清理两个复选框紧邻排列，窄窗按需换行；红色“🧹 清除构建产物”按钮位于底部主操作按钮右侧，安装 / 更新和卸载两种模式保持一致。应用程序路线显示红底白字的“🧹 清除构建产物”按钮，安装 / 卸载页签均可单独清理当前勾选功能，不要求重新安装；没有勾选或正在执行任务时禁用。“安装成功后清除此轮构建产物”复选框仅在应用程序安装模式出现，首次打开默认勾选，可手动取消。构建目录路线隐藏并清空自动清理复选框，独立清理按钮保持显示但禁用，避免清除正在使用的产物。清理须核验已安装联合 App、精确扩展登记与来源占用，失败保留运行功能，不清理源码或其它模块。

安装中原操作按钮改为“停止安装”。点击只请求完成当前共享 App 安装单元后停止，不终止其编译、签名、登记或回滚；后续单元标记“未执行”，不计失败或已完成百分比。同一共享 App 的叶功能一起提交。清理使用独立计时，不覆盖安装或卸载耗时。

**App 管理授权：** 新版 GUI 从名称固定的 `Jobs右键菜单管理面板.app` 运行。若 macOS 拒绝修改联合 App，面板显示授权入口并停止后续安装；在“系统设置 → 隐私与安全性 → App 管理”中添加 / 启用实际负责的管理面板后重试。此权限用于允许 App 更新或删除其它 App，参见 [Apple 官方说明](https://support.apple.com/en-au/guide/mac-help/mchl211c911f/mac)。普通目录可写不能替代此授权，不使用提权运行整个安装器或修改 TCC 数据库。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
