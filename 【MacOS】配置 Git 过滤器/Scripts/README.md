# 配置 Git 过滤器的管理与执行脚本

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、管理脚本](#management)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：9（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

双击[管理入口](<../【MacOS】管理配置 Git 过滤器Finder扩展.command>)，勾选本项并安装或卸载。右键文件夹时才启动[过滤器脚本](./【MacOS】ConfigureGitFilter.zsh/README.md)。操作和取消方法见[使用说明](../README.md#usage)。

## 一、<span id="management">管理脚本</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

- [单包管理器](./【MacOS】ManageExtension.zsh/README.md)只管理 `git-filter`。独立分发时由[启动器](./【MacOS】FinderManagerGUI.zsh/README.md)编译[本包面板](./ManagementPanel.swift)。点击执行前可直接关闭窗口。
- 安装时通过 [Xcode 工程](../JobsGitFilter.xcodeproj/project.pbxproj) 构建宿主与 FinderSync，将过滤器脚本与 [MarkdownToc 工具](./【MacOS】ConfigureGitFilter.zsh/MarkdownToc/README.md)打入宿主资源。[部署库](./【MacOS】AppDeployment.zsh/README.md)核验身份和登记，[联合管理资源](./【MacOS】联合App管理.zsh/README.md)支持从联合 App 管理已装功能。
- 面板默认安装到「应用程序」，也可选择本地构建目录。选择本地时须保留 `work/DerivedData` 下使用中的宿主。单包管理日志在 `${TMPDIR:-/tmp}/JobsGitFilterManage.log`。卸载只处理所选位置的扩展和登记。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
