# 开发与测试

[Android构建](ANDROID.md) · [贡献指南](../CONTRIBUTING.md) · [控制组件开发记录](control-components-roadmap.md)

## 从界面找到代码

| 调整目标 | 入口与职责 |
| --- | --- |
| 设置、设备和会话 | [移动端页面](../flutter/lib/mobile/pages/)中的`settings_page.dart`组织设置，`remote_page.dart`装配远控画面和浮层 |
| 共享控件 | [移动UI](../flutter/lib/mobile/ui/)提供输入、选择、菜单和代码编辑器，[rd_ui.dart](../flutter/lib/mobile/widgets/rd_ui.dart)汇总常用组件 |
| 按键与组合 | [布局编辑](../flutter/lib/mobile/widgets/control_layout_editor.dart)编辑成员和排列，[浮动控制组件](../flutter/lib/mobile/widgets/floating_control_pad.dart)处理触摸、位置和堆叠 |
| 存储和分享 | [布局模型](../flutter/lib/models/control_pad_settings.dart)管理按键、组合及预设，[ControlShare](../flutter/lib/models/control_share.dart)校验导入定义 |
| Lua | [ControlSurface](../flutter/lib/mobile/widgets/control_surface.dart)识别手势，[ControlFrame](../flutter/lib/models/control_program.dart)调用[原生运行时](../flutter/android/app/src/main/control/control.c)，再解析绘图、状态和动作 |
| 远程连接 | [Flutter桥接](../src/flutter_ffi.rs)连接应用界面与[Rust核心](../src/)。[公共协议与网络库](../libs/hbb_common)由子模块提供 |

脚本预览和真实会话共用事件计算。预览将结果写到操作记录，实际会话按动作列表派发输入。新增手势时，需要同时核对编辑器可选项、运行时分发、手势取消、导入校验与示例。

## 运行检查

完成[依赖安装和桥接生成](ANDROID.md)后，从仓库根目录运行。以下示例使用Linux和Ninja，在主机上编译供Flutter测试使用的Lua库。

```bash
cmake -S flutter/android/app/src/main/control -B build/control-host -G Ninja
cmake --build build/control-host
export REDESK_CONTROL_LIB="$PWD/build/control-host/libredesk_control.so"
cd flutter
flutter test --no-pub test/control_program_test.dart test/lua_editor_test.dart
flutter test --no-pub test/control_pad_settings_test.dart test/floating_control_pad_test.dart
flutter test --no-pub
```

Windows下将`REDESK_CONTROL_LIB`设为主机编译出的DLL绝对路径。手机APK内的ARM64库不能直接用于桌面测试。检查测试结果时留意跳过项，尤其是原生Lua测试。

[Android UI checks](../.github/workflows/android-checks.yml)检查输入控件和表单测试。涉及真实输入法、方向切换、远端画面和多指触控的改动，还需在对应环境复测。

## UI 组件库

在「设置 → 关于 ReDesk」连续点七次应用图标，打开「UI 组件库」。通过右上角菜单切换窄屏和放大文字，在目录顶部切换明暗主题。进入「代码编辑器」可以修改本地示例，展开候选或全屏运行模拟。进入「布局预览」可以切换方向并按住对比。示例操作不向远程设备发送输入。

开发移动界面时先在组件库挑选控件，缺少对应行为时先扩展现有控件或增加通用控件，再接入页面。设置行把当前值放在箭头左侧，第二行只放说明。选中和按下状态共用同一块背景。试用区统一使用交互画布，并验证内部操作不会滚动外层列表。

新增通用控件时，在 [组件目录](../flutter/lib/mobile/widgets/component_gallery.dart) 加入可操作的示例，并更新 [组件测试](../flutter/test/rd_controls_test.dart)，检查普通宽度和 320 dp 放大文字下的显示。

## 文档素材

在已准备好 Android 构建环境的 `flutter/` 目录运行以下命令，生成可与日常版并装的「ReDesk 展示」。

```sh
flutter build apk --release -t lib/showcase.dart --split-per-abi --target-platform android-arm64
```

将 `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` 另存为 `ReDesk-Showcase-arm64.apk`，后续构建会复用同一输出路径。展示版使用独立包名 `me.invefa.redesk.showcase` 和本地样例，已移除联网权限。右上角切换明暗主题，在首页滑动或长按快捷键即可演示堆叠。在「Lua 脚本 → 试用 → 模拟」中点「执行一次」，再点「沿用本次状态」后重新执行，可观察复制与粘贴交替触发。

首页使用应用自带的[图标](../flutter/assets/redesk_mark.png)和[界面局部](assets/)。保持界面原有色彩，裁掉系统栏、输入法、任务切换界面和设备标识，清除图片元数据。演示脚本只使用示例动作，录制堆叠时可用`FloatingControlPad.preview`，避免向真实电脑发送输入。
