# 🧰 配置 Git 过滤器的终端脚本

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、执行与退出](#run)
- [二、资源和生命周期](#resources)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：15（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[【MacOS】ConfigureGitFilter.zsh](./【MacOS】ConfigureGitFilter.zsh) 接收一个真实文件夹的绝对路径。

## 一、<span id="run">执行与退出</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

右键目标由宿主传入。手动测试时，在本目录启动并选择专用测试项目。

```shell
/bin/zsh -f ./【MacOS】ConfigureGitFilter.zsh "$HOME/Documents/我的测试项目"
```

- 终端首屏列出目标目录、折叠目录与前言行数两种转换、日志和作用范围。首屏直接回车开始检查。检测到已有预置文件、受控属性或本仓生效的同名驱动时，再输入大写 `YES` 并回车才覆盖本工具的配置。直接回车、其它输入、`Ctrl+C` 或结束输入均取消。大小写及首尾空格严格区分。遇到来源不明的工具或冲突配置仍会停止。
- 转换器按 LF 换行比对随包内容和已核实旧版的 SHA-256。JobsSkills 目录与行数模板、SwiftUI 基准版可升级。未识别的版本只报告路径和摘要，原脚本不会被执行或覆盖。
- 使用当前可用的 Git 和 Node.js 20 及以上版本。执行前复核文件夹身份，调用随包的 [PrepareMarkdownToc.mjs](./MarkdownToc/PrepareMarkdownToc.mjs) 的 `probe` 模式检测已有配置，经确认后进入 `configure` 模式。已有本仓时安装本地驱动，未建仓只预置文件，不接管父仓。扫描范围包含 `.github/` 中的 Markdown。建仓后按 Git 跟踪范围更新属性和清单，保留已跟踪文档，剔除被忽略且未跟踪的报告等路径，保留本地文件。
- 整文件暂存将 `[toc]` 转成可折叠目录。检出或拉取落盘时还原标签。两步都按本地文档更新前言已有的有效行数。只配置过滤器不会替用户暂存、提交、推送或改写历史记录。详见[使用与撤销](./MarkdownToc/README.md)。
- 正常完成返回 0，取消与输入中断返回 130，失败返回非零。失败时查看终端显示的 `JobsGitFilter.*` 日志路径。脚本缺少资源时更新[独立扩展](../../README.md#management)。

## 二、<span id="resources">资源和生命周期</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[宿主启动器](../../JobsGitFilter/GitFilterTerminal/GitFilterTerminal.swift)把脚本和 `MarkdownToc/` 内的两个模块与说明复制至本次私有临时目录。终端使用该次副本，结束时只清理该批文件。手动运行时也要保留脚本旁的 `MarkdownToc/` 目录。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
