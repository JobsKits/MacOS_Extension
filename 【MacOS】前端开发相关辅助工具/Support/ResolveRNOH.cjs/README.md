# ResolveRNOH.cjs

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

> 当前总行数：12（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

RN 一键配置的鸿蒙版本选择器。通过工程的 Node.js 和依赖读取 RN 版本、原生工程约束、npm 与 OHPM 的发行信息。Mac 和 Windows 使用相同的解析规则。

## 一、<span id="usage">使用与验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本目录执行以下只读检查，将路径换成已安装 JS 依赖的 RN 工程根目录。

```sh
node ResolveRNOH.cjs "/path/to/project" --select
```

- 工程需要 `semver`、`json5` 和唯一的 `harmony/` 或 `ohos/` 原生工程。模块依赖由 `oh-package.json5` 声明。
- 默认遵守工程声明的版本范围。私有工程可在 `package.json` 设置 `jobsRNOH.versionPolicy` 为 `highest-compatible-stable`，允许在当前 RN 版本线内前移直接锁定的适配器版本。仍核对稳定标签、RN peer、Node、SDK、覆盖规则和本地 HAR。
- 返回最高兼容稳定版。无匹配版本或缺少前置条件时返回 65。网络或执行错误会报告原因。
- 配置窗口确认后把版本号作为第二个参数。脚本重新检查版本，再调用工程包管理器和 OHPM 同步依赖。此步骤可能改写依赖清单、安装目录和锁文件，完成后复核两端版本。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
