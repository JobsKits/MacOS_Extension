# 编程语言 Finder 管理脚本

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、入口分工](#entry)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：11（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

从[公开管理入口](../【MacOS】管理编程语言开发辅助工具Finder扩展.command)进入。完整工程使用[总面板](../../Scripts/README.md)，范围限 Rust、Java、Go、C++、C、Ruby、Python。单独分发请保留[本包](../README.md)的全部文件。

## 一、<span id="entry">入口分工</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 入口 | 用途 |
| --- | --- |
| [管理器](./【MacOS】ManageLanguageTools.zsh/README.md) | 本地独立安装和按动作卸载。与总管理器共用一份开关和互斥锁。 |
| [部署库](./【MacOS】AppDeployment.zsh/README.md) | 校验宿主和扩展身份，管理部署、注册及回滚。 |
| [命令脚本](../Support/【MacOS】JobsLanguageTools.sh/README.md) | 在右键执行时按动作体检、构建、测试或运行工程。 |

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
