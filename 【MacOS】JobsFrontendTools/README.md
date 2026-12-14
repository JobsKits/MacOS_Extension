# <span id="前言">JobsFrontendTools</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

[toc]

---

## 一、<span id="usage">运行 RN 及其他项目</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

1、打开 [Finder 扩展总管理入口](../【MacOS】🧩管理Finder扩展.command)，在对应项目组勾选要安装的具体动作，再点“安装 / 更新”。

2、在 [**Finder**](https://support.apple.com/guide/mac-help/welcome/mac) 中右键单独选中的项目根目录。例如，右键 React Native 项目文件夹，选「⚛️ RN开发相关辅助工具 → ▶️ 从终端运行项目」。

鸿蒙组勾选「🛠️ 用 DevEco-Studio 打开」后，右键单个鸿蒙项目根目录即可从一级菜单直接打开 IDE。系统按 Bundle ID 查找已安装的 DevEco Studio，找不到时会显示提示。

3、Terminal 自述以红色粗体显示所点击的菜单名和本次运行的项目目录名，私有运行日志也以项目名称开头。RN 先选择 iOS 或 Android，再选「真机」或「模拟器」。原生 Android 和鸿蒙直接选择设备类型。两种设备详情都可以在原页选择「刷新设备」。模拟器列表也包含未启动的实例，末项是「新建模拟器…」。新建 iOS 模拟器时，确认菜单上方以绿色显示机型和系统，默认停在「返回上一层」。选择「创建并启动」后等待设备就绪，再运行当前工程。按 `Esc` 或 `Ctrl+C` 取消。首次由宿主控制 Terminal 时，按系统弹窗允许此次权限。

| Finder 子菜单 | 操作范围 |
| --- | --- |
| 🚀 配置开发环境、📥 拉取项目依赖 | 检查工程工具链，依照当前项目清单准备依赖 |
| ▶️ 从终端运行项目、📦 构建与打包 | 选择当前项目可用的本地运行或构建入口 |
| 🧩 提取依赖快照、📤 导入依赖快照、⬆️ 升级项目依赖 | 迁移或更新当前项目支持的依赖 |
| ⚙️ 自动化工具、🩺 项目体检 | 使用项目已有的脚本或任务，检查工具链和项目状态 |
| 🧹 清理构建产物 | 先列出本项目受支持的产物和确认方式，再执行清理 |

- npm 依照工程锁文件安装。当前缓存出现权限错误时，本次进程切换到用户缓存 `~/Library/Caches/JobsFrontendTools/npm`，重试一次。RN 的 Expo 工程在运行或构建前验证项目本地 CLI，缺失时先安装依赖。
- uni-app CLI 工程选择运行或构建目标后，先检查项目能否执行本地 `uni`。缺失或不可用时按工程清单安装依赖，npm 同时安装开发依赖。复检通过后继续所选脚本。纯 HBuilderX 工程仍交给 IDE。
- 用「从终端运行项目」直接启动 uni-app H5 开发脚本时，Vite 就绪后用默认浏览器打开实际服务地址。端口冲突时使用 Vite 重新分配的端口。终端继续运行开发服务，脚本已声明的浏览器选项仍由工程控制。
- JavaScript、Vue 3 等 Web 工程和 uni-app H5 启动开发服务前，终端会显示「温馨提示」。开发服务在当前终端前台运行，继续使用页面时可最小化终端，关闭窗口会停止服务。需要结束时，在终端按 `Ctrl+C`。
- Android 工程没有升级任务或依赖锁时，「升级项目依赖」会提供刷新依赖解析。看到范围提示后直接按回车执行，输入任意字符后按回车取消。终端先显示读取 Gradle 任务、再显示刷新阶段，等待期间约每 10 秒报告用时。Gradle 报错原文留在终端，本轮阶段和结果写入私有日志。[Gradle 依赖刷新](https://docs.gradle.org/current/userguide/dependency_caching.html#sec:refreshing-dependencies)
- 鸿蒙拉取依赖使用 OHPM。配置另需 Hvigor。可以用 `JOBS_HARMONY_CLT_HOME` 指定 DevEco Studio 或 CLI 目录。未找到工具时优先使用当前包内的工具准备入口。真机只补齐所需工具并由本人确认官方许可，系统镜像在模拟器流程中按需获取。[命令行工具镜像目录](https://libsdl.org/harmonyos-devtools/) · [华为工具说明](https://developer.huawei.com/consumer/cn/deveco-studio/resources/)
- 鸿蒙模拟器启动时可能请求本机摄像头权限，用于模拟设备的拍照和视频测试。macOS 显示权限提示，由用户决定是否允许。独立前端宿主声明用途，联合 App 在安装或更新前端宿主时同步该说明。[Apple 摄像头权限说明](https://developer.apple.com/documentation/bundleresources/requesting-authorization-for-media-capture-on-macos)

### 1.1、<span id="harmony-download-network">鸿蒙工具包与系统镜像的下载链路</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 「从终端运行项目」选择「模拟器 → 新建模拟器…」后，缺少工具时会从 SDL 下载约 2.03 GB 的 ARM64 DevEco 命令行工具包。下载前对实际归档使用限时小范围请求测速。默认比较当前链路和本机已启用的代理，显式设置的 curl HTTPS 代理、通用代理或绕过变量（含空值）优先。工具包继续按已审阅的大小和 SHA-256 校验。[SDL 镜像目录](https://libsdl.org/harmonyos-devtools/)
- 可用 `HARMONY_CLT_NETWORK` 选择 `auto`（默认）、`current`（只用当前调用环境）或 `system`（只用已启用的手工系统代理）。终端显示测速结果、实际下载链路、速率和剩余时间。长时间低速或断流后重新测速，对标识一致的归档续传。代理仅传给本次下载命令，可按 `Ctrl+C` 结束。已有同版本 ZIP 时可通过 `HARMONY_CLT_ARCHIVE` 使用本地文件，大小及 SHA-256 照常检查。
- 可启动的系统镜像由官方 DevEco Emulator 查询和下载，默认使用 Emulator 当前链路。需要指定代理时，设置 `HARMONY_IMAGE_HTTP_PROXY` 为带端口且不含凭据的 HTTP(S) 地址。该选项仅传给本次官方在线查询和下载命令。[华为模拟器命令行说明](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/ide-emulator-command-line)

### 1.2、<span id="harmony-run-from-terminal">从终端运行鸿蒙工程</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 在实际工程根目录选择「鸿蒙 → 从终端运行项目」。选择模拟器后，已停止的实例由 DevEco 后台启动。Terminal 显示等待状态，确认同一实例的 HDC 目标已连接后开始编译，并在安装前复核目标。
- DevEco 快照启动超时并自行冷启动时，终端继续等候同一实例的 HDC 连接。如果恢复后仍未就绪，终端保留原启动退出码和日志。
- 工程提供 `Scripts/build.zsh` 时，运行入口优先调用它，使用工程配置的依赖及构建参数。早期目录布局仍支持 `Scripts/Tools/build.zsh` 和 `Tools/build.zsh`。其余工程使用已发现的 Hvigor。
- 模拟器接受当前构建产出的未签名调试 HAP。需要签名的 Kit 仍按各自要求配置。真机需要与目标设备匹配的已签名 HAP。[华为模拟器调试说明](https://developer.huawei.com/consumer/cn/doc/harmonyOS-faqs/faqs-simulator-4/)

## 二、<span id="install">安装和卸载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- [单项管理入口](./【MacOS】管理前端开发辅助工具Finder扩展.command) 从完整检出调用同一管理面板并显示 RN、Android、鸿蒙、Web、uni-app 五个独立组。单独复制本功能目录时，该入口在 Terminal 中选定操作和具体动作，默认回车取消，安装产物位于本目录的 `work/DerivedData`。安装需 [**Xcode**](https://developer.apple.com/xcode/)。
- 鸿蒙组十一项，其余组各十项。动作可单独勾选，也可组内全选／全不选。所选动作由同一个 FinderSync 宿主提供。安装或卸载只处理勾选的动作，最后一个已启用动作卸载时移除该位置的宿主。
- 工具随 App 资源打包，管理器将动作配置写到当前用户 `Library/Application Support/JobsFinderExtensions/frontend-tools-features.conf`。旧版按类型保存的配置启用该类全部动作，按动作保存的配置沿用原勾选。配置缺失或损坏时菜单关闭。

## 三、<span id="project-detection">项目识别与代码入口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

依次检查 Flutter 排除、uni-app、RN、鸿蒙、Android、Web。Finder 只检查真正选中的文件夹及其本层工程声明，普通目录、文件、多选和背景菜单不显示本工具。独立扩展和联合 App 内模块均采用同一识别规则。点击菜单后，宿主复核项目类型和开关，再打开 DevEco Studio 或把该工程交给 Terminal。

- [FinderSync](./JobsFrontendToolsFinderSync/FinderSync.swift) 负责选中目标、菜单及派发。
- [FrontendProject](./Shared/FrontendProject.swift) 处理类型识别、启用配置、请求解析。
- [Terminal 宿主](./JobsFrontendTools/AppDelegate.swift) 负责参数传递。[业务脚本](./Support/JobsFrontendTools.sh) 负责工具链及具体操作。
- [随包模拟器创建器](./Support/SimulatorCreators/) 使用桌面模拟器工具的 iOS、Android 和鸿蒙创建脚本。更新桌面创建脚本时同步这三份随包资源，保留设备回执协议。鸿蒙已有实例由 [DevEco 清单解析器](./Support/HarmonySimulatorInventory.jxa) 核对。
- [双端功能和验证记录](../../项目相关报告/大前端右键工具资产盘点.md)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
