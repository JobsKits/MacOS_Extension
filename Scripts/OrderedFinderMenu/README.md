# Finder 菜单顺序和分组

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、本地构建与验签](#build)
- [二、菜单顺序与分组交互](#%E8%8F%9C%E5%8D%95%E9%A1%BA%E5%BA%8F%E4%B8%8E%E5%88%86%E7%BB%84%E4%BA%A4%E4%BA%92)
- [三、工程、文件与设备入口](#%E5%B7%A5%E7%A8%8B%E3%80%81%E6%96%87%E4%BB%B6%E4%B8%8E%E8%AE%BE%E5%A4%87%E5%85%A5%E5%8F%A3)
- [四、仓库与文件夹操作](#%E4%BB%93%E5%BA%93%E4%B8%8E%E6%96%87%E4%BB%B6%E5%A4%B9%E6%93%8D%E4%BD%9C)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：29（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

联合 App 通过一个 FinderSync 扩展按分类与用户偏好展示 Jobs 的自定义菜单。各功能仍由各自的宿主执行。右键普通文件时，扩展读取当前执行位，并按已安装功能显示「添加执行权限」或「移除执行权限」。

## 一、<span id="build">本地构建与验签</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在当前目录运行以下命令。构建依赖 [**Xcode**](https://developer.apple.com/xcode/) 的 macOS SDK 和命令行工具。暂存目录必须存在，使用解析过符号链接的绝对路径。

```shell
stage="$(mktemp -d "${TMPDIR:-/tmp}/jobs-ordered-finder.XXXXXXXX")" &&
stage="$(cd "$stage" && pwd -P)" &&
/bin/zsh ./【MacOS】PackageOrderedFinderMenu.zsh/【MacOS】PackageOrderedFinderMenu.zsh "$stage" &&
/usr/bin/codesign --verify --deep --strict "$stage/JobsOrderedFinderMenu.app"
```

- [打包入口](./【MacOS】PackageOrderedFinderMenu.zsh/【MacOS】PackageOrderedFinderMenu.zsh)在暂存目录生成经过本机临时签名的 `JobsOrderedFinderMenu.app`，宿主和 FinderSync 扩展均包含 arm64 和 x86_64 两种架构。编译诊断和验签结果写入当前终端。
- [构建程序](./BuildOrderedFinderMenu.swift)从源码根目录的 `【MacOS】<面板中文名>/Jobs*.xcodeproj` 读取各 FinderSync target 的编译清单，并生成固定顺序的注册表。工程读取失败时，日志包含模块名和实际尝试读取的 `project.pbxproj` 路径。[菜单主类](./OrderedFinderMenu.swift)合并菜单并把点击派发给对应功能。
- 联合管理器负责安装、登记及回滚。此处的构建命令只操作暂存目录，可用于独立验签。

## 二、<span id="菜单顺序与分组交互">菜单顺序与分组交互</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

联合菜单默认按类型分段，只显示当前可用的项目。依次为新建（文件、快捷入口、三个建仓入口）→ 配置 Git 过滤器 → 新建模拟器 → 打开（README、项目官网、终端、IDE、DevEco）→ 修复模拟器 → 发送到、文件操作和更新 → Git、iOS、Flutter、前端及编程语言工具 → 磁盘、构建清理和永久删除。同类操作默认连续显示。手动调整时，同组的功能可以越过原来的类别边界。联合菜单先按完整清单确定相对位置，再过滤本次不显示的功能，保留原有层级。Flutter 的原有子组按全组成员中最靠前的功能定位，隐藏部分动作时其余操作的相对顺序保持稳定。

打开[总管理面板](../README.md)，点分组标题的「✍️ 编辑」，用浅绿 ↑、浅黄 ↓ 或拖动插入调序，点「✅ 完成」退出。顺序按功能 ID 写入 `~/Library/Application Support/JobsFinderExtensions/feature-order.conf`，下次右键读取。只修改排序无需重新安装。升级旧联合菜单需从源码总面板走「应用程序」路线安装 / 更新。

[编程语言工具](../../【MacOS】编程语言开发辅助工具/README.md)按项目标志生成 Rust、Java、Go、C++、C、Ruby 或 Python 子菜单。带 `JobsLanguageToolsProvider` 标记的协调器统一排序；独立语言扩展读取同一份偏好，只调整自身子菜单。

[分组点击处理](./FinderGroupClicks.swift) 编进原有的 `JobsOrderedFinderMenu.app`。Finder 在前台且本次右键菜单有可用分组时，扩展用固定请求唤醒这个无窗口宿主，不传路径或操作参数。宿主只接收 Finder 进程的左键按下和抬起，核对插件标识、组名、父组和实际子菜单。命中后拦截这一对事件，菜单保持展开。普通命令和系统菜单正常响应。不采集键盘输入，不记录点击，不添加登录项。关闭最外层菜单、切到其他应用或本次等待达到 120 秒时退出。

**启用与关闭**　先在 Finder 对「Jobs自定义右键菜单.app」显示包内容，在 `Contents/Applications` 找到 `JobsOrderedFinderMenu.app`。进入「系统设置 → 隐私与安全 → 系统与 App 保护覆盖」（本机 macOS 27.3）。添加这个内置宿主后点「选取 App」，再点「无项目」下方的「＋」，按 ⌘⇧G 输入 `/System/Library/CoreServices/Finder.app`，选中「访达」并完成。旧版系统可在[辅助功能权限页](https://support.apple.com/zh-cn/guide/mac-help/mh43185/mac)查找该宿主。关闭授权后仍可悬停展开。重签或更新后如系统重新要求授权，请核对内置宿主。右键时不会弹出授权框。[验收记录](../../../.项目相关报告/右键菜单顺序资产盘点.md#finder-groups)

## 三、<span id="工程、文件与设备入口">工程、文件与设备入口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

单选 Android、Flutter 或鸿蒙项目根文件夹时，[模拟器操作](../../【MacOS】桌面模拟器与文件显示工具/README.md#project-simulators)按新建与修复两个类别显示在右键主菜单。项目入口和桌面入口共用功能开关。

右键文件或文件夹时，隐藏属性菜单按目标当前隐藏标记显示「隐藏所选项目」或「显示所选项目」。

[导出 Mermaid 图](<../../【MacOS】导出 Mermaid 图/README.md>) 仅在系统桌面背景和全为 Markdown 文档的选中项中显示。支持此功能的协调器带有 `JobsSupportsMermaidExport` 标记，旧版协调器仍由独立扩展提供这项菜单。

## 四、<span id="仓库与文件夹操作">仓库与文件夹操作</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[项目工具](<../../【MacOS】IDE 项目工具 ／ Git操作/README.md>)只生成一个「🌿 Git操作」子菜单。[⏫ 仅push](../../【MacOS】仅push/README.md)和[🪆 加入父仓库](../../【MacOS】加入父仓库/README.md)默认依次排在「commit+push」之后，限选中工作树根文件夹或其侧边栏目标。本层没有有效的 `.git` 目录或指针文件时，这两项隐藏。升级旧版默认排序时，「拉取 Git 到最新」后依次为「仅add」「add+commit」「add+commit+push」「commit+push」「仅push」「加入父仓库」。已自定义排序时保留原有项目的相对顺序，并补入缺失的新项。

单选本层没有 `.git` 文件或目录的普通文件夹时，按安装和启用情况依次提供三个一级菜单，[🌱 新建Git本地仓并同步](../../【MacOS】新建Git本地仓并同步/README.md)、[🐙 仅创建GitHub远程仓库](../../【MacOS】仅创建GitHub远程仓库/README.md)及[🚀 创建GitHub仓库并同步](../../【MacOS】创建GitHub仓库并同步/README.md)。它们属于新建操作，各自由 `JobsSupportsGitInitializer`、`JobsSupportsGitHubCreator` 和 `JobsSupportsGitHubSync` 协调，避免独立入口重复显示。

[🧰 配置 Git 过滤器](<../../【MacOS】配置 Git 过滤器/README.md>) 默认紧随三个建仓入口，适用于单选普通文件夹或工作树根目录。协调器通过 `JobsSupportsGitFilter` 接管这项一级菜单。读取已保存的旧顺序时，若含 `github-init-push` 且缺少 `git-filter`，在其后补入新项。已有的自定义顺序保持不变。

[📖 打开 README.md](<../../【MacOS】打开 README.md/README.md>) 排在「复制绝对路径」之前，只检查目标文件夹直属的 `README.md`。带有 `JobsSupportsReadmeOpener` 标记的协调器接管这项菜单，旧版协调器仍由独立扩展提供入口。

[🏠 打开项目官网](../../【MacOS】打开项目官网/README.md) 默认紧跟「打开 README.md」。旧顺序中缺少 `project-website` 时，在 `open-readme` 后补入，保留用户手动调整的位置。协调器带有 `JobsSupportsProjectWebsite` 时独立扩展让出入口，避免重复显示。

选中 Finder 替身时，扩展解析实际文件或文件夹，并把解析结果交给各功能筛选菜单。点击时再次核对真实目标，替身改指向后需重新打开菜单。

在 Finder 中挂载时间胶囊等网络共享后，进入实际共享文件夹。右键空白处可用「新建文件…」等背景菜单，右键文件或文件夹可用「复制绝对路径」等适用操作。联合扩展在启动、挂载、推出或宗卷改名时更新登记，各功能沿用既有开关与目标校验。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
