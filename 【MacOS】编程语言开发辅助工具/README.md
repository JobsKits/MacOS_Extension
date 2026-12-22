# JobsLanguageTools

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、从 Rust 项目开始](#usage)
- [二、识别条件和可选动作](#projects)
- [三、安装和卸载](#install)
- [四、代码入口与隔离测试](#tests)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：31（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

用 [**Finder**](https://support.apple.com/zh-cn/102339) 右键编译、运行或测试项目。七种语言共 52 个动作，按需勾选，每种语言都有「工具链体检」。菜单只查项目标志，点选动作后才打开终端。

## 一、<span id="usage">从 Rust 项目开始</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

1、打开[编程语言管理入口](./【MacOS】管理编程语言开发辅助工具Finder扩展.command)或[总管理面板](../【MacOS】🧩管理Finder扩展.command)，在 Rust 组勾选「工具链体检」「调试构建」「运行项目」，选「安装 / 更新」。构建扩展需要 [**Xcode**](https://developer.apple.com/xcode/)。

2、在上一级目录单选包含 `Cargo.toml` 的项目文件夹，右键选择「🦀 Rust 开发辅助工具 → 🩺 工具链体检」。确认终端显示的项目路径，按空回车继续。体检只检查，不安装工具。

3、用「调试构建」执行 `cargo build`，或用「运行项目」执行 `cargo run`。业务命令先检查所需工具，缺失时按动作尝试补齐并复检。仅对可信项目继续，依赖安装和构建可能运行项目代码。`Ctrl+C` 取消，清理产物还需输入 `YES`。

## 二、<span id="projects">识别条件和可选动作</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 分组 | 单选项目文件夹本层的标志 | 数量 | 默认顺序 |
| --- | --- | --- | --- |
| 🦀 Rust | `Cargo.toml`，支持工作区根目录 | 11 | 工具链体检、拉取依赖、检查代码、调试构建、发布构建、运行项目、运行测试、检查格式、代码检查、生成文档、清理构建产物 |
| ☕ Java | `pom.xml`，或带 Java / application 插件或 `src/main/java` 目录的 `build.gradle`、`build.gradle.kts`，排除 Android Gradle 项目 | 6 | 工具链体检、解析依赖、构建项目、运行项目、运行测试、清理构建产物 |
| 🐹 Go | `go.mod` | 8 | 工具链体检、下载依赖、构建项目、运行项目、运行测试、检查代码、检查格式、整理依赖 |
| 🔷 C++ | `CMakeLists.txt` 配合 CXX 声明或 `.cpp`、`.cc`、`.cxx` 源码依据 | 7 | 工具链体检、配置构建、调试构建、发布构建、运行项目、运行测试、清理构建产物 |
| 🔹 C | `CMakeLists.txt` 配合 C 声明或 `.c` 源码依据 | 7 | 工具链体检、配置构建、调试构建、发布构建、运行项目、运行测试、清理构建产物 |
| 💎 Ruby | `Gemfile` 或 `Rakefile` | 6 | 工具链体检、安装依赖、检查依赖、运行项目、运行测试、列出任务 |
| 🐍 Python | `pyproject.toml`、`setup.py`、`requirements.txt` 或 `Pipfile` | 7 | 工具链体检、创建虚拟环境、安装依赖、检查依赖、运行项目、运行测试、构建分发包 |

文件、多选、普通目录、空白处和没有自身项目标志的子目录不显示。文件夹替身和符号链接按实际目标判断，标志文件须为普通文件。混合工程可同时出现多个分组，组内只显示已安装动作。CMake 检查 `project`、`enable_language` 声明、源码引用及根目录和直属 `src` 下的源码，缺少语言依据时隐藏。具体命令、构建位置与项目入口见[业务脚本说明](./Support/【MacOS】JobsLanguageTools.sh/README.md#commands)。

## 三、<span id="install">安装和卸载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 完整检出时，单项入口只显示这七组。初始空选，按动作安装或卸载，多个动作共用一次宿主构建。要更新已安装的联合 App，请从源码总面板选「应用程序」路线重新安装 / 更新。安装后宿主位于 `Jobs自定义右键菜单.app/Contents/Applications/JobsLanguageTools.app`。
- 单独复制整个本目录时，同一入口改用终端。输入 `i` 安装 / 更新或 `u` 卸载，再输入 `rust-run,go-test` 选择动作，或 `rust` 选择全部 Rust 动作。直接回车取消。独立构建产物位于 `work/DerivedData/Build/Products/Debug/JobsLanguageTools.app`，使用期间请保留。
- 选项保存在 `~/Library/Application Support/JobsFinderExtensions/language-tools-features.conf`，每项使用 `language-rust-run` 形式的标识。组标题「编辑」允许用箭头或拖放调整顺序，「完成」恢复勾选。独立包和联合 App 都按同目录的 `feature-order.conf` 排列各语言组内的动作。
- 卸载部分动作时保留其余子菜单，移除最后一项才卸载本宿主。项目、构建工具、依赖、虚拟环境和用户排序均保留。菜单缺失时先核对安装位置、系统 Finder 扩展开关、项目标志和已选动作。终端无法打开时检查系统的自动化授权。

## 四、<span id="tests">代码入口与隔离测试</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[管理脚本](./Scripts/README.md)维护开关和部署。[识别与请求校验](./Shared/LanguageProject.swift)由 [Finder 扩展](./JobsLanguageToolsFinderSync/FinderSync.swift)和[宿主](./JobsLanguageTools/AppDelegate.swift)共用。宿主校验单个动作及项目后把路径作为参数交给包内脚本。新增动作时同步更新[工程资源](./JobsLanguageTools.xcodeproj/project.pbxproj)、面板清单和[命令测试](./Tests/【MacOS】LanguageCommands.zsh/README.md)。

在本目录执行以下命令，用临时目录和模拟选区运行[原生菜单测试](./Tests/LanguageProjectTests.swift)。测试不安装扩展，不执行项目代码。

```shell
out="$(mktemp -d)" &&
xcrun swiftc -D JOBS_ORDERED_FINDER_MENU Shared/LanguageProject.swift \
    JobsLanguageToolsFinderSync/FinderSync.swift Tests/LanguageProjectTests.swift \
    -o "$out/LanguageProjectTests" &&
"$out/LanguageProjectTests"
```

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
