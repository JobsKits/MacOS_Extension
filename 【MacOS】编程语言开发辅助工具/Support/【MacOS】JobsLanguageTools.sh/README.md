# Finder · 编程语言命令

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、命令与适用范围](#commands)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：21（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

从[独立管理入口](../../README.md)勾选需要的动作，在系统文件管理器右键单个可信项目根文件夹。也可以从本目录用以下命令检查 Rust 项目。将示例路径替换为实际路径。

## <span id="commands">一、命令与适用范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```shell
/bin/zsh ./【MacOS】JobsLanguageTools.sh rust-doctor "/path/to/project"
/bin/zsh ./【MacOS】JobsLanguageTools.sh rust-run "/path/to/project" --plan
```

[执行脚本](./【MacOS】JobsLanguageTools.sh)使用 系统 zsh。计划模式仅校验动作和目录。其它入口按空回车继续，输入文字或空格会重问，Ctrl+C 或 EOF 停止。清理构建产物另需在交互终端输入全大写 `YES`。系统临时目录的 `JobsLanguageTools*` 日志记录目标、步骤和结果。原生程序保留当前终端输入输出。

每一组都有工具链体检。体检不发起安装，工程 Wrapper 只做静态检查。业务入口按当前动作检查命令能否运行，缺失时尝试复用 Homebrew 或 rustup，补齐后复检。只重试准备工具时的临时下载故障。工具不可用、需要许可或版本不兼容时按提示处理。安装依赖、构建和运行可能执行工程代码。卸载右键命令保留工具链、虚拟环境和项目产物。

Rust 体检检查 Cargo、rustc、rustfmt、Clippy 和 `cc`。Go 体检把一行示例交给 `gofmt`，核对返回结果。Java 排除只在注释和示例字符串中出现的插件，空 Wrapper 会中止。CMake 忽略块注释中的源码和语言声明。

Python 体检核对已有 `.venv` 的解释器归属和 pip，缺少环境时只检查系统解释器，保留异常目录供排查。工具模块使用 `-I` 隔离工程中的同名文件。补齐 pip、Pipenv 或 build 后再检查版本，仍不可用就停止。执行项目和测试保留原有模块搜索方式。

| 工程与标志 | 可选动作和默认命令 |
| --- | --- |
| Rust · `Cargo.toml` | 拉取依赖 `cargo fetch`、检查代码 `cargo check`、调试构建 `cargo build`、发布构建 `cargo build --release`、运行 `cargo run`、测试 `cargo test`、格式检查 `cargo fmt --all -- --check`、静态分析 `cargo clippy --all-targets`、文档 `cargo doc --no-deps`、清理 `cargo clean`。沿用当前工程的工具链。 |
| Java · `pom.xml` 或带 Java 插件或源码目录的 Gradle 工程 | 优先 Maven。优先用项目 Wrapper，否则找 `mvn` 或 `gradle`。解析、构建、运行、测试和清理对应 Maven 的 `dependency:resolve`、`package`、`compile exec:java`、`test`、`clean` 或 Gradle 的 `dependencies`、`build`、`run`、`test`、`clean`。运行需项目配置主类或 run 任务。排除 Android Gradle 工程。 |
| Go · `go.mod` | `go mod download`、`go build ./...`、`go run .`、`go test ./...`、`go vet ./...`、`gofmt -l .`、`go mod tidy`。运行以根包为入口。格式检查只列文件，整理依赖会改模块声明和校验文件。 |
| C++、C · `CMakeLists.txt` 加对应语言或源码依据 | 各有配置、调试构建、发布构建、运行、测试、清理。通过 `cmake -S . -B` 配置，再按动作调用 `cmake --build` 或 `ctest`。分别使用 `build/jobs-debug` 和 `build/jobs-release`。运行与测试先构建 Debug。运行从 [CMake File API](https://cmake.org/cmake/help/latest/manual/cmake-file-api.7.html) 返回的可执行目标中选择。混合工程共用同一套构建目录。清理仅调用这两处、源目录匹配的 `clean` 目标。 |
| Ruby · `Gemfile` 或 `Rakefile` | `bundle install`、`bundle check` 需 Gemfile。运行优先 `main.rb`、`app.rb`。测试用 `rake test`，仅有 spec 目录时用 RSpec。任务列表用 `rake -T`。有 Gemfile 时在 `bundle exec` 下运行项目和任务。 |
| Python · `pyproject.toml`、`setup.py`、`requirements.txt` 或 `Pipfile` | 创建或复用本项目的 `.venv`，使用该环境的 Python 运行。安装依次匹配 `pip install -r requirements.txt`、`pip install .` 或 Pipenv。检查用 `pip check`，运行优先 `main.py`、`app.py`、`__main__.py`，测试优先 pytest，未安装时用 unittest，构建用 `python -m build`。已有异常环境会停止，保留原目录。 |

多个可执行入口使用 `fzf` 单选，按 Esc 取消。库工程可使用构建、检查或测试，缺少入口时请先在工程配置可运行目标。CMake 运行目标解析还使用 jq，编译需可用的命令行开发工具。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
