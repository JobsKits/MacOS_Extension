# 首次提交与远端同步脚本

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、执行与退出](#run)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：14（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[【MacOS】InitializeGitRepository.zsh](./【MacOS】InitializeGitRepository.zsh) 接收单个普通文件夹的绝对路径。

## 一、<span id="run">执行与退出</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

日常使用[右键菜单](../../README.md#usage)。也可在本目录的交互终端运行，示例路径需换成实际目标。

```shell
/bin/zsh -f ./【MacOS】InitializeGitRepository.zsh "$HOME/Documents/我的项目"
```

需要系统 zsh、Git 和可用的提交身份。首屏空回车后复核目录，排他创建 `.git`。首次暂存普通文件、根 `.gitignore` 和 `.github/` 中未被忽略的文件。无内容则停止。核对摘要后填写提交说明和分支，默认 `first commit`、`main`。

暂存前先检查 Markdown 目录标签和前言行数，按需用 Node.js 启用本仓过滤器。命中过滤器规则时，另加根 `.gitattributes` 与 `.jobs-markdown-toc/` 中的转换工具、清单及说明。工作区和提交使用同一份属性与清单，只登记实际纳入的文档。其余顶层隐藏项和忽略项继续排除。校验暂存内容失败时停止，不提交、不推送。[过滤器命令与恢复](./MarkdownToc/README.md)

GitHub HTTPS 地址带或不带 `.git` 均可。远端地址通过格式检查和 `git ls-remote` 验证后才可确认，空值和失败均重问。按 `←` 返回重填，空回车保存 `origin` 并设置上游，非空只保存。推送前复核目录、提交、分支和推送地址。仅推送所选分支。推送成功后显示仓库网页并询问「是否打开远端？」。直接回车用默认浏览器打开，输入任意字符再回车跳过。跳过或打开失败不影响已完成的推送。

**推送失败时**，直接回车重试一次。再次失败仍可回车，不限次数。输入任意字符再回车、按 `Ctrl+C` 或结束输入即可停止。每次推送前复核仓库、原提交、分支和目标地址，发生变化立即停止。重试不会重复建仓、暂存、提交或强推。

先显示提交快照已核对的文件数、总数及百分比，再显示 Git 写入对象数和百分比、累计数据量及写入速率。写入速率可能包含本地缓冲，不能用来推算公网带宽。Git 以对象打包传输，同一文件可能对应多个版本，不同文件也可能共享内容。文件检查完成或写入到 100% 时仍需等待远端确认。未收到采样时显示「未采样」，用实际字节和时间算出的均速单独标明。

正常完成或跳过同步返回 0，输入结束或 `Ctrl+C` 返回 130，其他错误返回非零。已完成的操作保留。日志使用 `${TMPDIR:-/tmp}/JobsGitInitializer.XXXXXXXX` 的独立临时文件，记录进度及目标，推送诊断对凭据类信息和 URL 做脱敏。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
