# 【MacOS】⬆️Pod_Update.command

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

> 当前总行数：24（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

脚本名称：【MacOS】⬆️Pod_Update.command

核心用途：在目标 Podfile 所在目录执行一次依赖更新，网络选择由工程自己的适配入口负责。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、运行与资源 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

在 Finder 的「iOS 开发辅助工具」中选「Pod Update」。阅读说明后按回车继续，按 Ctrl+C 取消。Apple Silicon 使用 Rosetta 运行 `pod update`。Intel 另有执行选择，回车跳过，输入任意字符后回车执行。更新成功后才会尝试创建工作空间的桌面链接。

实际源码：[./【MacOS】⬆️Pod_Update.command](./【MacOS】⬆️Pod_Update.command)。保留完整上级功能包，先阅读上级说明中的模式、参数、依赖及影响范围；本说明不把源码整理等同于已安装或已部署。

分发器把所选目录传给 `JOBS_IOS_PROJECT_DIR`，脚本根据该目录定位 `Podfile`。输入和输出直连终端，项目自己的下载进度与交互原样保留。脚本只向本次更新进程传入 `JOBS_POD_OUTER_SUMMARY=1` 和私有的 `JOBS_POD_RESULT_FILE`，由外层统一给出结论。支持此约定的项目有步骤跳过时写一行 `skip`。脚本读取后清理临时文件。

| 本次结果 | 终端结论 | 退出码 |
| --- | --- | --- |
| 更新成功 | 绿色 `[OK]` | `0` |
| 用户跳过更新，或项目报告部分步骤跳过 | 黄色 `[SKIP]`，文字区分两种情况 | `0` |
| 更新失败 | 红色 `[ERROR]`，即便项目已报告跳过也按失败处理 | 保留命令的非零退出码 |

脚本自身的纯文本日志保存在 `$TMPDIR/【MacOS】⬆️Pod_Update.log`，没有 `TMPDIR` 时使用 `/tmp`。设置 `NO_COLOR` 可关闭终端颜色。

脚本只读检查 `Podfile` 中的网络适配和选源调用。它从 `Podfile` 所在目录查找 `Scripts/ScriptsByPods/`、其下的 `Cocoapods相关脚本/` 和旧布局 `ScriptsByPods/`。若 `Podfile` 引用了 `../Scripts/ScriptsByPods/`，也检查该目录。网络、归档、选源三个模块可直接存放或置于同名目录中。找到入口后仍由工程验证实际网络。未找到时提示并继续使用工程原有配置。

接入 `jobs_pod_output.rb` 的工程在彩色终端用绿色下划线标出下载源和代理地址，警告与错误行也保留这个标记。纯文本输出和日志不加颜色。

仅检查语法：

```shell
/bin/zsh -n "./【MacOS】⬆️Pod_Update.command"
```

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、路径、风险和验证 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

影响范围：可能修改项目依赖、生成文件、构建产物或开发工具配置。

源码采用同名目录；Bundle、后台会话和旧状态清单中的原资源名称由发布复制阶段保留。实际自身文件与逻辑资源目录分别解析，支持目录整体搬迁、中文和空格路径及工程外启动目录。

安装、依赖获取、构建、清理、授权或配置写入均沿用原功能的保护与取消边界；不因为测试或路径迁移自动执行。日志保留原脚本或上级面板的位置与纯文本内容，详细模式见源码和上级功能说明。

已核对原解释器语法、源码及旧发布路径的隔离寻址和受影响测试；真实 SDK 获取、应用构建、设备和安装后菜单另验。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
