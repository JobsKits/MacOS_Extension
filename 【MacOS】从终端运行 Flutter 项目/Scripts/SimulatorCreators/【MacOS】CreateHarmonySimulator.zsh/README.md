# 随包新建 Harmony 模拟器

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行与影响](#usage)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：20（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

> [创建脚本](./【MacOS】CreateHarmonySimulator.zsh) 基于[桌面创建内核](<../../../../【MacOS】新建 Harmony 模拟器/Scripts/【MacOS】CreateHarmonySimulator.zsh/【MacOS】CreateHarmonySimulator.zsh>)，复用 [**HarmonyOS**](https://developer.huawei.com/consumer/cn/) 官方模拟器流程。

## 一、<span id="usage">运行与影响</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

先选机型，再选系统。输入模拟器名或直接回车采用默认名，核对清单后再按回车确认创建。清单用绿色显示机型、系统和模拟器名，用黄色显示工具来源、存储位置及日志等提示。确认页可按 ← 返回改名，命名页可按 ← 重选系统。

[**fzf**](https://formulae.brew.sh/formula/fzf) 首行是「← 返回上一层」时，未筛选默认选中下一行。用 ↑ / ↓ 或 Tab 移动，回车确认。按 ← 逐层返回，退到绿色自述后须再次回车。Esc 在菜单中取消，Ctrl+C 可中止流程。

```shell
/bin/zsh ./CreateHarmonySimulator.zsh --create
/bin/zsh ./CreateHarmonySimulator.zsh --prepare
/bin/zsh ./CreateHarmonySimulator.zsh --check
```

- 在「从终端运行 Flutter 项目」中新建鸿蒙模拟器时，选好机型和系统后，可输入名称，也可直接回车采用提示中的默认名。核对绿色清单中的机型、系统和模拟器名，阅读黄色提示后按回车确认创建并启动，重名或格式有误时可重新输入。按 `←` 返回系统选择，按 `Ctrl+C` 取消。名称最多 64 个字符，以英文字母开头，其余可用英文字母、数字、空格、下划线和加号，末尾不能有空格。
- 独立调用时，交互首屏空回车继续，非空输入重等，`Ctrl+C` 取消；按设备类型、已下载 Release 镜像、唯一名称选择并最终确认，新建后核验唯一实例再交给官方工具启动，不覆盖或删除既有实例。
- 缺工具时沿原流程准备命令行工具，缺镜像沿官方获取流程补齐并复检。SDK 获取显示真实进度并持续重试至就绪或主动结束；许可和额外账号授权仍由本人完成。`--prepare` 只准备工具和镜像，不创建设备；`--check` / `--help` 只读。
- `HARMONY_EMULATOR_BIN` 可显式指定官方工具；`DEVECO_STUDIO_HOME` / `TOOL_HOME` 指定已有工具根目录；`--name 名称` 指定新名称，`--no-start` 只创建不启动。日志显示系统临时目录中的实际路径。
- 运行器等候回执中的官方实例进入 HDC 和 Flutter 列表，再继续原 Dart 入口。

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

键盘选择使用 ↑/↓ 或 Tab 导航、回车确认；按 Esc 或 Ctrl+C 取消。子层按 ← 返回真实上一层，仍有效的查询会保留；候选变化后清空失效查询。返回、取消和选择器失败均不启动所选业务。

健康 fzf 直接复用；仅调用方已经确认的交互流程在缺失或损坏时沿 Homebrew 依赖链准备并复检。临时网络失败持续重试，Ctrl+C 可结束；确定的本地、认证、许可或版本错误停止。选择器不向 Shell 启动文件写入配置。只读检查不修复；非终端不等待交互。供 source 的库仅注册能力，不在加载时安装或重复确认。

Homebrew 下载按当前公网出口选源。仅中国大陆出口优先测试清华和中科大镜像。境外和地区未知时只测官方线路，低速或失败重试也不访问大陆镜像。跳过更新且无需下载时不探测。保留用户显式源，不改全局配置。 交互终端的退出码零绿、非零红，日志为纯文本。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
