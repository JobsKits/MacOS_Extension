# `JobsGitRemoteOpener`

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、适用场景](#jobs-toc-heading-2)
- [二、环境先决条件](#jobs-toc-heading-3)
- [三、独立工程调试](#jobs-toc-heading-4)
- [四、实现边界](#jobs-toc-heading-5)
- [五、排查说明](#jobs-toc-heading-6)
- [六、安装与卸载](#install-uninstall)
  - [6.1、安装位置、卸载与清理](#%E5%AE%89%E8%A3%85%E4%BD%8D%E7%BD%AE%E3%80%81%E5%8D%B8%E8%BD%BD%E4%B8%8E%E6%B8%85%E7%90%86)
- [七、本仓目录与脚本入口](#repository-layout-and-entrypoints)
  - [EnableFinderExtension.zsh](#jobs-toc-heading-10)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 <font id=前言>前言</font></span><!-- jobs-toc:heading-end -->

> 当前总行数：131（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

在 Finder 中右键仓库目录或工作树中的子目录，选择「Git操作 → 打开 Git 远程地址」。默认浏览器会打开仓库网页。刚执行过 `git init` 的目录也能用。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、适用场景 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

> 安装与卸载由 [JobsProjectTools](<../【MacOS】IDE 项目工具 ／ Git操作/README.md>) 统一管理，本项位于“Git操作”子菜单。只有有效 Git 工作树的普通文件夹或其内部空白处显示；文件、普通非 Git 目录和多选隐藏。此目录的入口仅启停 `git_remote` 单项，请保留完整仓库；下文保留远程地址解析与旧独立工程的说明，不代表常规安装会恢复旧一级菜单。

**侧边栏：** 统一工具组与保留的独立扩展均接入真实本地文件夹的侧边栏右键；打开动作读取右键目标，不使用主区域选中项。常规安装仍由 JobsProjectTools 按 Git 工作树条件筛选。

![image-20260628130841110](./assets/image-20260628130841110.png)

- 未配置远端时，终端会先询问地址。
- 只有一个 `remote` 时直接用系统默认浏览器打开；多个 `remote` 时打开 Terminal，绿色自述后按空回车，再用 [**fzf**](https://formulae.brew.sh/formula/fzf) 显示远程名称和网页地址，选择本次要打开的仓库。
- 方向键或 Tab 移动、回车打开选中的 remote。按 `←`、Esc 或 Ctrl+C 取消，空选也会直接退出。配置 upstream 或 `origin` 时仍需选择。
- 支持常见地址：

  | remote 形式 | 打开结果 |
  | --- | --- |
  | `https://github.com/org/repo.git` | `https://github.com/org/repo` |
  | `git@github.com:org/repo.git` | `https://github.com/org/repo` |
  | `ssh://git@gitlab.com/org/repo.git` | `https://gitlab.com/org/repo` |
  | `git@ssh.dev.azure.com:v3/org/project/repo` | `https://dev.azure.com/org/project/_git/repo` |

**第一次配置远端**

1. 已有远程仓库时，在终端粘贴 `HTTPS` 或 `SSH` 地址。不要包含密码、令牌、查询参数或片段。
2. 需要新仓库时，在地址提示处直接回车。再次回车同意创建 GitHub **公开空仓库**，输入其他内容则取消。核对当前 `gh` 账号，仓库名可手填，留空使用工作树根目录名。
3. 脚本会校验地址，新建仓库时还会核对公开状态。确认本地仍无远端后，添加并复核 `origin`，随后打开仓库网页。整个流程不暂存、不提交、不推送。

按 `Ctrl+C` 可中止，已经创建的仓库或写入的地址会保留。

```mermaid
flowchart TD
    A["打开 Git 远程地址"] --> B{"已配置远端？"}
    B -->|是| C["单个直接使用，多个由用户选择"]
    B -->|否| D["终端询问远程地址"]
    D -->|粘贴| E{"HTTPS 或 SSH 地址有效？"}
    E -->|否| D
    D -->|空回车| F{"创建公开 GitHub 仓库？"}
    F -->|取消| X["停止，不写入 origin"]
    F -->|回车同意| G["核对账号与仓库名<br/>默认工作树根目录名"]
    G --> H["创建公开空仓，核对公开状态和地址"]
    H --> I{"校验通过且本仓仍无远端？"}
    E -->|是| I
    I -->|否| X
    I -->|是| J["新增并复核 origin"]
    J --> K["打开仓库网页"]
    C --> K
```

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、环境先决条件 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 检查项 | 要求 | 说明 |
| --- | --- | --- |
| 系统版本 | macOS `12.0` 及以上 | 工程 `MACOSX_DEPLOYMENT_TARGET` 为 `12.0`，功能依赖 Finder Sync Extension。 |
| 开发工具 | [**Xcode**](https://developer.apple.com/xcode) + `xcodebuild` | 手动运行用 Xcode；根目录批量安装脚本会调用 `xcodebuild` 构建主 App 和扩展。 |
| Finder 扩展 | 启用 JobsProjectTools 对应的 Finder 扩展 | 构建阶段会注册并尝试启用扩展；如果菜单未出现，先确认系统设置里的 Finder 扩展开关。 |
| 未配置远端 | Terminal 和 Git | 只有新建 GitHub 公开空仓库时才需要登录 [**GitHub CLI**](https://cli.github.com/)。 |
| Git 仓库结构 | 目标目录存在可解析的 `.git` 信息 | 支持健康的普通仓库、子模块和 worktree；宿主通过 `/usr/bin/git` 读取实际配置（含 include），元数据损坏时停止并提示。 |
| 多远程选择 | 健康的 `fzf` 与 Terminal | 仅在多个 remote 时需要；可通过 `brew install fzf` 准备。缺失、损坏或所需选项不支持时停止，不自动安装或打开默认项。 |
| 默认浏览器 | 系统默认浏览器可打开网页 | 点击菜单后会把 remote 地址转成网页地址并交给 macOS 默认浏览器打开。 |

建议运行前先做基础自检：

```shell
xcode-select -p
xcodebuild -version
pluginkit -m -p com.apple.FinderSync -A -v | grep JobsGitRemote
```

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、独立工程调试 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

1. 用 [**Xcode**](https://developer.apple.com/xcode) 打开 `JobsGitRemoteOpener.xcodeproj`。
2. 选择 `JobsGitRemoteOpener` Scheme，直接运行主 App。
3. Xcode 构建阶段会自动注册并启用 `com.jobs.JobsGitRemoteOpener.FinderSyncExtension`，成功后会重启 Finder 刷新右键菜单缓存。
4. 回到 Finder，右键 Git 仓库文件夹，点击 `打开 Git 远程地址`。
5. 首次重新安装后，构建阶段可能会等待几十秒，用来等 `pluginkit` 从空状态异步登记到可启用状态。

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">四、实现边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

常规安装由[项目工具宿主](<../【MacOS】IDE 项目工具 ／ Git操作/JobsProjectTools/AppDelegate.swift>)读取远端列表。只有列表为空时，才调用[终端配置脚本](../【MacOS】仅push/Scripts/【MacOS】PushGitRepository.zsh/【MacOS】PushGitRepository.zsh)。读取出错会停止。

以下说明仅供调试 [MacOS@Extension](../README.md) 保留的独立工程。

- Finder Sync Extension 可以进入 Finder 右键一级菜单区域，但最终位置由 macOS 决定，不能保证排在系统菜单项前面。
- 扩展默认监控 `/`，用于覆盖 Finder 中任意位置的文件夹右键菜单。
- 沙盒扩展只把目标文件夹通过 `jobsgitremoteopener` 请求转交宿主；宿主调用本机 Git 枚举所有 remote，再执行直接打开或 Terminal 选择。聚合菜单复用已有远端的打开实现。
- 支持普通仓库、子模块和 linked worktree，并遵循 Git 的 include 配置。每个 remote 使用首个 fetch URL；同一 remote 的 fetch / push 地址不重复列项，两个名称即使指向相同地址也分别显示。
- 选择列表和请求日志不显示 HTTP 用户名或密码；不修改仓库、分支、remote 或全局 Git 配置。首次向 Terminal 派发时可能需要系统自动化授权。
- 打开流程隔离验证覆盖原生 Git 配置、单 / 多远程分流、选择与取消；浏览器及 Terminal 派发均用替身拦截。
- Finder Sync Extension 保留 App Sandbox；本机自用版通过 `com.apple.security.temporary-exception.files.absolute-path.read-only` 给 `/` 增加只读例外，否则菜单可以出现，但点击后读取仓库 `.git/config` 会被 macOS 沙盒拦截。

## <span id="jobs-toc-heading-6" data-jobs-toc="v2">五、排查说明 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 右键菜单未出现：
  - 确认 `JobsGitRemoteFinderSync.entitlements` 保留了 `com.apple.security.app-sandbox`；Finder Sync Extension 去掉 sandbox 后可能无法被 `pluginkit` 登记出来。
  - 确认系统设置中 Finder 扩展已经启用，或点击 App 内的 `重新启用扩展`。
  - 重新打开 Finder 窗口。
  - 重新编译后构建阶段会重新启用扩展，并自动重启 Finder。
  - 也可以执行下面命令确认扩展已启用，输出行前面有 `+` 表示启用：

    ```shell
    pluginkit -m -p com.apple.FinderSync -A -v | grep JobsGitRemote
    ```

  - 如果已经注册但没有 `+`，执行下面命令启用：

    ```shell
    pluginkit -e use -i com.jobs.JobsGitRemoteOpener.FinderSyncExtension
    ```

- 点击后没有打开浏览器：
  - 确认 `JobsGitRemoteFinderSync.entitlements` 保留了 `com.apple.security.app-sandbox`。
  - 确认 `JobsGitRemoteFinderSync.entitlements` 里有 `com.apple.security.temporary-exception.files.absolute-path.read-only`，并包含 `/`。
  - 用 `git remote` 检查远端。若没有输出，请从「Git操作」进入并查看终端提示。若已写入 `origin`，直接重选本项即可，无需重复建仓。
  - 单 remote 直接打开；多个 remote 时先在新 Terminal 按空回车，再选择地址。fzf 的取消、空选和失败都不会回退到 upstream、`origin` 或第一项。
  - 如果 Git 元数据损坏，请先修复 `.git` / worktree / 子模块关联；不会绕过读取错误选一个默认地址。
  - 多 remote 时确认 `fzf --version` 可运行，且系统允许宿主通过自动化控制 Terminal；本轮终端日志位于输出提示的 `$TMPDIR/JobsGitRemoteOpen-<PID>.log`。
  - 暂不处理需要额外登录或自定义跳转规则的私有 Git 服务。

- 查看扩展调试日志：

  ```shell
  log stream --predicate 'process == "JobsGitRemoteFinderSync"' --style compact
  ```

  ```shell
  tail -n 200 "$HOME/Library/Containers/com.jobs.JobsGitRemoteOpener.FinderSyncExtension/Data/Library/Application Support/JobsGitRemoteFinderSync/FinderSync.log"
  ```

## 六、<span id="install-uninstall">安装与卸载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

菜单安装与卸载统一使用 [图形管理入口](./【MacOS】管理打开Git远程地址Finder扩展.app)。直接打开面板，选择“安装 / 更新”或“卸载”并勾选当前范围内的功能；默认空选，点击操作按钮即确认。功能整行可切换勾选，失败日志入口保留独立动作，拖动、滚动和执行中不误选。每项显示等待、正在安装 / 卸载、成功或失败；底部日志实时滚动，可选择复制或复制全部。运行中锁定选择，关闭直接退到 Dock（程序坞）及系统状态栏，不询问、不打断任务；空闲关闭时选择后台或完全退出，默认后台。状态项可恢复原面板，完成后继续驻留供查看结果与日志。首次打开或面板源码更新后会在后台编译，失败以桌面提示和启动日志说明。

原同名 `.command` 入口保留，终端只负责唤起独立 GUI，随后结束启动脚本；本次启动任务结束后自动关闭对应终端页，安装 / 卸载、进度与实时日志均由 GUI 后台处理。已有交互 Shell 中手工调用时保留原工作会话。内部实现为 `Scripts/【MacOS】ManageExtension.zsh/【MacOS】ManageExtension.zsh`；完整仓内单功能入口使用总面板的受限范围。可独立复制的包须整体保留 `.command`、`.app`、Scripts、工程源码和资源。

启动器按自身位置定位配套文件，不依赖本机固定目录或启动时的工作目录。`.command` 会把当前包目录传给同名 App；直接打开 App 无法定位 `Scripts` 时，按提示选择同时包含同名 App 与 `Scripts/` 的原始目录，取消选择不会执行安装或卸载。

本入口转交 [JobsProjectTools](<../【MacOS】IDE 项目工具 ／ Git操作/README.md>)，只管理 `git_remote`，需要保留同仓聚合工程源码。旧宿主、扩展与 Xcode 工程仍供实现参考和隔离验证；常规菜单安装不再注册本目录的旧独立扩展。

需要 macOS 12+、完整 [**Xcode**](https://developer.apple.com/xcode/) 与 macOS SDK。安装成功后启用本入口对应功能并保留其它已装选择；卸载仅减去对应功能，仍有其它项时保留共享 App 和登记，最后一项才停用聚合扩展。源码、用户工程、SDK、模拟器、业务数据和既有业务配置保留；安装与卸载只管理菜单，不执行菜单业务。操作完成后刷新 Finder，请先结束 Finder 文件搬移。

诊断保留在终端；聚合工程的构建、配置与登记边界见包说明。

也可从 [总管理面板](../【MacOS】🧩管理Finder扩展.command) 选择一个或多个功能，在同一面板切换安装 / 更新或卸载。

### 6.1、<span id="安装位置、卸载与清理">安装位置、卸载与清理</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**安装 / 卸载位置：** 面板提供“使用「应用程序」中的联合 App 安装 / 卸载”复选框，首次打开默认勾选，可手动取消。不勾选时沿用本地 `work` 内的构建产物；勾选时将所选功能统一安装到 `/Applications/Jobs自定义右键菜单.app`，面板同时显示这个联合 App 的名字。完整宿主及其扩展收在联合 App 内，不再为本轮所选功能生成其它顶层 App。安装到应用程序后，清理仓库构建输出或移走源码不影响已安装功能；构建目录模式仍须保留正在使用的 App。两种方式都保留各功能自身的工具链依赖。

**安装后清理：** 仅在“安装 / 更新”且勾选应用程序路线时，显示“安装成功后清除此轮构建产物”；首次打开默认勾选，可手动取消。保持勾选时，只有当前模块部署、登记和提交全部成功才清理本轮对应的 DerivedData；卸载模式隐藏但保留当前选择，返回安装时恢复；构建目录路线隐藏并清空该选项。失败安装保留构建产物，清理失败会提示并保留已安装功能；不会整目录清理所有 `work`、其它模块或源码。

卸载按同一复选框选定的位置执行，所选位置没有 App 时保留另一位置及其功能配置；共享宿主仍有未卸载菜单时保留 App，最后一项移除后注销并删除该功能模块；联合 App 的最后一个模块移除后才删除外层 `Jobs自定义右键菜单.app`。切换位置安装会把登记切到新位置，构建目录中的另一份产物保留；所选功能的旧版顶层自有 App 在成功提交后收拢至联合 App，未知 App 不覆盖或删除。完整说明见[App 部署支持库](./Scripts/【MacOS】AppDeployment.zsh/README.md)。


**独立清理与停止：** 安装位置与安装后自动清理两个复选框紧邻排列，窄窗按需换行；红色“🧹 清除构建产物”按钮位于底部主操作按钮右侧，安装 / 更新和卸载两种模式保持一致。应用程序路线显示红底白字的“🧹 清除构建产物”按钮，安装 / 卸载页签均可单独清理当前勾选功能，不要求重新安装；没有勾选或正在执行任务时禁用。“安装成功后清除此轮构建产物”复选框仅在应用程序安装模式出现，首次打开默认勾选，可手动取消。构建目录路线隐藏并清空自动清理复选框，独立清理按钮保持显示但禁用，避免清除正在使用的产物。清理须核验已安装联合 App、精确扩展登记与来源占用，失败保留运行功能，不清理源码或其它模块。

安装中原操作按钮改为“停止安装”。点击只请求完成当前共享 App 安装单元后停止，不终止其编译、签名、登记或回滚；后续单元标记“未执行”，不计失败或已完成百分比。同一共享 App 的叶功能一起提交。清理使用独立计时，不覆盖安装或卸载耗时。

**App 管理授权：** 新版 GUI 从名称固定的 `Jobs右键菜单管理面板.app` 运行。若 macOS 拒绝修改联合 App，面板显示授权入口并停止后续安装；在“系统设置 → 隐私与安全性 → App 管理”中添加 / 启用实际负责的管理面板后重试。此权限用于允许 App 更新或删除其它 App，参见 [Apple 官方说明](https://support.apple.com/en-au/guide/mac-help/mchl211c911f/mac)。普通目录可写不能替代此授权，不使用提权运行整个安装器或修改 TCC 数据库。

## 七、<span id="repository-layout-and-entrypoints">本仓目录与脚本入口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

以下为本工程源码与维护入口；依赖环境、Git 元数据、构建缓存和生成产物略去。

```text
.
├── 【MacOS】管理打开Git远程地址Finder扩展.command
├── assets/
├── icon.png
├── JobsGitRemoteFinderSync/
│   ├── FinderSync.swift
│   ├── GitRemoteResolver.swift
│   ├── Info.plist
│   └── JobsGitRemoteFinderSync.entitlements
├── JobsGitRemoteOpener/
│   ├── AppDelegate.swift
│   ├── GitRemoteBrowserOpener.swift
│   ├── GitRemoteOpenRequest.swift
│   ├── Info.plist
│   ├── JobsGitRemoteOpener.entitlements
│   └── MainViewController.swift
├── JobsGitRemoteOpener.xcodeproj/
├── README.md
└── Scripts/
    └── 【MacOS@Xcode】EnableFinderExtension.zsh/【MacOS@Xcode】EnableFinderExtension.zsh
```

* `JobsGitRemoteOpener/` 保存宿主 APP；`JobsGitRemoteFinderSync/` 保存 Finder 扩展与菜单逻辑；`JobsGitRemoteOpener.xcodeproj/` 保存工程和构建阶段配置。
* `Scripts/` 保存构建后自动注册入口；工程根只保留一个管理脚本，转交相邻聚合包启停对应功能。

### <span id="jobs-toc-heading-10" data-jobs-toc="v2">[EnableFinderExtension.zsh](./Scripts/【MacOS@Xcode】EnableFinderExtension.zsh/【MacOS@Xcode】EnableFinderExtension.zsh)</span><!-- jobs-toc:heading-end -->

> **目的：** 在 Xcode 构建后注册、启用 JobsGitRemoteOpener 扩展并刷新 Finder。

* 由 Xcode Build Phase 传入构建目录和 APP 名称后自动调用，日志写入系统临时目录。
  * 外层安装器设置 `JOBS_SKIP_FINDER_EXTENSION_BUILD_PHASE=1`：跳过，由外层统一处理。
* 读取扩展状态并停止旧宿主进程，定位本次构建 APP 内的扩展。
  * 扩展目录缺失：保留刷新标记，交给后续 APP 启动处理。
* 注册并请求启用扩展，轮询系统状态；成功后重启 Finder 并清理标记。
  * 未确认启用：保留标记和日志；该构建阶段入口最终返回成功，不把它视作菜单已生效的证明。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
