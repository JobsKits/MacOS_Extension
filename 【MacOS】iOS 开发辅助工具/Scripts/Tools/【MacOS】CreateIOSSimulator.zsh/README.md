# `【MacOS】CreateIOSSimulator.zsh`

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、调用与验证](#integration)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：11（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

随包提供 [**Xcode**](https://developer.apple.com/xcode/) 模拟器创建工具，复用 MacOS 桌面右键的流程。

## 一、<span id="integration">调用与验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

由 [Terminal 分发器](../【MacOS】DispatchIOSTools.zsh/README.md)或项目运行脚本调用。阅读绿色自述后按回车，依次选机型、系统，再输入模拟器名称。直接回车采用默认名，重名或格式有误时重新输入。绿色清单列出机型、系统和模拟器名，黄色文字说明兼容性、工具链和日志位置。核对后在「创建并启动上述模拟器」上按回车才会创建。项目运行入口使用创建回执中的设备标识。

[**fzf**](https://formulae.brew.sh/formula/fzf) 菜单若首行是返回，未筛选时默认定位第二行。按 `↑/↓` 或 `Tab` 移动，回车确认。按 `←` 依次从确认页返回命名、系统、机型和自述。回到自述会再次等待回车，沿用本轮体检和日志。按 `Esc` 或 `Ctrl+C` 取消。

在本目录只检查 Shell 语法时，执行以下命令。

```shell
/bin/zsh -n "./【MacOS】CreateIOSSimulator.zsh"
```

具体入口、依赖和设备行为见[工具包说明](../../../README.md#native-workflow)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
