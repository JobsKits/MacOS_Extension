# 【MacOS】DownloadProjectGradle.zsh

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

脚本名称：DownloadProjectGradle.zsh。

核心用途：按项目固定 Wrapper 版本及所选 Java 校验、下载 Gradle 并预热构建插件。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、运行与资源 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

运行提示：自述回车后 fzf 选自动 / 官方 / 镜像，Ctrl+C / Esc 取消；--check 只读不联网；source 只定义函数。

实际源码：[./【MacOS】DownloadProjectGradle.zsh](./【MacOS】DownloadProjectGradle.zsh)。保留完整上级功能包，先阅读上级说明中的模式、参数、依赖及影响范围；本说明不把源码整理等同于已安装或已部署。

解释器为系统 `/bin/zsh`。独立交互入口保留原自述、确认和日志；后台 worker、转发器和 source 库遵守其原调用协议。需要 SDK、Xcode、Dart 或其它工具的能力继续按原入口检查，目录包装不新增 Python / Node / Ruby 业务依赖。

Gradle 官方固定 ZIP 默认按出口地区选源。仅大陆出口优先腾讯镜像，境外或地区未知时只在官方地址间切换。低速时依次尝试备用源，每个来源单独续传，摘要始终使用项目锁定值或 Gradle 官方值。自定义 URL 保持原样。

自动模式在中国大陆优先为 Google Maven、Maven Central 和 Gradle 插件门户的公共工具链依赖添加临时阿里云镜像。境外或地区未知时沿用工程仓库。插件镜像通过本轮 `--init-script` 绑定到实际声明的公共源，保留私库顺序。官方模式不添加镜像。公共仓库发生临时断连时只重试 `Gradle help`，保留已下载的缓存。允许镜像时与工程原线路交替尝试，默认从 2 秒开始退避，最长间隔 30 秒，可按 `Ctrl+C` 停止。私库、认证、证书和版本错误直接返回。

仅检查语法：

```shell
/bin/zsh -n "./【MacOS】DownloadProjectGradle.zsh"
```

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、路径、风险和验证 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

影响范围：用户 Gradle 缓存、普通构建配置缓存与项目脚本执行；不改 Wrapper、AGP 或系统代理。

源码采用同名目录；Bundle、后台会话和旧状态清单中的原资源名称由发布复制阶段保留。实际自身文件与逻辑资源目录分别解析，支持目录整体搬迁、中文和空格路径及工程外启动目录。

安装、依赖获取、构建、清理、授权或配置写入均沿用原功能的保护与取消边界；不因为测试或路径迁移自动执行。日志保留原脚本或上级面板的位置与纯文本内容，详细模式见源码和上级功能说明。

已核对原解释器语法、源码及旧发布路径的隔离寻址和受影响测试；真实 SDK 获取、应用构建、设备和安装后菜单另验。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
