# PIF 解锁

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、入口与确认](#usage)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

用于原生 iOS/Xcode 工程持续出现「unable to initiate PIF transfer session (operation in progress?)」时，结束当前 GUI Xcode 的构建服务。Xcode 按需启动构建服务。服务可处理同一 Xcode 实例里的多个工作区，因此请先停止这个实例中的构建、测试和归档。该动作验证原服务是否退出，PIF 状态需重新执行原操作后确认。[Swift Build 架构](https://github.com/swiftlang/swift-build/blob/main/SwiftBuild.docc/Architecture/build-system-architecture.md) · [PIF 会话实现](https://github.com/swiftlang/swift-build/blob/main/Sources/SWBBuildService/Session.swift)

## 一、<span id="usage">入口与确认</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

Finder 只对单个可识别的原生 iOS/Xcode 工程目录提供此动作。脚本受调度器调用，也可在终端传入包含 `.xcodeproj` 或 `.xcworkspace` 的现有绝对目录供诊断。脚本优先采用 `DEVELOPER_DIR`，否则读取 `xcode-select -p`，并展示 Xcode、GUI 父进程、服务 PID 及其进程状态。进程状态无法证明 Xcode 中的任务已经停止。[Apple 命令行工具选择](https://developer.apple.com/documentation/xcode/configuring-command-line-tools-settings)

只有同一用户、同一 Xcode 应用内的已知构建服务可入选，服务必须是 GUI Xcode 的直接子进程。发现多个匹配服务或服务存在子进程即停止。核对上面列出的实际范围后，直接按回车确认。输入任意字符（包括空格）再回车、遇到 EOF 或按 `Ctrl+C` 均取消。确认后在系统临时目录生成独立日志，复核服务和父进程身份，仅发送一次 `SIGTERM`。退出核验失败时返回非零，建议保存工作并在 Xcode 中停止任务，必要时正常退出再打开 Xcode。项目文件、依赖、缓存、配置以及命令行 `xcodebuild` 服务均保留。

隔离回归使用替身进程表和真实伪终端验证用户、父进程、PID 重用、取消和超时，信号发送使用替身。[隔离测试](../../../Tests/UnlockXcodePIFTests.rb/UnlockXcodePIFTests.rb)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
