# SourceLayoutHelper.rb

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、使用与验证](#jobs-toc-heading-2)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：8（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

`each_panel_resource` 枚举总面板快照和随包引导库用于校验，只有显式调用[同步命令](../../Scripts/【MacOS】联合App管理.zsh/README.md)才写入。`stamp_panel` 给临时替身程序生成与源码匹配的缓存凭据。

[SourceLayoutHelper.rb](./SourceLayoutHelper.rb) 是测试专用 Ruby 模块：将源码旧路径解析到同名包装，分别取得逻辑资源目录，并在旧平铺发布夹具中保留原文件名。Shell 子夹具内联同一原生解析函数；生产脚本不引用此模块。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、使用与验证 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

测试通过相对 `require_relative` 加载，依赖系统 Ruby 标准库；导入不打印、不确认、不执行真实业务。路径映射对应当前维护源码，旧平铺断言保持原协议。整体复制工程后运行上级测试；源码地址、夹具目标与机器输出不能混用。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
