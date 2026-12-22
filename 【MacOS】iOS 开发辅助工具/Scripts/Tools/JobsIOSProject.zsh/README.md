# `JobsIOSProject.zsh`

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、调用与验证](#integration)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：11（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

为原生 iOS 项目运行与打包提供 [**Xcode**](https://developer.apple.com/xcode/) 工程、Scheme 选择及应用产物定位。

## 一、<span id="integration">调用与验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

由 [Terminal 分发器](../【MacOS】DispatchIOSTools.zsh/README.md)调用。按传入的文件夹识别工程，结合 Xcode 当前可用清单和工程 Target 筛选 App Scheme。显式 Scheme 按 Run 目标识别，自动 Scheme 按同名 App Target 识别。

选择器仅显示项目目录内 App 的可运行 Scheme。依赖、测试和扩展 Scheme 被过滤，构建仍使用已选 Workspace 及其依赖。没有可用 App Scheme 时，终端提示检查 Xcode 的 Run 目标并结束。

在本目录只检查 Shell 语法时，执行以下命令。

```shell
/bin/zsh -n "./JobsIOSProject.zsh"
```

具体入口、依赖和设备行为见[工具包说明](../../../README.md#native-workflow)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
