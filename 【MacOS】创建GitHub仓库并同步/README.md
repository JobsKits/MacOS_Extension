# 🚀 创建GitHub仓库并同步

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、菜单范围和准备](#scope)
- [二、在终端创建仓库](#usage)
- [三、安装与卸载](#management)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：18（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

要把本地项目上传到一个全新的 GitHub 仓库，右键目标文件夹选「🚀 创建GitHub仓库并同步」。远端由菜单创建，无需粘贴地址。

## 一、<span id="scope">菜单范围和准备</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

仅当单选文件夹本层不存在 `.git` 文件、目录或链接时显示。父仓库内的普通子目录也可使用。排除文件、多选、空白处和 Git 元数据目录。点击后先看目标路径，直接回车开始。按 `Ctrl+C` 取消，保留已完成的操作。

需要 [**GitHub CLI**](https://cli.github.com/) 和有建仓权限的 github.com 登录账号。可先用 `gh auth status --hostname github.com` 检查登录，未登录时执行 `gh auth login --hostname github.com`。终端用 [**gh api**](https://cli.github.com/manual/gh_api) 读取当前账号，再调用 [**GitHub 创建仓库接口**](https://docs.github.com/en/rest/repos/repos#create-a-repository-for-the-authenticated-user)。新仓库固定为个人**公开仓库（Public）**，不自动创建 README。推送后，任何人都能查看提交的内容。即使跳过推送，刚创建的空仓库仍然公开。

## 二、<span id="usage">在终端创建仓库</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

终端显示当前账号、公开可见性和所选文件夹名。例如选中 `JobsIM`，在「GitHub 仓库名」处直接回车就创建 `JobsIM`。也可输入新名称后回车创建。支持 1 至 100 个英文字母、数字、点、下划线或短横线，不能是 `.`、`..` 或以 `.git` 结尾。文件夹名无效时须手填。仅输入空格、名称非法或重名时会重新询问，输入结束会停止。仅当返回的仓库地址符合预期且确认是公开仓库时才继续。遇到权限、限流或结果不确定时停止，请先核对账号下的实际仓库，避免重复创建。

创建成功后先打印网页地址。再使用本机 Git 初始化。首次暂存普通文件、根 `.gitignore` 和 `.github/` 中未被忽略的文件。检查清单避免提交密钥。输入提交说明和分支名，直接回车分别使用 `first commit`、`main`。终端把新仓库 HTTPS 克隆地址保存为 `origin`。

暂存前先检查 Markdown 目录标签和前言行数，按需用 Node.js 启用本仓过滤器。命中过滤器规则时，另加根 `.gitattributes` 与 `.jobs-markdown-toc/` 中的转换工具、清单及说明。工作区和提交使用同一份属性与清单，只登记实际纳入的文档。其余顶层隐藏项和忽略项继续排除。校验暂存内容失败时停止，不提交、不推送。[过滤器命令与恢复](./Scripts/【MacOS】CreateAndSyncGitHub.zsh/MarkdownToc/README.md)

**推送失败时**，直接回车重试一次。再次失败仍可回车，不限次数。输入任意字符再回车、按 `Ctrl+C` 或结束输入即可停止。每次推送前复核仓库、原提交、分支和目标地址，发生变化立即停止。重试不会重复建仓、暂存、提交或强推。

「是否同步」直接回车执行推送并设置上游，输入任意字符再回车仅保存远端。推送成功后显示仓库网页并询问「是否打开远端？」。直接回车用默认浏览器打开，输入任意字符再回车跳过。跳过或打开失败不影响已完成的推送。若本地没有可提交文件，或 Git 身份未配置，新建的远程仓库仍然保留。已完成首次提交和远端设置时，可以用[仅push](../【MacOS】仅push/README.md)重试。

先显示提交快照已核对的文件数、总数及百分比，再显示 Git 写入对象数和百分比、累计数据量及写入速率。写入速率可能包含本地缓冲，不能用来推算公网带宽。Git 以对象打包传输，同一文件可能对应多个版本，不同文件也可能共享内容。文件检查完成或写入到 100% 时仍需等待远端确认。未收到采样时显示「未采样」，用实际字节和时间算出的均速单独标明。

出现 `Empty reply from server` 时先核对远端分支是否已更新，再检查网络及 Git 代理。读取远端成功也不能保证写入必然成功。脚本保留已经完成的操作，不自动强推、重建或删除仓库。

## 三、<span id="management">安装与卸载</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

在 macOS 12 及以上、已安装完整 Xcode 的机器上打开[总面板](../【MacOS】🧩管理Finder扩展.command)的「Git 工具」或[单项管理器](./【MacOS】管理创建GitHub仓库并同步Finder扩展.command)，选择「安装 / 更新」或「卸载」。未执行前关闭窗口可取消。默认装入「应用程序」中的 `Jobs自定义右键菜单.app`。使用构建目录时请保留相应的构建产物。卸载仅处理所选安装位置的模块，不删除仓库。

单项管理日志在系统临时目录的 `JobsGitHubSyncManage.log`。业务日志路径 `JobsGitHubSync.*` 在终端显示。入口标识 `github-init-push`，详见[脚本说明](./Scripts/README.md)和[隔离回归](../Tests/GitInitializerScriptTests.rb/README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
