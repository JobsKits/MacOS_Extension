# 仅push 的脚本入口

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、安装与执行](#install)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：9（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

从[单项管理入口](../【MacOS】管理仅pushFinder扩展.command)启停 `git-push`。右键菜单通过 [JobsProjectTools](<../../【MacOS】IDE 项目工具 ／ Git操作/README.md>) 调用[推送脚本](./【MacOS】PushGitRepository.zsh/README.md)。

业务脚本也处理「仅add」「add+commit」「add+commit+push」「commit+push」及打开和复制地址时的首次远端配置。各入口独立勾选。组合操作提交后询问是否推送，回车同意，输入任意字符只保留本地提交。

## 一、<span id="install">安装与执行</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[单项管理器](./【MacOS】ManageExtension.zsh/README.md)选择现有聚合包的一个开关。[部署支持](./【MacOS】AppDeployment.zsh/README.md)与[联合管理资源](./【MacOS】联合App管理.zsh/README.md)负责部署和后续管理。运行条件、取消、日志和失败处理见[使用说明](../README.md#usage)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
