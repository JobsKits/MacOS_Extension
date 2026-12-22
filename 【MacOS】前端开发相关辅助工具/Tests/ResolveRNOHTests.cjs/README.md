# 鸿蒙版本选择回归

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

使用 Node.js 和工程已有的 semver 离线验证选版算法。版本元数据由测试提供，不安装依赖。

## 一、<span id="usage">使用与验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本目录指定能解析 semver 的 RN 工程，省略路径时从当前目录解析。

```sh
node ResolveRNOHTests.cjs "/path/to/project"
```

覆盖稳定标签、版本排序、RN 约束、原生 SDK、两端发布交集、预发布及废弃版本。断言失败返回非零。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
