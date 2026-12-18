<p align="center"><img width="96" alt="ReDesk" src="flutter/assets/redesk_mark.png"></p>

# ReDesk

面向 Android 触控操作的远程桌面客户端。基于 [RustDesk](https://github.com/rustdesk/rustdesk) 开发，由 invefa 独立维护。当前公开预览仅覆盖 Android，电脑端可使用兼容的 RustDesk 客户端。

[下载安装包](https://github.com/invefa/ReDesk/releases) · [English](docs/REDESK-EN.md) · [隐私与数据](docs/PRIVACY.md) · [反馈问题](https://github.com/invefa/ReDesk/issues)

## 从手机连接电脑

1. 大多数手机选择 arm64-v8a，x86_64 设备选择对应版本。下载后可用同一发布页的 SHA256SUMS.txt 核对文件。
2. 在电脑上打开 RustDesk。使用自建服务时，在手机的「设置 → 网络与服务器 → ID/中继服务器」填写与电脑端一致的地址和公钥。
3. 在设备页点加号，输入对端 ID，点连接，由对端确认或输入连接密码。仅连接已获授权的设备。

## 移动端改动

- 最近访问、收藏和发现列表支持搜索、横滑切换和独立排序。
- 双指滚动与缩放分开判定，可调整启动距离、滚动速度和视区跟随。
- 支持自定义悬浮鼠标键、长按拖拽和连续滚轮。工具栏和控制按钮可独立调整。
- 电脑键盘支持多套布局、快捷键、横竖屏预设及停靠位置。打开输入法时视区会考虑键盘遮挡。

## 预览范围

首版以简体中文和 ARM64 手机为主。不同厂商的输入法、横屏浮窗、后台恢复、平板和 x86_64 设备仍需更多实测。反馈时请附应用版本、设备型号、Android 版本和复现步骤，截图请遮盖设备 ID、地址和凭据。

## 开发与许可

[Android 构建说明](docs/ANDROID.md) · [上游项目说明](docs/RUSTDESK-UPSTREAM.md) · [GNU AGPL v3](LICENCE)

保留上游版权和提交历史。2026-12-19 发布的 ReDesk 预览版修改了 Android 应用标识、界面、输入、手势、设备管理和更新入口。发行包对应源码见同名标签，克隆时请递归获取子模块。
