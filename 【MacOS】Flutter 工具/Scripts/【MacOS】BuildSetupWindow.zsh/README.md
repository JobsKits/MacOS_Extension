# 【MacOS】BuildSetupWindow.zsh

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

本功能随包原生 Shell 工具。按原有参数与调用协议执行，资源以自身来源位置定位；被 source 的库只提供原有定义或显式初始化，不接管调用者的交互和终端。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、运行与资源 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

实际源码：[./【MacOS】BuildSetupWindow.zsh](./【MacOS】BuildSetupWindow.zsh)。保留完整上级功能包，先阅读上级说明中的模式、参数、依赖及影响范围；本说明不把源码整理等同于已安装或已部署。

工程的 `Build Setup Window` 阶段及其输入文件清单共同指向 `Scripts/【MacOS】BuildSetupWindow.zsh/【MacOS】BuildSetupWindow.zsh`。该阶段在资源复制之后、扩展登记之前运行，从 `SRCROOT/Scripts/Tools/SetupProjectWindow.swift` 编译配置窗口，将各目标架构合并、签名后写入构建 App 的 `Contents/Resources/Tools/JobsFlutterSetup`；不运行窗口或注册扩展。

RN 宿主也调用此脚本，在临时目录生成窗口，再以 `Support/JobsRNSetup` 随包分发。公共窗口、构建脚本、`SetupVersion.json` 和终端资源均以本工程为准。修改后运行[共享窗口测试](../../Tests/SetupWindowTests.rb/README.md)，再按[独立包同步说明](../../../【MacOS】前端开发相关辅助工具/Scripts/【MacOS】BuildRNSetupWindow.zsh/README.md#sync)执行 `--sync` 和 `--check`。

解释器为系统 `/bin/zsh`。独立交互入口保留原自述、确认和日志；后台 worker、转发器和 source 库遵守其原调用协议。需要 SDK、Xcode、Dart 或其它工具的能力继续按原入口检查，目录包装不新增 Python / Node / Ruby 业务依赖。

仅检查语法：

```shell
/bin/zsh -n "./【MacOS】BuildSetupWindow.zsh"
```

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、路径、风险和验证 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

源码采用同名目录；Bundle、后台会话和旧状态清单中的原资源名称由发布复制阶段保留。实际自身文件与逻辑资源目录分别解析，支持目录整体搬迁、中文和空格路径及工程外启动目录。

安装、依赖获取、构建、清理、授权或配置写入均沿用原功能的保护与取消边界；不因为测试或路径迁移自动执行。日志保留原脚本或上级面板的位置与纯文本内容，详细模式见源码和上级功能说明。

已核对原解释器语法、源码及旧发布路径的隔离寻址和受影响测试；真实 SDK 获取、应用构建、设备和安装后菜单另验。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
