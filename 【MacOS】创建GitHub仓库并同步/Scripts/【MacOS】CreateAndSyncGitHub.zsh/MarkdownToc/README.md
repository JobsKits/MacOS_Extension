# Markdown 目录与有效行数过滤器

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、安装和核对](#jobs-toc-heading-2)
- [二、检查、恢复和卸载](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：17（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

- 对含独占行 `[toc]` 的文档，整文件暂存时生成默认折叠的章节目录。检出或拉取实际写入文件时还原标签。普通推送只发送已有提交。
- 对前言已有「当前总行数」的文档，暂存和检出时按本地标签形态更新有效行数。空行、以 # 开头的行和代码围栏不计，代码正文计入。仅有统计栏的文档不会被加上目录。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、安装和核对</span><!-- jobs-toc:heading-end -->

需要 Git 和 Node.js。普通文件夹可先预置文件。建仓后，在第一次整文件暂存之前，从仓库根目录进入 `.jobs-markdown-toc` 执行下列命令。已配置本机精确远端条件驱动的仓库先查看状态，避免重复安装。

```sh
node ./MarkdownToc.mjs status
node ./MarkdownToc.mjs install
node ./MarkdownToc.mjs verify
node ./MarkdownToc.mjs preview
```

安装仅配置本仓，恢复工作区的本地标签和行数。首次提交须一并核对并整文件暂存清单中所有文档、根 `.gitattributes`、本目录的 `MarkdownToc.mjs`、`manifest.json` 和本说明。安装不自动暂存、提交或推送。日常只需整文件暂存改动的受控文档。新增或移动文档后重新核对清单与精确属性。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、检查、恢复和卸载</span><!-- jobs-toc:heading-end -->

- `node ./MarkdownToc.mjs check` 核对原始暂存版本。部分暂存可能导致正文和目录不一致。
- `node ./MarkdownToc.mjs restore` 将当前内容的自有目录块恢复为标签，保留手写正文。
- `node ./MarkdownToc.mjs uninstall` 根据安装记录撤销本仓驱动，保留共享配置和工具，工作区改为生成后的目录。不移除机器层的条件注册。
- 仓库配置不会随克隆自动安装。新机器请审查工具后安装一次。右键菜单使用的 `PrepareMarkdownToc.mjs` 仅随扩展分发，负责扫描、预置和首次建仓检查。

<a id="🔚" href="#前言">回到前言</a>
