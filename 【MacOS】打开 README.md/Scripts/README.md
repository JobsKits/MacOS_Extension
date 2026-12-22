# 打开 README.md 的管理脚本

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、执行顺序](#scripts)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：10（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

双击[管理入口](../【MacOS】管理打开README文档Finder扩展.command)，选择「打开 README.md」，再点击「安装 / 更新」或「卸载」。确认前关窗即可取消。使用条件和菜单范围见[功能说明](../README.md)。

## 一、<span id="scripts">执行顺序</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

- [单包管理器](./【MacOS】ManageExtension.zsh/README.md)只接受 `open-readme`。完整仓库使用总面板，单独复制整个目录后由[面板启动器](./【MacOS】FinderManagerGUI.zsh/README.md)编译[随包面板](./ManagementPanel.swift)。
- 确认安装后用 Xcode 构建 [JobsReadmeOpener](../JobsReadmeOpener.xcodeproj/project.pbxproj)。[部署库](./【MacOS】AppDeployment.zsh/README.md)核对签名与登记位置，[联合管理资源](./【MacOS】联合App管理.zsh/README.md)支持从已安装的联合 App 管理此功能。
- 独立构建使用本包的 `work/DerivedData`。默认安装到「应用程序」，可选择成功后清理本轮构建产物。使用本地构建目录时需保留运行中的 App。卸载仅处理指定位置的功能和登记，文档保持原样。
- 面板显示操作进度。独立后台日志位于 `${TMPDIR:-/tmp}/JobsReadmeOpenerManage.log`。日常点击时，FinderSync 将请求交给[配套应用](../JobsReadmeOpener/AppDelegate.swift)复核并用系统默认应用打开文档，不执行上述管理脚本。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
