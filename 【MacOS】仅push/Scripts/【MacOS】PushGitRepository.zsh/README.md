# 仅推送已有分支

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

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

[【MacOS】PushGitRepository.zsh](./【MacOS】PushGitRepository.zsh) 在交互终端接收一个工作树根目录的绝对路径。

## 一、<span id="run">执行与退出</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

下列示例确认选择后会实际推送。

```shell
/bin/zsh -f ./【MacOS】PushGitRepository.zsh "$HOME/Documents/我的项目"
```

依赖 Git 和 fzf。回车后复核目录与仓库身份，再查询 `origin`。仅在远端无分支时接受新名称。用完整的 `refs/heads/分支名:refs/heads/分支名` 指定同名源和目标，避免标签同名或前导加号改变含义。左键返回，Ctrl+C 取消。成功返回 0，取消返回 130，失败返回非零。详见[日志与排查](../../README.md#usage)。

查询 `origin` 失败时，直接回车只重试查询。查询成功前不会当成空仓库处理。

**推送失败时**，直接回车重试一次。再次失败仍可回车，不限次数。输入任意字符再回车、按 `Ctrl+C` 或结束输入即可停止。每次推送前复核仓库、原提交、分支和目标地址，发生变化立即停止。重试不会重复建仓、暂存、提交或强推。无需重新选分支。

推送成功后显示仓库网页并询问「是否打开远端？」。直接回车用默认浏览器打开，输入任意字符再回车跳过。跳过或打开失败不影响已完成的推送。使用本次 `origin` 的推送地址，去掉凭据、查询参数、片段和末尾的 `.git`，SSH 地址转换为同主机的 HTTPS 网页。本地路径、多个推送地址或无法安全识别的地址跳过打开。

先显示提交快照已核对的文件数、总数及百分比，再显示 Git 写入对象数和百分比、累计数据量及写入速率。写入速率可能包含本地缓冲，不能用来推算公网带宽。Git 以对象打包传输，同一文件可能对应多个版本，不同文件也可能共享内容。文件检查完成或写入到 100% 时仍需等待远端确认。未收到采样时显示「未采样」，用实际字节和时间算出的均速单独标明。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
