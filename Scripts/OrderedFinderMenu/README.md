# Finder 固定顺序菜单

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、本地构建与验签](#build)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

联合 App 通过一个 FinderSync 扩展按固定顺序展示 Jobs 的自定义菜单。各功能仍由各自的宿主执行。右键普通文件时，扩展读取当前执行位，并按已安装功能显示「添加执行权限」或「移除执行权限」。

右键文件或文件夹时，隐藏属性菜单按目标当前隐藏标记显示「隐藏所选项目」或「显示所选项目」。

[导出 Mermaid 图](<../../【MacOS】导出 Mermaid 图/README.md>) 仅在系统桌面背景和全为 Markdown 文档的选中项中显示。支持此功能的协调器带有 `JobsSupportsMermaidExport` 标记，旧版协调器仍由独立扩展提供这项菜单。

[📖 打开 README.md](<../../【MacOS】打开 README.md/README.md>) 排在「复制绝对路径」之前，只检查目标文件夹直属的 `README.md`。带有 `JobsSupportsReadmeOpener` 标记的协调器接管这项菜单，旧版协调器仍由独立扩展提供入口。

选中 Finder 替身时，扩展解析实际文件或文件夹，并把解析结果交给各功能筛选菜单。点击时再次核对真实目标，替身改指向后需重新打开菜单。

在 Finder 中挂载时间胶囊等网络共享后，进入实际共享文件夹。右键空白处可用「新建文件…」等背景菜单，右键文件或文件夹可用「复制绝对路径」等适用操作。联合扩展在启动、挂载、推出或宗卷改名时更新登记，各功能沿用既有开关与目标校验。

## 一、<span id="build">本地构建与验签</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在当前目录运行以下命令。构建依赖 [**Xcode**](https://developer.apple.com/xcode/) 的 macOS SDK 和命令行工具。暂存目录必须存在，使用解析过符号链接的绝对路径。

```shell
stage="$(mktemp -d "${TMPDIR:-/tmp}/jobs-ordered-finder.XXXXXXXX")" &&
stage="$(cd "$stage" && pwd -P)" &&
/bin/zsh ./PackageOrderedFinderMenu.zsh "$stage" &&
/usr/bin/codesign --verify --deep --strict "$stage/JobsOrderedFinderMenu.app"
```

- [打包入口](./PackageOrderedFinderMenu.zsh)在暂存目录生成经过本机临时签名的 `JobsOrderedFinderMenu.app`，内含 arm64 和 x86_64 两种架构的 FinderSync 扩展。编译诊断和验签结果写入当前终端。
- [构建程序](./BuildOrderedFinderMenu.swift)从源码根目录的 `【MacOS】<面板中文名>/Jobs*.xcodeproj` 读取各 FinderSync target 的编译清单，并生成固定顺序的注册表。工程读取失败时，日志包含模块名和实际尝试读取的 `project.pbxproj` 路径。[菜单主类](./OrderedFinderMenu.swift)合并菜单并把点击派发给对应功能。
- 联合管理器负责安装、登记及回滚。此处的构建命令只操作暂存目录，可用于独立验签。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
