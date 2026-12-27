# Git 加入父仓库隔离回归

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行与范围](#usage)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：9（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[GitAddToParentTests.rb](./GitAddToParentTests.rb) 在独立临时主目录和伪终端中运行[加入父仓库脚本](../../【MacOS】加入父仓库/Scripts/【MacOS】AddToParent.zsh/README.md)，不安装扩展或访问线上服务。

## 一、<span id="usage">运行与范围</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

需要 macOS、[**Git**](https://git-scm.com/)、[**Ruby**](https://www.ruby-lang.org/)、Minitest、PTY 和系统 zsh。在本目录运行。

```shell
ruby ./GitAddToParentTests.rb
```

测试在临时目录创建仓库与提交，覆盖多层父仓、重复与连续登记、默认否、明确同意、结束输入、特殊路径、真实索引与子仓改动保留、地址选择、链接工作树、锁冲突及写入失败。结束时清理本次夹具，断言失败返回非零。Finder 菜单显示和目标身份另见[菜单测试](../GitPusherTests.swift)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
