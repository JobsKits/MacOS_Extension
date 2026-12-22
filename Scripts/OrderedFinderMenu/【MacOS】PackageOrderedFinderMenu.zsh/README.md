# 【MacOS】PackageOrderedFinderMenu.zsh

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、只在临时目录验证](#build)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：9（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[构建脚本](./【MacOS】PackageOrderedFinderMenu.zsh)由总管理器调用，生成已签名的 `JobsOrderedFinderMenu.app`。需要 macOS、zsh、Xcode 的 Swift 编译器、lipo 与 codesign。沿用[固定菜单源码](../README.md)及其上级仓库，单独搬走此目录无法编译。

## <span id="build">一、只在临时目录验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

从脚本所在目录执行。唯一参数为已存在、无链接且不包含同名 App 的暂存目录绝对路径。

```shell
stage="$(mktemp -d)" && /bin/zsh ./【MacOS】PackageOrderedFinderMenu.zsh "$(cd "$stage" && pwd -P)"
```

扩展与宿主同时包含 Apple Silicon 和 Intel 架构。诊断写到调用终端或面板日志，编译或验签失败返回非零状态。入口只构建与签名，不会安装、登记或重启 Finder。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
