# 回归测试入口

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、脚本导航](#jobs-toc-heading-2)
- [二、联合 App 自定义菜单验证](#jobs-toc-heading-3)
- [三、独立构建目录背景菜单顺序验证](#jobs-toc-heading-4)
- [四、Git 菜单与终端启动器](#git-push-tests)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：70（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

脚本测试按同名目录组织，<u>[**Swift**](https://www.swift.org/)</u> 菜单测试从源码编译。运行前请确认依赖和实际影响。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、脚本导航 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- [构建产物识别测试](./BuildArtifactProjectTests.swift)与终端或 iOS 包中的 `DependencyProjectValidator.swift` 一起编译，将一份或多份 `【MacOS】CleanBuildArtifacts.zsh` 的路径作为参数传入。对比 Finder 识别结果和脚本的 `--detect`，只使用临时工程。
- [管理面板独立工程](../管理面板/README.md)中按 `⌘U` 测试应用宿主、相对路径及按钮行为。[功能行测试](./ManagerFeatureRowTests.rb/README.md)遍历 18 组 220 行，[启动测试](./GUIHostIdentityTests.rb/README.md)校验成品与缓存切换。
- [编程语言原生菜单测试](../【MacOS】编程语言开发辅助工具/README.md#tests)及[命令测试](../【MacOS】编程语言开发辅助工具/Tests/【MacOS】LanguageCommands.zsh/README.md)覆盖七种语言、52 个开关、混合工程、普通目录隐藏及顺序偏好。
- [管理器动作映射](./FinderManagerTests.rb/README.md)及[面板逐行编辑](./ManagerFeatureRowTests.rb/README.md)覆盖独立勾选、箭头移动、拖动插入位置和排序文件。
- [Git 建仓菜单与启动器](./GitInitializerTests.swift)（[编译方式](../【MacOS】新建Git本地仓并同步/README.md#tests)）和[终端业务回归](./GitInitializerScriptTests.rb/README.md)
- [Git 菜单与启动器](./GitPusherTests.swift)（[编译方式](#git-push-tests)），共用[推送与 GitHub 业务回归](./GitInitializerScriptTests.rb/README.md)
- [ManagementGUIBackendTests.rb](./ManagementGUIBackendTests.rb/README.md)
- [PortableLauncherTests.rb](./PortableLauncherTests.rb/README.md)
- [HiddenFilesInstallerIntegrationTests.rb](./HiddenFilesInstallerIntegrationTests.rb/README.md)
- [RunRevocationInstallerIntegrationTests.rb](./RunRevocationInstallerIntegrationTests.rb/README.md)
- [IOSToolsInstallerIntegrationTests.rb](./IOSToolsInstallerIntegrationTests.rb/README.md)
- [DesktopFinderMenuTests.rb](./DesktopFinderMenuTests.rb/README.md)
- [FileCreatorInstallerIntegrationTests.rb](./FileCreatorInstallerIntegrationTests.rb/README.md)
- [IOSToolsCodeSnippetsTests.rb](./IOSToolsCodeSnippetsTests.rb/README.md)
- [AndroidSimulatorRepairInstallerIntegrationTests.rb](./AndroidSimulatorRepairInstallerIntegrationTests.rb/README.md)
- [FlutterMaintenanceResourceParityTests.rb](./FlutterMaintenanceResourceParityTests.rb/README.md)
- [磁盘清理与 Dart 依赖保护](./DiskCleanupPubTests.rb/README.md)
- [FinderManagerPanelTests.rb](./FinderManagerPanelTests.rb/README.md)
- [FinderManagerPreflightTests.rb](./FinderManagerPreflightTests.rb/README.md)
- [AndroidSimulatorInstallerIntegrationTests.rb](./AndroidSimulatorInstallerIntegrationTests.rb/README.md)
- [SidebarBasicMenuTests.rb](./SidebarBasicMenuTests.rb/README.md)
- [TerminalFeaturePanelTests.rb](./TerminalFeaturePanelTests.rb/README.md)
- [HarmonySimulatorInstallerIntegrationTests.rb](./HarmonySimulatorInstallerIntegrationTests.rb/README.md)
- [HarmonySimulatorRepairInstallerIntegrationTests.rb](./HarmonySimulatorRepairInstallerIntegrationTests.rb/README.md)
- [IPAResignInstallerIntegrationTests.rb](./IPAResignInstallerIntegrationTests.rb/README.md)
- [FinderFeatureSelectionTests.rb](./FinderFeatureSelectionTests.rb/README.md)
- [FlutterInstallerIntegrationTests.rb](./FlutterInstallerIntegrationTests.rb/README.md)

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、联合 App 自定义菜单验证 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

[打开项目官网测试](./ProjectWebsiteTests.rb/README.md)用临时目录检查普通与隐藏官网、缺少首页、同名文件、多选、替身、过期目标及独立和联合菜单。运行 `ruby Tests/ProjectWebsiteTests.rb/ProjectWebsiteTests.rb` 一并验证独立面板和模拟的 GitHub Pages 响应，无需注册扩展。

[OrderedFinderMenuTests.swift](./OrderedFinderMenuTests.swift) 编译生产 Finder 扩展主对象，使用临时安装包和替身功能。覆盖重复打开时的固定排序、仅显示适用的执行权限动作、嵌套菜单和 AppKit 动作分发，点击时复核过期目标、权限或已移除功能。测试只修改临时文件的权限。启用 `FINDER_GROUP_TESTS` 后还会核对[组名范围](../Scripts/OrderedFinderMenu/FinderGroupClicks.swift)、普通命令放行和父级限定，无需辅助功能授权。真实点击须在已授权的 Finder 菜单单独验证。

在 `MacOS@Extension` 目录编译并运行：

```shell
test_dir="$(mktemp -d "${TMPDIR:-/tmp}/jobs-ordered-finder-menu.XXXXXX")"
xcrun swiftc -swift-version 5 -D FINDER_GROUP_TESTS -parse-as-library \
  Scripts/OrderedFinderMenu/FinderGroupClicks.swift \
  Tests/OrderedFinderMenuTests.swift \
  Scripts/OrderedFinderMenu/OrderedFinderMenu.swift \
  -o "$test_dir/OrderedFinderMenuTests"
"$test_dir/OrderedFinderMenuTests"
```

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、独立构建目录背景菜单顺序验证 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

[OrderedDesktopMenuTests.swift](./OrderedDesktopMenuTests.swift) 编译真实 AppKit 菜单协调器与原请求解析器，覆盖全部十五种安装子集、唯一展示者、过滤、叶开关、复制菜单 tag、精确宿主、失效请求、符号链接及损坏清单。菜单复制后清除 `target`／`representedObject`，由 `NSApplication.sendAction` 将 selector 交给测试 principal，再进入协调器；不直接调用协调器模拟点击。仅使用临时目录和业务运输替身，不注册扩展、不打开宿主、不操作模拟器或真实文件。

在 `MacOS@Extension` 目录运行：

```shell
xcrun swiftc -parse-as-library \
  Tests/OrderedDesktopMenuTests.swift \
  JobsDesktopTools/Shared/OrderedDesktopMenu/*.swift \
  JobsDesktopTools/Shared/DesktopMenuAction/DesktopMenuAction.swift \
  JobsDesktopTools/Shared/DesktopMenuRequest/DesktopMenuRequest.swift \
  JobsFileCreator/Shared/FileCreationContext/FileCreationContext.swift \
  JobsFileCreator/Shared/FileCreationRequest/FileCreationRequest.swift \
  JobsDiskSpaceInfo/Shared/DiskCleanupRequest.swift \
  JobsEnvironmentUpdater/Shared/EnvironmentUpdateRequest.swift \
  -o "${TMPDIR%/}/JobsOrderedMenuTests"
"${TMPDIR%/}/JobsOrderedMenuTests"
```

共享协调器与只读磁盘标题实现随各独立功能包提供；四份协调器及四份磁盘显示源码必须逐字节一致。原各功能菜单测试保留无共享清单的独立路径，不能以其单独通过代替本套联合菜单验证。

[四包真实 principal 回归](./OrderedDesktopPrincipalTests.rb/README.md) 分别编译 JobsFileCreator、JobsDesktopTools、JobsEnvironmentUpdater、JobsDiskSpaceInfo 的完整生产 `FinderSync.swift`，调用真实 `menu(for:)`。同文件测试 extension 只注入临时协调器与宿主运输替身，验证每项菜单的 target 为当前 principal、principal 响应复制项 action，并通过 AppKit selector 分发到精确宿主。磁盘清理 UUID 协议及重复票据一并核验；测试不发送 AppleEvents、不启动 Terminal 或执行清理。

```shell
ruby Tests/OrderedDesktopPrincipalTests.rb/OrderedDesktopPrincipalTests.rb
```

## 四、<span id="git-push-tests">Git 菜单与终端启动器</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在当前 `Tests/` 目录运行。测试注入选中项和功能开关，检查实际菜单中只有一个「🌿 Git操作」分组，并核对拉取、仅add、add+commit、add+commit+push、commit+push、仅push 和加入父仓库的默认顺序和独立开关。仅push 和加入父仓库限工作树根目录，暂存和提交支持从子目录定位工作树根。临时目录覆盖嵌套仓、子模块、独立工作树与过期请求，替代脚本校验终端参数。测试不会登记扩展或访问远端。

```shell
output="$(mktemp -d)/GitPusherTests"
project='../【MacOS】IDE 项目工具 ／ Git操作'
xcrun swiftc -D JOBS_ORDERED_FINDER_MENU \
  "$project"/Shared/{ProjectMenuAction,GitRepositoryValidator}.swift \
  "$project"/JobsProjectToolsFinderSync/FinderSync.swift \
  '../【MacOS】用 Android Studio 打开项目'/JobsAndroidStudioFinderSync/{XcodeProjectDetector,FlutterProjectValidator}.swift \
  '../【MacOS】Git 提交回退'/JobsGitRollbackShared/GitRollbackMenuContext/GitRollbackMenuContext.swift \
  '../【MacOS】仅push'/JobsGitPusher/GitPushTerminal/GitPushTerminal.swift \
  ./GitPusherTests.swift -o "$output" && "$output"
```

可在测试程序后追加 `JobsProjectTools.app` 路径，额外检查包内是否有 `PushGitRepository.zsh` 和 `AddToParent.zsh`。实际登记和缺少父仓时默认取消的验证见[子模块脚本回归](./GitAddToParentTests.rb/README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
