# 随包新建 Android 模拟器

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

> 当前总行数：19（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

> [创建脚本](./【MacOS】CreateAndroidSimulator.zsh) 基于[桌面创建内核](<../../../../【MacOS】新建 Android 模拟器/Scripts/【MacOS】CreateAndroidSimulator.zsh/【MacOS】CreateAndroidSimulator.zsh>)，按本机架构准备 [**Android**](https://developer.android.com/) 工具和系统镜像。

## 一、<span id="usage">运行与影响</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```shell
/bin/zsh ./CreateAndroidSimulator.zsh --create
/bin/zsh ./CreateAndroidSimulator.zsh --prepare
/bin/zsh ./CreateAndroidSimulator.zsh --check
```

- 独立调用时，首屏空回车继续，非空输入重等；`--create` 进入机型、系统镜像和名称选择，最终确认后创建并启动；无参数入口同时提供已有 AVD 启动。保留原有名称冲突检查，不覆盖、删除或擦除现有 AVD。
- `--prepare` 只准备并复检必要工具链，不创建模拟器；`--check` / `--help` 只读。必需 SDK 获取显示真实进度，失败持续重试，可用 `Ctrl+C` 结束；许可证仍由本人阅读接受。
- 选择器优先复用 [**fzf**](https://github.com/junegunn/fzf)。日志和模拟器日志位于系统临时目录，终端显示实际位置；网络配置仅作用本次流程，不改系统代理或 Shell 配置。
- 后台模拟器进程保持运行只说明启动命令已发出，系统仍需开机。运行器重新查询设备，尚未出现时等待片刻再重新加载；取消不视为创建成功。

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

在「从终端运行 Flutter 项目」中新建 AVD 时，选好机型和系统后，可输入名称，也可直接回车采用提示中的默认名。核对清单后确认创建并启动，重名或格式有误时可重新输入。按 `←` 返回系统选择，按 `Ctrl+C` 取消。名称长度为 1–80 位，以英文字母或数字开头，其余可用英文字母、数字和 `_`、`.`、`-`。

绿色自述后按空回车继续。依次选择机型、系统映像并输入模拟器名，直接回车沿用默认名。清单用绿色显示机型、系统和模拟器名，黄色显示提示。回车确认后才下载缺失映像、创建并启动。带返回行的 fzf 菜单默认选中第一项业务。按 `←` 可从确认页依次返回命名、系统和机型，独立入口继续返回自述，重新按回车进入。按 `Esc` 取消菜单，`Ctrl+C` 中止。

键盘选择使用 ↑/↓ 或 Tab 导航、回车确认；按 Esc 或 Ctrl+C 取消。子层按 ← 返回真实上一层，仍有效的查询会保留；候选变化后清空失效查询。返回、取消和选择器失败均不启动所选业务。

健康 fzf 直接复用；仅调用方已经确认的交互流程在缺失或损坏时沿 Homebrew 依赖链准备并复检。临时网络失败持续重试，Ctrl+C 可结束；确定的本地、认证、许可或版本错误停止。选择器不向 Shell 启动文件写入配置。只读检查不修复；非终端不等待交互。供 source 的库仅注册能力，不在加载时安装或重复确认。

Homebrew 下载按当前公网出口选源。仅中国大陆出口优先测试清华和中科大镜像。境外和地区未知时只测官方线路，低速或失败重试也不访问大陆镜像。跳过更新且无需下载时不探测。保留用户显式源，不改全局配置。 交互终端的退出码零绿、非零红，日志为纯文本。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
