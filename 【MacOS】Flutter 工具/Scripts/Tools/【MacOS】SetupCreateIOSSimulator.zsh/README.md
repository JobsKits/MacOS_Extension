# 【MacOS】SetupCreateIOSSimulator.zsh

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行与资源](#jobs-toc-heading-2)
- [二、路径、风险和验证](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：19（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

脚本名称：CreateIOSSimulator.zsh。

核心用途：先选本机完整 iPhone / iPad 型号，再选已安装的 iOS Runtime，创建并启动新模拟器。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、运行与资源 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

阅读绿色自述后按回车，依次选机型、系统，再输入模拟器名称。直接回车采用默认名，重名或格式有误时重新输入。绿色清单列出机型、系统和模拟器名，黄色文字说明兼容性、工具链和日志位置。核对后在「创建并启动上述模拟器」上按回车才会创建。`--help` 和 `--check` 为只读入口。

实际源码：[./【MacOS】SetupCreateIOSSimulator.zsh](./【MacOS】SetupCreateIOSSimulator.zsh)。保留完整上级功能包，先阅读上级说明中的模式、参数、依赖及影响范围；本说明不把源码整理等同于已安装或已部署。

解释器为系统 `/bin/zsh`。独立交互入口保留原自述、确认和日志；后台 worker、转发器和 source 库遵守其原调用协议。需要 SDK、Xcode、Dart 或其它工具的能力继续按原入口检查，目录包装不新增 Python / Node / Ruby 业务依赖。

仅检查语法：

```shell
/bin/zsh -n "./【MacOS】SetupCreateIOSSimulator.zsh"
```

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、路径、风险和验证 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

影响范围：只新增一个模拟器并打开 Simulator，不关闭、删除或重置已有设备，不安装 Xcode 或 Runtime；交互缺少健康 fzf 时准备必要选择器。

[**fzf**](https://formulae.brew.sh/formula/fzf) 菜单若首行是返回，未筛选时默认定位第二行。按 `↑/↓` 或 `Tab` 移动，回车确认。按 `←` 依次从确认页返回命名、系统、机型和自述。回到自述会再次等待回车，沿用本轮体检和日志。按 `Esc` 或 `Ctrl+C` 取消。候选未变时保留有效查询，候选改变后清空。返回、取消或选择器失败均不创建设备。

健康 fzf 直接复用；仅调用方已经确认的交互流程在缺失或损坏时沿 Homebrew 依赖链准备并复检。临时网络失败持续重试，Ctrl+C 可结束；确定的本地、认证、许可或版本错误停止。选择器不向 Shell 启动文件写入配置。只读检查不修复；非终端不等待交互。供 source 的库仅注册能力，不在加载时安装或重复确认。

源码采用同名目录；Bundle、后台会话和旧状态清单中的原资源名称由发布复制阶段保留。实际自身文件与逻辑资源目录分别解析，支持目录整体搬迁、中文和空格路径及工程外启动目录。

安装、依赖获取、构建、清理、授权或配置写入均沿用原功能的保护与取消边界；不因为测试或路径迁移自动执行。日志保留原脚本或上级面板的位置与纯文本内容，详细模式见源码和上级功能说明。

已核对原解释器语法、源码及旧发布路径的隔离寻址和受影响测试；真实 SDK 获取、应用构建、设备和安装后菜单另验。

Homebrew 下载按当前公网出口选源。仅中国大陆出口优先测试清华和中科大镜像。境外和地区未知时只测官方线路，低速或失败重试也不访问大陆镜像。跳过更新且无需下载时不探测。保留用户显式源，不改全局配置。 交互终端的退出码零绿、非零红，日志为纯文本。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
