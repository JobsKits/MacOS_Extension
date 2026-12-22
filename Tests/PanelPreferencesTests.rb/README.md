# <span id="前言">管理面板主题与语言隔离验证</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、运行方式](#jobs-toc-heading-2)
- [二、覆盖与隔离边界](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：20（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

> [PanelPreferencesTests.rb](./PanelPreferencesTests.rb) 编译实际面板源码，以原生 [**AppKit**](https://developer.apple.com/documentation/appkit) 控件和临时用户偏好域核对主题、语言、偏好保存与切换时的任务状态保留；不执行扩展安装或卸载。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、运行方式 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

在仓库根目录运行，需要 [**MacOS**](https://www.apple.com/macos/) 图形桌面、[**Ruby**](https://www.ruby-lang.org/) 和已有的 [**Xcode**](https://developer.apple.com/xcode/) 命令行工具；测试不安装依赖。

```shell
ruby ./Tests/PanelPreferencesTests.rb/PanelPreferencesTests.rb
```

在 `MacOS@Extension` 下运行以下命令，可单独复拍[管理面板](../../管理面板/README.md)的两张简中截图。命令会覆盖 `Screenshots/manager.png` 和 `Screenshots/edit.png`，可将输出目录改为临时目录进行比对。测试只在离屏窗口中勾选四项、进入组内编辑并检查箭头状态。

```shell
JOBS_PANEL_PREVIEW_DIR="$PWD/管理面板/Screenshots" \
  ruby ./Tests/PanelPreferencesTests.rb/PanelPreferencesTests.rb --name test_native_manager_screenshots
```

默认编译产物与面板预览保存在临时目录，结束后清理。设置 `JOBS_PANEL_PREVIEW_DIR` 可将 `english-day.png`、`traditional-night.png`、`simplified-light-status-columns.png`、`tibetan-light-full.png` 和 `german-dark-full.png` 保留到指定输出目录，供辅助检查；预览仅包含测试构造的面板状态，离屏绘制不含全部系统合成效果，完整画面仍需桌面实测。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、覆盖与隔离边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 十种语言逐组核对「✍️ 编辑」与「✅ 完成」的图标、本地化文案及按钮宽度，检查两种状态不截断标题，也不挤占已选数。
- 核对黑夜、白天、跟随系统、液态玻璃，以及简体中文、繁体中文、藏文、英文、日文、法文、西班牙文、德文、俄罗斯文、韩文及跟随系统；默认值、保存与恢复在临时偏好域内验证，同时核对右上角布局、窗口缩放、窄窗回退，以及安装位置与两个清理控件同排、垂直居中和统一间隔。
- 核对系统首选界面语言的十种语言识别与未知语言的英文回退，以及系统区域通知、应用重新激活后的刷新；反复切换后保留功能勾选、当前状态、执行中标记和原始日志；「应用程序」路线切换安装 / 卸载也保留自动清理的勾选或取消状态，卸载时隐藏且不传清理参数。
- 逐项核对七种新增语言的完整目录和动态占位符；以原生全功能面板检查长文本、藏文字体、状态固定列及 1440 / 1024 / 800 宽度布局及矮屏单列滚动。
- 逐字节对照总面板和根联合 App 管理快照。跨面板核对结果统计、进度文案、玻璃效果和译文入口。单任务独立包与随包快照之间额外比对完整计时和收尾实现。总面板的双任务收尾由[部署位置测试](../DeploymentLocationPanelTests.rb/README.md)验证。实测窄窗与授权按钮同屏的计时布局，并模拟减少透明度和增强对比度。
- 测试不改系统主题、系统语言或真实用户的面板偏好，不调用安装器、系统登记、卸载或文件管理器重启；原生控件隔离结果不能代替目标系统桌面的完整视觉验收。

<!-- jobs-language-terminal-style-v1 -->

**终端配色保护：** `PanelPreferencesTests.rb` 直接运行时，在可可靠保存与恢复配色的交互终端中临时使用黑底白字和统一强调色；正常退出、失败及可捕获中断后恢复进入前的配色，保留原业务清理和退出状态。导入本文件不接管终端；无法可靠保护、纯文本模式或无交互终端时按纯文本约定降级。运行中另行修改的颜色会保留并报告冲突，强制终止后可按运行提示使用独立恢复入口。 此实现保留原解释器选项和预载状态；无可用 fork、Windows 或预载多线程时不重启脚本，以纯文本继续。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
