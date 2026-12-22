# <span id="前言">前端开发辅助工具独立管理</span>

## 🔥 前言

> 当前总行数：5（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

通过功能目录的 [管理入口](../../【MacOS】管理前端开发辅助工具Finder扩展.command) 安装或卸载。单独复制到别处时保留 `JobsFrontendTools.xcodeproj`、`Scripts`、源码和 `Support`。独立管理器使用包内构建位置，并在刷新 Finder 后检查安装登记。应用程序模式由完整仓库的总管理面板提供。回车取消操作，脚本输出保留在当前终端。

## 一、<span id="功能选择与部署模块">功能选择与部署模块</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在终端选择安装或卸载后，输入 `rn-configure` 可同时管理[一键配置 RN 项目](../../README.md#rn-setup)和原「配置开发环境」入口。拉取依赖、运行项目等动作仍可单独选择。配置窗口由[构建脚本](../【MacOS】BuildRNSetupWindow.zsh/README.md)随宿主一起打包。

部署模块按脚本所在位置查找，支持中文路径及未设置语言环境的启动方式。模块缺失或为链接时，日志会给出查找的完整路径，当前安装或卸载停止。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
