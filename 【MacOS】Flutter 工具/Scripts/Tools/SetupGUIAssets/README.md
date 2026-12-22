# Flutter 配置窗口终端资源

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、来源与许可证](#jobs-toc-heading-2)
- [二、终端桥与输出](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：10（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[terminal.html](./terminal.html) 仅供原生 WebKit 窗口加载，承接 PTY 的 ANSI 输出、fzf、按键与窗口尺寸变化。页面禁止网络连接及远程导航。显示滚动缓冲区为 50,000 行，完整输出另由原生窗口写入本机私有 `terminal.raw.log`，不以滚动缓冲区代替完整日志。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、来源与许可证</span><!-- jobs-toc:heading-end -->

随包固定 [xterm.js](https://github.com/xtermjs/xterm.js) `6.0.0` 与 `@xterm/addon-fit` `0.11.0`，均为 MIT。发布包来自 npm 官方注册源，按元数据的 SHA-512 `integrity` 核对后提取原始分发文件，第三方文件保持原样。版本、来源 URL、完整摘要分别见 [xterm.source.json](./xterm.source.json)、[addon-fit.source.json](./addon-fit.source.json)，许可证见 [xterm.LICENSE](./xterm.LICENSE) 和 [addon-fit.LICENSE](./addon-fit.LICENSE)。运行时不需要 Node.js、npm 或 CDN。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、终端桥与输出</span><!-- jobs-toc:heading-end -->

键盘、粘贴及终端查询由 xterm 的 `onData/onBinary` 交给本地 `pty` 桥。页面只转发按键，一键配置的 fzf 菜单由脚本处理。首项为返回且有下一项时，光标默认停在第二项，需按回车确认。连续按 `←` 回到最外层后，按提示回车可重新进入菜单，`Esc` 或 `Ctrl+C` 可取消。

终端四周的留白设在 `#terminal` 外层。拖动分隔条或调整窗口尺寸时，Fit 按内侧可用空间计算完整行列，再将新尺寸发给 PTY。滚到底部时，最后一行文字和光标都在可见范围内。输出以 Base64 字节传入，避免把终端内容作为 JavaScript 源码解释。

终端保留脚本的绿色自述和红色粗体确认提示。普通输出按行首标记区分绿色成功、黄色警告、红色错误和紫色说明。Gradle 与 Flutter 的版本详情和 `flutter --version --machine` 的版本 JSON 标绿。URL 优先显示为蓝色下划线，地址结束后恢复本行颜色。浅色与深色主题切换后，已有内容随之重绘。配色只影响终端显示，`terminal.raw.log` 保留原始 PTY 输出。业务入口和状态协议见[上级脚本说明](../../README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
