# 🪆 加入父仓库 · 终端脚本

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、确认目标](#flow)
- [二、核对登记结果](#scope)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：18（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

右键 `工作区/组件/工具`，选择「🌿 Git操作 → 🪆 加入父仓库」。[终端脚本](./【MacOS】AddToParent.zsh) 只登记所选的 `工具` 仓库。需要 macOS、[**Git**](https://git-scm.com/) 和系统 [**zsh**](https://www.zsh.org/)。[安装与卸载](../../README.md)

## 一、<span id="flow">确认目标</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 实际目录 | 操作结果 |
| --- | --- |
| `工作区` 为最近的上层仓库 | 核对父仓、路径 `组件/工具` 和子仓提交，直接回车登记。非空输入重新等待，Ctrl+C 或结束输入取消 |
| `组件` 也有独立仓库 | 只加入 `组件`，不修改 `工作区` |
| 上层没有仓库 | 只询问将 `组件` 初始化为父仓并加入。回车默认否，输入 `y`、`yes`（不分大小写）或 `是` 才继续 |
| 已有清单条目和子模块指针 | 保留已有记录，即使子仓又有新提交也不更新指针 |

直接运行时从本目录传入所选仓库根的绝对路径。请在交互终端执行，确认后会实际写入。

```shell
/bin/zsh -f ./【MacOS】AddToParent.zsh "$HOME/工作区/组件/工具"
```

## 二、<span id="scope">核对登记结果</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

- 子仓须有提交。优先使用 `origin` 或唯一其他远端。缺少安全且明确的克隆地址时，可手填 HTTPS、SSH 或本地绝对路径，空回车取消。输入仅用于父仓。本地路径供本机使用，换机前请核对可访问性。
- 例如父仓为 `https://host.example/team/main.git`，子仓为 `https://host.example/team/toolkit.git`，两侧各只有这一条线路时，示例清单采用 `path = 组件/工具` 和 `url = ../toolkit.git`。仓名取自地址。多线路或跨组织保留明确地址。脚本不联网验证提交可达性。
- 保留无关暂存，只增补 `.gitmodules` 和指向子仓当前提交的 `160000` 记录。初始化本地子模块，普通独立仓库通过 `git submodule absorbgitdirs` 归集元数据。链接工作树、存在下级子模块或共享对象库等情况保留原位置。
- 父仓已跟踪该目录、存在删除或忽略规则、清单有未暂存改动、锁冲突或身份变化时停止。终端显示临时日志和父仓 Git 目录内的 `JobsGitParent.*` 备份位置。已完成的步骤会保留。可在父仓运行 `git diff --cached --submodule` 核对范围，用户自行决定是否提交。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
