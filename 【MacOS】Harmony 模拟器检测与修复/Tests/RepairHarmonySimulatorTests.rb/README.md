# RepairHarmonySimulatorTests 回归入口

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

[实际测试脚本](./RepairHarmonySimulatorTests.rb)验证同包功能的接口和边界；保留原回归协议，不增加重复确认。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、运行方式 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

在当前脚本包目录运行，保留完整功能目录以定位被测源码：

```shell
ruby "./RepairHarmonySimulatorTests.rb"
```

使用已有 Ruby 与文件声明的测试库，不因目录包装安装或升级环境。各平台、GUI、SDK和网络分支的依赖及取消条件以用例声明为准；未满足的条件不能当作测试通过。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、覆盖项与结果 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- `test_check_is_read_only_and_accepts_official_bool_state`
- `test_unknown_state_rejects_all_operations`
- `test_duplicate_names_and_path_identity_fail_closed`
- `test_empty_official_instance_list_is_diagnostic_failure`
- `test_noninteractive_and_unknown_flags_do_not_mutate_or_query`
- `test_explicit_bad_tool_never_falls_back`
- `test_coldboot_stops_running_instance_then_checks_false_and_true`
- `test_stopped_instance_coldboot_does_not_issue_stop`
- `test_stop_failure_never_starts`
- `test_stop_readback_still_running_never_starts`
- `test_unsupported_coldboot_does_not_stop_instance`
- `test_cancel_coldboot_never_starts_or_stops`
- `test_instance_recreated_during_confirmation_is_rejected`
- `test_sdk_repair_preserves_full_backup_and_unrelated_content`
- `test_sdk_repair_refuses_running_instance_and_linked_content`
- `test_missing_sdk_is_reported_without_any_automatic_download`
- `test_sdk_path_with_newline_is_never_written`
- `test_config_change_during_sdk_probe_is_preserved`

终端输出通过、失败和跳过；非零退出表示失败。临时夹具、日志及子进程按用例输出定位。目录迁移与语法检查不代表真实安装、设备、GUI或目标系统业务已验收。

[返回测试目录](../README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
