# 独立包的窗口编译脚本

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：7（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[编译脚本](./【MacOS】BuildSetupWindow.zsh)供上层 [RN 窗口构建入口](../../../README.md)调用。独立构建时从同包读取[窗口源码](../Tools/SetupProjectWindow.swift)，在临时目录编译、合并目标架构并签名。上层脚本将产物打包为 `Support/JobsRNSetup`。

本文件夹内的脚本来自公共源。修改公共源后按[同步说明](../../../README.md#sync)更新并校验副本。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
