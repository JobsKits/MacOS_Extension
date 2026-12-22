# 新建鸿蒙模拟器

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

使用 DevEco Emulator 创建 Harmony 模拟器。前端工具在设备选择和环境准备阶段共用此脚本。

## 一、<span id="usage">使用方法</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本目录运行 [`【MacOS】CreateHarmonySimulator.zsh`](./【MacOS】CreateHarmonySimulator.zsh)。

```shell
/bin/zsh "./【MacOS】CreateHarmonySimulator.zsh" --help
```

`--check` 只核对本机环境。`--tools-only` 只准备运行工具。创建时使用 `--create`，选择设备类型和可用的 Release 镜像，确认名称与许可。

## 二、<span id="scope">依赖与影响范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

依赖 macOS 上的 zsh、DevEco 命令行工具及 Emulator。工具或镜像缺失时可在交互确认后下载。

创建会写入当前账号的模拟器目录。与运行流程联动时会返回设备身份。按 Control + C 可中止，保留已经安装的工具及镜像。

[返回前端工具说明](../../../README.md)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
