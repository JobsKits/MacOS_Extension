# 🐙 仅创建GitHub远程仓库的终端脚本

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Integration Finder](https://img.shields.io/badge/integration-Finder-077e80)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、执行与退出](#run)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：13（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[【MacOS】CreateGitHubRepository.zsh](./【MacOS】CreateGitHubRepository.zsh) 接收一个真实文件夹的绝对路径，右键菜单由宿主向终端传入目标。

## 一、<span id="run">执行与退出</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

手动测试时请使用专用文件夹，执行会创建真实的 GitHub 仓库。

```shell
/bin/zsh -f ./【MacOS】CreateGitHubRepository.zsh "$HOME/Documents/我的项目"
```

需要 [**GitHub CLI**](https://cli.github.com/) 和有建仓权限的 github.com 登录账号。可先用 `gh auth status --hostname github.com` 检查登录，未登录时执行 `gh auth login --hostname github.com`。终端用 [**gh api**](https://cli.github.com/manual/gh_api) 读取当前账号，再调用 [**GitHub 创建仓库接口**](https://docs.github.com/en/rest/repos/repos#create-a-repository-for-the-authenticated-user)。新仓库固定为个人**公开仓库（Public）**，不自动创建 README。只创建公开空仓库，不会上传所选文件夹中的内容。

终端显示当前账号、公开可见性和所选文件夹名。例如选中 `JobsIM`，在「GitHub 仓库名」处直接回车就创建 `JobsIM`。也可输入新名称后回车创建。支持 1 至 100 个英文字母、数字、点、下划线或短横线，不能是 `.`、`..` 或以 `.git` 结尾。文件夹名无效时须手填。仅输入空格、名称非法或重名时会重新询问，输入结束会停止。仅当返回的仓库地址符合预期且确认是公开仓库时才继续。遇到权限、限流或结果不确定时停止，请先核对账号下的实际仓库，避免重复创建。

创建完成后，终端打印经核对的仓库网址。再按一次回车打开浏览器，输入任何字符后回车跳过。关闭浏览器或取消打开都保留新仓库。后续可用[新建Git本地仓并同步](../../../【MacOS】新建Git本地仓并同步/README.md)上传本地项目。

正常完成返回 0，输入中断返回 130，失败返回非零。日志、取消和恢复方法见[功能说明](../../README.md#usage)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
