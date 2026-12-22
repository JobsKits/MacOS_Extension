# 🧰 配置 Git 过滤器

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、过滤器做什么](#usage)
- [二、选择目标与启用](#scope)
- [三、管理与日志](#management)
- [四、隔离验证](#tests)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：20（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

在 Finder 里右键单个项目文件夹，选择「🧰 配置 Git 过滤器」。终端显示目标和配置范围。首屏直接回车开始检查。检测到已有预置文件、受控属性或本仓生效的同名驱动时，再输入大写 `YES` 并回车才覆盖本工具的配置。直接回车、其它输入、`Ctrl+C` 或结束输入均取消。大小写及首尾空格严格区分。已识别的旧版转换工具会升级到随包版本，LF 与 CRLF 换行差异不影响识别。遇到冲突配置仍会停止。若提示“无法识别现有转换工具”，请保留原文件，按日志中的路径和 SHA-256 核对来源。

## 一、<span id="usage">过滤器做什么</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

- 整文件暂存时，把 [**Markdown**](https://markdown.cn) 文档中独占一行的 `[toc]` 转成默认收起的章节目录。检出或拉取实际写入文件时还原标签。单独推送只发送已有提交。
- 暂存与检出时，按本地标签形态更新前言中已有的「当前总行数」。空行、以 `#` 开头的行和代码围栏行不计，代码正文计入。仅有统计栏的文档会保持无目录。
- 仅对所选目录本层配置。此操作不初始化仓库、不暂存、不提交、不推送，也不修改全局或父仓配置。

## 二、<span id="scope">选择目标与启用</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

支持单选真实文件夹及侧边栏文件夹。Finder 替身按真实目标处理。排除文件、多选、空白处、符号链接、系统根目录和 `.git` 元数据目录。需要 [**Git**](https://git-scm.com/) 和 [**Node.js**](https://nodejs.org/) 20 或更高版本。

| 所选文件夹 | 执行结果 |
| --- | --- |
| 已有本仓 | 扫描范围包含 `.github/` 中的 Markdown。建仓后按 Git 跟踪范围更新属性和清单，保留已跟踪文档，剔除被忽略且未跟踪的报告等路径，保留本地文件。更新根 `.gitattributes` 的精确路径和 `.jobs-markdown-toc/`，安装本仓驱动，核验本地标签与行数。发生属性或配置冲突时按终端提示检查。 |
| 未建仓或仅位于父仓内 | 只预置过滤器文件。手动 `git init` 后，在首次 `git add` 前再次选择本项。右键「新建Git本地仓并同步」「创建GitHub仓库并同步」会在首次暂存前处理。 |
| 没有符合条件的文档和现有清单 | 显示未匹配，不写入过滤器文件。 |

首次发布要审查并整文件暂存清单内全部文档、根 `.gitattributes` 与完整工具目录，再用 `node .jobs-markdown-toc/MarkdownToc.mjs check` 核对原始暂存内容。旧提交保持原样。详见[过滤器命令和恢复说明](./Scripts/【MacOS】ConfigureGitFilter.zsh/MarkdownToc/README.md)。

## 三、<span id="management">管理与日志</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

在 macOS 12 或更高版本、已安装完整 Xcode 的机器上使用[总面板](../【MacOS】🧩管理Finder扩展.command)的「Git 工具」或[单项管理器](<./【MacOS】管理配置 Git 过滤器Finder扩展.command>)。勾选本项，选择「安装 / 更新」或「卸载」。点击执行前可关闭取消。默认装入「应用程序」中的 `Jobs自定义右键菜单.app`。若选择构建目录，请保留对应构建产物。卸载菜单后保留项目中配置的过滤器。

功能标识为 `git-filter`。管理日志保存在系统临时目录的 `JobsGitFilterManage.log`。配置日志路径 `JobsGitFilter.*` 在终端显示。运行时使用本次点击的脚本与工具副本，终端退出时清理该次临时启动文件。详见[脚本说明](./Scripts/README.md)。

## 四、<span id="tests">隔离验证</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

在临时目录构建[宿主和 Finder 扩展](./JobsGitFilter.xcodeproj)，检查签名和三份随包资源。从非工程目录执行[终端脚本](./Scripts/【MacOS】ConfigureGitFilter.zsh/README.md)，核对未建仓预置、本仓启用、取消、目标替换与父仓保全。真实安装、Finder 登记和实机菜单点击另行验收。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
