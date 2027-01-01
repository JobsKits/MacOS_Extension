# 【MacOS】ManageFinderExtensions.zsh

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行与依赖](#jobs-toc-heading-2)
- [二、边界、日志与兼容](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：21（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

启动预检按安装、卸载、清理分别检查工具。清理不要求重启 Finder 的命令。会话使用独立临时日志目录，自述和参数检查随本轮日志保留。固定菜单先查旧发布位置，再查[源脚本包](../OrderedFinderMenu/【MacOS】PackageOrderedFinderMenu.zsh/README.md)。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、运行与依赖 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

本功能内部 GUI 后台管理入口，解析操作、功能范围、安装位置和停止请求，执行面板已经确认的安装 / 更新、卸载或构建产物清理。公开入口仍是功能目录中的 `.command` 与同名 App。首次打开面板不执行业务，空选、取消和参数不合法时停止。

从上级公开管理入口打开面板，勾选本轮范围后点击安装 / 更新或卸载。“文件与通用工具”中的“更新开发环境（update）”对应 `environment-update` 与独立 [JobsEnvironmentUpdater](../../【MacOS】更新开发环境（update）/README.md)，只管理桌面菜单；实际升级须另在点击菜单后打开的 Terminal 中按原脚本确认。后台 `--non-interactive` 参数只用于已确认的管理流程，不作为绕过确认的公开入口。

「Git 工具」中，[新建Git本地仓并同步](../../【MacOS】新建Git本地仓并同步/README.md)、[仅创建GitHub远程仓库](../../【MacOS】仅创建GitHub远程仓库/README.md)和[创建GitHub仓库并同步](../../【MacOS】创建GitHub仓库并同步/README.md)分别使用 `git-init`、`github-create`、`github-init-push`，对应 `JobsGitInitializer`、`JobsGitHubCreator`、`JobsGitHubSync`。三者都有独立一级菜单，要求文件夹本层没有 `.git`。

[配置 Git 过滤器](<../../【MacOS】配置 Git 过滤器/README.md>) 使用独立开关 `git-filter` 和宿主 `JobsGitFilter`。单选普通目录或工作树根目录都能调用。未建仓只预置，已建仓则安装并核验本仓驱动。管理面板只管理菜单，卸载保留目标项目的配置。

[仅push](../../【MacOS】仅push/README.md)对应 `git-push`，[加入父仓库](../../【MacOS】加入父仓库/README.md)对应 `git-add-to-parent`。两项分别使用 `JobsProjectTools`，勾选后进入同一个「🌿 Git操作」子菜单。安装或卸载只管理该开关，保留其他已选功能。需要更新联合排序扩展时，从完整源码的总面板选择应用程序路线，再勾选所需功能。受限的 `--scope` 入口沿用当前协调器。

「仅add」对应 `git-add`、「add+commit」对应 `git-add-commit`、「add+commit+push」对应 `git-add-commit-push`、「commit+push」对应 `git_empty_commit_push`。四个开关均可单独勾选，更新和卸载保留同组其他选择。

[编程语言工具](../../【MacOS】编程语言开发辅助工具/README.md)的 52 项动作使用 `language-rust-run` 等标识。管理器按七个语言分组过滤范围，再归并到同一个 `JobsLanguageTools` 宿主。增量安装或卸载都保留未涉及的动作，管理过程中不运行用户项目。

「打开 README.md」对应独立安装单元 [JobsReadmeOpener](<../../【MacOS】打开 README.md/README.md>)，功能 ID 为 `open-readme`。安装和卸载只管理菜单。打开文档须在 Finder 里右键文件夹，选择「📖 打开 README.md」。

「打开项目官网」对应 [JobsProjectWebsite](../../【MacOS】打开项目官网/README.md)，功能 ID 为 `project-website`。安装或卸载该项不会改变「打开 README.md」的开关。

实际脚本：[./【MacOS】ManageFinderExtensions.zsh](./【MacOS】ManageFinderExtensions.zsh)；解释器为系统 `/bin/zsh`。资源以脚本位置解析，支持中文、空格和整体搬迁；不依赖启动工作目录。保留原功能的 Xcode / Swift、签名和系统权限要求，源码布局变更不代表已构建或安装。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、边界、日志与兼容 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

源码采用同名目录；发布 App、旧状态清单与联合管理器中的既有平铺资源名保持原协议。内部解析优先接受已发布平铺文件，再查找源码同名包装，拒绝链接替代的脚本。实际脚本路径和资源基准分别保留，不能以包装目录重建一个不存在的自身路径。

管理日志与逐项结果沿用上级面板及原脚本的路径；终端保护不写入日志。GUI worker 和支持库不增加重复阻塞确认。安装影响当前用户本功能的菜单与精确产物，卸载保留未选模块、源码和业务数据；运行前阅读上级功能说明。

在总面板卸载时可以点击「清除构建产物」，清理时也可以切换页签并勾选卸载项。清理和卸载各用独立任务、日志和计时，两项均结束后才可安装或更新。先启动的任务创建会话锁，两个后台通过 `JOBS_FINDER_CLEANUP_GATE` 使用同一把锁。卸载整轮持锁，清理取得锁后才显示「清理中」并复核部署状态。清理每处理完一个安装单元就释放锁，卸载可以在单元之间执行，避免校验与重签同一个联合 App 时相互干扰。安装结束时自动清理仍归本次安装管理。[隔离测试](../../Tests/DeploymentLocationPanelTests.rb/README.md)

重复卸载按叶状态区分：所选位置没有 App，或合法的明确配置证明所选功能已经关闭时，显示“未安装，无需卸载”，计入无需卸载而不增加成功数。共享 App 因其它功能保留时也逐叶判断；混合选择分别记录实际卸载与无需卸载。缺配置沿用原兼容判断，配置损坏、链接、路径异常或真实 worker 失败均不能冒充未安装。

验证范围为原解释器语法、隔离的源目录 / 发布目录寻址和受影响回归；未执行真实安装、卸载、登记、SDK 下载或构建。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
