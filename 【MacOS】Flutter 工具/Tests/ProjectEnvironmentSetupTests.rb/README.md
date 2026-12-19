# ProjectEnvironmentSetupTests 回归入口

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

[实际测试脚本](./ProjectEnvironmentSetupTests.rb)验证同包功能的接口和边界；保留原回归协议，不增加重复确认。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、运行方式 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

分发包测试记录每个请求的主机名，覆盖大陆镜像降速、海外及未知出口仅切换两个官方地址、显式来源和已校验缓存。

在当前脚本包目录运行，保留完整功能目录以定位被测源码：

```shell
ruby "./ProjectEnvironmentSetupTests.rb"
```

使用已有 Ruby 与文件声明的测试库，不因目录包装安装或升级环境。各平台、GUI、SDK和网络分支的依赖及取消条件以用例声明为准；未满足的条件不能当作测试通过。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、覆盖项与结果 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- `test_gradle_plugin_*` 核对大陆与境外选路、手选来源、连续断连重试，以及取消、证书、私库和权限错误时停止。
- `test_gui_plan_validates_before_work_and_runs_only_selected_targets` 核对平台选择和逐项配置。
- `test_apple_only_intro_and_check_exclude_android` 检查只选 iOS 时的终端说明和只读检查，不涉及 Android 工具链。
- `test_live_empty_selection_prepares_only_flutter` 验证空选只准备公共 SDK、保存配置，跳过 Pub 和平台依赖。
- `test_live_added_web_reuses_flutter_and_skips_deselected_android` 验证后加的 Web 复用公共 SDK，已取消的 Android 不执行。
- `test_live_platforms_follow_shared_sdk` 检查 iOS 和后加的 Android 复用同一套 Flutter SDK，进入 Android 阶段后才选择 Java、处理 Gradle。
- `test_live_queue_rejects_repeat_and_stops_on_common_failure` 检查拒绝重复和非法目标，公共 SDK 准备失败时停止处理。
- `test_configuration_stops_after_dependencies_and_keeps_real_failures` 核对配置在依赖处理后结束，保留失败退出码，不进入设备选择或应用启动流程。
- `test_harmony_only_reports_verified_sdk_mismatch_as_attention` 区分版本约束不符和工具失败。
- `test_harmony_only_uses_its_own_sdk_and_prepares_tools_before_plugin_gate` 核对独立鸿蒙 SDK、工具链和插件检查顺序。
- `test_gui_plan_cancel_stops_remaining_targets` 确认取消时不再处理后续平台。
- `test_source_is_pure_and_redacts_urls`
- `test_wrapper_fixed_version_and_java_matrix`
- `test_invalid_dynamic_duplicate_and_insecure_wrapper`
- `test_gradle_criteria_conflict_stops_before_network`
- `test_verified_official_fallback_and_cache_reuse`
- `test_bad_checksum_never_executes_archive`
- `test_official_checksum_required_when_wrapper_has_none`
- `test_cross_platform_environment_is_not_silently_applied`
- `test_environment_configuration_java_wins_over_old_jenv`
- `test_gui_fzf_first_business_item_and_reopen_root` 检查默认第二行、逐层返回与回车重进。
- `test_gui_fzf_return_operation_and_explicit_cancel` 区分返回和主动取消。
- `test_gui_fzf_nested_tools_and_confirmation_wait_for_enter` 检查子工具的版本选择与显式回车确认。
- `test_gui_fzf_late_step_does_not_replay_finished_work` 确认后续步骤返回时保留已有结果。
- `test_mode_back_navigation_and_cancel_do_not_write_project`
- `test_complete_system_mode_flow_preserves_existing_bindings_and_orders_stages`
- `test_pub_failure_stops_plugin_prewarm`
- `test_non_network_gradle_error_is_not_retried_or_marked_ready`
- `test_doctor_missing_toolchain_has_distinct_incomplete_status` 核对 `--sdk-only` 诊断缺项返回 `3`。
- `test_check_mode_is_read_only`
- `test_system_java_ignores_broken_jenv_declarations`
- `test_cross_platform_environment_can_be_reconfigured_with_backup`
- `test_full_web_flow_skips_broken_android_and_never_claims_actual_run` 检查 Web 仅准备资源和依赖，不触发设备查询、构建、安装或运行。
- `test_missing_android_in_sdk_only_is_not_fatal`
- `test_no_java_environment_record_can_be_reused_without_installing_java`
- `test_fvm_manager_cancel_stops_even_when_old_sdk_is_healthy`
- `test_fzf_left_with_no_match_still_returns_previous_level`
- `test_ignoring_term_task_is_killed_after_timeout_grace`
- `test_event_version_is_optional_and_retained_at_stage_completion`
- `test_successful_sdk_flow_emits_actual_detected_versions`
- `test_sdk_bootstrap_progress_stays_separate_from_machine_version_and_events`
- `test_fvm_visible_version_comes_from_actual_manager_output`
- `test_tool_version_parser_ignores_other_component_warning_versions`

终端输出通过、失败和跳过；非零退出表示失败。临时夹具、日志及子进程按用例输出定位。目录迁移与语法检查不代表真实安装、设备、GUI或目标系统业务已验收。

[返回测试目录](../README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
