# 前端工程命令入口

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、使用方法](#usage)
- [二、依赖与影响范围](#scope)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：12（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

对选中的 [React Native](https://reactnative.dev/)、Android、鸿蒙、Web 或 uni-app 工程执行单项操作。日常可直接使用对应的 Finder 右键菜单。

## 一、<span id="usage">使用方法</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本目录运行 [`【MacOS】JobsFrontendTools.sh`](./【MacOS】JobsFrontendTools.sh)。

```shell
/bin/zsh "./【MacOS】JobsFrontendTools.sh" --help
```

在此目录查看帮助后，根据工程类型传入动作和完整项目路径。例如 `/bin/zsh ./【MacOS】JobsFrontendTools.sh web doctor "/路径/站点"` 会复核项目类型并体检工具链。RN 配置窗口调用 `rn setup`，可选平台由窗口传入。

## 二、<span id="scope">依赖与影响范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

依赖 macOS 自带的 zsh、plutil 和 Perl。根据所选项目使用 Node.js、包管理器、Android SDK、Xcode 或 DevEco 工具。请保留整个 [Support 目录](../)，其中包含鸿蒙清单解析、版本选择和模拟器创建脚本。

配置、运行和构建可能下载依赖、执行项目脚本或写入构建目录。导入、升级和清理另行确认。只处理可信工程，按 Control + C 可中断，已完成的更改会保留。

[返回前端工具说明](../../README.md)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
