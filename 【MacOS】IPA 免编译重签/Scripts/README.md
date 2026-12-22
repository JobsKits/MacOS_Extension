# `JobsIPAResigner` 脚本说明

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、目录与入口](#entrypoints)
- [二、重签流程、依赖与副作用](#business)
- [三、描述文件位置与右键临时副本](#profiles)
- [四、构建后注册与安装入口](#registration)
- [五、日志、临时文件与验证边界](#logs-and-cleanup)
- [六、安装入口与日志操作](#%E5%AE%89%E8%A3%85%E5%85%A5%E5%8F%A3%E4%B8%8E%E6%97%A5%E5%BF%97%E6%93%8D%E4%BD%9C)
- [七、面板显示与语言](#%E9%9D%A2%E6%9D%BF%E6%98%BE%E7%A4%BA%E4%B8%8E%E8%AF%AD%E8%A8%80)
- [八、安装位置、停止与清理](#%E5%AE%89%E8%A3%85%E4%BD%8D%E7%BD%AE%E3%80%81%E5%81%9C%E6%AD%A2%E4%B8%8E%E6%B8%85%E7%90%86)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：78（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本目录保存“IPA 免编译重签”的完整终端业务脚本与 [**Xcode**](https://developer.apple.com/xcode) 构建后注册入口。业务脚本随宿主 App 打包，注册脚本由 Xcode Build Phase 调用；各自的入口、确认和日志分别说明。

## 一、<span id="entrypoints">目录与入口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 文件 | 职责与调用方式 |
| --- | --- |
| [ResignIPA.command](./【MacOS】ResignIPA.command/【MacOS】ResignIPA.command) | 完整重签业务；打包为 App 资源，由 Terminal 执行，也可独立终端调用 |
| [EnableFinderExtension.zsh](./【MacOS@Xcode】EnableFinderExtension.zsh/【MacOS@Xcode】EnableFinderExtension.zsh) | 构建后注册并启用当前精确路径的 Finder 扩展，成功后刷新 Finder |
| `描述文件/` | 可选目录；独立执行本目录业务脚本时放置有效 `.mobileprovision` |

以下命令以当前 `Scripts/` 目录为基准，示例文件与 UDID 需要换成实际值：

```shell
/bin/zsh ./ResignIPA.command

/bin/zsh ./ResignIPA.command \
  './待处理/App.ipa'

/bin/zsh ./ResignIPA.command \
  './待处理/App.ipa' \
  '目标设备UDID'
```

| 位置参数 | 缺省行为 |
| --- | --- |
| 第一个：IPA 路径 | 提示输入或拖入单个 IPA；输入 `q` 退出 |
| 第二个：硬件 UDID | 扫描真实 iPhone / iPad；在 fzf 中选择设备或「刷新设备」，未找到时也可手填 |

参数只预填 IPA 和设备，不会跳过运行自述、工程关联或安装确认。该脚本没有 `--file`、`--check`、`--help` 或无交互模式，不能套用其它扩展的命名选项。单独检查语法不会重签或安装：

```shell
/bin/zsh -n ./ResignIPA.command
/bin/zsh -n ./【MacOS@Xcode】EnableFinderExtension.zsh/【MacOS@Xcode】EnableFinderExtension.zsh
```

## 二、<span id="business">重签流程、依赖与副作用</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

1、在可交互终端展示内置说明，回车确认后建立本次日志和临时副本；`Ctrl+C` 取消。[**Finder**](https://support.apple.com/guide/mac-help/welcome/mac) 已预填所选 IPA；独立运行可以在提示处拖入路径。

2、关联对应工程并验证主 App Bundle ID，再选择设备。工程回车自动从 IPA 目录向上查找，失败后可以重试或手动拖入目录。

3、检查系统工具和 Xcode 工具链，解包并为主 App / 每个扩展恢复权限；拒绝损坏、加密或不支持的包。描述文件、设备授权、证书私钥和权限都匹配后才重签。

4、材料不足时暂停，按提示人工打开 Xcode 刷新；输入 `r` 复检，首次检查后最多额外三轮。脚本不自动登录 Apple、不续期材料、不重新编译。

5、临时副本从内向外签名，回读权限并对最终 IPA 解包复验，通过后原路径覆盖原文件。<span style="color:red"><b>不自动保留旧版本；替换前请自行备份。</b></span>

6、替换成功后，直接回车安装到已选设备；任何非空输入（包括空格）或输入结束则结束。安装超时为 180 秒，失败时保留重签 IPA，不回滚、不自动卸载旧 App，也不自动启动 App。

业务使用系统 [**zsh**](https://www.zsh.org/)、原生 plist / 签名工具及 `xcrun otool`、`devicectl`，不需要 Python、Node 或 Ruby。交互选择设备时自检 [**fzf**](https://formulae.brew.sh/formula/fzf)；需安装 / 修复时借助健康 [**Homebrew**](https://brew.sh/)，回车跳过并退出、输入任意字符才执行，不自动安装 Homebrew。

```mermaid
flowchart TD
    A[自述与回车确认] --> B[关联工程和设备]
    B --> C{签名材料完整？}
    C -->|否| D[人工刷新 Xcode 后输入 r]
    D -->|最多额外三轮| C
    C -->|是| E[临时重签、权限回读与最终复验]
    E -->|失败| F[停止，原 IPA 保留]
    E -->|成功| G[原路径覆盖 IPA]
    G --> H{安装确认}
    H -->|回车| I[devicectl 安装并确认结果]
    H -->|非空或输入结束| J[保留重签 IPA 并结束]
```

## 三、<span id="profiles">描述文件位置与右键临时副本</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

业务搜索当前用户的 Xcode UserData 与旧版 MobileDevice 描述文件缓存，以及**当前实际执行脚本**旁的 `描述文件/`，在这些目录中递归查找 `.mobileprovision`。私钥必须位于钥匙串，放入描述文件不能替代私钥。

独立调用本目录 `./【MacOS】ResignIPA.command/【MacOS】ResignIPA.command` 时，可以使用以下布局：

```text
./
├── ResignIPA.command
├── 【MacOS@Xcode】EnableFinderExtension.zsh/【MacOS@Xcode】EnableFinderExtension.zsh
├── README.md
└── 描述文件/                    # 可选，手动准备
    ├── 主App.mobileprovision
    └── 扩展.mobileprovision
```

Finder 入口把打包脚本复制到每次请求的私有临时目录再运行，因此默认使用 Xcode 缓存；不会把本目录或 App 资源旁的 `描述文件/` 一起复制。需要使用该补充目录时，在可交互终端独立调用这里的脚本，或使用原独立脚本及其相邻 `描述文件/`。

当原 IPA 内嵌描述文件缺失时，提示提供的“原始描述文件”只用于确认团队与 App ID 前缀，可以过期；有效的新文件仍须位于上述搜索目录。主 App 和各扩展分别匹配，不共用一份不适合的材料。

## 四、<span id="registration">构建后注册与安装入口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

`./【MacOS@Xcode】EnableFinderExtension.zsh/【MacOS@Xcode】EnableFinderExtension.zsh` 只在 `JobsIPAResigner.app` 的有效 Xcode 构建上下文中处理固定扩展 `com.jobs.JobsIPAResigner.FinderSyncExtension`。它注册并启用当前构建产物，轮询核对当前完整扩展路径的 `+` 状态，成功后重启 [**Finder**](https://support.apple.com/guide/mac-help/welcome/mac)。旧副本已启用不算当前路径成功。

注册、启用或刷新失败时写日志并保留 `JobsIPAResignerNeedsFinderRestart` 标记，供宿主初始化重试；Build Phase 仍允许构建继续，**构建成功不代表扩展已启用**。缺少构建上下文时拒绝执行，不能把它当成独立安装入口。

外层安装器及隔离构建设置 `JOBS_SKIP_FINDER_EXTENSION_BUILD_PHASE=1`，跳过本脚本的注册与 Finder 刷新。Xcode 自身仍可能自动登记产物，需要按本次精确产物路径另行检查；这个开关不代表系统登记完全没有副作用。安装 / 卸载请使用[工程根目录的成对入口](../README.md#installation)。

## 五、<span id="logs-and-cleanup">日志、临时文件与验证边界</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 内容 | 位置与保留行为 |
| --- | --- |
| 单次业务日志 | 系统临时目录中的 `IPA免编译重签.时间戳.进程号.log`；结束时打印完整路径，保留用于排查 |
| 业务工作目录 | 系统临时目录中的 `jobs-ipa-resign.*`，保存解包、权限、检查报告和安装 JSON；正常退出时清理 |
| 右键启动载体 | 系统临时目录中的 `JobsIPAResigner-*`，只含本次 `launch.zsh` 与业务副本；正常结束后精确清理 |
| 构建后注册日志 | 系统临时目录中的 `JobsIPAResignerBuildPhase.log` |
| 注册重试标记 | 系统临时目录中的 `JobsIPAResignerNeedsFinderRestart` |

业务结果只有原路径上替换后的 IPA，不生成桌面报告或额外结果目录。强制终止可能留下临时文件；安装超时后需检查设备实际状态。日志记录路径、签名检查与工具错误，分享前核对其中的工程和设备信息。

`zsh -n` 只验证语法；目标类型、URL / Shell 参数及取消分支需要隔离测试，真实 IPA 材料、权限回读、Finder 可见性与设备安装需分别验证。不要以静态通过代替实际重签或安装成功。

## 六、<span id="安装入口与日志操作">安装入口与日志操作</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[ManageExtension.zsh](./【MacOS】ManageExtension.zsh/【MacOS】ManageExtension.zsh) 是本功能的内部管理器，由上级 `.command` 启动器唤起的独立 App 调用；启动器结束后，安装 / 卸载确认、逐项状态和实时日志都在 GUI 内处理。正常使用从上级管理入口进入，后台非交互参数仅由面板提交已确认的计划。

本目录的 [ManagementPanel.swift](./ManagementPanel.swift) 与 [FinderManagerGUI.zsh](./【MacOS】FinderManagerGUI.zsh/【MacOS】FinderManagerGUI.zsh) 负责随包面板和编译缓存。总进度按已处理项 / 本次所选项显示计数和百分比；成功与失败计入已处理，等待中和执行中不计入，100% 表示全部处理完毕，结果以成功 / 失败汇总为准。安装 / 更新和卸载分别计时；点击时只清零并启动当前操作计时，后台全部结束或启动失败时只冻结当前耗时。右上角以绿色大号数字显示“安装用时”或“卸载用时”，每秒刷新，结束后显示对应的总用时。用时按秒、分秒或时分秒显示，如 `9`、`31:29`、`25:01:01`，小时持续累计。底部保留进度和结果。两份耗时只在当前面板会话内独立保留。状态图标与活动指示器共用固定列并垂直居中，状态文字始终从同一位置开始；安装成功以独立绿色对勾图标和绿色“安装成功”文字显示。切换操作会显示该操作已有的耗时。支持独立复制时须连同上级 App、启动脚本、源码及资源整体保留。

日志区上方的分隔条可上下拖动，窗口也可调整大小；功能列表与日志分别滚动，并保留操作按钮。日志右键提供“全选”，也可用 `⌘A` 全选后 `⌘C` 复制；拖动不会清空日志或改变功能勾选。

## 七、<span id="面板显示与语言">面板显示与语言</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[返回功能说明](../README.md)，工程材料、权限匹配与完整操作过程见[原独立脚本说明](../../../../JobsCommand@iOS/【MacOS】其他/【MacOS】✍️IPA免编译重签.command/README.md)。


**面板与状态：** 主标题为“自定义Finder右键菜单”（繁体：自定義Finder右鍵菜單；英文：Customize Finder Context Menu）。安装 / 更新与卸载之间切换保留当前全部功能勾选；状态图标与活动指示器居中共用固定列，状态文字保持同一左边界。 功能分组支持按住标题拖动排序及跨列移动，布局保存在当前用户偏好中；默认右列仅放 Flutter，其余分组在左列。拖动和切换主题、语言或操作模式保留功能勾选、执行状态和日志；窄窗按布局顺序显示为单列。

**主题与语言：** 面板右上角可选择“跟随系统 / 黑夜 / 白天 / 液态玻璃”和“简体中文 / 繁体中文 / 藏文 / 英文 / 日文 / 法文 / 西班牙文 / 德文 / 俄罗斯文 / 韩文 / 跟随系统”，默认均为“跟随系统”。主题和语言下拉入口紧凑显示，当前文字居中；窄窗无法与标题同排时，工具组移至标题下一行并保持右对齐。选择后即时更新并保存，下次打开自动恢复；总面板、随包面板及联合 App 内置面板共用当前用户设置。切换保留勾选、安装 / 卸载任务、进度与日志；界面功能名称、状态和对话框按所选语言显示，后台工具原始日志保留原文。系统主题变化随原生外观更新，跟随系统语言在系统区域通知或窗口重新激活时重新读取。 偏好保存在当前用户的 `com.jobs.finderextensions.managementpanel.preferences` 域：`theme` 为 `system` / `dark` / `light` / `liquidGlass`，`language` 为 `system` / `zh-Hans` / `zh-Hant` / `bo` / `en` / `ja` / `fr` / `es` / `de` / `ru` / `ko`；不会写入工程或修改系统主题与语言。

## 八、<span id="安装位置、停止与清理">安装位置、停止与清理</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**安装位置参数：** 总 worker 与单功能 worker 接受 `--install-location build|applications`，非交互调用默认 `build`。GUI 首次打开默认使用应用程序中的联合 App，并勾选安装成功后清理；显式参数或环境设置优先，用户可在面板手动取消。GUI 将“使用「应用程序」文件夹安装 / 卸载”的勾选状态作为明确参数传入，执行期间锁定该选择。不勾选时登记本地构建目录，勾选后通过[部署库](./【MacOS】AppDeployment.zsh/README.md)将完整签名功能模块收进 `/Applications/Jobs自定义右键菜单.app` 再登记；构建器始终写原来的构建目录。缺少目录写权限、同名 App 身份不符、复制或签名校验失败均报告失败，不隐式切回另一位置。

可选布尔参数 `--cleanup-build-products` 仅接受 `--action install --install-location applications`，其它组合在业务前报错。非交互 worker 默认不清理；GUI 首次打开默认勾选应用程序路线与安装成功后清理，用户可手动取消。UI 仅在应用程序安装模式显示自动清理选项，切换到卸载时隐藏但保留当前清理选择，返回安装时恢复；切换至构建目录才清空，切回应用程序路线不恢复旧勾选。成功提交之后才核验并清理该模块本轮 DerivedData，清理错误进入日志而不回滚已成功安装的联合 App。

安装 / 更新切换登记位置而保留其它位置文件；卸载只处理本次位置，缺失副本不改另一位置的功能配置。共享宿主最后一叶移除后才注销并删除该模块，联合 App 中最后一个模块移除后才删除 `Jobs自定义右键菜单.app`。原有 SDK、业务文件与源码不删除。未使用 `--manager` 的旧选择预览模式保持原计划格式，不提供位置复选框。


**独立清理与停止：** 安装位置与安装后自动清理两个复选框紧邻排列，窄窗按需换行；红色“🧹 清除构建产物”按钮位于底部主操作按钮右侧，安装 / 更新和卸载两种模式保持一致。应用程序路线显示红底白字的“🧹 清除构建产物”按钮，安装 / 卸载页签均可单独清理当前勾选功能，不要求重新安装；没有勾选或正在执行任务时禁用。“安装成功后清除此轮构建产物”复选框仅在应用程序安装模式出现，首次打开默认勾选，可手动取消。构建目录路线隐藏并清空自动清理复选框，独立清理按钮保持显示但禁用，避免清除正在使用的产物。清理须核验已安装联合 App、精确扩展登记与来源占用，失败保留运行功能，不清理源码或其它模块。

安装中原操作按钮改为“停止安装”。点击只请求完成当前共享 App 安装单元后停止，不终止其编译、签名、登记或回滚；后续单元标记“未执行”，不计失败或已完成百分比。同一共享 App 的叶功能一起提交。清理使用独立计时，不覆盖安装或卸载耗时。

**App 管理授权：** 新版 GUI 从名称固定的 `Jobs右键菜单管理面板.app` 运行。若 macOS 拒绝修改联合 App，面板显示授权入口并停止后续安装；在“系统设置 → 隐私与安全性 → App 管理”中添加 / 启用实际负责的管理面板后重试。此权限用于允许 App 更新或删除其它 App，参见 [Apple 官方说明](https://support.apple.com/en-au/guide/mac-help/mchl211c911f/mac)。普通目录可写不能替代此授权，不使用提权运行整个安装器或修改 TCC 数据库。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
