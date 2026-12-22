# Git 工作树操作与远端配置

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、仅推送已有分支](#run)
- [二、暂存、提交与推送](#commit)
- [三、首次配置远端](#origin)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：50（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[【MacOS】PushGitRepository.zsh](./【MacOS】PushGitRepository.zsh) 在交互终端接收一个工作树根目录的绝对路径。

## 一、<span id="run">仅推送已有分支</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

未传入 `JOBS_GIT_ACTION` 时默认执行「仅push」。下列示例确认选择后会实际推送。

```shell
/bin/zsh -f ./【MacOS】PushGitRepository.zsh "$HOME/Documents/我的项目"
```

依赖 Git 和 fzf。回车后复核目录与仓库身份，再查询 `origin`。仅在远端无分支时接受新名称。用完整的 `refs/heads/分支名:refs/heads/分支名` 指定同名源和目标，避免标签同名或前导加号改变含义。左键返回，Ctrl+C 取消。成功返回 0，取消返回 130，失败返回非零。详见[日志与排查](../../README.md#usage)。

查询 `origin` 失败时，直接回车只重试查询。查询成功前不会当成空仓库处理。

**推送失败时**，直接回车重试一次。再次失败仍可回车，不限次数。输入任意字符再回车、按 `Ctrl+C` 或结束输入即可停止。每次推送前复核仓库、原提交、分支和目标地址，发生变化立即停止。重试不会重复建仓、暂存、提交或强推。无需重新选分支。

推送成功后显示仓库网页并询问「是否打开远端？」。直接回车用默认浏览器打开，输入任意字符再回车跳过。跳过或打开失败不影响已完成的推送。使用本次 `origin` 的推送地址，去掉凭据、查询参数、片段和末尾的 `.git`，SSH 地址转换为同主机的 HTTPS 网页。本地路径、多个推送地址或无法安全识别的地址跳过打开。

先显示提交快照已核对的文件数、总数及百分比，再显示 Git 写入对象数和百分比、累计数据量及写入速率。写入速率可能包含本地缓冲，不能用来推算公网带宽。Git 以对象打包传输，同一文件可能对应多个版本，不同文件也可能共享内容。文件检查完成或写入到 100% 时仍需等待远端确认。未收到采样时显示「未采样」，用实际字节和时间算出的均速单独标明。

## 二、<span id="commit">暂存、提交与推送</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[终端启动器](../../JobsGitPusher/GitPushTerminal/README.md)将选中目录所属的最近工作树根传给脚本。先检查终端首屏的仓库和操作范围，再回车开始。合并、变基或拣选尚未结束，或存在未解决冲突时，先完成处理再操作。

| `JOBS_GIT_ACTION` | 菜单 | 范围 |
| --- | --- | --- |
| `git-add` | 仅add | 在根目录运行 `git add -A -- .`，显示暂存摘要后结束 |
| `git-add-commit` | add+commit | 暂存整个工作树并提交，保留在本地 |
| `git-add-commit-push` | add+commit+push | 暂存整个工作树并提交，再确认推送 |
| `git_empty_commit_push` | commit+push | 仅提交已有暂存区，再确认推送 |

整个工作树包括新增、修改和删除，也涵盖未被忽略的隐藏项。提交说明按输入原文使用，直接回车允许空说明，无变更时也允许空提交。涉及推送的组合先检查当前分支的上游，未设置时使用 `origin` 同名分支。等待输入时分支、提交或暂存区发生变化会停止。重试推送时只发送已核实的提交。

```mermaid
flowchart TD
  A["核对工作树与动作"] -->|带 add| B["暂存工作树"]
  B -->|仅add| C["显示摘要并结束"]
  B -->|含 commit| D["输入说明或直接回车留空"]
  A -->|commit+push 使用现有暂存区| D
  D --> E["核对暂存区并提交"]
  E -->|add+commit| L["保留本地提交"]
  E -->|含 push| F{"是否推送到所示分支？"}
  F -->|输入任意字符| L
  F -->|回车| P["推送"]
  P -->|失败后回车| P
  P -->|失败后取消| L
  P -->|成功| O["可选打开远端"]
```

## 三、<span id="origin">首次配置远端</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

「打开 Git 远程地址」和「复制 Git 远程地址」发现工作树没有远端时，分别以 `git_remote` 或 `git_remote_copier` 进入终端。可以粘贴 HTTPS 或 SSH 仓库地址。地址中不要包含令牌、密码、查询参数或片段。选择新建时需要已登录的 GitHub CLI。退出或取消不能撤销已经完成的建仓。

```mermaid
flowchart TD
  A["粘贴远程地址"] -->|有输入| B{"地址有效？"}
  B -->|否| A
  B -->|是| C["复核仓库仍无远端"]
  A -->|回车| D{"创建 GitHub 公开空仓库？"}
  D -->|输入任意字符| X["取消"]
  D -->|回车| E["输入仓库名，回车默认工作树根目录名"]
  E --> F["创建并核对公开仓库回执"]
  F --> C
  C -->|已出现远端| Y["停止并保留已有配置"]
  C -->|仍无远端| G["写入并核对 origin"]
  G -->|打开| H["打开仓库网页"]
  G -->|复制| I["复制 Git 地址"]
```

两条路径均不提交、不推送。脚本另见[隔离回归](../../../Tests/GitInitializerScriptTests.rb/README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
