# ⏫ 仅push

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、选择要推送的分支](#usage)
- [二、安装与卸载](#management)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：17（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本地已提交、最后一步推送中断时，右键仓库根目录，选择「🌿 Git操作 → ⏫ 仅push」。本项默认紧随「commit+push」。它不会重新建仓、暂存文件、创建空白提交或切换分支。

## 一、<span id="usage">选择要推送的分支</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

1、仅在工作树根目录提供。支持本层 `.git` 目录，也支持子模块或 linked worktree 的 `.git` 指针文件。外层仓库不会让普通子目录出现此项。不是有效工作树、没有 `origin` 或无法查询时会停止。

2、在终端核对目录，回车后用 `git ls-remote --heads origin` 查询实时分支。即使只有一个分支，也使用 [**fzf**](https://github.com/junegunn/fzf) 单选。↑/↓ 移动，回车推送，← 返回首屏，Esc 或 Ctrl+C 取消。远端确实没有分支时才询问名称，直接回车用 `main`。

3、例如选中 `main`，执行等效于 `git push -u origin main` 的操作。推送同名本地分支并设置其上游。没有同名本地分支时停止，不会把当前 HEAD 当成其他分支。Git 拒绝非快进时不会强推。

查询 `origin` 失败时，直接回车只重试查询。查询成功前不会当成空仓库处理。

**推送失败时**，直接回车重试一次。再次失败仍可回车，不限次数。输入任意字符再回车、按 `Ctrl+C` 或结束输入即可停止。每次推送前复核仓库、原提交、分支和目标地址，发生变化立即停止。重试不会重复建仓、暂存、提交或强推。无需重新选分支。

推送成功后显示仓库网页并询问「是否打开远端？」。直接回车用默认浏览器打开，输入任意字符再回车跳过。跳过或打开失败不影响已完成的推送。使用本次 `origin` 的推送地址，去掉凭据、查询参数、片段和末尾的 `.git`，SSH 地址转换为同主机的 HTTPS 网页。本地路径、多个推送地址或无法安全识别的地址跳过打开。

先显示提交快照已核对的文件数、总数及百分比，再显示 Git 写入对象数和百分比、累计数据量及写入速率。写入速率可能包含本地缓冲，不能用来推算公网带宽。Git 以对象打包传输，同一文件可能对应多个版本，不同文件也可能共享内容。文件检查完成或写入到 100% 时仍需等待远端确认。未收到采样时显示「未采样」，用实际字节和时间算出的均速单独标明。

出现 `Empty reply from server` 时先核对远端分支是否已更新，再检查网络及 Git 代理。读取远端成功也不能保证写入必然成功。脚本保留已经完成的操作，不自动强推、重建或删除仓库。

## 二、<span id="management">安装与卸载</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

需要 macOS 12 或以上、Xcode、Git 和 fzf。打开[总管理面板](../【MacOS】🧩管理Finder扩展.command)的「Git 工具」或[单项管理器](./【MacOS】管理仅pushFinder扩展.command)，选择「仅push」安装 / 更新或卸载。操作前关闭窗口可取消。默认使用应用程序中的联合 App，也可选构建目录，后者须保留使用中的产物。

`git-push` 由 [JobsProjectTools](<../【MacOS】IDE 项目工具 ／ Git操作/README.md>) 承载，保留完整平台仓库。卸载本项保留同组其他选项及工作树。安装日志看面板，业务日志在终端打印的系统临时文件 `JobsGitPusher.*`。详见[执行脚本](./Scripts/README.md)、[启动器](./JobsGitPusher/GitPushTerminal/README.md)和[回归测试](../Tests/GitInitializerScriptTests.rb/README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
