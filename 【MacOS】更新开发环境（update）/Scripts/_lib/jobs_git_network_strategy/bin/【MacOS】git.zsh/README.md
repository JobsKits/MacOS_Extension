# `【MacOS】git.zsh`

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、入口与依赖](#jobs-toc-heading-2)
- [二、日志与验证](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：10（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

Jobs Git 网络策略的唯一完整实现。HTTP(S) 网络操作先尊重显式代理及空值，再按配置短探测直连或当前系统代理。单目标 `push` 暂无可用线路时默认等待恢复，选定线路后才执行 Git 一次。可取消任务或按 `Ctrl+C` 停止，也可为单次命令设置 `JOBS_GIT_PUSH_WAIT_FOR_NETWORK=0` 快速失败。普通本地、SSH、帮助和不明确形式沿用原生透传协议。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、入口与依赖 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

公开 PATH 入口仍是上级 `bin/git`，它只按相对路径转交本文件；保留整个策略目录。依赖系统 zsh、系统 Git 与原有原生探测工具，不新增运行时。Git 参数、stdin、stdout、stderr 与取消退出状态不经额外包装；不为命令协议增加确认，也不对机器输出着色。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、日志与验证 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

原审计位于当前用户 `Library/Logs/JobsGitNetworkStrategy/push.log`，仍保留脱敏与链接保护。纯语法检查：

```shell
/bin/zsh -n './【MacOS】git.zsh'
```

[完整策略与配置](../../README.md)列明优先级、超时、环境作用域和恢复；隔离路由与真实 Git 的回环集成覆盖等待恢复、执行次数和实际传输。公网仓库仍以 Git 执行结果验收。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
