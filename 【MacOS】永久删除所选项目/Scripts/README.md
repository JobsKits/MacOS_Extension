# 永久删除所选项目扩展 · 管理脚本

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、文件与脚本职责](#%E6%96%87%E4%BB%B6%E4%B8%8E%E8%84%9A%E6%9C%AC%E8%81%8C%E8%B4%A3)
- [二、运行依赖与构建缓存](#%E8%BF%90%E8%A1%8C%E4%BE%9D%E8%B5%96%E4%B8%8E%E6%9E%84%E5%BB%BA%E7%BC%93%E5%AD%98)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：15（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

此目录为独立功能 `permanent-delete` 提供管理面板、安装 / 更新、卸载和已装模块构建产物清理。由上一级 [公开管理入口](../【MacOS】管理永久删除所选项目Finder扩展.command) 启动；完整功能说明见 [README](../README.md)。

## 一、<span id="文件与脚本职责">文件与脚本职责</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 文件 / 目录 | 职责 |
| --- | --- |
| `./【MacOS】ManageExtension.zsh/【MacOS】ManageExtension.zsh` | 校验本包范围，打开面板或执行已确认的后台操作；只管理 `JobsPermanentDeleter` |
| `./【MacOS】FinderManagerGUI.zsh/【MacOS】FinderManagerGUI.zsh` | 编译、缓存、签名并打开原生 GUI；不自行安装或卸载扩展 |
| `ManagementPanel.swift` | 随包管理面板，提供十语言、四种主题、空选门禁、逐项状态与可复制日志 |
| [【MacOS】AppDeployment.zsh](./【MacOS】AppDeployment.zsh/README.md) | 精确 App 身份核验、安装位置、事务备份恢复与清理 |
| [【MacOS】联合App管理.zsh](./【MacOS】联合App管理.zsh/README.md) | 将面板与本功能卸载资源装入联合 App，源码移走后仍可管理已安装功能 |

## 二、<span id="运行依赖与构建缓存">运行依赖与构建缓存</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

依赖 MacOS 自带 zsh、Swift 编译器、Xcode、codesign、LaunchServices 和 PlugInKit。管理入口只在用户于面板点击操作按钮后构建并注册或卸载本项扩展，安装完成刷新 Finder；不删除任何业务文件；右键删除业务仍须独立二次确认。取消或空选不执行安装／卸载；任务中关窗会继续后台执行。

构建缓存位于本包 `work/`，管理日志为系统临时目录中的 `JobsPermanentDeleterManage.log`，面板另外保留完整会话日志；互斥锁为本包 `work/.manager-lock`。同包已有任务时停止重复执行，故障先查看日志，不并行运行第二次管理。需要单独复制时应完整保留本功能包，不只复制此目录。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
