# 🚀 创建GitHub仓库并同步的终端脚本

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

> 当前总行数：16（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[【MacOS】CreateAndSyncGitHub.zsh](./【MacOS】CreateAndSyncGitHub.zsh) 接收一个真实文件夹的绝对路径，右键菜单由宿主向终端传入目标。

## 一、<span id="run">执行与退出</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

手动测试时请使用专用文件夹，执行会创建真实的 GitHub 仓库。

```shell
/bin/zsh -f ./【MacOS】CreateAndSyncGitHub.zsh "$HOME/Documents/我的项目"
```

需要 [**GitHub CLI**](https://cli.github.com/) 和有建仓权限的 github.com 登录账号。可先用 `gh auth status --hostname github.com` 检查登录，未登录时执行 `gh auth login --hostname github.com`。终端用 [**gh api**](https://cli.github.com/manual/gh_api) 读取当前账号，再调用 [**GitHub 创建仓库接口**](https://docs.github.com/en/rest/repos/repos#create-a-repository-for-the-authenticated-user)。新仓库固定为个人**公开仓库（Public）**，不自动创建 README。推送后，任何人都能查看提交的内容。即使跳过推送，刚创建的空仓库仍然公开。

终端显示当前账号、公开可见性和所选文件夹名。例如选中 `JobsIM`，在「GitHub 仓库名」处直接回车就创建 `JobsIM`。也可输入新名称后回车创建。支持 1 至 100 个英文字母、数字、点、下划线或短横线，不能是 `.`、`..` 或以 `.git` 结尾。文件夹名无效时须手填。仅输入空格、名称非法或重名时会重新询问，输入结束会停止。仅当返回的仓库地址符合预期且确认是公开仓库时才继续。遇到权限、限流或结果不确定时停止，请先核对账号下的实际仓库，避免重复创建。

创建成功后先打印网页地址。再使用本机 Git 初始化。首次暂存普通文件、根 `.gitignore` 和 `.github/` 中未被忽略的文件。检查清单避免提交密钥。输入提交说明和分支名，直接回车分别使用 `first commit`、`main`。终端把新仓库 HTTPS 克隆地址保存为 `origin`。

暂存前先检查 Markdown 目录标签和前言行数，按需用 Node.js 启用本仓过滤器。命中过滤器规则时，另加根 `.gitattributes` 与 `.jobs-markdown-toc/` 中的转换工具、清单及说明。工作区和提交使用同一份属性与清单，只登记实际纳入的文档。其余顶层隐藏项和忽略项继续排除。校验暂存内容失败时停止，不提交、不推送。[过滤器命令与恢复](./MarkdownToc/README.md)

**推送失败时**，直接回车重试一次。再次失败仍可回车，不限次数。输入任意字符再回车、按 `Ctrl+C` 或结束输入即可停止。每次推送前复核仓库、原提交、分支和目标地址，发生变化立即停止。重试不会重复建仓、暂存、提交或强推。

推送成功后显示仓库网页并询问「是否打开远端？」。直接回车用默认浏览器打开，输入任意字符再回车跳过。跳过或打开失败不影响已完成的推送。

正常完成返回 0，输入中断返回 130，失败返回非零。日志、取消和恢复方法见[功能说明](../../README.md#usage)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
