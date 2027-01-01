# 🏠 打开项目官网

![Platform macOS](https://img.shields.io/badge/platform-macOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、选择范围](#scope)
- [二、安装和卸载](#management)
- [三、隔离验证](#tests)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：26（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

在 [**Finder**](https://support.apple.com/guide/mac-help/welcome/mac) 右键项目文件夹，选择「🏠 打开项目官网」。按回车用默认浏览器查看本地首页，点「远程官网」查看已部署的 [**GitHub Pages**](https://pages.github.com/)，按 Esc 取消。每次默认本地，不记住上次选择。选择窗口和错误提示共用[蓝色房屋与地球图标](./JobsProjectWebsite/Resource/ProjectWebsite.svg)，由宿主加载[多尺寸图标文件](./JobsProjectWebsite/Resource/ProjectWebsite.icns)。

| 项目目录中的内容 | 菜单与点击结果 |
| --- | --- |
| `.官网/index.html` 和 `官网/index.html` 同时存在 | 显示菜单，优先使用隐藏目录的首页 |
| `.官网/` 为空，`官网/index.html` 可用 | 显示菜单，使用后者 |
| 仅有空的 `官网/` 或 `.官网/` | 显示菜单，点击后直接结束，不联网、不打开浏览器 |
| 只有 `docs/官网/`、上级目录的官网、同名文件或目录符号链接 | 不显示菜单 |

## 一、<span id="scope">选择范围</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

- 支持右键单个普通文件夹、其 [**Finder**](https://support.apple.com/guide/mac-help/welcome/mac) 替身、侧边栏中的目录或文件夹内的空白处。文件、多选、应用包及桌面空白处不显示。
- [菜单](./JobsProjectWebsiteFinderSync/FinderSync.swift)只检查目标的直属目录。[配套应用](./JobsProjectWebsite/AppDelegate.swift)按顺序查找[有效首页](./Shared/ProjectWebsiteTarget/ProjectWebsiteTarget.swift)，排除目录、符号链接和替身。等待选择或远程检查时首页被移走或替换，请重新右键。
- 本地模式适用于普通文件夹，无需 [**Git**](https://git-scm.com/)。按系统默认浏览器打开文件，保留 HTML 文稿的原有编辑器关联。首次访问受保护目录时，[**macOS**](https://www.apple.com/macos/) 可能请求该目录的访问权限。
- 远程模式支持仓库根目录和独立发布的子目录。[地址检查](./Scripts/【MacOS】ResolveProjectWebsite.zsh/README.md)优先采用当前目录 README 中匹配的官网地址。子目录无需独立的 `.git`，但必须有自己的站点声明，不沿用上级官网。
- 读取仓库超过 15 秒会提示检查文件夹访问权限。若系统正在询问是否允许访问「文稿」，请先处理系统提示再重试。地址不明确、网络检查失败、重定向、404 或非 HTML 响应均不打开浏览器。已确定地址时，错误提示会列出网址和失败原因。

## 二、<span id="management">安装和卸载</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

1. 使用 macOS 12 或更高版本及完整的 [**Xcode**](https://developer.apple.com/xcode/)。保留整个功能目录，双击[管理入口](./【MacOS】管理打开项目官网Finder扩展.command)或同名 App。也可在总面板「文件与通用工具」勾选「打开项目官网」。
2. 选择位置并点击「安装 / 更新」。默认部署到 `/Applications/Jobs自定义右键菜单.app`，可选择本地构建目录。若系统要求授权，在系统设置中启用相应 Finder 扩展。操作前关窗即可取消。
3. 要移除菜单，在同一位置勾选本功能并点击「卸载」。卸载保留项目和官网文件。进度与结果见面板日志，独立后台日志位于系统临时目录的 `JobsProjectWebsiteManage.log`。

[随包脚本](./Scripts/README.md)支持独立安装，功能标识为 `project-website`。宿主 `JobsProjectWebsite.app` 携带 `JobsProjectWebsiteFinderSync.appex` 与远程检查脚本，处理完请求后自动退出。

## 三、<span id="tests">隔离验证</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

在功能目录中执行以下命令，仅检查入口路径和编译类型，不安装扩展。真实菜单显示、权限和默认浏览器需在安装后分别验证。

```shell
/bin/zsh './【MacOS】管理打开项目官网Finder扩展.app/Contents/MacOS/LaunchManager' --diagnose-paths
xcrun swiftc -typecheck -application-extension Shared/*/*.swift JobsProjectWebsiteFinderSync/FinderSync.swift
xcrun swiftc -typecheck Shared/*/*.swift JobsProjectWebsite/*.swift JobsProjectWebsite/*/*.swift
```

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
