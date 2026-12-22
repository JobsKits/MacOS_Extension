# 磁盘清理与 Dart 依赖保护回归

![Jobs出品，必属精品](https://picsum.photos/1500/400)

[toc]

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：13（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[测试脚本](./DiskCleanupPubTests.rb)默认验证 [Finder 清理磁盘](../../【MacOS】磁盘空间总览（附：磁盘清理）/Scripts/【MacOS】清理磁盘空间.command/README.md)，可同时核对终端 `clean`。需要 macOS、zsh、Git、Ruby 和 Minitest。

## 一、运行方式 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本目录运行。第二条命令适用于同时检出环境配置仓库的 JobsGenesis 目录布局。

```shell
ruby ./DiskCleanupPubTests.rb
JOBS_TEST_CLEAN='../../../../JobsConfigOS/【MacOS】🌍JobsMacEnvVarConfigs/scripts/【MacOS】clean.command/【MacOS】clean.command' ruby ./DiskCleanupPubTests.rb
```

## 二、覆盖范围 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 普通扫描和全选保留公共包、哈希以及被 Git 忽略的 `.dart_tool`。同时检查构建目录嵌套工程和自定义 `PUB_CACHE` 的保护。
- 输入大写 `PUB` 后只允许公共源白名单。覆盖私有源、软链接、进程占用、输入偏差、拒绝确认、EOF、Ctrl+C 和选择器取消。
- 仅提取清理函数到临时主目录，用模拟选择器和进程占用查询驱动测试。删除入口只记录路径。测试结束回收夹具，失败返回非零。真实终端按键、安装和磁盘删除需另行验收。

[返回测试目录](../README.md)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
