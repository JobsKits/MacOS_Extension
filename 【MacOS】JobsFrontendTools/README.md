# <span id="前言">JobsFrontendTools</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

[toc]

---

## 一、<span id="usage">运行 RN 及其他项目</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

1、打开 [Finder 扩展总管理入口](../【MacOS】🧩管理Finder扩展.command)，在对应项目组勾选要安装的具体动作，再点“安装 / 更新”。

2、在 [**Finder**](https://support.apple.com/guide/mac-help/welcome/mac) 中右键单独选中的项目根目录。例如，右键 React Native 项目文件夹，选「⚛️ RN开发相关辅助工具 → ▶️ 从终端运行项目」。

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
- 鸿蒙拉取依赖使用 OHPM。配置另需 Hvigor。可以用 `JOBS_HARMONY_CLT_HOME` 指定 DevEco Studio 或 CLI 目录。未找到工具时，交由可用的 Jobs 鸿蒙工具准备入口校验镜像工具包，并在 Terminal 展示官方许可供本人确认。[命令行工具镜像目录](https://libsdl.org/harmonyos-devtools/) · [华为工具说明](https://developer.huawei.com/consumer/cn/deveco-studio/resources/)

## 二、<span id="install">安装和卸载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- [单项管理入口](./【MacOS】管理前端开发辅助工具Finder扩展.command) 从完整检出调用同一管理面板并显示 RN、Android、鸿蒙、Web、uni-app 五个独立组。单独复制本功能目录时，该入口在 Terminal 中选定操作和具体动作，默认回车取消，安装产物位于本目录的 `work/DerivedData`。安装需 [**Xcode**](https://developer.apple.com/xcode/)。
- 每组十项动作可以单独勾选，也可组内全选／全不选。所选动作由同一个 FinderSync 宿主提供。安装或卸载只处理勾选的动作，最后一个已启用动作卸载时移除该位置的宿主。
- 工具随 App 资源打包，管理器将动作配置写到当前用户 `Library/Application Support/JobsFinderExtensions/frontend-tools-features.conf`。旧版按类型保存的勾选会读取为该类型的全部十项动作。配置缺失或损坏时菜单关闭。

## 三、<span id="project-detection">项目识别与代码入口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

依次检查 Flutter 排除、uni-app、RN、鸿蒙、Android、Web。Finder 只检查真正选中的文件夹及其本层工程声明，普通目录、文件、多选和背景菜单不显示本工具。独立扩展和联合 App 内模块均采用同一识别规则。点击菜单后，宿主在当前工程直达 Terminal 之前复核项目类型和开关。

- [FinderSync](./JobsFrontendToolsFinderSync/FinderSync.swift) 负责选中目标、菜单及派发。
- [FrontendProject](./Shared/FrontendProject.swift) 处理类型识别、启用配置、请求解析。
- [Terminal 宿主](./JobsFrontendTools/AppDelegate.swift) 负责参数传递。[业务脚本](./Support/JobsFrontendTools.sh) 负责工具链及具体操作。
- [随包模拟器创建器](./Support/SimulatorCreators/) 使用桌面模拟器工具的 iOS、Android 和鸿蒙创建脚本。更新桌面创建脚本时同步这三份随包资源，保留设备回执协议。鸿蒙已有实例由 [DevEco 清单解析器](./Support/HarmonySimulatorInventory.jxa) 核对。
- [双端功能和验证记录](../../项目相关报告/大前端右键工具资产盘点.md)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
