# <span id="前言">Xcode 六组清理隔离验证</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

[toc]

---

## 一、<span id="run">运行</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本目录执行：

```shell
ruby ./XcodeCleanupTests.rb
```

依赖系统 [**Ruby**](https://www.ruby-lang.org/)、[**zsh**](https://zsh.sourceforge.io/) 和 [**MacOS**](https://www.apple.com/macos/) 自带 JXA；存在健康 [**fzf**](https://github.com/junegunn/fzf) 时额外执行真实 PTY 按键验证。缺少 fzf 会明确跳过该项，其余隔离用例照常运行。

## 二、<span id="coverage">验证范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 核对两份脚本的路径保护和 fzf 键位，覆盖六组路径边界、fzf 默认 ALL 与用户环境隔离、真实 Space 无勾选确认当前项／全选／跳过、既有单选／多选不增选当前光标、取消最后一个勾选及 Esc 取消、分组跳过、父链链接、清单后与暂存后并发修改、归档恢复失败保留、精确模拟器 UUID 停机删除、孤儿登记过滤与实体恢复保留，以及跨平台设备 JSON 路径校验。
- 保留右键 `main`、终端 `main` 与 source 模式 `jobs_clean_main` 的真实阶段编排。Xcode 普通失败后常规确认、初始化和清理继续且各执行一次；最终仍返回失败，成功常规步骤不清屏抹掉前置错误。复用 source 入口时上一轮失败不污染下一轮。
- 两入口共享常规清理自述，各自说明 Xcode 进程检查时机。直接展示自述不创建业务日志。真实 PTY 验证完整功能、影响与安全说明先于常规执行，以及回车确认、任意非空输入取消。取消不初始化或清理。终端 list 来源另验证 ← 返回、Esc／非空／EOF 取消和回车继续。
- Finder 用真实扫描、确认和临时目录文件操作验证单选 DerivedData 时跳过进程查询和终止，保留未选目录。混选时在最终确认后统一检查进程，获准结束进程并复查通过后处理全部选项。跳过或查询失败时保留其它组，只处理选中的 DerivedData。查询失败返回失败，EOF 中止本轮并保留全部候选。
- 终端 `clean` 通过实际 Xcode 阶段和 `builtin read` 验证扫描前与删除前的进程门禁。回车只对已列出且身份复核通过的当前用户进程发送终止请求，复查确认退出后才继续。复用 PID、新出现进程、身份变化和其他用户进程分别用夹具覆盖。非空内容加回车跳过整个 Xcode 阶段，EOF 中止本轮，复查失败则保留候选并继续常规确认，最终返回失败。
- 用临时目录中的真实内核文件锁验证活任务互斥、异常结束后的兼容链接接管、正常退出后的同 inode 锁文件复用，以及旧锁目录、陌生文件、符号链接和被替换入口的保全。
- 最终确认直接回车执行，左方向键的两种终端编码均返回六组重选。重选后未提交的旧范围不会执行。`skip`、`YES` 或空格加回车均跳过 Xcode 并进入常规阶段，Esc／EOF 停止整个运行。另覆盖初始跳过不扫描、取消码 `129/130/143` 传播、常规确认或初始化失败即停止，以及常规失败和取消时保留对应退出状态。

## 三、<span id="boundaries">隔离边界</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

测试在私有临时 HOME 中建立夹具。进程测试替换系统进程表、终止信号和等待，保留真实进程筛选、身份复核与调用顺序。Finder 上述场景保留真实文件处理，通用阶段编排用例以记录代替清理步骤。阶段确认用例使用真实输入读取和隔离终端能力替身，fzf 按键使用独立的真实 PTY。验证范围限于隔离环境。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
