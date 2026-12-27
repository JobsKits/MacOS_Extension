# Finder 扩展 App 部署函数库

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、模式与能力](#capabilities)
- [二、管理器接口](#interfaces)
- [三、隔离验证](#validation)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：51（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

> [【MacOS】AppDeployment.zsh](./【MacOS】AppDeployment.zsh)供已完成操作确认的管理器加载。它使用 [**macOS**](https://www.apple.com/macos/) 自带工具，把完整宿主 App、内嵌 Finder 扩展和资源部署到“Jobs自定义右键菜单”联合 App，并提供失败回滚、精确卸载与可选构建清理；加载文件本身不安装、不登记、不弹窗。

## 一、<span id="capabilities">模式与能力</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 设置 | 默认值 | 行为 |
| --- | --- | --- |
| `JOBS_FINDER_INSTALL_LOCATION` | `build` | `build` 保留管理器的构建目录安装流程；`applications` 部署到 `Jobs自定义右键菜单.app/Contents/Applications/<原宿主名>.app`，再由管理器登记内嵌宿主及扩展。其它值报错。 |
| `JOBS_FINDER_APPLICATIONS_DIR` | `/Applications` | 应用程序目标根。必须已存在、无链接父级且可写；隔离测试可显式传入临时目录。函数库不自动提权。 |

- 复制前核对宿主与扩展 Bundle ID、执行程序及深度签名；复制后再次核验。资源随整个 App 复制，不依赖源码目录运行。
- 更新已有同名 App 时，只有宿主及预期内嵌扩展身份均相符才允许替换；未知 App、链接目标、外部链接资源或危险目标根均拒绝。
- 同盘临时目录保存完整待发布 App 与旧版备份。待发布副本通过签名核验后，先在原安装路径精确注销旧宿主及扩展，再将旧版移入备份，避免 LaunchServices 跟随旧宿主进入事务目录。总管理器在登记及配置保存成功后提交，并在释放备份及锁之前精确清理 `previous.app` 可能残留的登记。提交前失败时恢复旧文件，并重新登记事务开始前已启用的副本，包含构建目录副本。最终安装结果由登记稳定核验决定。
- 应用程序根只创建一个 `Jobs自定义右键菜单.app`，显示名为“Jobs自定义右键菜单”，固定身份为 `com.jobs.finderextensions.manager`。内部宿主保留各自 Bundle ID、签名与完整资源；仅最后一个宿主卸载后删除外容器，未知内部项保留。所选功能更新成功时，可核验的旧顶层同名宿主收拢进联合 App；其它功能和未知顶层 App 不动。
- 容器管理资源由相邻 `【MacOS】联合App管理.zsh/【MacOS】联合App管理.zsh` 的 `jobs_prepare_combined_manager_resources` 函数补齐。全容器互斥锁覆盖资源准备、宿主变化与签名；安装先签外层再登记子扩展，提交仅验证既有签名；卸载集合变化后重新签外层。递归验证但不深度重签子宿主，避免改掉子扩展权限。事务备份在应用程序根的隐藏目录，不进入外层签名内容。
- `jobs_deployment_retire_other_copies` 只注销其它位置的启用登记并保留其文件，使切换失败可恢复原位置。卸载只注销精确 App / appex 路径，不使用同 Bundle ID 的全局禁用。
- 并发改动导致目标或事务目录身份发生变化时，停止清理并保留备份；日志指出实际路径。进程异常终止可能留下互斥锁，应先核对事务与备份再处理。
- 管理 App 图标使用本仓现有 `MacOS@Extension/icon.png`，未引入外部素材。由系统 `sips` 与 `iconutil` 生成的多尺寸 [JobsFinderManager.icns](./Resources/JobsFinderManager.icns) 随本部署库交付；联合 App 更新时复制到包内并设置 `CFBundleIconFile`，运行不依赖原图片位置或网络。资源路径从函数库的实际文件位置解析，兼容中文、空格和目录整体搬迁，不依赖启动工作目录或 UTF-8 语言环境，也不修改现有语言环境。图标缺失或含链接时，错误会同时列出准确的源图标与目标资源路径，并停止本次部署。

## 二、<span id="interfaces">管理器接口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 函数 | 参数与结果 |
| --- | --- |
| `jobs_deployment_app_path` | `builtApp`：标准输出仅返回所选宿主路径；不要求构建产物存在，适用于源码已删除后的卸载。 |
| `jobs_deployment_container_path` | 标准输出返回固定联合 App 路径；已有同名未知对象报错。 |
| `jobs_deployment_prepare_container` | 创建、验证联合容器并准备同包管理资源；由安装事务在容器互斥锁内调用。 |
| `jobs_deployment_matches_path` | `candidate builtApp`：仅匹配所选宿主或其直接内嵌 appex，不匹配另一安装位置、同前缀副本或更深路径。 |
| `jobs_deployment_selected_exists` | `appPath`：只读判断所选 App 是目录且自身不是链接。完整身份由安装 / 卸载接口校验。 |
| `jobs_deployment_has_other_enabled` | `appPath extID`：`0` 有其它位置启用，`1` 没有，`2` 查询失败；调用者须把查询失败作为错误处理。 |
| `jobs_deployment_install` | `builtApp appID extName extID`：应用程序模式创建部署事务；构建模式仅记录原启用位置，继续现有构建与登记流程，不复制或改动构建文件。 |
| `jobs_deployment_prepare_registration` | 应用程序模式在登记前准备外层签名；同一事务已准备时只验证，不重复写入；构建模式不操作。`install` 和 `retire_other_copies` 均内置此步骤以兼容原单包管理器。 |
| `jobs_deployment_retire_other_copies` | `selectedApp appID extName extID`：注销其它启用副本，保存登记恢复信息；两种模式均可调用。 |
| `jobs_deployment_commit` | 所有登记、启用和配置保存成功后调用；先精确注销 `previous.app` 旧副本，再清理备份及锁。最终安装结果仍由全部后处理之后的登记稳定核验决定。 |
| `jobs_deployment_rollback` | 事务提交前失败，或 worker 异常退出且事务仍有效时调用，恢复旧文件和原启用位置；恢复失败保留备份并返回非零。 |
| `jobs_deployment_verify_registrations` | `stable maximum maxrepairs [host appID extName extID identity]...`：对本轮精确目标共享连续稳定窗口；管理器传入 `60 150 2`，`identity` 为本轮冻结宿主的 `device:inode`；每次恢复完成后只读等待 5 秒，约每 10 秒输出进度。节点变化、另一位置同 ID 启用或查询失败即停止；取消码原样返回。此接口核验并按预算修复登记，不执行用户缓存或构建清理。 |
| `jobs_deployment_uninstall` | `appPath appID extName extID`：应用程序模式核验、精确注销并删除所选自有 App；构建模式不操作，由原管理器继续卸载。 |
| `jobs_deployment_cleanup_build_products` | `builtApp derivedRoot appID extName extID`：成功提交后，额外核验精确启用位置、完整部署签名、构建来源无残留登记或运行进程，才清除此轮明确的 DerivedData。默认不调用。 |
| `jobs_deployment_cleanup_existing_build_products` | 参数同上：独立清理所选模块的历史构建根，不要求本轮安装凭据。已安装模块仍校验联合 App 内宿主及外层签名、准确启用登记；已卸载模块校验构建 App 身份，并确认来源没有登记或运行引用后再清理。两条分支均保留路径边界和搬移后的复核；源目录不存在或为空时不操作。 |

`appID` 与 `extID` 必须为调用管理器维护的固定 `com.jobs.*` 身份，`extName` 必须是单个 `.appex` 文件名，不能由任意用户输入推导。诊断与来源 / 目标日志写标准错误，进入管理器已有会话日志；函数库不单独创建日志文件。管理器负责命令行 `--install-location build|applications` 的解析、GUI 勾选、默认空选和按钮确认。

安装编排在构建后执行 `install → retire_other_copies → prepare_registration → 所选位置登记与启用 → 保存配置 → commit`；提交前失败执行 `rollback`。签名在新扩展登记前完成，`commit` 不再创建签名封套，并在释放旧备份前精确注销 `previous.app`。每个 App 必须先提交或回滚，才能处理下一个 App；事务函数不能放进命令替换或其它子 Shell，否则内存恢复状态不会回到调用者。所有本轮 `commit`、可选构建清理及最终刷新结束后，再调用 `verify_registrations`，通过后才发送 `succeeded`；最终核验失败保留已提交 App 和失败结果，不将文件部署当成安装成功。

总管理器把本轮所有安装单元传入同一次核验，共享连续 60 秒稳定窗口；独立磁盘管理器只传本项，不为每个目标串行增加 60 秒。观察总预算为 150 秒，每个扩展 ID 最多定向恢复 2 次，每次恢复完成后等待 5 秒且只读观察，再决定是否重试；约每 10 秒输出进度。管理器冻结来源及目标节点，节点变化、另一位置启用同 ID 扩展或系统查询失败即停止，不覆盖外部并发选择。`129`／`130`／`143` 取消码原样返回，取消后不继续登记恢复或下一安装单元。总预算在操作之间检查，不承诺中断内核 I/O 或正在返回的系统命令。

以下调用仅位于已经确认的安装流程中，变量由管理器的固定 Bundle 身份和本轮节点快照取得；不是独立自动清理入口：

```shell
jobs_deployment_verify_registrations 60 150 2 \
  "$selected_app" "$app_id" "$extension_name" "$extension_id" "$selected_identity"
```

精确扩展注销保持幂等：`pluginkit -r` 失败后，只有成功复核该 Bundle ID 已无相同路径记录才视为已移除；查询失败或精确记录仍在时继续报错。签名写入若出现 `Operation not permitted` / `EPERM`，返回专属退出码 `77` 并输出 `JOBS_MANAGER_BLOCKED` / `app-management` 标记，说明应检查当前负责应用的“App 管理”授权；其它签名错误保留原码，不混报权限。负责应用优先从 `JOBS_FINDER_RESPONSIBLE_APP` 取得，否则只读检查父进程链。该分支不自动授权、不弹管理员密码、不以 root 运行整个安装器、不修改系统目录权限或隐私数据库。

宿主注销仅在系统明确报告所选精确路径 `-10814` 时复核 `lsregister -dump Bundle` 的完整记录；确认该路径已无登记才继续删除。另一安装位置或同前缀 App 的登记不阻塞清理所选旧副本，也不会被注销；查询失败、空响应、格式异常、精确路径仍登记，以及权限或其它注销错误均保留失败及 App 文件。删除命令的真实退出码继续回传，返回成功但所选 App 仍存在也报告未完成；重复卸载不存在的所选副本无需操作。 实际删除失败且原生输出明确指向所选 App 的权限拒绝时，保留原输出并发出既有 `JOBS_MANAGER_BLOCKED`／退出码 `77`，使管理器停止后续单元；提示检查面板 App 管理授权及目录权限，不仅凭错误文字断定 TCC。其它删除错误保留原退出码，相同前缀的另一 App 权限信息不能触发本次阻断。

总管理器可预建私有 `JobsFinderControl.*` 目录内的 `app-management.blocked`，通过 `JOBS_FINDER_BLOCKED_FILE` 传入。阻断时仅向当前用户所有、目录权限 `700`、普通单链接文件权限 `600` 的既有空文件写 `app-management`；不创建文件、不跟随链接、不接受其它文件名或目录名，打开后复核句柄身份。控制文件无效或未传入时仍保留原退出码及日志标记；管理器可在每个单元结束后检查旗标，避免子脚本丢失退出码后继续安装。

仅用户额外选择构建清理时，在 `commit` 后调用清理接口。它只接受 `work/<原宿主名>DerivedData` 或单包 `work/DerivedData`，且 `builtApp` 必须正好在该根的 `Build/Products/Debug` 或 `Release` 下。全 `work`、源码根、应用程序目录、链接父级和未经本次提交验证的来源一律拒绝。清理先同盘搬移锁定旧目录、再复查登记和进程，避免删除期间新建的同名构建目录；状态变化时保留或恢复来源。普通清理失败返回非零，管理器沿既有策略报告文件已部署但构建清理失败，保留已提交 App，不回滚联合 App，也不宣称清理成功；最终安装成功仍须等待登记稳定核验。取消码原样停止，不转成普通清理警告；没有这次额外选择时保留构建产物。

独立清理入口使用 `jobs_deployment_cleanup_existing_build_products`：已安装模块继续验证联合 App、签名、准确启用登记和来源状态，临时复用相同安全删除内核，最后还原调用者原有凭据。对应子 App 已卸载时，不再因安装副本缺失直接报错；只有构建 App 身份、路径范围和来源无登记、无运行引用均通过后，才清理该模块的残留 DerivedData。卸载后分支同时检查 PlugInKit、LaunchServices、进程路径及 `lsof` 打开文件 / 工作目录，校验前后和暂存后复核目录身份。查询失败、来源仍被使用、链接或身份不匹配均保留目录；搬移后状态变化时保留或恢复来源。它不构建、不安装、不注销登记、不结束进程、不改已安装 App，也不扩大到兄弟单元；自动安装清理接口仍保留“必须本次成功提交”的限制。

## 三、<span id="validation">隔离验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本目录执行语法验证：

```shell
zsh -n './【MacOS】AppDeployment.zsh'
```

在 macOS 总仓根目录执行 `ruby './Tests/AppDeploymentTests.rb/AppDeploymentTests.rb'` 运行临时夹具；单功能包只携带运行模块，不要求存在这份仓库级测试。

测试依赖 [**Ruby**](https://www.ruby-lang.org/) 与 macOS 原生 `PlistBuddy`、`ditto`；系统登记全部使用函数替身。签名流程通常隔离替换，专门的签名测试只在临时 Bundle 中实际签名，核对外层签名后内嵌扩展权限保留。清理测试实际删除临时 DerivedData 后执行联合 App 内宿主读取包内资源，兄弟目录保留；不构建工程、不写真实应用程序目录、不结束进程或重启 Finder。临时夹具通过不能代替真实 Finder 菜单或另一台机器验收。


**联合 App 固定菜单清单：** 外层签名前按已安装且声明 `JobsOrderedDesktopMenuVersion=1` 的四个背景菜单宿主重建 `Contents/Resources/DesktopMenu.json`，仅写白名单模块名与固定优先级输出者。安装、卸载和回滚沿既有签名生命周期重建；卸载输出者改由下一项输出，最后移除本协议模块时删除清单。业务宿主、逐叶开关和独立安装单元保留。独立构建目录模式无联合清单，保留原菜单行为；系统手动禁用输出扩展会关闭整组背景展示，需按管理器明确选择更新／启用。更新完整顺序须更新四模块，旧协议模块混用不保证跨扩展顺序。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
