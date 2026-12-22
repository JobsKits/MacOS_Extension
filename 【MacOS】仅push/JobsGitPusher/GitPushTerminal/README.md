# 仅push 终端启动器

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行边界](#lifecycle)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：8（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[GitPushTerminal.swift](./GitPushTerminal.swift) 由 [JobsProjectTools](<../../../【MacOS】IDE 项目工具 ／ Git操作/README.md>) 编译。入口是[Git操作 → 仅push](../../README.md)。

## 一、<span id="lifecycle">运行边界</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

宿主复制已打包脚本到本次专用临时目录。启动器只传本次目标、菜单标题和目录与仓库身份。脚本重新核实本层工作树，按用户选定的同名分支推送。推送成功后由业务脚本询问是否打开远端。启动器只在出错且未取消时保留结束提示。退出时清理临时启动脚本，保留独立日志和现有提交。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
