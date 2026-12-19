# 永久删除 · 隔离验证

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

仅在原生 MacOS 上使用系统 Swift 编译器，夹具由测试在临时目录新建，清理仅限这些夹具。不会注册扩展、重启 Finder 或删除真实用户文件。原生窗口测试需要登录桌面会话，截图仅显示测试夹具。

| 测试 | 验证 |
| --- | --- |
| [PermanentDeleteBehaviorTests.swift](./PermanentDeleteBehaviorTests.swift/PermanentDeleteBehaviorTests.swift) | 20项：特殊路径、URL往返、空选／重复／重叠／关键根保护、文件／目录递归、符号链接不穿透、目标与父目录替换、失败后剩余内容还原和无暂存遗留 |
| [PermanentDeleteInterfaceTests.swift](./PermanentDeleteInterfaceTests.swift/PermanentDeleteInterfaceTests.swift) | 27 项。覆盖左红右蓝、默认取消、标题栏按钮隐藏、无下拉框、Tab 焦点、保存的语言与明暗主题、十语言表、点击取消、关闭、红按钮焦点下的 Return、Esc、显式确认和隔离截图。 |
| [PermanentDeleteControllerTests.swift](./PermanentDeleteControllerTests.swift/PermanentDeleteControllerTests.swift) | 4项：完整确认→后台删除夹具→modal自动唤醒→结果，最终busy和删除状态；不需要补充输入唤醒 |

在功能包根目录执行，输出位于本包 `work/confirmation-ui-tests/`。

```shell
mkdir -p work/confirmation-ui-tests
for name in PermanentDeleteBehaviorTests PermanentDeleteInterfaceTests PermanentDeleteControllerTests; do
  swiftc -parse-as-library -framework AppKit -framework FinderSync \
    Shared/**/*.swift JobsPermanentDeleter/PermanentDelete*/*.swift \
    "Tests/${name}.swift/${name}.swift" -o "work/confirmation-ui-tests/${name}" || break
  "work/confirmation-ui-tests/${name}" "$PWD/work/confirmation-ui-tests/ConfirmationPreview.png" || break
done
```

确认框[预览](../work/confirmation-ui-tests/ConfirmationPreview.png)只展示临时测试文件。当前成品、源码与 Finder 实测记录见[资产盘点](../../../../项目相关报告/永久删除资产盘点.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
