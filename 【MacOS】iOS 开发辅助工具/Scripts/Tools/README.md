# iOS 随包工具与来源

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、分发与适用目录](#dispatch)
- [二、路径适配](#paths)
- [三、载体和依赖](#carrier)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：22（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

这里保存 JobsCommand@iOS 中用户明确指定的业务脚本副本、完整构建产物清理核心、原生 iOS 工程运行与打包工具，以及 `./【MacOS】DispatchIOSTools.zsh/【MacOS】DispatchIOSTools.zsh`。

## 一、<span id="dispatch">分发与适用目录</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

`SourceManifest.json` 逐项列出脚本功能 ID、规范源相对路径、原始 SHA-256 与副本 SHA-256；原脚本未被迁移或删除。具体功能与副作用见[功能总览](../../README.md#前言)与[菜单范围](../../README.md#project-scope)。

`./【MacOS】DispatchIOSTools.zsh/【MacOS】DispatchIOSTools.zsh` 只接受一个固定动作和一个绝对路径目录，重新检查同层 iOS 工程标记；本地 Pod 编译检查额外要求同层 `*.podspec`，构建清理、PIF 解锁、新建模拟器、终端运行与打包另要求识别为原生 iOS 工程。`--plan` 只显示动作、目标与脚本映射，不运行业务，不写项目或用户配置。实际运行必须拥有交互终端，直接调用原业务副本，不用管道自动输入确认。

旧 `ios-clean-cache` 请求归一为 `ios-clean-build-artifacts`，使用同一份白名单清理核心与 `CLEAN` 确认，不再随包携带删除 Pods、锁文件及全局 DerivedData 的缓存脚本。

`Pod Install` 不经过此分发器。Swift launcher 在项目门禁通过后，直接向 Terminal 的交互 Shell 发送 `cd -- <安全引用的项目路径> && pod install`；没有中间载体或输出管道，保留 Podfile 原生 TTY 提示与输入。该项不对应一份随包双击脚本。

## 二、<span id="paths">路径适配</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

副本的 Finder 适配范围：

- 禁用沙盒、Pod Update、本地仓库更新以 `JOBS_IOS_PROJECT_DIR` 取代脚本所在目录作为目标。
- Pod 相关文件提取、依赖报告直接采用 Finder 的目标目录，保留后续自述、环境检查和输出交互。
- 本地 Pod 检查直接采用当前目录的 podspec；多个时选择一个，用父目录扫描兄弟依赖。Finder 入口跳过其它仓库 `x.command` 等待文案修补。
- 安装 CocoaPods、切换 Specs 源保留原全局环境流程；目标工作目录由分发器设置。
- JobsCodeSnippets 使用 `--finder <项目路径>`，项目只决定菜单资格；实际安装 / 升级固定处理当前用户 Xcode `UserData/CodeSnippets`。完整脚本与规范源逐字节同步，失败保留原片段目录，不在所选工程提交或拉取。
- `./【MacOS】CleanBuildArtifacts.zsh/【MacOS】CleanBuildArtifacts.zsh` 与 Terminal 工程的核心逐字节一致，以 Finder 项目路径为唯一清理根，保留类型复检、归属检查、白名单预览与 `CLEAN` 门禁；Flutter 根由统一 Flutter 子菜单处理。

- [JobsIOSProject.zsh](./JobsIOSProject.zsh/README.md)、[JobsIOSDevices.zsh](./JobsIOSDevices.zsh/README.md) 和 [JobsIOSPackaging.zsh](./JobsIOSPackaging.zsh/README.md) 通过分发器进入原生工程入口，复用项目、Scheme 和设备选择。
- [【MacOS】CreateIOSSimulator.zsh](./【MacOS】CreateIOSSimulator.zsh/README.md) 复用 MacOS 桌面创建器，既可作为单独项目菜单使用，也可在终端运行时创建选中的模拟器。
- [【MacOS】UnlockXcodePIF.zsh](./【MacOS】UnlockXcodePIF.zsh/README.md) 是本包专用脚本。构建后位于宿主 `Contents/Resources/Tools/UnlockXcodePIF.zsh`，由固定动作 `ios-pif-unlock` 调用。

## 三、<span id="carrier">载体和依赖</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

宿主把本目录复制到权限为 `700` 的临时目录，以权限为 `600` 的载体打开 Terminal；目录和动作均为安全引用的数据参数。载体只清理自己的临时资源，业务退出码保留。运行不读取原工作树，分发器也不跳过原脚本的防误触或危险确认。

双击脚本来源为同一 JobsGenesis 根下的 `JobsCommand@iOS`，产物清理核心来源为本仓 `【MacOS】用终端打开/Scripts/【MacOS】CleanBuildArtifacts.zsh/【MacOS】CleanBuildArtifacts.zsh`；此目录没有独立第三方脚本。业务依赖仍由原流程自检，安装本 Finder 扩展不代表已完成 CocoaPods / Ruby / Graphviz 环境安装。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
