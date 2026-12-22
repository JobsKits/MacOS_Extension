# 新建 iOS 模拟器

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

在前端项目运行时选择新建 iOS 模拟器。创建成功后，宿主按设备标识继续运行。

## 一、<span id="usage">使用方法</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本目录运行 [`【MacOS】CreateIOSSimulator.zsh`](./【MacOS】CreateIOSSimulator.zsh)。

```shell
/bin/zsh "./【MacOS】CreateIOSSimulator.zsh" --help
```

使用 `--check` 只读检查本机型号和 Runtime。创建时不传选项，按提示选择 iPhone 或 iPad 型号、已安装的 iOS Runtime 与名称。

## 二、<span id="scope">依赖与影响范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

依赖 macOS 的 zsh、完整的 Xcode、xcrun 和 simctl。需要先在 Xcode 中安装兼容的 iOS Runtime。

确认后会新增并启动模拟器，不下载 Runtime。按 Control + C 可中止，已经创建的设备会保留。

[返回前端工具说明](../../../README.md)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
