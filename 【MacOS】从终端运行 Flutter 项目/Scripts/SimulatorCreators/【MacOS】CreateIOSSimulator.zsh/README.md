# 随包新建 iOS 模拟器

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行与影响](#usage)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> [创建脚本](./【MacOS】CreateIOSSimulator.zsh) 沿用桌面创建流程，使用本机已安装的 [**Xcode**](https://developer.apple.com/xcode/) 和可用 [**iOS**](https://developer.apple.com/ios/) Runtime，并向 Flutter 运行器回传本轮设备。

## 一、<span id="usage">运行与影响</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```shell
/bin/zsh ./CreateIOSSimulator.zsh
/bin/zsh ./CreateIOSSimulator.zsh --check
/bin/zsh ./CreateIOSSimulator.zsh --help
```

- 在「从终端运行 Flutter 项目」中选择新建模拟器，用 [**fzf**](https://github.com/junegunn/fzf) 先选机型，再选已安装的系统版本。然后输入名称，回车采用默认名。名称通过检查后直接创建并启动。重名或格式有误时可重新输入，按 `←` 返回系统选择，按 `Ctrl+C` 取消。
- 创建后启动设备、打开系统模拟器界面，并有界等待 `simctl bootstatus`。不删除、关闭或重置已有设备，不安装工具或 Runtime。
- `--check` 只读体检工具链和可用组合，`--help` 只显示帮助。交互日志位于系统临时目录，实际位置显示在终端；失败保留已创建的设备并显示可追踪的 UDID。
- Flutter 运行器根据本轮私有回执等待指定 UDID 进入设备列表，随后继续原 Dart 入口。

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

用 `↑/↓` 或 `Tab` 选择，回车确认。子层按 `←` 返回上层，按 `Esc` 或 `Ctrl+C` 取消。返回时保留有效查询，候选变化后清空失效查询。返回、取消和选择器失败均不创建设备。

终端用绿色显示已选机型和系统。直接调用脚本时，自述处按空回车继续，非空输入重等。选好机型和系统后，最终确认菜单默认停在「返回上一层」，选中「创建并启动上述明确组合」再回车才创建。

健康 fzf 直接复用；仅调用方已经确认的交互流程在缺失或损坏时沿 Homebrew 依赖链准备并复检。临时网络失败持续重试，Ctrl+C 可结束；确定的本地、认证、许可或版本错误停止。选择器不向 Shell 启动文件写入配置。只读检查不修复；非终端不等待交互。供 source 的库仅注册能力，不在加载时安装或重复确认。

Homebrew 下载按当前公网出口选源。仅中国大陆出口优先测试清华和中科大镜像。境外和地区未知时只测官方线路，低速或失败重试也不访问大陆镜像。跳过更新且无需下载时不探测。保留用户显式源，不改全局配置。 交互终端的退出码零绿、非零红，日志为纯文本。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
