# Git 建仓与工作树脚本隔离回归

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行](#test)
- [二、推送失败后重试](#retry)
- [三、已有工作树的操作](#worktree)
- [四、其他检查](#other-tests)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：30（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[GitInitializerScriptTests.rb](./GitInitializerScriptTests.rb) 在伪终端里运行建仓、暂存、提交、推送、配置远端和过滤器脚本。需要 macOS、[**Git**](https://git-scm.com/)、[**fzf**](https://formulae.brew.sh/formula/fzf)、[**zsh**](https://www.zsh.org/)、[**Ruby**](https://www.ruby-lang.org/)、Minitest、PTY 和 [**Node.js**](https://nodejs.org/)。测试替身用 [**jq**](https://jqlang.org/) 筛选模拟回执。

## 一、<span id="test">运行</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

在本目录执行，失败时返回非零。

```shell
ruby ./GitInitializerScriptTests.rb
```

测试自建临时主目录、嵌套工作树和裸仓，结束后清理。只允许 Git 文件协议，使用本地替身模拟 [**GitHub**](https://github.com/) 登录和建仓接口，浏览器替身记录打开的地址。菜单测试另见[功能说明](../../【MacOS】新建Git本地仓并同步/README.md#tests)。

## 二、<span id="retry">推送失败后重试</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

- [新建Git本地仓并同步](../../【MacOS】新建Git本地仓并同步/Scripts/【MacOS】InitializeGitRepository.zsh/README.md)、[创建GitHub仓库并同步](../../【MacOS】创建GitHub仓库并同步/README.md)和[仅push](../../【MacOS】仅push/README.md)都模拟连续两次连接 443 端口超时。每次失败后单独按回车，第三次推送到本地裸仓，核对提交、目标分支和上游。重试不重复建仓或提交，成功后只询问一次是否打开网页。
- 「仅push」先模拟两次远程查询失败，回车重试查询后使用真实 fzf 选择非当前分支。推送失败后只重试推送，不重新查询或切换分支。
- 核对非空输入、`Ctrl+C`、输入结束和粘贴多余回车。等待重试时改变目标或提交，脚本应停止。不同历史的拒绝推送不得变成强制覆盖。

## 三、<span id="worktree">已有工作树的操作</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

通过 `JOBS_GIT_ACTION` 选择[同一份脚本](../../【MacOS】仅push/Scripts/【MacOS】PushGitRepository.zsh/README.md)。真实暂存、提交和推送均在临时目录内完成，浏览器与剪贴板使用替身。

```mermaid
flowchart TD
  A["创建临时工作树和裸仓"] --> B{"选择操作"}
  B -->|仅add| C["核对隐藏项、删除和忽略项，确认没有新提交"]
  B -->|add+commit| D["核对中文与特殊字符"]
  B -->|add+commit+push| E["空说明提交，回车推送，超时后回车重试"]
  B -->|commit+push| F["核对原暂存区、空提交与指定上游"]
  B -->|打开或复制| G["粘贴地址或回车确认建仓"]
  G --> H["检查 origin 及网页或剪贴板替身"]
  E --> I["核对提交次数与远端内容"]
  F --> I
```

组合推送检查三种中断情况。缺少远端时在暂存前停止，等待提交说明时暂存区变化则拒绝提交，提交后跳过推送会保留本地提交。首次配置远端覆盖取消、包含凭据的地址、公开性回执不一致和输入期间其他进程写入远端，检查既有配置不被覆盖。菜单层验证见[启动器测试](../README.md#git-push-tests)。

## 四、<span id="other-tests">其他检查</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

- [仅创建GitHub远程仓库](../../【MacOS】仅创建GitHub远程仓库/README.md)和建仓同步流程覆盖文件夹名默认值、手填名称、空格、无效地址、左键重填、暂存范围、跳过与取消。
- 两个独立 GitHub 建仓入口必须发送 `private=false` 和 `auto_init=false`。测试用脚本传给 `gh --jq` 的表达式筛选回执，只有 `private` 为布尔值 `false`、`visibility` 为 `public` 且地址与预期一致时才继续。私有仓库、字段缺失、类型错误或可见性矛盾时停止，核对未重复建仓、未初始化本地仓库、未打开网页。
- 「仅push」还验证无远程分支、工作树指针、HTTP 断线和进度显示。推送成功后单独确认打开网页，测试非空跳过、输入结束、地址脱敏、多个目标和浏览器启动失败。
- 两条本地建仓流程分别验证新发现和已预置的 `.github/Distribution/README.md`，检查折叠目录和有效行数转换。首次提交保留 `.gitignore`、`.github/` 和过滤器文件，排除其他顶层隐藏项及被忽略的文件。
- 预置清单含被忽略的报告时，检查报告仍在本地、远端清单与属性均未登记报告，原有自定义属性保留，工作树没有残留差异。[配置 Git 过滤器](<../../【MacOS】配置 Git 过滤器/README.md>)验证预置、覆盖确认和取消。
- 默认检查 LF 和 CRLF 换行、未知工具拒绝执行及原配置和索引保全。运行前可将 `JOBS_TEST_MARKDOWN_TOC` 设为已核实的旧版 `MarkdownToc.mjs` 路径。测试只读取样本，在临时仓库用两种换行分别验证 `YES` 后的升级。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
