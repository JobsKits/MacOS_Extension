# <span id="前言">Xcode 六组清理隔离验证</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [一、运行](#run)
- [二、验证范围](#coverage)
- [三、隔离边界](#boundaries)

</details>
<!-- jobs-toc:end -->

---

## 一、<span id="run">运行</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本目录执行：

```shell
ruby ./XcodeCleanupTests.rb
```

依赖系统 [**Ruby**](https://www.ruby-lang.org/)、[**zsh**](https://zsh.sourceforge.io/) 和 [**MacOS**](https://www.apple.com/macos/) 自带 JXA；存在健康 [**fzf**](https://github.com/junegunn/fzf) 时额外执行真实 PTY 按键验证。缺少 fzf 会明确跳过该项，其余隔离用例照常运行。

## 二、<span id="coverage">验证范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 开发构建阶段覆盖扫描排除 IPA、签名材料和独立仓库，纯保护项正常结束，混合候选仅执行安全项，确认后新增签名材料和实际执行失败均返回非零。
- 两个 macOS 入口在私有临时目录中使用 npm 缓存结构，替换 root 属主探针和 `sudo`，验证历史残留独立选择、链接与异常目录排除、整组一次授权、拒绝、输入结束、认证失败、并发变化、占用、删除失败回迁及普通缓存不提权。测试不请求真实管理员口令。
- 核对两份脚本的路径保护和 fzf 键位，覆盖六组路径边界、fzf 默认 ALL 与用户环境隔离、全选行回车或空格单键提交、真实 Space 无勾选确认当前项／跳过、既有单选／多选不增选当前光标、取消最后一个勾选及 Esc 取消、分组跳过、父链链接、清单后与暂存后并发修改、归档恢复失败保留、精确模拟器 UUID 停机删除、孤儿登记过滤与实体恢复保留，以及跨平台设备 JSON 路径校验。
- 保留右键 `main`、终端 `main` 与 source 模式 `jobs_clean_main` 的真实阶段编排。Xcode 普通失败后常规确认、初始化和清理继续且各执行一次；最终仍返回失败，成功常规步骤不清屏抹掉前置错误。复用 source 入口时上一轮失败不污染下一轮。
- 两入口分别说明工程扫描的默认行为。隔离 PTY 检查动态容量标题、绿色正文、非空重等、空回车、EOF 和 list 左键返回。确认前不创建业务日志。临时主目录覆盖私有路径存在、缺失、链接、显式配置和关闭调用。
- 两入口在实质选择混合 DerivedData 与 Archives 之后直接复检。用会报错的旧进程门禁替身断言清理无需进程退出，复检失败和未选目录按原路径保留。
- 首次预览只统计占用。只有选中后才产生内容清单。设备刚启动时保留，已关机设备仅对选定 UUID 调用注销。
- 模拟器扫描报告保留设备的名称、组别、UUID 和状态。`R` 或 `r` 重扫后按新设备状态更新候选。直接继续会保留运行中的设备，重扫发现设备已关机时仍须选择和最终确认。测试覆盖重复保护、EOF 取消及确认前后的精确设备查询。
- 用临时目录中的真实内核文件锁验证活任务互斥、异常结束后的兼容链接接管、正常退出后的同 inode 锁文件复用，以及旧锁目录、陌生文件、符号链接和被替换入口的保全。
- 最终确认直接回车执行，左方向键的两种终端编码均返回六组重选。重选后未提交的旧范围不会执行。`skip`、`YES` 或空格加回车均跳过 Xcode 并进入常规阶段，Esc／EOF 停止整个运行。另覆盖初始跳过不扫描、取消码 `129/130/143` 传播、常规确认或初始化失败即停止，以及常规失败和取消时保留对应退出状态。
- 两入口对原选且发生变化的同一 DerivedData 目录自动复核，提示后按回车执行一次续清。覆盖根目录新增成员、内容变化、替换前后保护、再次变化、输入文字保留和取消。真实 PTY 验证复核期间提前按下的回车被忽略，已核对目录仍须等待新的确认。

## 三、<span id="boundaries">隔离边界</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

测试在私有临时 HOME 中建立夹具。设备测试替换 simctl 的系统动作，保留真实阶段编排、候选筛选和文件复检。Finder 上述场景保留真实文件处理，通用阶段编排用例以记录代替清理步骤。阶段确认用例使用真实输入读取和隔离终端能力替身，fzf 按键使用独立的真实 PTY。验证范围限于隔离环境。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
