# `JobsIOSDevices.zsh`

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

为原生 iOS 项目提供终端设备选择、模拟器创建和运行。

## 一、<span id="integration">调用与验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

由 [Terminal 分发器](../【MacOS】DispatchIOSTools.zsh/README.md)加载。通过本机 [**Xcode**](https://developer.apple.com/xcode/) 工具读取连接真机和可用模拟器，以设备标识绑定构建、安装与启动。选择前对 [**fzf**](https://github.com/junegunn/fzf) 做实际运行检查。

新建模拟器时，候选中省去「取消本轮」。按 `Esc` 或 `Ctrl+C` 取消，子层可按 `←` 返回。

在本目录只检查 Shell 语法时，执行以下命令。

```shell
/bin/zsh -n "./JobsIOSDevices.zsh"
```

具体入口、依赖和设备行为见[工具包说明](../../../README.md#native-workflow)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
