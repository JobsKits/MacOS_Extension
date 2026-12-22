# 新建 Android 模拟器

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

在前端项目选择 Android 设备时，可从设备列表新建 AVD。宿主以 `--create` 调用此脚本，并读取本次创建的设备标识。

## 一、<span id="usage">使用方法</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本目录运行 [`【MacOS】CreateAndroidSimulator.zsh`](./【MacOS】CreateAndroidSimulator.zsh)。

```shell
/bin/zsh "./【MacOS】CreateAndroidSimulator.zsh" --help
```

使用 `--check` 检查工具链。需要创建时改用 `--create`，选择设备、系统映像与名称，核对后确认。

## 二、<span id="scope">依赖与影响范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

需要 macOS 的 zsh、Java、Android SDK 命令行工具和 Emulator。缺少组件时，交互流程可在确认后下载，许可需本人接受。

会增加 SDK 组件、映像及虚拟设备并启动模拟器。按 Control + C 可中止，不回滚已下载的文件。

[返回前端工具说明](../../../README.md)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
