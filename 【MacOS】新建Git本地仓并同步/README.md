# 🌱 新建Git本地仓并同步

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、菜单出现的条件](#scope)
- [二、首次提交与同步](#usage)
- [三、安装与卸载](#management)
- [四、实现与隔离验证](#tests)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：37（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

在 [**Finder**](https://support.apple.com/guide/mac-help/welcome/mac) 中选中一个普通文件夹，右键选择「🌱 新建Git本地仓并同步」。终端会进入这个文件夹，创建本地仓库和首次提交，再按你的选择推送到已有远端。建议使用空的远程仓库。

## 一、<span id="scope">菜单出现的条件</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

- 只检查目标本层。已有 `.git` 目录、文件或链接时隐藏，包括工作树、子模块使用的指针文件。上级仓库不会阻止你单独给子文件夹建仓。
- 支持侧边栏的文件夹和指向普通文件夹的 Finder 替身。多选、文件、应用包、桌面和文件夹空白处、`.git` 元数据目录及其内部均不提供此项。
- 菜单位于右键主菜单。在终端按回车开始前，先确认显示的真实路径。若目录已更换或已经建仓，脚本停止。

## 二、<span id="usage">首次提交与同步</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 终端步骤 | 直接回车 | 其他输入 |
| --- | --- | --- |
| 开始 | 初始化并暂存下方列出的文件 | 留在首屏。按 `Ctrl+C` 退出 |
| 首次提交说明 | `first commit` | 使用输入的单行说明 |
| 远程分支名 | `main` | 如 `release/v1`，无效时重问。本地分支同步改名 |
| 远程仓库地址 | 继续询问 | 输入 HTTP、HTTPS 或 SSH 地址，验证可读后进入下一步 |
| 是否同步 | 保存 `origin` 并推送该分支，设置上游 | 输入任意字符再回车只保存 `origin`。按 `←` 重填地址 |
| 是否打开远端 | 推送成功后另按一次回车打开网页 | 输入任意字符再回车跳过，不影响上游设置 |

**提交前请看暂存摘要。** 首次暂存普通文件、根 `.gitignore` 和 `.github/` 中未被忽略的文件。顶层 `.env` 不纳入。普通子目录中的点文件可能被提交。发现密钥或不应上传的内容时按 `Ctrl+C`。

暂存前先检查 Markdown 目录标签和前言行数，按需用 Node.js 启用本仓过滤器。命中过滤器规则时，另加根 `.gitattributes` 与 `.jobs-markdown-toc/` 中的转换工具、清单及说明。工作区和提交使用同一份属性与清单，只登记实际纳入的文档。其余顶层隐藏项和忽略项继续排除。校验暂存内容失败时停止，不提交、不推送。[过滤器命令与恢复](./Scripts/【MacOS】InitializeGitRepository.zsh/MarkdownToc/README.md)

GitHub 可输入 `https://github.com/JobsKits/JobsRelayKits` 或 `https://github.com/JobsKits/JobsRelayKits.git`，校验和保存时统一为带一个 `.git` 的地址。也支持 `git@github.com:JobsKits/JobsRelayKits.git`。请使用自己有写权限的仓库。不要在地址里填密码、令牌或查询参数。地址为空、格式错误或无法读取时会继续询问。推送成功后可选择打开仓库网页，SSH 地址按同主机的 HTTPS 网页处理。

**中断或失败会保留已经完成的步骤。** 空目录或没有可暂存文件时只保留本地仓库。身份配置或提交钩子报错时请按 Git 的提示处理。远端拒绝推送时不会强推、自动合并或打开网页。已有 `.git` 后菜单会隐藏，可在该目录的终端查看 `git status`、`git remote -v` 和 `git branch -vv`。已经设置好 `origin` 时可用[Git操作 → 仅push](../【MacOS】仅push/README.md)重试。

**推送失败时**，直接回车重试一次。再次失败仍可回车，不限次数。输入任意字符再回车、按 `Ctrl+C` 或结束输入即可停止。每次推送前复核仓库、原提交、分支和目标地址，发生变化立即停止。重试不会重复建仓、暂存、提交或强推。

先显示提交快照已核对的文件数、总数及百分比，再显示 Git 写入对象数和百分比、累计数据量及写入速率。写入速率可能包含本地缓冲，不能用来推算公网带宽。Git 以对象打包传输，同一文件可能对应多个版本，不同文件也可能共享内容。文件检查完成或写入到 100% 时仍需等待远端确认。未收到采样时显示「未采样」，用实际字节和时间算出的均速单独标明。

出现 `Empty reply from server` 时先核对远端分支是否已更新，再检查网络及 Git 代理。读取远端成功也不能保证写入必然成功。脚本保留已经完成的操作，不自动强推、重建或删除仓库。

## 三、<span id="management">安装与卸载</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

使用 macOS 12 或以上系统和完整的 [**Xcode**](https://developer.apple.com/xcode/)。运行菜单需要可用的 [**Git**](https://git-scm.com/)、提交身份和远端访问权限。

1、保留整个功能目录。双击[管理入口](./【MacOS】管理新建Git本地仓并同步Finder扩展.command)或同名 App，也可在[总面板](../【MacOS】🧩管理Finder扩展.command)的「Git 工具」里勾选「新建Git本地仓并同步」。

2、点「安装 / 更新」，默认使用 `/Applications/Jobs自定义右键菜单.app`，也可选择本地构建目录。若系统询问，请启用对应 Finder 扩展。尚未执行时可关闭面板取消。单包后台日志在系统临时目录的 `JobsGitInitializerManage.log`。

3、选中对应安装位置的本项，点「卸载」可移除菜单。安装和卸载都不操作项目或远程仓库。日常建仓日志位于终端所示的 `JobsGitInitializer.*` 临时文件。

## 四、<span id="tests">实现与隔离验证</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[菜单](./JobsGitInitializerFinderSync/FinderSync.swift)和[宿主](./JobsGitInitializer/AppDelegate.swift)共用[目标判断](./Shared/GitInitTarget/GitInitTarget.swift)。[终端启动器](./JobsGitInitializer/GitInitTerminal/GitInitTerminal.swift)把本次脚本复制到私有临时目录，执行结束后清理。构建和脚本入口见[脚本说明](./Scripts/README.md)。

从完整平台仓库的根目录运行以下命令，使用临时目录、模拟浏览器和本地裸仓，无需安装扩展。

```shell
base='【MacOS】新建Git本地仓并同步'
tmp="$(mktemp -d)" &&
xcrun swiftc "$base"/Shared/*/*.swift "$base"/JobsGitInitializer/GitInitTerminal/GitInitTerminal.swift \
  "$base"/JobsGitInitializerFinderSync/FinderSync.swift Tests/GitInitializerTests.swift -o "$tmp/git-init-tests" &&
"$tmp/git-init-tests" &&
ruby Tests/GitInitializerScriptTests.rb/GitInitializerScriptTests.rb
```

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
