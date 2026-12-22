# RN 项目配置窗口构建

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、同步独立包](#sync)
- [二、产物与验证](#package)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：12（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

安装或更新[前端开发辅助工具](../../README.md#rn-setup)时，[**Xcode**](https://developer.apple.com/xcode) 的 `Build RN Setup Window` 阶段会调用[构建脚本](./【MacOS】BuildRNSetupWindow.zsh)。这个阶段只编译和打包窗口，无需选择 RN 工程或安装 Flutter 工具。

## 一、<span id="sync">同步独立包</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

完整仓库以 [Flutter 工具的窗口源码](<../../../【MacOS】Flutter 工具/Scripts/Tools/SetupProjectWindow.swift>)为准。修改公共窗口、版本文件、构建脚本或终端资源后，在本目录执行以下命令。`--sync` 会覆盖[独立包镜像](./Resources/README.md)中的对应文件。`--check` 只逐个比对文件，发现差异时返回非零退出码。

```shell
/bin/zsh ./【MacOS】BuildRNSetupWindow.zsh --sync
/bin/zsh ./【MacOS】BuildRNSetupWindow.zsh --check
```

单独复制本功能目录后，构建直接使用镜像，无需执行同步命令。已安装的工具使用包内资源，更新镜像后重新构建才能加载改动。

## 二、<span id="package">产物与验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

宿主的 `Contents/Resources/Support` 中应有签名后的 `JobsRNSetup`、`SetupVersion.json`、`SetupGUIAssets` 和[前端脚本](../../Support/【MacOS】JobsFrontendTools.sh/README.md) `【MacOS】JobsFrontendTools.sh/【MacOS】JobsFrontendTools.sh`，旧包仍识别平铺的 `JobsFrontendTools.sh`。窗口以 `--project <工程路径> --tools <Support 路径> --rn` 启动，点击开始后在内嵌终端运行 `rn setup`。

[菜单测试](../../Tests/FrontendProjectTests.swift)检查安装开关和参数传递。实际安装后的菜单和真实项目配置另行验证。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
