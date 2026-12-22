# 🚀 add+commit+push

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、操作流程](#usage)
- [二、安装与卸载](#manage)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：21（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

在 Finder 右键工作树文件夹，选择「🌿 Git操作 → 🚀 add+commit+push」。先暂存整个工作树中的新增、修改与删除，再输入提交说明，提交成功后询问是否推送。

## 一、<span id="usage">操作流程</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

```mermaid
flowchart TD
  S0["选择工作树目录"] --> S1["在终端核对仓库根目录"] --> S2["暂存整个工作树"] --> S3["输入提交说明或直接回车"] --> S4["提交暂存区"] --> Confirm{"是否推送到所示分支？"}
  Confirm -->|输入任意字符| Local["仅保留本地提交"]
  Confirm -->|直接回车| Push["推送本次提交"]
  Push -->|失败后按回车| Push
  Push -->|失败后输入任意字符| Local
  Push -->|成功| Done["可选打开远端"]
```

暂存时在仓库根目录执行 `git add -A -- .`，覆盖新增、修改和删除，含未被忽略的隐藏文件。

例如选中 `Example/Sources`，最近的仓库根为 `Example`，操作范围是整个 `Example`。选中独立子仓库时只处理子仓库。先检查终端显示的实际根目录和操作范围。`Ctrl+C` 可取消，已经完成的步骤会保留。

**提交说明**　输入文字后回车会使用这段说明。直接回车将说明留空。没有待提交变更时也允许创建空提交。

**推送确认**　运行前检查当前分支的上游，未设置上游时使用 `origin` 同名分支。提交成功后核对推送目标，直接回车推送，输入任意字符再回车仅保留本地提交。

**推送失败**　直接回车只重试推送，输入其他内容再回车停止。本地提交会保留，不重复暂存或提交。

## 二、<span id="manage">安装与卸载</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

需要 macOS 12 或更高版本、Xcode 和 Git。保留完整的 `MacOS@Extension` 目录，从[单项管理器](./【MacOS】管理add+commit+pushFinder扩展.command)或[总管理面板](../管理面板/README.md)的「Git 工具」勾选本项。点击「安装 / 更新」生效，关闭面板取消。卸载仅关闭 `git-add-commit-push`，保留其他菜单及仓库。

安装记录见面板日志，操作日志路径见终端。使用[项目工具宿主](<../【MacOS】IDE 项目工具 ／ Git操作/README.md>)及[随包脚本](./Scripts/README.md)。默认安装在「应用程序」中的联合 App，选择构建目录时请保留产物。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
