# FinderManagerTests.rb

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行方式](#jobs-toc-heading-2)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：15（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

双端源码同级时，`test_cross_platform_catalog_matches_reviewed_menu_ids` 读取父目录的功能对照表，核对 Finder 后台的功能 ID 与清单顺序。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、运行方式 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

安装了 `pwsh` 时继续读取 Windows 实际选项，列出缺项、重复及新增 ID。仅检出 Finder 仓库时跳过跨端检查。

使用系统 Ruby / Minitest 和 `/bin/zsh` 隔离验证总管理器的选择、分发、取消、失败与安装后验顺序。全部业务命令使用替身与临时文件，不安装、卸载或登记真实扩展。

```shell
ruby "./FinderManagerTests.rb"
```

测试依据自身目录定位源码，支持目录整体搬迁；中文与空格路径和旧发布平铺协议分别由配套套件覆盖。失败保留真实退出状态，详细输出见当前终端。

独立功能 `open-readme` 分别验证安装和卸载计划，重复勾选只保留一次，并检查含空格的真实源码目录、工程名和宿主及扩展标识。

独立功能 `project-website` 验证安装、卸载、去重、范围隔离和工程定位。双端对照表检查该 ID 各出现一次。

编程语言回归检查各组 ID、非法标识和重复项、精确合并与按动作卸载。使用临时菜单配置和替代执行器，不调用真实 Finder。

共享模块的替身匹配实际 `jobs_layout_file` 调用，核对只转交所选叶 ID、真实 worker 失败码继续上报，以及共享单元失败按菜单项展开；不会因源码路径包装变化而误调用临时目录中的缺失脚本。

重复卸载矩阵覆盖项目工具、桌面工具、Flutter、终端及 iOS 五类共享模块的全无需卸载和混合请求；合法配置中的已关闭叶归入独立 `not-installed` 终态，真正处理叶保留成功／失败，原始退出码 `3`／`37`／`77` 不会被误当作无需卸载。配置损坏、链接、另一安装位置和缺配置兼容分别验证。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
