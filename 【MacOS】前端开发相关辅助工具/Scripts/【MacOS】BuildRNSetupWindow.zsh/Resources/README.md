# RN 配置窗口独立构建资源

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、随包资源与校验](#%E9%9A%8F%E5%8C%85%E8%B5%84%E6%BA%90%E4%B8%8E%E6%A0%A1%E9%AA%8C)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：10（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

单独复制前端开发辅助工具时，请完整保留本目录。宿主通过[构建入口](../README.md#sync)读取公共窗口的构建脚本和运行资源，不需要从其他已安装的扩展读取文件。

## 一、<span id="随包资源与校验">随包资源与校验</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- [构建脚本](./Scripts/【MacOS】BuildSetupWindow.zsh/README.md)按宿主的架构和最低系统版本编译窗口。
- [窗口源码](./Scripts/Tools/SetupProjectWindow.swift)与[版本文件](./Scripts/Tools/SetupVersion.json)由公共源同步。
- [终端资源](./Scripts/Tools/SetupGUIAssets/)包含本地页面、脚本、样式、来源和许可证。第三方文件原样保留。

只在完整仓库中通过[同步与校验命令](../README.md#sync)更新这些文件。日常构建不会写入镜像。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
