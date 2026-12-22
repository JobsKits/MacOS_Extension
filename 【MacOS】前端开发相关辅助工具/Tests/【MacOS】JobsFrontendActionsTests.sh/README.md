# 前端命令隔离回归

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

验证前端命令分派、项目复核、模拟器脚本定位、RN 平台配置、依赖快照与清理范围。

## 一、<span id="usage">使用方法</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本目录运行 [`【MacOS】JobsFrontendActionsTests.sh`](./【MacOS】JobsFrontendActionsTests.sh)。

```shell
/bin/zsh "./【MacOS】JobsFrontendActionsTests.sh"
```

需要 macOS 的 zsh、Git、Node.js 及系统命令行工具。测试从自身位置查找 [业务脚本](../../Support/【MacOS】JobsFrontendTools.sh/README.md)，可从任意工作目录用完整路径启动。

## 二、<span id="scope">依赖与影响范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在临时工程中替换包管理器、SDK 和设备命令，覆盖新旧资源布局。仅对临时工程执行写入、快照还原和清理，退出时删除临时目录。

通过时打印夹具成功信息并返回 0。失败时输出具体场景并返回非零。按 Control + C 可中止。

[返回前端工具说明](../../README.md)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
