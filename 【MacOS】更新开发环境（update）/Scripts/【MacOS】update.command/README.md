# 桌面菜单 update 独立副本

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行方式](#jobs-toc-heading-2)
- [二、依赖与边界](#jobs-toc-heading-3)
- [三、验证](#jobs-toc-heading-4)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：41（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本目录携带原 `【MacOS】update.command` 的完整业务源码；由[桌面菜单宿主](../../README.md)在私有快照中启动。运行不转调原仓库。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、运行方式 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

从本目录查看原脚本完整自述和参数：

```zsh
/bin/zsh ./【MacOS】update.command --help
```

菜单无参数运行，与终端直接输入 `update` 一样默认低打扰：绿色自述后按回车开始，非空输入重问，取消或无交互输入时停止。各项自动执行，收尾不询问重试。启动时复用已有管理员授权，必要时系统通过 `sudo -v` 请求密码。脚本每 45 秒尝试以 `sudo -n -v` 保活。仅在前台交互终端，Homebrew 安装、重装、升级或清理需要提权时，可以由系统 `sudo` 再次请求密码。密码直接输入系统终端，脚本不读取、保存或代填，也不修改 `sudoers`。后台、重定向运行及其他工具不会追加密码提示。

先用 `brew outdated --cask --json=v2` 核对待更新名单，保留已锁定版本。`BREW_CASKS` 清单中的应用只走各自的逐项流程，避免把 Motrix 等应用的升级结果重复计入两组，Flutter 先检查 SDK 工作区。其余待更新应用按名称批量升级。空名单不执行批量升级，名单异常则报告未完成并继续逐项检查。升级失败时保留缓存。

普通子命令使用输入结束，已知确认点定点自动回答；需要额外认证或未知输入时报告未完成并继续，不等待填写，不自动打开下载页面。收尾保留日志与未完成项并返回实际状态，需要再试时重新执行 `update`；`Ctrl+C` 可中止本轮，已完成更新不自动回滚。参数只保留 `-h`／`--help`，`-t`、`--trust`、`--unattended` 不再接受。

低打扰约定覆盖脚本自身交互；普通命令的输入结束与非交互环境不能保证任意第三方安装器绝不弹出独立系统授权或自行读取终端，实际要求以该安装器行为为准，不绕过权限。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、依赖与边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

需要同时保留相邻 `../_lib/` 的五组模块。更新包括系统及开发工具维护，按回车后开始维护；帮助和参数错误只显示说明。右键菜单的日志保留在 `$TMPDIR/【MacOS】update.log`，失败、缺失和权限受限按实际结果汇总。

Apple Terminal 沿用原窗口配色，升级完成行以绿色粗体显示。执行期间不发送 OSC 配色查询，落盘日志保留纯文本。非交互输出、`NO_COLOR` 及既有纯文本模式不添加 ANSI。

在支持样式的终端中，“下载出口”后的 URL 用蓝色下划线，其余 URL 用绿色下划线，链接结束后恢复原有文字样式。写入日志和供结果核验的命令输出继续使用纯文本。

支持动态显示的终端把下载进度放在同一行，行尾的旋转符在等待时继续转动。下载器提供实际量与总量时显示两者和百分比，只有百分比时沿用原值。预取 Cask 时显示包名、单文件速率、已下载量、总量、百分比、用时和 IP 协议。只能观察 Homebrew 公共缓存时，标明共享未完成缓存合计及变化，可能包含并发下载。普通输出、警告和错误各自保留。重定向和禁色时合并连续进度，日志保留纯文本。

需要下载时限时查询公网出口地区，仅取地区码。中国大陆先测[清华](https://mirrors.tuna.tsinghua.edu.cn/help/homebrew-bottles/)和[中科大](https://mirrors.ustc.edu.cn/help/homebrew-bottles/)镜像。境外、港澳台和地区未知时，自动选路只用官方渠道，首选慢、失败或断网重试都不探测中国大陆镜像。此规则也适用于 Flutter、FVM、npm、pip、RubyGems 和公共 Specs。显式源、自定义下载配置及其空值优先。

对首个可识别的公开 formula，按版本和架构取实际 bottle 的前 `64 KiB`，其余情况采样 API。每个候选的 IPv4、IPv6 并行，单次最多 `4` 秒。校验 HTTP 206、范围、大小和文件头，首选组达不到 `128 KiB/s` 时比较本地区允许的备用路线。Cask 的索引测速只用于索引。

官方 `homebrew/cask` 中可验证 SHA-256 的公开 GitHub Release 安装包，按实际版本和文件名并行试取 IPv4、IPv6 的前 `256 KiB`。大陆先查[山东大学镜像](https://mirrors.sdu.edu.cn/github-release/)，Motrix 也可试项目下载站。境外和未知地区从 GitHub 原地址开始。低速或失败时可换用 [GitHub 官方附件 API](https://docs.github.com/en/rest/releases/assets)。检查范围、长度及完整 SHA-256，持锁写入新缓存后由 Homebrew 复验。保留旧断点，不跨源拼接。禁用项、已有缓存、自定义来源、特殊下载参数及无法可靠校验的包交给 Homebrew 处理。

公式和 Cask 分开升级。公式下载前两轮连续 `20` 秒低于 `64 KiB/s` 即结束本次慢传输。网络错误触发重新测速，遇到 HTTP/2 流错误先在原线路重试 HTTP/1.1。最多三轮，仅公式等非 Cask 命令末轮放宽至 `8 KiB/s` 持续 `45` 秒。Cask 全程保持 `64 KiB/s` 和 `20` 秒，原生下载发生网络错误时最多追加一次 HTTP/1.1 重试。保留缓存，跨域能否续传取决于 Homebrew。权限、认证、证书、磁盘和校验错误直接报告。停用 cask 保留原版本并记录跳过。

选源和临时 curl 配置仅作用于当前命令，结束或中断时回收临时文件。Homebrew 自身的 API 请求可能采用独立的速度限制，Git 传输独立处理。选路不修改系统代理、Git 远端、用户 curl 配置或 Shell 启动文件。原有 shellenv 维护范围不变。

`brew update` 单独探测 Homebrew 本体的 Git 服务。中国大陆先测中科大或清华，境外和未知出口只连 GitHub。仓库握手或传输失败时，大陆可切换候选，其他地区可在未指定 HTTP 版本时使用 HTTP/1.1 重试。只对默认公开仓库临时映射，保留自定义仓库、显式配置和其他 tap 的地址。若启动器会过滤 Git 变量，本次更新使用临时主目录引用原 Git 配置，沿用 Homebrew 缓存和日志目录。结束后清理临时配置，原 `origin` 保持不变。

需要提权的 npm 操作用管理员主目录与独立缓存。普通用户的默认 `~/.npm/_cacache` 有异主或只读目录时，仅该命令改用 `~/Library/Caches/JobsMacEnv/npm`。保留显式缓存设置和原缓存。CodeGraph 写缓存失败时保留真实退出码，不自动提权或重放安装。

Oh My Zsh 只运行一次官方升级脚本。官方 HTTPS 仓库遇到明确的网络故障时，只重试对应 Git 命令一次，最后仍核对远端提交。CocoaPods 的自动选源若没有可刷新源，只对明确超时且能刷新的源再测一次。复测沿用原代理并用 HTTP/1.1 请求。CDN 恢复后未指定并发时使用两路并发。仍失败就保留缓存并报告未完成。

npm、pip、nvm LTS 和 RubyGems 的公开源在安装前按出口和有效响应测速。保留显式源与凭证配置，选中后只执行一次安装命令。Flutter SDK 按版本与架构选择清单和制品，项目锁定继续生效。

支持颜色的终端将退出码 `0` 显示为绿色，非零显示为红色。命令返回 `0` 但结果校验失败时保留原始数字，并将失败计入汇总。日志、重定向和禁色模式保留纯文本。

`softwareupdate --install --all --verbose` 自动安装所有可用系统更新，脚本不请求自动重启。连续 15 分钟无原生输出或累计等待 2 小时，先到者生效。到限只结束前台等待，记为未完成（124）并继续其它工具。旋转符和脚本计时不会重置静默时限。

终端和右键入口共用 `~/Library/Logs/JobsEnvironmentUpdate/`。`latest` 指向最近取得安装锁的任务目录，`output.log` 保留原生输出，命令结束后写入 `exit-code`。持锁期间再次运行不会重复发起安装（75）。`Ctrl+C` 取消本轮后安装可能继续。缺少退出码时，请到“系统设置 → 通用 → 软件更新”核对。

可按需设置 `JOBS_SOFTWAREUPDATE_IDLE_SECONDS`（默认 900）和 `JOBS_SOFTWAREUPDATE_TIMEOUT_SECONDS`（默认 7200），均接受 1～86400 的整数秒。

全局 Flutter 升级前先检查 SDK 的 Git 工作区。Homebrew 更新 Flutter Cask 前也检查它管理的 SDK。若 stable 频道的 `pubspec.lock` 等文件有改动，终端和日志会列出首个变动文件及查看全部改动的命令。脚本保留文件，将该项记为未完成，继续其它更新。核对并处理改动后可重新执行 `update`。

`flutter upgrade` 从没有 `pubspec.yaml` 的系统根目录调用，避免连带更新当前工程或 SDK 自身的 Pub 依赖。网络超时仍自动重试，按 `Ctrl+C` 可取消。

FVM／全局 Flutter 更新前，如果检测到 Dart，前台终端询问是否修复 Pub 缓存。直接回车保留缓存并继续更新，输入任意字符后回车先运行 `dart pub cache repair`，再继续更新。非交互、输入结束或未检测到 Dart 时跳过修复。修复可能重新下载并解压包，终端原位显示用时，日志每 20 秒记录一次，Dart 输出同步显示并写入日志。修复完成、失败或取消后停止进度提示，结果沿用原生命令及现有退出状态判断。

播放器使用 [**IINA**](https://iina.io/)。已由 Homebrew 管理时使用 `brew upgrade --cask iina`。手动安装在 `/Applications/IINA.app` 时，只读核对本地版本、独立构建号与 cask 元数据。无法确认完全一致时，脚本将该项记为待处理的跳过并保留现有 App。[播放器验证记录](../../../../.项目相关报告/右键菜单顺序资产盘点.md#environment-update-iina)

确认未装或停用的 cask，以及确认未安装的 OpenCLI，计入跳过统计。命令失败及阻断更新的跳过仍保留真实退出状态。

Python 预检先复用满足 3.11 下限且通过运行检查的 Homebrew 解释器，缺失时从公式目录解析兼容的正式版本。Tk 按 Homebrew 当前默认 Python 公式派生，已有旧版 Tk 的环境可补齐对应 ABI 并保留旧版。npm 自身、OpenCLI 与 CodeGraph 按当前 Node.js 解析兼容的版本。

已有 Android SDK 时，通过 [**Android sdkmanager**](https://developer.android.com/tools/sdkmanager) 查询 Google 稳定频道，按数字选取最高正式平台和 Build Tools，定向安装并复检修订与关键文件。继续保留已有版本及项目绑定。

缺少必需的 Homebrew 且采用用户目录安装时，先定位并检查可用 Git。显式开发目录或已有开发目录异常时按实际诊断停止。需要补齐 Apple Command Line Tools 时，仅交互终端打开一次原生安装窗口并持续复检，`Ctrl+C` 可退出。

自动模式下仅复用已经登记的[清华 Specs 镜像](https://mirrors.tuna.tsinghua.edu.cn/help/CocoaPods/)，不新增 Git 仓库。只有明确的中国大陆出口才探测、选择或复测该镜像。其他地区只在官方 CDN 与 GitHub 间选择。若 GitHub HEAD 同时可用但与镜像不同，跳过镜像。显式 `cdn`、`git` 和私有源保持原语义。

公共 CocoaPods Specs 刷新从官方分片索引、官方镜像或官方 CDN 仓库的原始索引发现稳定样本，再校验两源的同一份 podspec。Git 源码选路验证远端 HEAD。索引连接和整体下载分别限时。索引无可用版本或候选均未通过时记录原因并保留现有缓存。

原始维护源位于 `JobsConfigOS/【MacOS】🌍JobsMacEnvVarConfigs/scripts/【MacOS】update.command/【MacOS】update.command`；菜单及终端入口在同一任务逐项同步业务、依赖与可分发资源，沿用自己的标题来源及本地资源定位。测试和原源完整说明不放进运行包，不把原仓库相对路径当作随包资源。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、验证 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

默认入口、帮助／参数错误、管理员授权及首屏按键的隔离验收状态见[资产盘点](../../../../.项目相关报告/右键菜单顺序资产盘点.md#environment-update)。未执行真实更新或联网下载。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
