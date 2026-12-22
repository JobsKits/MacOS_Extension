# <span id="前言">Flutter SDK网络入口</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、命令接口与来源校验](#%E5%91%BD%E4%BB%A4%E6%8E%A5%E5%8F%A3%E4%B8%8E%E6%9D%A5%E6%BA%90%E6%A0%A1%E9%AA%8C)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：7（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

此私有库供Flutter命令、安装和升级入口source；加载时只定义函数。SDK实际调用才创建任务缓存，以子进程探测原始来源和候选路线，SDK获取失败持续重试，Ctrl+C或终止信号取消。健康缓存直接复用，run/pub/analyze/build只执行一次。

## 一、<span id="命令接口与来源校验">命令接口与来源校验</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

`jobs_flutter_sdk_command 原命令 参数...`保留参数、stdin与退出码；`jobs_flutter_sdk_versions`沿用公共清单选路与 JSON 验证，显式制品源及空值优先。全局 FVM 工具包在未指定 Pub 源时核验官方与 CFUG 的发布信息，项目依赖仍按原设置执行。Brew Flutter cask从brew真实JSON元数据读取原URL，URL和SHA由Brew校验，不替换下载主机。不source用户配置，不写全局代理或Flutter源。菜单工程将本目录与同级 FlutterSDK命令适配、FlutterSDK网络选路、SDK获取重试模块一起打包到 App 的 `Resources/Scripts/_lib/`；宿主运行前复制完整私有快照，不依赖原终端环境仓。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
