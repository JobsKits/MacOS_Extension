# Jobs Finder 扩展管理面板

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、源码和成品](#sources)
- [二、操作和排序](#use)
- [三、构建与更新成品](#release)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：39（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

**使用面板**　双击 [JobsFinderManager.app](./JobsFinderManager.app)。请保留整个 `MacOS@Extension` 目录，管理器要读取同级的 [Scripts](../Scripts/README.md) 和功能包。管理面板默认空选，打开窗口不会安装、卸载或清理。

## 一、<span id="sources">源码和成品</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

macOS 总面板分 18 组，共 226 个可选功能。「文件与通用工具」中的[🏠 打开项目官网](../【MacOS】打开项目官网/README.md)对应 `project-website`，默认在「打开 README.md」之后。「Git 工具」的 15 个开关包括三项建仓、配置过滤器和十一项[Git 操作](<../【MacOS】IDE 项目工具 ／ Git操作/README.md>)。「仅add」对应 `git-add`、「add+commit」对应 `git-add-commit`、「add+commit+push」对应 `git-add-commit-push`、「commit+push」对应 `git_empty_commit_push`。[🪆 加入父仓库](../【MacOS】加入父仓库/README.md)对应 `git-add-to-parent`，默认在「仅push」之后。各项均可单独勾选，更新和卸载保留同组其他选择。

**双端管理面板**　点击截图查看原图。macOS 截图来自 2026-12-24 的 225 项面板。Windows 截图来自 2026-12-22 的 197 项面板，当时尚无「加入父仓库」。

| 操作 | **macOS · Finder** | **Windows · 资源管理器** |
| --- | --- | --- |
| **勾选功能** | [![macOS · Finder · 勾选功能](./Screenshots/manager.png)](./Screenshots/manager.png) | [![Windows · 资源管理器 · 勾选功能](./Screenshots/Windows/manager.png)](./Screenshots/Windows/manager.png) |
| **组内排序** | [![macOS · Finder · 组内排序](./Screenshots/edit.png)](./Screenshots/edit.png) | [![Windows · 资源管理器 · 组内排序](./Screenshots/Windows/edit.png)](./Screenshots/Windows/edit.png) |

macOS 图中勾选了四项。右侧蓝色「已选择」表示本次准备执行的操作，点击「安装 / 更新」才会提交。

**修改界面**　用 Xcode 打开 [JobsFinderManager.xcodeproj](./JobsFinderManager.xcodeproj)，选择共享方案 `JobsFinderManager` 和「我的 Mac」。按 `⌘R` 运行，按 `⌘U` 测试。调试前若有旧面板在后台，先在空闲时选「完全退出」，否则会恢复原窗口。

| 入口 | 用途 |
| --- | --- |
| [SelectFinderExtensionFeatures.swift](./SelectFinderExtensionFeatures.swift) | AppKit 窗口、功能清单、勾选、排序、进度、日志和任务切换。 |
| [FinderManagerProject.swift](./FinderManagerProject/FinderManagerProject.swift) | Xcode 应用入口。运行方案从工程位置找后台，双击成品从应用所在目录找。缺少后台时可重新选择完整的 `MacOS@Extension`。 |
| [ManagerPanelTranslations.json](./ManagerPanelTranslations.json) | 面板翻译对照表。修改后核对 Swift 内嵌文本与[偏好测试](../Tests/PanelPreferencesTests.rb/PanelPreferencesTests.rb)。 |
| [管理后台](../Scripts/【MacOS】ManageFinderExtensions.zsh/【MacOS】ManageFinderExtensions.zsh) · [启动支持库](../Scripts/【MacOS】FinderManagerGUI.zsh/README.md) | 工程导航器的「共享后台与启动入口」直接引用同一份脚本。 |
| [原生测试](./Tests/JobsFinderManagerTests/JobsFinderManagerTests.swift) · [功能行测试](../Tests/ManagerFeatureRowTests.rb/README.md) | 校验资源、迁移与窗口行为。测试使用隔离的宿主或夹具，不提交真实管理任务。 |

[原有 App](../【MacOS】🧩管理Finder扩展.app) 和 [命令入口](../【MacOS】🧩管理Finder扩展.command) 优先打开本目录的签名成品。启动时检查程序身份、签名、图标和两份 Swift 源文件指纹。成品缺失、校验不符或显式指定缓存路径时，使用原来的 `swiftc` 缓存流程。已安装的联合 App 有自己的[管理快照](../Scripts/【MacOS】联合App管理.zsh/README.md)，更新源码不会修改已安装的副本。

## 二、<span id="use">操作和排序</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 默认使用「应用程序」中的联合 App，安装成功后清除此轮构建产物。切换安装和卸载保留勾选。卸载时可点「🧹 清除构建产物」，清理时也可切换页签提交卸载。每项按点击时的勾选执行。操作同一联合 App 时，另一项等待解锁后继续。两项都结束后才能安装或更新。
- 组标题右端点「✍️ 编辑」，浅绿 ↑ 和浅黄 ↓ 每次移动一行。组内允许拖动插入，只有首行不能上移、末行不能下移。点「✅ 完成」回到勾选状态。按钮按当前语言中较长的标题等宽显示。
- 顺序随调整保存到当前用户的 `~/Library/Application Support/JobsFinderExtensions/feature-order.conf`。新版联合菜单按稳定的功能标识恢复顺序，其他应用或系统的菜单由 Finder 安排。[菜单顺序](../Scripts/OrderedFinderMenu/README.md)

macOS 两张图取自同一 [AppKit 测试窗口](../Tests/PanelPreferencesTests.rb/README.md)的完整内容区。测试使用临时偏好，未提交安装任务。

## 三、<span id="release">构建与更新成品</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

应用最低支持 macOS 12，测试目标为 macOS 14 及以上。日常调试使用 Xcode 的构建目录，保留发布成品。在本目录运行以下命令，可从临时构建目录取出通用版。

```zsh
(
  set -e
  output="$(mktemp -d)"
  xcodebuild -project JobsFinderManager.xcodeproj -scheme JobsFinderManager \
    -configuration Release -destination 'generic/platform=macOS' \
    -derivedDataPath "$output" ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO build
  app="$output/Build/Products/Release/JobsFinderManager.app"
  codesign --verify --deep --strict "$app"
  lipo -archs "$app/Contents/MacOS/JobsFinderManager"
  open -R "$app"
)
```

完全退出旧面板后，在 Finder 将显示的成品复制到本目录，替换同名 App。工程使用本地临时签名，未做 Developer ID 公证。仅更新管理界面无需重新安装扩展。若修改了联合菜单代码，需要在总面板中更新对应的已装功能才会改变 Finder 中的实际菜单。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
