# 项目官网右键菜单隔离测试

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行方式](#run)
- [二、验证范围](#scope)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：13（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[测试入口](./ProjectWebsiteTests.rb)在临时目录编译[独立与联合菜单测试](../ProjectWebsiteTests.swift)，验证[打开项目官网](../../【MacOS】打开项目官网/README.md)的菜单显示、首页选择、单包管理和远程探测。测试不安装扩展、不重启 Finder、不开浏览器、不联网，结束后清理临时仓库与编译产物。

## 一、<span id="run">运行方式</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

需要 [**macOS**](https://www.apple.com/macos/)、[**Xcode**](https://developer.apple.com/xcode/) 的 `xcrun swiftc`、[**Ruby**](https://www.ruby-lang.org/) 与 [**Minitest**](https://github.com/minitest/minitest)、系统 [**zsh**](https://www.zsh.org/) 和 [**Git**](https://git-scm.com/)。在本目录运行，任一断言失败时返回非零。

```shell
ruby ./ProjectWebsiteTests.rb
```

## 二、<span id="scope">验证范围</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

- 菜单层覆盖空目录仍显示、隐藏首页优先、普通首页回退、非 Git 目录、文件夹替身、多选、包、符号链接、侧边栏和容器空白处。校验路径往返、替换后的旧请求及本地默认、远程与取消按钮。用最小应用包和独立可执行文件分别验证选择框、错误提示的随包图标和系统地球图标回退。
- 独立管理面板只允许 `project-website`，验证安装和卸载范围、默认安装位置及十种语言标题。临时移除 GUI 启动入口，不启动管理操作。
- [地址解析](../../【MacOS】打开项目官网/Scripts/【MacOS】ResolveProjectWebsite.zsh/README.md)使用真实临时仓库，覆盖普通站、账户站、分支站、父站托管、`portal`、子目录汇总页、组件别名及中文路径。验证子目录不会继承上级站点，忽略跨仓、跨账户和链接形式的说明文档，拒绝冲突或非法地址。
- [网络与读取错误测试](../ProjectWebsiteNetworkTests.swift)模拟八种响应及重试结果，检查成功、404、跳转、非 HTML、超时和服务不可用时的处理。同时检查读取工作树超时和权限错误的提示。
- 只将脚本副本中的 [**curl**](https://curl.se/) 替换成本地程序。核对 `--resolve-only` 不发请求，默认模式的请求地址、HTTPS HEAD、限时、离线和非 HTML 响应符合预期。真实网络、桌面点击和系统权限需另验。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
