# MacOS 发送到设备资产盘点

![Jobs出品，必属精品](https://picsum.photos/1500/400)

[toc]

---

## 🔥 <span id="前言">前言</span>

用户于2026-11-18要求：为 [**MacOS**](https://www.apple.com/macos/) 文件／文件夹右键增加“发送到”，将所选项目复制到U盘、移动硬盘、时间胶囊等设备，等同复制粘贴，源文件保留。[**Windows**](https://www.microsoft.com/windows) 经典右键已有“发送到”，按用户明确例外不新增Windows实现。

## 一、<span id="scope">既有资产与实现合同</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 项目 | 合同／默认值 |
| --- | --- |
| 既有入口 | Finder的文件／目录选择菜单；本仓现有独立FinderSync功能包与十语言／主题管理基础设施可复用。 |
| 独立功能 | 新增 `MacOS@Extension/JobsSendTo`，功能ID `send-to`，独立工程／宿主／扩展／安装卸载入口，接入本端总面板。 |
| 目的地 | 已挂载且可写的外接／可移除物理卷及网络共享卷；时间胶囊须先由系统正常挂载，不自动扫局域网、认证或连接设备。 |
| 排除范围 | 系统内部卷、只读／受保护卷及不适用的磁盘镜像不冒充外设；源自身、源目录内部及无效目的地不得复制。 |
| 复制语义 | 支持文件、文件夹及多选；源保留，不执行所选文件；按目录原内容复制，包含隐藏条目；目录内部链接复制链接本身，不递归越出源树。 |
| 同名默认 | 保留已有目的项，自动编号保留两份；最终发布不得覆盖并发创建的同名对象。此为本功能实现默认，不推断为用户跨项目稳定偏好。 |
| 动态列表 | 后台扫描与快照缓存，不让Finder同步等待NAS；扫描中／空态／失败提供说明及重载入口。 |
| 进度与暂停 | 本轮需求改为暂停／失败默认保留断点，重启后手动打开工具选择任务继续；已完成复制项保留。明确放弃任务才校验并清理其暂存数据；实现与本轮验证见下节。 |
| 持久化 | 本机Application Support保存任务记录，目标卷保存私有暂存和已确认进度；不依赖TMP／内存，不保存设备密码，不改系统挂载、Finder设置或开机启动。 |
| 界面基础 | 完整十语言与白天／黑夜／跟随系统，复用当前用户管理偏好；普通用户权限，系统拒绝如实报告。 |

## 二、<span id="implementation">工程与代码入口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 资产 | 位置／状态 |
| --- | --- |
| 新包源码与说明 | [JobsSendTo](../MacOS@Extension/JobsSendTo/README.md)，独立工程、宿主、扩展、管理入口齐全 |
| 卷枚举／复制核心 | [Shared/SendToCore](../MacOS@Extension/JobsSendTo/Shared/SendToCore/README.md)；公开Disk Arbitration／挂载API筛选，描述符绑定身份，私有暂存＋排他发表 |
| Finder菜单／请求 | `JobsSendToFinderSync/FinderSync.swift`、`Shared/SendToRequest/SendToRequest.swift`；principal接收两个动作，tag绑定快照，128项／64KiB严格传输；后台扫描、15秒期限与挂载事件刷新 |
| 宿主与界面 | `JobsSendTo/AppDelegate.swift`、`SendToWindowController/`、`SendToRecovery/`；后台复制、准备／进度、暂停与原始诊断，运行前重新核对目的卷；手动无请求打开为未完成传输中心 |
| 管理接入 | 总清单／worker／面板及随包副本同步；本端90项选择、16安装单元、37工程，保留原有功能。口径为本轮源码管理映射（2026-11-18）。 |
| 源码与成品 | [Xcode工程](../MacOS@Extension/JobsSendTo/JobsSendTo.xcodeproj/)、[双架构App](../MacOS@Extension/JobsSendTo/work/DerivedData/Build/Products/Debug/JobsSendTo.app/)、[构建回执](../MacOS@Extension/JobsSendTo/work/BuildVerification.json)；宿主 `com.jobs.sendto`／扩展 `com.jobs.sendto.findersync`，完整可修改管理源码及运行入口齐全 |

## 三、<span id="verification">此前普通复制的验证基线</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

下表为上一轮普通复制的限定基线；用户新增死机自动重启后续传需求，当前持久引擎与产物的验证见第四节，下表旧断言数不作为新续传版本已通过的证据。

| 检查 | 结果／范围 |
| --- | --- |
| 复制核心 | 70项断言、Swift warnings-as-errors编译通过；真实临时文件／目录复制、同名保留两份、不合并、硬链接两名多选、内部符号链接不跟随、源／目的／暂存替换、元数据、部分失败、取消与清理验证。 |
| 大文件取消 | 16MiB真实夹具在系统数据回调报告已复制1MiB后取消，未发表半文件，源保留，暂存回收。 |
| 错误回调 | ENOSPC／EIO／ENOTSUP／EPERM边界夹具验证生产COPYFILE_ERR立即QUIT并保留errno，不无界重写；未填满真实磁盘。 |
| 发布后掉线 | 已发表结果仍记成功，单列post-publication核验诊断，不删除或重试覆盖。 |
| 菜单／请求 | 146项Transport断言通过；真实principal接收复制菜单selector、严格字段／长度／数量、tag单次消费、精确宿主、重载与十语言动态提示。无真实AppleEvents或设备写入。 |
| 构建与签名 | 最终宿主／扩展arm64＋x86_64构建、严格deep签名通过，管理面板已真实编译；5个Shell入口语法及命中范围差异检查通过。 |
| 管理定向 | 联合资源7例93断言、GUI入口4例934断言、90项AppKit选择器1例8断言、独立管理器14例390断言通过；各组同源副本同字节。 |
| 文档 | MacOS 326份工作区文档往返／幂等通过，新包10份含目录说明精确登记。 |
| 真实挂载 | 只读实采1个网络卷、0个本地候选；NAS上的本地缓存镜像未作为外接盘入选。 |
| 真设备写入 | 未向用户U盘、移动硬盘或时间胶囊写入测试数据，SMB／AFP及exFAT／FAT写入、元数据与排他发表兼容待各目标验收。尝试创建独占exFAT测试镜像时系统返回“操作不被允许”，未成功创建／挂载，不以本机APFS结果外推。 |
| 安装 | 上一轮交付时未安装；本轮只读进程观察已存在安装容器内的JobsSendTo扩展，不能继续沿用“当前未安装”的旧状态。本轮续传版本尚未替换已安装程序；不新增Windows实现，不提交或推送。 |

系统不支持某项元数据或排他发表时，本项明确失败，不隐式降级成会覆盖已有内容的操作。源在自身复制期间被编辑／替换时拒绝本项，整个目录不构成同一瞬间的原子快照。

只读UI首轮核验：独占临时副本宿主在当前桌面正常打开，黑夜／简体中文布局无重叠，实际扫描显示网络卷 `Data — /Volumes/Data`；无源请求时明确提示从Finder选中文件／文件夹，复制按钮禁用。仅展开目的地列表并关闭窗口，未改变语言／主题偏好，未执行复制。临时预览路径的系统登记已精确撤销；此证据不是Finder右键或真设备写入验收。

## 四、<span id="crash-resume">死机／自动重启后的断点续传</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

用户于2026-11-18补充：刚遇到机器卡死并自动重启，希望此前传输能够断点继续。此需求替代原“取消后回收未完成暂存”的行为；此前普通复制没有持久清单，不能无依据领养旧版残留并承诺恢复。

| 项目 | 实现合同／当前状态 |
| --- | --- |
| 恢复入口 | 已实现手动打开JobsSendTo显示未完成任务，提供刷新、重新扫描设备、继续与明确放弃；默认不选任务、不自动恢复、不新增开机自启动。AppKit隔离界面31断言通过，最终成品核验另记。 |
| 断点粒度 | 已实现4MiB块SHA-256校验和及已确认位置，目录逐项记账，完成项核验后跳过；源数据先建立校验基线，显示准备阶段，不以文件长度当成功进度。 |
| 落盘顺序 | 已实现数据fsync后才提交检查点，尝试F_FULLFSYNC；本机清单原子写入并同步父目录。静态节点计划与小进度文件分离，完成后精简为收据，不保留不可见的大账本。同步能力不足时按实际错误报告，不冒充硬件已持久化。 |
| 跨挂载身份 | 已实现稳定卷UUID或去凭据后的网络端点摘要、文件系统类型及卷根身份核对，配合暂存nonce；不要求dev／fsid跨挂载保持一致。同名新设备不自动接续；身份不能证明时阻塞。 |
| 异常恢复 | 已实现重验源指纹／已传块，坏块与未确认尾部回退到最后可信断点；源改变、清单损坏或目标无法证明时保留并阻塞。损坏清单任务仍可见，不静默忽略。 |
| 发表事务 | 已实现发表前持久记录意图，排他rename及目标目录同步后再记完成；rename成功而完成记录未落盘时核验并补记。0400文件／0500目录窗口已覆盖，仅对本任务副本暂时授写并还原，不改源权限。 |
| 暂停与放弃 | 已实现暂停／关窗／退出／失败保留记录，退出等工作线程保存后结束；明确放弃才在任务独占锁内验证并删除本任务暂存，源和已发表内容保留。放弃后保留同一锁inode与小禁用收据，避免分裂锁。 |
| 故障注入 | 独立进程22场景122断言通过，其中21次worker在生产数据／检查点／元数据／意图／rename窗口SIGSTOP后被父进程SIGKILL，再以新进程恢复；包含0400坏块修复还原权限、0500权限窗口、rename后源删除补记、完成子项不重写、块损坏、源／卷／计划／nonce替换、未知暂存保护、取消与并发锁。 |
| 当前生产路径 | `SendToCore.copy/resume/pendingTasks/discard`已接持久引擎，36断言通过，覆盖真实临时文件／目录、冲突与内部链接、准备阶段、4MiB暂停、已确认块损坏与伪长尾回退、源变阻塞、损坏记录、放弃与完成收据精简、任务目录被换成链接时拒绝创建外部锁或删除外部数据。旧70仅为历史组件测试。 |
| 菜单与十语言 | Transport当前211断言通过，涵盖严格请求、真实principal selector及84个业务文案键的十语言完整性；恢复界面31断言验证真实AppKit控件与隔离存储／复制替身，不代替真设备传输。 |
| 最终构建 | 当前续传源码宿主与FinderSync均arm64＋x86_64构建成功，严格deep签名通过；独立复核47项生产源码／资源、12份文档、5份测试源码、7项App文件及管理器哈希全部匹配。完整故障回执为包内 `work/ResumeCrashVerification.json`，其18项测试相关源码哈希与当前源码一致；源码／产物对应见 `work/BuildVerification.json`。 |
| 文档 | MacOS工作区328份文档目录往返／幂等通过；本包12份文档精确登记，根README与本表的本轮相对链接及目录检查通过。 |
| 成品界面与登记 | 原生恢复界面31断言已验；独占成品副本目视检查因Mac锁屏被CUA阻止，未取得当前成品画面。副本未运行、无PlugInKit登记并已核对二进制后清理；本轮只读核对原安装路径登记仍为启用状态，未替换已安装App，不重启Finder或实际传输。 |

核心实现位于 `Shared/SendToCore/SendToPersistentEngine.swift`、`SendToPersistentPlanner.swift`、`SendToPersistentIO.swift`、`SendToPersistentModels.swift`；本机任务库为系统解析的 `Application Support/Jobs/JobsSendTo/Transfers`，不依赖启动目录或临时目录。界面位于 `JobsSendTo/SendToRecovery/SendToRecoveryWindowController.swift`，最终源码与构建哈希记录在包内 `work/BuildVerification.json`。

进程强杀回归用于验证恢复协议，不能单独证明真实硬断电后的设备／NAS服务器缓存持久性。fsync失败会保留错误；目标不支持F_FULLFSYNC时仅具有系统fsync确认，不能推断硬件介质已抗断电落盘。恢复校验需要重新读取已传数据，最后尚未可靠保存的部分可能重传。没有实际重启机器，也不向用户外接盘或NAS写测试数据。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
