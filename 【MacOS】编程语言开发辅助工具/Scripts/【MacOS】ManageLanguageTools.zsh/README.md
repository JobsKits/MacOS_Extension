# 编程语言工具独立管理器

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、操作和参数](#usage)
- [二、配置和排查](#state)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：15（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[管理器](./【MacOS】ManageLanguageTools.zsh)由[单项入口](../../【MacOS】管理编程语言开发辅助工具Finder扩展.command)及联合 App 的卸载流程调用。管理器只维护扩展及菜单开关。具体语言命令见[业务说明](../../Support/【MacOS】JobsLanguageTools.sh/README.md)。

## 一、<span id="usage">操作和参数</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

独立分发时双击单项入口，先输入 `i` 或 `u`，再输入 `rust` 或 `rust-run,python-test`。任一步直接回车均取消。安装需要 [**Xcode**](https://developer.apple.com/xcode/)。安装成功会刷新 Finder，请先结束文件操作。安装到「应用程序」请从完整工程的总面板进入。

| 内部参数 | 取值与边界 |
| --- | --- |
| `--action` | `install` 或 `uninstall`。非交互调用还需 `--non-interactive`。 |
| `--features` | 逗号分隔的完整标识，如 `language-rust-check,language-go-test`。安装必填，卸载省略时覆盖本工具全部动作。 |
| `--install-location` | 独立安装使用 `build`，卸载也支持 `applications`。 |
| `--skip-finder-restart` | 供批量管理器统一刷新时使用。 |

## 二、<span id="state">配置和排查</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

更新 `~/Library/Application Support/JobsFinderExtensions/language-tools-features.conf` 前锁定同目录的 `.language-tools.lock`。配置只保存已选动作，校验和部署成功后原子替换。配置无效或锁正被占用时退出并保留原文件。卸载最后一项前复核目标身份，保留项目源码和工具链。请先核对[部署库](../【MacOS】AppDeployment.zsh/README.md)的路径与登记，再处理异常。

可在本目录运行 `/bin/zsh -n ./【MacOS】ManageLanguageTools.zsh` 仅检查语法。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
