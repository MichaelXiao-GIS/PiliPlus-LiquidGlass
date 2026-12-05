# 测试版 41：消息详情顶栏

验证日期：2026-12-05。基于 PiliPlus 2.2.1，应用构建号 41。

## 修改

私信和官方账号会话现在允许消息滚到顶栏后方，沿用消息主页的半透明渐变模糊。标题、头像和返回按钮保持清晰。应援团、陌生人等二级消息列表，以及点赞详情，也使用同一个消息页布局。

短对话原来按固定留白定位，开启顶栏叠加后可能挡住最早的消息。现在按实际顶栏高度留白，并在旋转和输入区域变化后重新计算。输入框仍位于消息列表下方。本次没有增加模糊渲染层。

## 模拟器结果

| 设备 | 检查 | 结果 |
| --- | --- | --- |
| iPhone 18 Pro，iOS 27.2 | 官方通知、普通私信、短对话、应援团列表、点赞详情；软件键盘；实际拖动及返回 | 通过 |
| iPhone Duo，展开横屏，iOS 27.2 | 同上，并检查右侧系统区域和横屏输入框 | 通过 |
| 13 英寸 iPad Pro（M5），iPadOS 27.2 | 同上；补查横竖屏软件键盘、旋转和横屏列表拖动 | 通过 |

三设备共完成 18 组页面检查，并分别检查了深色模式下的通知顶栏。正文和列表头像进入顶栏后逐渐模糊，固定控件清晰；短对话及长对话的最早消息可以完整显示。实测最早消息顶部距顶栏底部 22 点。

输入框文字、光标及发送按钮完整可见。软件键盘高度分别为 iPhone 328 点、Duo 264 点、iPad 竖屏 403 点、横屏 498 点；输入文字底部距键盘上沿约 20 点。另以 iPhone 软件键盘实际点击输入 `test`，确认文字更新正常。验证没有发送消息。

| iPhone：滚动后的通知 | Duo：横屏输入 | iPad：滚动后的应援团 |
| --- | --- | --- |
| ![iPhone](../assets/screenshots/liquid_glass/message-iphone-test41.jpg) | ![Duo](../assets/screenshots/liquid_glass/message-duo-test41.jpg) | ![iPad](../assets/screenshots/liquid_glass/message-ipad-test41.jpg) |

## 复现与检查范围

模拟器使用 [preview_message_details.dart](../tool/preview_message_details.dart)，运行正式页面、控制器和原生玻璃组件，接口返回固定的本地示例消息及头像。它使用独立的应用标识 `com.example.piliplus.headerqa`，没有覆盖已安装应用的数据。正式 IPA 的入口仍为 `lib/main.dart`，不包含测试接口。

在完成项目要求的 Flutter、Material 和 iOS 补丁后，可使用以下入口复现：

```sh
flutter run -t tool/preview_message_details.dart
```

页面提供官方通知、私信、短对话、应援团和点赞详情入口。测试服务只监听本机回环地址，端口写入应用数据目录的 `header-qa/qa-port.txt`。`/route?kind=private-short` 切换页面，`/scroll?to=oldest` 滚到最早消息，`/focus` 显示输入框并填入测试文字，`/state` 返回布局位置和 Flutter 错误记录。

- 完整 Flutter 回归测试：357 项通过。
- 静态分析：0 个错误、1 个已有警告、47 条提示。警告是应用原生验证码补丁后未使用的 `_openWeb`。
- 新增会话布局测试覆盖 iOS 和 Android、短对话、旋转、输入区域变高、长历史记录及顶栏按钮点击。
- 模拟器检查没有发现 Flutter 布局异常；没有实测真实账号的消息收发、真机安装或真机性能。模拟器不加载设备专用的 GT3 验证码库；正式 IPA 保留该库。

Release 的 `message-header-validation.zip` 提供布局记录、验证日志及代表性原始截图。
