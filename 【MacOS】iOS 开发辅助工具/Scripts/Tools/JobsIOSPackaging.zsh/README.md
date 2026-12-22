# `JobsIOSPackaging.zsh`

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

> 当前总行数：10（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

为原生 iOS 工程打包真机 `.ipa` 或模拟器 `.app.zip`。

## 一、<span id="integration">调用与验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

由 [Terminal 分发器](../【MacOS】DispatchIOSTools.zsh/README.md)加载。打包前选择具体目标设备和输出目录。真机沿用 [**Xcode**](https://developer.apple.com/xcode/) 工程签名配置与本机签名资源，导出后验证所选设备在描述文件中。模拟器包可解压并安装到兼容模拟器。直接回车将产物保存到系统桌面。成功后显示输出路径，失败时保留本轮临时构建目录供排查。

在本目录只检查 Shell 语法时，执行以下命令。

```shell
/bin/zsh -n "./JobsIOSPackaging.zsh"
```

具体入口、依赖和设备行为见[工具包说明](../../../README.md#native-workflow)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
