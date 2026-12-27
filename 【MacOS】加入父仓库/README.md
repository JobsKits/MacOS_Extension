# 🪆 加入父仓库

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、选择与确认](#usage)
- [二、登记结果](#result)
- [三、安装与卸载](#management)
- [四、验证](#tests)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：16（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

例如 `Workspace` 和 `Workspace/Components/Kit` 各自是独立的 [**Git**](https://git-scm.com/) 仓库。右键 `Kit`，点「🌿 Git操作 → 🪆 加入父仓库」。终端显示最近的外层仓库 `Workspace` 和相对路径 `Components/Kit`。核对后直接回车，父仓只新增子模块清单和指向 `Kit` 当前提交的记录。子仓保留自己的历史和未提交内容。

## 一、<span id="usage">选择与确认</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

- 单选有效工作树根文件夹，或右键其侧边栏收藏。普通子目录、无效的 `.git`、Git 元数据目录、文件、多选和空白处隐藏。支持 `.git` 目录与有效的 `gitdir:` 指针文件。
- **有父仓**时从直属上级逐层查找，选最近的一个。直接回车确认，输入字符后会再次等待。已完整登记时保留原有记录和提交指针。
- **没有父仓**时询问是否新建并加入。上例只询问把 `Components` 初始化为父仓。**回车默认否**。输入 `y`、`yes`（不分大小写）或 `是` 才继续。不会初始化更高层目录，也不会暂存其他文件。确认前可按 Ctrl+C 或结束输入取消。
- 子仓至少需要一笔提交。优先使用 `origin`，也支持唯一的其他远端。不能确定可共享的地址时，输入不含凭据的子仓克隆地址，直接回车取消。地址只用于登记子模块，不改变子仓远端。

## 二、<span id="result">登记结果</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

父仓暂存 `.gitmodules` 和模式为 `160000` 的子模块指针，保留原有暂存内容。只有父子远端各自唯一且能核实相同站点、协议和命名空间时，才会采用 `../真实仓名.git`。其他情形使用明确的克隆地址。不会设置分支、联网、提交或推送。发布父仓前，请确认子仓的这笔提交能从登记的地址获取。

父仓先保存清单及索引备份，再初始化本地关联。可安全归集时用 `git submodule absorbgitdirs` 把子仓的 Git 元数据移入父仓，子目录内留下指针文件。已使用指针文件、另有关联工作树或存在嵌套依赖时保留原位置。路径冲突、忽略规则、异常清单、锁或身份变化可能中止操作。写入后出错时根据终端提示和备份核对已完成的步骤。

## 三、<span id="management">安装与卸载</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

使用 macOS 12 或以上、完整 Xcode 和 Git。保留整个 `MacOS@Extension` 目录。打开[总管理面板](../【MacOS】🧩管理Finder扩展.command)或[单项入口](./【MacOS】管理加入父仓库Finder扩展.command)，勾选「加入父仓库」后点击安装 / 更新或卸载。确认前可关窗退出。首次默认安装到应用程序中的联合 App，也可选择构建目录。旧版联合菜单需在总面板安装 / 更新本项才能加载新入口。

独立开关 `git-add-to-parent` 由 [JobsProjectTools](<../【MacOS】IDE 项目工具 ／ Git操作/README.md>) 承载。卸载保留同组其它选择和已建立的子模块关系。管理日志查看面板，业务日志查看终端给出的系统临时文件 `JobsGitParent.*`。详见[脚本索引](./Scripts/README.md)。

## 四、<span id="tests">验证</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[菜单与启动器](../Tests/README.md#git-push-tests)核对显示条件、排序、目录和仓库身份。[临时仓库测试](../Tests/GitAddToParentTests.rb/README.md)检查实际登记和取消。隔离测试不会安装扩展或改动用户仓库。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
