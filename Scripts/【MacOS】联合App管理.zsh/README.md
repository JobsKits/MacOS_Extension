# <span id="前言">联合 App 内置管理资源</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、管理资源与边界](#jobs-toc-heading-2)
- [二、生成资源快照同步](#jobs-toc-heading-3)
- [三、隔离验证](#jobs-toc-heading-4)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：15（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

> [【MacOS】联合App管理.zsh](./【MacOS】联合App管理.zsh) 是部署流程调用的函数库，为 `Jobs自定义右键菜单.app` 装配管理资源。打开联合 App 默认进入「应用程序」路线的卸载面板；源码目录移走后仍能管理已装功能。此函数库不构建、不登记、不卸载扩展。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、管理资源与边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

调用 `jobs_prepare_combined_manager_resources 容器绝对路径`。仅接受名称 `Jobs自定义右键菜单.app`、固定身份 `com.jobs.finderextensions.manager` 且无链接跳转的容器，先在同卷暂存，再替换 `Contents/Resources/ManagerRoot`；准备失败保留原管理目录。

全仓部署带入 25 个实际安装单元的管理脚本与部署库。`git-init`、`github-create`、`github-init-push`、`git-filter` 分别使用独立宿主。「配置 Git 过滤器」由 `JobsGitFilter` 承载。`git-push` 归入 `JobsProjectTools` 的单项开关。单包部署只带入本包，并合并保留其它已安装单元的管理文件。不会复制业务 `Tools`、工程源码或开发机路径。资源入口 `Contents/Resources/ManageInstalledExtensions.zsh` 从自身位置定位；原生面板编译缓存写到用户的 `Library/Caches/JobsFinderExtensions/Management`，不修改 App 内文件。缺少工程源码时安装 / 更新会明确失败，卸载不要求工程源码。

[编程语言工具](../../【MacOS】编程语言开发辅助工具/README.md)由 `JobsLanguageTools` 一个安装单元承载，使用独立的 `ManageLanguageTools.zsh` 处理按动作卸载。根管理入口和内置面板都读取 `feature-order.conf` 的组内偏好，详见[面板操作](../README.md)。

**面板偏好：** 内置管理面板右上角同样提供“跟随系统 / 黑夜 / 白天 / 液态玻璃”和“简体中文 / 繁体中文 / 藏文 / 英文 / 日文 / 法文 / 西班牙文 / 德文 / 俄罗斯文 / 韩文 / 跟随系统”，默认跟随系统，选择即时生效并保存在当前用户偏好中，与源码总面板和随包面板共用。主题和语言下拉入口紧凑显示，当前文字居中；窄窗无法与标题同排时，工具组移至标题下一行并保持右对齐。主题跟随原生系统外观；系统语言在区域变化通知或窗口重新激活时重新读取。切换保留功能勾选、执行任务和已有日志；后台工具原始日志保留原文。 功能卡片可拖动排序或跨列移动并保存布局，按十八个分组的内容高度分为两列；与源码及随包面板共用布局偏好。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、生成资源快照同步 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

`Resources/RootWorker.txt`、`PanelSource.txt`、`GuiBootstrap.txt` 是标准根管理器、面板和启动支持库的文本快照，不另行维护业务逻辑。每次标准源变更后刷新对应快照，再将完整同名函数库包同步到功能包；应在标准源最终修改后检查逐字节一致，不能把旧快照反向覆盖标准源。

核对以下源文件后，从 Mac 仓库根目录执行。该命令覆盖有差异的自有分发快照和引导库。清单来自[测试寻址模块](../../Tests/SourceLayoutHelper.rb/README.md)，遇到缺失的文件或链接时停止，业务脚本不依赖此模块。

```shell
ruby -r ./Tests/SourceLayoutHelper.rb/SourceLayoutHelper.rb -e 'JobsSourceLayout.each_panel_resource { |src, dst| FileUtils.copy_file(src, dst) unless FileUtils.compare_file(src, dst) }'
```

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、隔离验证 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

[CombinedManagerResourcesTests.rb](../../Tests/CombinedManagerResourcesTests.rb/CombinedManagerResourcesTests.rb) 使用临时伪 App 与假 GUI 缓存，覆盖完整装配、单包合并、源码移走后入口和缓存定位、链接 / 非自有容器拒绝及失败保留旧资源；不打开真实面板、不执行安装、清理或系统登记。


**面板生命周期等待：** 私有管理快照在本次会话导出JOBS_FINDER_GUI_WAIT=1，由GUI引导器通过LaunchServices独立启动面板并等待其真正退出；随后才清理当前快照。普通公开App启动壳可及时退出，同时保留卸载自身后继续执行与查看日志所需资源。纯同步调用的stdout／退出码不变，不把open已派发视为后台安装完成。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
