# 🧜 导出 Mermaid 图

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、使用入口](#launch)
- [二、安装与卸载](#manage)
- [三、实现与隔离验证](#verify)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

从 Markdown 中逐张导出完整的 Mermaid 图，长流程图也能保留全部内容。放大查看选 SVG，粘贴分享选 PNG，打印选 PDF。源文档保持原样。

## 一、<span id="launch">使用入口</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 在哪里开始 | 在新终端中的操作 |
| --- | --- |
| 系统桌面空白处右键 → 🧜 导出 Mermaid 图 | 输入或拖入一个或多个 Markdown 文件或目录。目录递归扫描。 |
| 选中一个或多个 `.md` 文件右键 → 🧜 导出 Mermaid 图 | 直接使用所选文档，跳过输入源文件。 |
| 双击[独立脚本](./Scripts/【MacOS】导出Mermaid图.command/【MacOS】导出Mermaid图.command) | 与桌面入口相同，可以单独运行。 |

扩展名忽略大小写。Finder 替身按真实目标判断，普通目录背景、侧边栏、混合选择和名为 `*.md` 的目录隐藏此项。

`.command` 检查依赖后，用 Node.js 运行同目录的 [`export.cjs`](./Scripts/【MacOS】导出Mermaid图.command/export.cjs)。它负责校验路径、提取 Markdown 中的 Mermaid 图、调用本机浏览器渲染并保存。来源留空、指定路径无效或整批找不到图时会反复询问。输出目录不可用时只重问保存位置。按 Ctrl+C 可停止。

输入或拖入一个输出文件夹，回车默认使用系统桌面。选择格式、主题及 PNG 倍率，核对目录后输入 `y` 开始。菜单中按 Esc 可取消。

本次只成功导出一个文件时直接保存在所选目录。多个文件放进同一个新建的 `Mermaid 导出` 子文件夹，包括一张图导出多种格式的情况。文件或文件夹重名时自动追加编号。首次使用按需下载本机渲染依赖，后续复用用户缓存。详见[命令行参数、依赖和输出规则](./Scripts/【MacOS】导出Mermaid图.command/README.md)。

## 二、<span id="manage">安装与卸载</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

1. 使用装有完整 [**Xcode**](https://developer.apple.com/xcode/) 的 macOS 12 或更高版本。保留本目录完整结构，双击[管理入口](./【MacOS】管理Mermaid导出Finder扩展.command)或旁边的同名 App，也可以在总管理面板「文件与通用工具」中勾选「导出 Mermaid 图」。
2. 安装时选定位置并确认「安装 / 更新」。默认将完整宿主及脚本装入 `/Applications/Jobs自定义右键菜单.app`，也可选择本地构建目录。仅打开面板不会安装，执行前可直接关闭。系统要求授权时，在系统设置中启用相应 Finder 扩展。
3. 同一位置选中本功能，确认「卸载」。仅处理当前功能及其登记，不删除原始文档、导出图片、项目源码和用户渲染缓存。终端执行中可用 Ctrl+C 停止，已写出的图保留。
4. 管理日志见面板及临时目录下的 `JobsMermaidExporterManage.log`（单包后台）。导出日志路径由终端显示。单包构建产物在 `work/DerivedData` 下，已安装宿主通过自身资源目录读取脚本，可以脱离源码运行。

## 三、<span id="verify">实现与隔离验证</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

功能 ID 是 `mermaid-export`。[菜单](./JobsMermaidExporterFinderSync/FinderSync.swift)在点击时复核选择，只唤起所属宿主。[请求](./Shared/MermaidTarget/MermaidTarget.swift)逐个传递文件路径，[终端入口](./JobsMermaidExporter/MermaidTerminal/MermaidTerminal.swift)为每次点击创建私有启动文件，启动即清理。安装不会自动运行导出工具。

在当前目录编译[隔离测试](./Tests/MermaidExportTests.swift)，用临时脚本验证菜单范围、多选、特殊文件名、失效请求和清理。测试不调用安装器，不打开 Terminal。

```zsh
stage="$(mktemp -d)" &&
  xcrun swiftc -D JOBS_ORDERED_FINDER_MENU Shared/*/*.swift \
    JobsMermaidExporterFinderSync/FinderSync.swift \
    JobsMermaidExporter/MermaidTerminal/MermaidTerminal.swift \
    Tests/MermaidExportTests.swift -o "$stage/MenuTests" &&
  "$stage/MenuTests"
```

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
