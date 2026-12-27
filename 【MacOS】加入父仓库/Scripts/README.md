# 加入父仓库的脚本入口

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行与部署](#scripts)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：8（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[单项入口](../【MacOS】管理加入父仓库Finder扩展.command)只管理 `git-add-to-parent`。安装完成后右键工作树根目录，选择「🌿 Git操作 → 🪆 加入父仓库」。已有父仓时核对后按回车确认。没有父仓时回车取消，输入 `y`、`yes` 或 `是` 才创建直属上级仓库。

## 一、<span id="scripts">运行与部署</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[管理脚本](./【MacOS】ManageExtension.zsh/README.md)委托[统一宿主](<../../【MacOS】IDE 项目工具 ／ Git操作/README.md>)管理本项。[部署支持](./【MacOS】AppDeployment.zsh/README.md)和[随包管理资源](./【MacOS】联合App管理.zsh/README.md)用于安装、更新与卸载。

Finder 点击后，宿主把[子模块脚本](./【MacOS】AddToParent.zsh/README.md)和目录身份交给终端。操作只在本地执行。地址选择、确认、清单备份和日志见[使用说明](../README.md#usage)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
