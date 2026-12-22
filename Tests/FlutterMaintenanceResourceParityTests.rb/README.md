# FlutterMaintenanceResourceParityTests 回归入口

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行方式](#jobs-toc-heading-2)
- [二、覆盖项与结果](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：16（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[实际测试脚本](./FlutterMaintenanceResourceParityTests.rb)验证同包功能的接口和边界；保留原回归协议，不增加重复确认。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、运行方式 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

在当前脚本包目录运行，保留完整功能目录以定位被测源码：

```shell
ruby "./FlutterMaintenanceResourceParityTests.rb"
```

使用已有 Ruby 与文件声明的测试库，不因目录包装安装或升级环境。各平台、GUI、SDK和网络分支的依赖及取消条件以用例声明为准；未满足的条件不能当作测试通过。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、覆盖项与结果 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- `test_maintenance_direct_actions` 核对 16 个 `maint-*` 直达项在 Swift、分发脚本与 Dart 预览中的一致性。在临时工程中用模拟的 `fzf` 和 `flutter` 验证全局清理、拉取、修复、仅清理、清理后拉取与升级的命令顺序，以及运行前 `pubspec.lock` 的保留或删除。用 `ruby ./FlutterMaintenanceResourceParityTests.rb -n /maintenance_direct/` 单独运行，优先使用 `DART_BIN` 或 `PATH` 中已安装的 Dart，缺失时跳过，不下载 SDK。
- `test_independent_and_aggregated_stream_filters_are_identical`
- `test_packaged_resources_are_self_contained_copies_of_the_standard_source`
- `test_codegen_selects_project_with_multiple_font_families` 使用含两组字体、本地包和缓存副本的工程，验证代码生成计划。
- `test_doctor_selects_project_with_multiple_font_families` 使用同一工程结构，验证体检计划指向主工程。运行 `ruby ./FlutterMaintenanceResourceParityTests.rb -n /multiple_font_families/` 可单独检查这两项，不调用真实 SDK。

终端输出通过、失败和跳过；非零退出表示失败。临时夹具、日志及子进程按用例输出定位。目录迁移与语法检查不代表真实安装、设备、GUI或目标系统业务已验收。

[返回测试目录](../README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
