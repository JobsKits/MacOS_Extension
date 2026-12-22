# RN Android 依赖解析回归

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、使用与验证](#usage)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：9（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

用临时工程模拟 Gradle 本地缓存、网络和代理。仅需要 macOS 自带的 zsh 及命令行工具，不联网，不安装 SDK。

## 一、<span id="usage">使用与验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

从当前目录执行以下命令。

```sh
/bin/zsh ./【MacOS】RNGradleResolution.zsh
```

测试覆盖命中缓存、联网补齐、显式代理优先、连续断线恢复、取消、鉴权和证书错误，以及 Gradle 退出码为零但依赖仍缺失的情况。成功返回 0，失败时打印场景并返回非零。退出时清理测试目录。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
