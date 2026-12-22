# 【MacOS】ManageHarmonyFlutterVersion.zsh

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

> 当前总行数：20（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

脚本名称：ManageHarmonyFlutterVersion.zsh，Created by Jobs。

核心用途：查询 CPF-Flutter 的鸿蒙适配 tag，安装或切换指定项目的 FVM SDK。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、运行与资源 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

运行提示：先读自述并回车，选择版本后再按回车安装或切换当前项目。输入其它内容或按 Ctrl+C 取消。`--check` 仅本地只读检查。

自动获取公开 Flutter SDK 时，按当前网络出口选择已验证的路线。只有中国大陆出口优先使用可信大陆镜像。境外和地区未知时只测官方线路，慢速和失败重试也遵守地区限制。显式源、代理及空值保持原样。

实际源码：[./【MacOS】ManageHarmonyFlutterVersion.zsh](./【MacOS】ManageHarmonyFlutterVersion.zsh)。保留完整上级功能包，先阅读上级说明中的模式、参数、依赖及影响范围；本说明不把源码整理等同于已安装或已部署。

解释器为系统 `/bin/zsh`。独立交互入口保留原自述、确认和日志；后台 worker、转发器和 source 库遵守其原调用协议。需要 SDK、Xcode、Dart 或其它工具的能力继续按原入口检查，目录包装不新增 Python / Node / Ruby 业务依赖。

仅检查语法：

```shell
/bin/zsh -n "./【MacOS】ManageHarmonyFlutterVersion.zsh"
```

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、路径、风险和验证 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

影响范围：确认后准备缺失 FVM、隔离 SDK 缓存和项目绑定；保留 IDE / ignore 配置。

查询版本清单前，脚本核对 [**Git**](https://git-scm.com/) 对 `refs/tags/*` 返回的实际标签引用。随后读取并筛选鸿蒙版本，下载前继续核对所选标签的精确引用。 下载后把核验通过的发布标签保存到 SDK 本地 Git 仓库。旧缓存缺少标签时，优先复用已下载的 Git 对象。若当前提交的生成版本记录仍为 `0.0.0-unknown`，先将旧记录移到本轮日志目录，再由 Flutter 重新生成版本信息。

键盘选择使用 ↑/↓ 或 Tab 导航、回车确认；按 Esc 或 Ctrl+C 取消。子层按 ← 返回真实上一层，仍有效的查询会保留；候选变化后清空失效查询。返回、取消和选择器失败均不启动所选业务。

健康 fzf 直接复用；仅调用方已经确认的交互流程在缺失或损坏时沿 Homebrew 依赖链准备并复检。临时网络失败持续重试，Ctrl+C 可结束；确定的本地、认证、许可或版本错误停止。选择器不向 Shell 启动文件写入配置。只读检查不修复；非终端不等待交互。供 source 的库仅注册能力，不在加载时安装或重复确认。

源码采用同名目录；Bundle、后台会话和旧状态清单中的原资源名称由发布复制阶段保留。实际自身文件与逻辑资源目录分别解析，支持目录整体搬迁、中文和空格路径及工程外启动目录。

安装、依赖获取、构建、清理、授权或配置写入均沿用原功能的保护与取消边界；不因为测试或路径迁移自动执行。日志保留原脚本或上级面板的位置与纯文本内容，详细模式见源码和上级功能说明。

已核对原解释器语法、源码及旧发布路径的隔离寻址和受影响测试；真实 SDK 获取、应用构建、设备和安装后菜单另验。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
