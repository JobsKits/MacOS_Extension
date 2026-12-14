# 桌面菜单 update 独立副本

![Jobs出品，必属精品](https://picsum.photos/1500/400)

[toc]

---

## 🔥 <span id="前言">前言</span>

本目录携带原 `【MacOS】update.command` 的完整业务源码；由[桌面菜单宿主](../../README.md)在私有快照中启动。运行不转调原仓库。

## 一、运行方式 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

从本目录查看原脚本完整自述和参数：

```zsh
/bin/zsh ./【MacOS】update.command --help
```

菜单无参数运行，与终端直接输入 `update` 一样默认低打扰：显示自述后自动按顺序维护，不等待开场回车、逐项确认或收尾重试选择。启动时复用已有管理员授权，必要时调用一次 `sudo -v` 请求系统密码，本轮每 45 秒保活，后续使用 `sudo -n`；不保存密码、不修改 `sudoers`。后台缺少授权时不询问密码，受限项明确计入未完成。

普通子命令使用输入结束，已知确认点定点自动回答；需要额外认证或未知输入时报告未完成并继续，不等待填写，不自动打开下载页面。收尾保留日志与未完成项并返回实际状态，需要再试时重新执行 `update`；`Ctrl+C` 可中止本轮，已完成更新不自动回滚。参数只保留 `-h`／`--help`，`-t`、`--trust`、`--unattended` 不再接受。

低打扰约定覆盖脚本自身交互；普通命令的输入结束与非交互环境不能保证任意第三方安装器绝不弹出独立系统授权或自行读取终端，实际要求以该安装器行为为准，不绕过权限。

## 二、依赖与边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

需要同时保留相邻 `../_lib/` 的五组模块。更新包括系统及开发工具维护，直接运行即自动执行维护；帮助和参数错误只显示说明。右键菜单的日志保留在 `$TMPDIR/【MacOS】update.log`，失败、缺失和权限受限按实际结果汇总。

Apple Terminal 沿用原窗口配色，升级完成行以绿色粗体显示。执行期间不发送 OSC 配色查询，落盘日志保留纯文本。非交互输出、`NO_COLOR` 及既有纯文本模式不添加 ANSI。

支持样式的终端把自述、脚本状态和子命令输出里的 URL 显示为绿色下划线，链接结束后恢复原有文字样式。写入日志和供结果核验的命令输出继续使用纯文本。

FVM／全局 Flutter 更新前，如果检测到 Dart，前台终端询问是否修复 Pub 缓存。直接回车保留缓存并继续更新，输入任意字符后回车先运行 `dart pub cache repair`，再继续更新。非交互、输入结束或未检测到 Dart 时跳过修复。修复可能重新下载并解压包，执行期间每 20 秒报告用时，Dart 输出同步显示并写入日志。修复完成、失败或取消后停止进度提示，结果沿用原生命令及现有退出状态判断。

播放器使用 [**IINA**](https://iina.io/)。已由 Homebrew 管理时使用 `brew upgrade --cask iina`。手动安装在 `/Applications/IINA.app` 时，只读核对本地版本、独立构建号与 cask 元数据。无法确认完全一致时，脚本将该项记为待处理的跳过并保留现有 App。[播放器验证记录](../../../../项目相关报告/右键菜单顺序资产盘点.md#environment-update-iina)

确认未装或停用的 cask，以及确认未安装的 OpenCLI，计入跳过统计。命令失败及阻断更新的跳过仍保留真实退出状态。

Python 预检先复用满足 3.11 下限且通过运行检查的 Homebrew 解释器，缺失时从公式目录解析兼容的正式版本。Tk 按 Homebrew 当前默认 Python 公式派生，已有旧版 Tk 的环境可补齐对应 ABI 并保留旧版。npm 自身、OpenCLI 与 CodeGraph 按当前 Node.js 解析兼容的版本。

已有 Android SDK 时，通过 [**Android sdkmanager**](https://developer.android.com/tools/sdkmanager) 查询 Google 稳定频道，按数字选取最高正式平台和 Build Tools，定向安装并复检修订与关键文件。继续保留已有版本及项目绑定。

缺少必需的 Homebrew 且采用用户目录安装时，先定位并检查可用 Git。显式开发目录或已有开发目录异常时按实际诊断停止。需要补齐 Apple Command Line Tools 时，仅交互终端打开一次原生安装窗口并持续复检，`Ctrl+C` 可退出。

公共 CocoaPods Specs 刷新从官方分片索引、官方镜像或官方 CDN 仓库的原始索引发现稳定样本，再校验两源的同一份 podspec。Git 源码选路验证远端 HEAD。索引连接和整体下载分别限时。索引无可用版本或候选均未通过时记录原因并保留现有缓存。

原始维护源位于 `JobsConfigOS/【MacOS】🌍JobsMacEnvVarConfigs/scripts/【MacOS】update.command/【MacOS】update.command`；菜单及终端入口在同一任务逐项同步业务、依赖与可分发资源，沿用自己的标题来源及本地资源定位。测试和原源完整说明不放进运行包，不把原仓库相对路径当作随包资源。

## 三、验证 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

默认入口、帮助／参数错误、管理员授权及无额外输入的隔离验收状态见[资产盘点](../../../../项目相关报告/右键菜单顺序资产盘点.md#environment-update)；快照及引号验证见[测试说明](../../Tests/README.md)。未执行真实更新或联网下载。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
