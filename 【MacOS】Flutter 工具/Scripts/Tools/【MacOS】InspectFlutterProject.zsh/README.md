# 【MacOS】InspectFlutterProject.zsh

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

> 当前总行数：22（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

用于检查工程、拉取依赖和准备开发工具。

脚本名称：【MacOS@SourceTree】🐦Flutter项目体检.command

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、运行与资源 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

默认执行 `doctor` 检查 Flutter 开发环境。`pub-get` 按需引导绑定 SDK，用根工程的同一套 Flutter / Dart 升级并拉取全工程依赖。

交互式 `pub-get` 确认自述后先显示工程根目录 `pubspec.lock` 的路径。直接回车保留，输入任意字符（含空格）再回车直接删除。文件不存在时也会询问，选择后提示无需删除。只处理根锁，不主动删除子包和示例的锁文件。遇到链接、文件状态变化、删除失败、输入结束或 `Ctrl+C` 即停止。确认完成后才准备 SDK 和拉取依赖，后续 Pub 解析可能更新或重新生成锁文件。Sourcetree 动作和只读检查跳过询问，不主动删除。

主包、独立子包及示例分别执行 `flutter pub upgrade --no-example` 和 `flutter pub get --no-example`。按当前 SDK、依赖约束和覆盖设置选择最新兼容版本，更新各自的锁文件和包映射。Flutter 也可能自动迁移分析配置。只有 `clean-get` 在终端输入大写 `YES` 后先清理一次根工程。



运行提示：终端回车确认；Sourcetree 连续执行；--help / --check 只读且无等待。

「拉取 Flutter Pub 依赖」用蓝色显示工程目录和 Flutter 命令的路径值。缓存就绪、步骤完成和最终成功行用绿色粗体。版本检查通过后，整个 JSON 用绿色显示，仓库链接保留绿色下划线。Dart 检查通过后，`Dart SDK version` 整行标绿。正在检查的 SDK、当前包、依赖解析和下载提示用黄色。失败步骤、失败目录和有失败项的汇总用红色。禁色、重定向、Sourcetree 和日志均保留纯文本。

自动获取公开 Flutter SDK 时，按当前网络出口选择已验证的路线。只有中国大陆出口优先使用可信大陆镜像。境外和地区未知时只测官方线路，慢速和失败重试也遵守地区限制。显式源、代理及空值保持原样。

实际源码：[./【MacOS】InspectFlutterProject.zsh](./【MacOS】InspectFlutterProject.zsh)。保留完整上级功能包，先阅读上级说明中的模式、参数、依赖及影响范围；本说明不把源码整理等同于已安装或已部署。

解释器为系统 `/bin/zsh`。独立交互入口保留原自述、确认和日志；后台 worker、转发器和 source 库遵守其原调用协议。需要 SDK、Xcode、Dart 或其它工具的能力继续按原入口检查，目录包装不新增 Python / Node / Ruby 业务依赖。

仅检查语法：

```shell
/bin/zsh -n "./【MacOS】InspectFlutterProject.zsh"
```

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、路径、风险和验证 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

`--check <工程路径> pub-get` 只列出计划。跳过隐藏、链接、嵌套仓库、第三方、构建、SDK 和鸿蒙兼容模板目录。工作区成员由工作区根统一处理。单包出错后继续其它独立包，结束时列出失败目录并返回首个失败码。中断后保留已完成的结果。

脚本从指定位置向上查找最近声明 `dependencies.flutter.sdk: flutter` 的工程。字体等列表项可以重复使用 `family`，不参与依赖匹配。向上查找未命中时，向下搜索跳过 `.codex`、`.pub-cache`、`pub-cache` 等缓存目录，只接受唯一候选。运行 `doctor` 时优先从所选 SDK 的 `bin` 目录查找 Flutter 和 Dart，系统 `PATH` 保持不变。

源码采用同名目录；Bundle、后台会话和旧状态清单中的原资源名称由发布复制阶段保留。实际自身文件与逻辑资源目录分别解析，支持目录整体搬迁、中文和空格路径及工程外启动目录。

安装、依赖获取、构建、清理、授权或配置写入均沿用原功能的保护与取消边界；不因为测试或路径迁移自动执行。日志保留原脚本或上级面板的位置与纯文本内容，详细模式见源码和上级功能说明。

已核对原解释器语法、源码及旧发布路径的隔离寻址和受影响测试；真实 SDK 获取、应用构建、设备和安装后菜单另验。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
