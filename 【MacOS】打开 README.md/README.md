# 📖 打开 README.md

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、哪些目录会显示菜单](#scope)
- [二、安装和卸载](#management)
- [三、隔离回归](#tests)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

在 [**Finder**](https://support.apple.com/guide/mac-help/welcome/mac) 中右键单个文件夹，选择「📖 打开 README.md」。系统用默认应用打开该文件夹直属的 `README.md`。也可以在文件夹内的空白处或侧边栏收藏的文件夹上右键。

## 一、<span id="scope">哪些目录会显示菜单</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 右键目标 | 结果 |
| --- | --- |
| `项目/` 中有 `README.md`，子目录里也有同名文件 | 只打开 `项目/README.md` |
| 只有 `项目/docs/README.md` 或上级目录的说明文档 | 隐藏入口，保留目录原样 |
| 指向 `项目/` 的 Finder 替身 | 检查实际文件夹，文件名大小写遵循所在文件系统 |
| 同名目录、符号链接或充当 `README.md` 的替身 | 隐藏入口 |
| 选中文件、多选、应用包、虚拟位置或桌面空白处 | 隐藏入口 |

点击时再核对选择和文件身份。文档被移走或替换后需重新右键。本功能不创建文件、不递归、不打开终端，也不改变默认应用。

首次打开「文稿」等受保护目录中的文件时，macOS 可能询问是否允许「打开 README.md」访问该目录。确认目标后允许即可，无需开启完全磁盘访问权限或修改文件权限。

## 二、<span id="management">安装和卸载</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

1. 使用 macOS 12 或更高版本和完整的 [**Xcode**](https://developer.apple.com/xcode/)。保留整个功能目录，双击[管理入口](./【MacOS】管理打开README文档Finder扩展.command)或旁边的同名 App。也可在总面板「文件与通用工具」勾选「打开 README.md」。
2. 选择位置并点击「安装 / 更新」。默认安装到 `/Applications/Jobs自定义右键菜单.app`，也可选择本地构建目录。若系统要求授权，在系统设置中启用相应 Finder 扩展。操作前可直接关闭面板取消。
3. 要移除菜单，在对应位置选中本功能并点击「卸载」。卸载保留所有文档。进度和结果见面板日志，单包后台另写入系统临时目录的 `JobsReadmeOpenerManage.log`。

[管理脚本和构建产物](./Scripts/README.md)随本包提供。功能标识为 `open-readme`。独立扩展和联合菜单共用[目标判断](./Shared/ReadmeTarget/ReadmeTarget.swift)与[点击入口](./JobsReadmeOpenerFinderSync/FinderSync.swift)。从 1.1 起，扩展将目录和文件身份交给[配套应用](./JobsReadmeOpener/AppDelegate.swift)，由它复核直属文档后调用默认应用，处理完请求即退出。

## 三、<span id="tests">隔离回归</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

在本目录运行[测试](./Tests/ReadmeOpenerTests.swift)，分别验证独立菜单和联合菜单。测试使用临时目录，核对目标应用、请求参数与文档身份，不安装扩展，也不启动编辑器。验证受保护目录的访问权限时，需在 Finder 中右键「文稿」下的实际文件夹，并核对编辑器打开的完整路径。

```shell
out="$(mktemp -d)" &&
xcrun swiftc Shared/*/*.swift JobsReadmeOpenerFinderSync/FinderSync.swift Tests/ReadmeOpenerTests.swift -o "$out/standalone" &&
"$out/standalone" &&
xcrun swiftc -D JOBS_ORDERED_FINDER_MENU Shared/*/*.swift JobsReadmeOpenerFinderSync/FinderSync.swift Tests/ReadmeOpenerTests.swift -o "$out/ordered" &&
"$out/ordered"
```

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
