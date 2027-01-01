# 检查项目的远程官网

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、选择站点](#resolution)
- [二、检查响应](#probe)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：16（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

在[打开项目官网](../../README.md)中选择「远程官网」后，[配套应用](../../JobsProjectWebsite/ProjectWebsiteResolver/ProjectWebsiteResolver.swift)使用 `/bin/zsh -f` 调用[检查脚本](./【MacOS】ResolveProjectWebsite.zsh)，传入所选目录的绝对路径及 `--resolve-only`。脚本只解析 [**GitHub Pages**](https://pages.github.com/) 地址，由配套应用检查网络并打开浏览器。无法确定地址时脚本不输出网址，退出码非零。

## 一、<span id="resolution">选择站点</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

1. 先确定当前目录所属的 [**Git**](https://git-scm.com/) 工作树。读取 [**GitHub**](https://github.com) 拉取和推送地址，同一项目只算一次。忽略其他托管平台。
2. 只查所选目录自己的 `README.md`。多个有效声明冲突时停止。仓库根目录识别「官网」「项目官网」「浏览官网」「仓库名 官网」及「Pages 目标地址」，支持 `/仓库名/portal/`、`/仓库名/分支/` 和 `/父站/仓库名/`。
3. 子目录的链接必须属于同账户、同仓库，并与当前目录或组件相符。例如 `JobsModules` 的「汇总官网」、`JobsBlock@Pods` 的「组件官网」以及 `JobsByGradle` 的「Pages 发布路径」。如果当前目录直接发布在仓库站点根路径，须明确标有本目录名，如「OS@Extension 官网」。没有相符的声明就停止，不沿用上级官网。
4. 只有工作树根目录在没有匹配声明时才依次检查 `origin`、`GitHub`、所有远端，使用首个仅含一个候选项目的范围。普通项目生成 `https://账户.github.io/仓库名/`，仓库名与域名相同的用户站或组织站使用域名根路径。

## 二、<span id="probe">检查响应</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

从 Finder 运行时，配套应用为每次脚本调用设置 15 秒上限。脚本返回 `4` 表示无法读取工作树，应用会提示检查目录权限与仓库状态。

应用通过临时 `URLSession` 发送 HTTPS GET，收到响应头即停止读取，不使用已保存的凭据或 Cookie。仅在连接失败或收到 HTTP 408、429、500、502、503、504 时，用下面的 HEAD 检查复核一次，地址必须一致。404、跳转及非 HTML 响应直接报告网址和原因。

单独执行时，若仅传入一个绝对目录，脚本通过系统 [**curl**](https://curl.se/) 向候选地址发送 HTTPS HEAD 请求，连接限时 4 秒，总计最多 8 秒。只有 HTTP 200 且内容类型为 `text/html` 时才返回地址。不跟随跳转，不输出克隆地址，不改仓库。

从当前脚本目录运行以下示例，可在不联网的情况下检查语法，并解析所在仓库的候选网址。命令输出只说明地址已确定，线上可用性需另验。

```shell
/bin/zsh -n './【MacOS】ResolveProjectWebsite.zsh'
/bin/zsh -f './【MacOS】ResolveProjectWebsite.zsh' "$(git rev-parse --show-toplevel)" --resolve-only
```

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
