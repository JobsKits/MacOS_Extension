# 【MacOS】SetupFlutterRun.zsh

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

> 当前总行数：18（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

供调用方加载的平台工具链、依赖和运行函数。各入口只调用自己需要的步骤。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、运行与资源 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

配置入口可以选择已有的 `windows/` 工程，供上层预检 WindowsOS。桌面编译工具链由 Windows 主机配置。

沿用父流程选择的 SDK。许可和签名由本人处理，工具不会执行启动配置中的 Shell 任务。

一键配置只调用工具链与依赖准备步骤。设备选择、应用启动项和运行验证不进入配置窗口。需要编译原生库或运行项目时，使用相应的独立入口。

缺少 HAP 时红字提示，按绿色提示回车查询正式版。Flutter 和 Dart 要求分别来自 `pubspec.yaml` 的 `environment.flutter`、`environment.sdk`。无匹配版本时可独立安装并复检。只有收到 SDK 核验回执且复检确定版本不符，才显示工程待适配并跳过鸿蒙构建。

核对官方 stable 版本上限时，仅大陆出口优先大陆镜像，境外和地区未知时只查询官方清单。指定 SDK 源或显式空值时保留原配置。

实际源码：[./【MacOS】SetupFlutterRun.zsh](./【MacOS】SetupFlutterRun.zsh)。保留完整上级功能包，先阅读上级说明中的模式、参数、依赖及影响范围；本说明不把源码整理等同于已安装或已部署。

解释器为系统 `/bin/zsh`。独立交互入口保留原自述、确认和日志；后台 worker、转发器和 source 库遵守其原调用协议。需要 SDK、Xcode、Dart 或其它工具的能力继续按原入口检查，目录包装不新增 Python / Node / Ruby 业务依赖。

仅检查语法：

```shell
/bin/zsh -n "./【MacOS】SetupFlutterRun.zsh"
```

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、路径、风险和验证 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

源码采用同名目录；Bundle、后台会话和旧状态清单中的原资源名称由发布复制阶段保留。实际自身文件与逻辑资源目录分别解析，支持目录整体搬迁、中文和空格路径及工程外启动目录。

安装、依赖获取、构建、清理、授权或配置写入均沿用原功能的保护与取消边界；不因为测试或路径迁移自动执行。日志保留原脚本或上级面板的位置与纯文本内容，详细模式见源码和上级功能说明。

已核对原解释器语法、源码及旧发布路径的隔离寻址和受影响测试；真实 SDK 获取、应用构建、设备和安装后菜单另验。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
