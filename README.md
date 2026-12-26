<p align="center"><img src="flutter/assets/redesk_mark.png" width="84" alt="ReDesk"></p>
<h1 align="center">ReDesk</h1>
<p align="center"><strong>为触控设计的远程桌面客户端</strong></p>
<p align="center">
  <a href="https://github.com/invefa/ReDesk/releases"><img alt="Stable release" src="https://img.shields.io/github/v/release/invefa/ReDesk?label=stable&color=215fc4"></a>
  <a href="https://github.com/invefa/ReDesk/releases"><img alt="Downloads" src="https://img.shields.io/github/downloads/invefa/ReDesk/total?color=215fc4"></a>
  <a href="https://github.com/invefa/ReDesk/actions/workflows/android-checks.yml"><img alt="Android UI checks" src="https://github.com/invefa/ReDesk/actions/workflows/android-checks.yml/badge.svg"></a>
  <a href="LICENCE"><img alt="AGPL-3.0" src="https://img.shields.io/badge/license-AGPL--3.0-46556d"></a>
</p>
<p align="center">
  <a href="https://github.com/invefa/ReDesk/releases/latest"><strong>下载应用</strong></a> ·
  <a href="docs/getting-started.md">快速开始</a> ·
  <a href="docs/README.md">使用手册</a> ·
  <a href="docs/scripting.md">脚本开发</a> ·
  <a href="https://github.com/invefa/ReDesk/issues/new/choose">问题反馈</a> ·
  <a href="README.en.md">English</a>
</p>

把手机屏幕当成触控板，在拇指旁边放一枚鼠标左键，再把常用快捷键叠在一起。ReDesk 是基于 [RustDesk](https://github.com/rustdesk/rustdesk) 开发的 Android 远程桌面客户端，可以连接电脑上已有的 RustDesk，也支持自建服务器。

![连接监测、堆叠快捷键与画面手势](docs/assets/overview.png)

## 第一次连接

| Android 设备 | 下载 |
| --- | --- |
| 大多数手机和平板 | [ARM64 安装包](https://github.com/invefa/ReDesk/releases/download/v1.11.1/ReDesk-1.11.1-arm64.apk) |
| x86_64 设备和模拟器 | [x86_64 安装包](https://github.com/invefa/ReDesk/releases/download/v1.11.1/ReDesk-1.11.1-x86_64.apk) |

在电脑上打开 RustDesk。手机「设备」页点 **＋**，输入电脑的设备 ID。由电脑端接受请求，或在手机上输入连接密码。使用自建服务时，两端需要配置相同的服务器地址和公钥。

[安装与校验](docs/getting-started.md) · [更新记录](CHANGELOG.md) · [连接排查](docs/troubleshooting.md)

## 一个位置，四个快捷键

在控制布局里添加「编辑快捷键」。复制一段文字后，拇指一滑就能切到粘贴，松手再点一下执行。想撤销时，长按展开其余按键，滑到撤销再松手。

<p align="center"><img src="docs/assets/stack.gif" width="460" alt="滑动切换快捷键，长按展开其余成员"></p>

| 场景 | 操作 |
| --- | --- |
| 拖动文件 | 一指按住左键，另一指移动指针，到了目标位置再松手。 |
| 浏览长网页 | 拉动滚轮条持续滚动，离中心越远，滚动越快。 |
| 编辑文档 | 把方向键和修饰键固定在键盘上方，收起输入法后仍能操作。 |
| 给桌面腾出空间 | 把工具栏折叠到屏幕边缘，从角落展开扇形按键。每台电脑都可以保存自己的布局。 |

[远控操作](docs/remote.md) · [设计控制布局](docs/controls.md) · [导入现成预设](examples/README.md)

## 自定义一个控制组件

从单键或组合开始，绑定动作后就能在本地预览。需要记住状态、定时触发或绘制反馈时，可以加一段 Lua。[示例库](examples/README.md)里有跟随手指的刻度条，也有单击复制、双击粘贴的按键。

[Lua 接口](docs/scripting.md) · [Android 构建](docs/ANDROID.md) · [开发与测试](docs/development.md) · [参与贡献](CONTRIBUTING.md) · [项目方向](ROADMAP.md)

ReDesk 由 invefa 独立维护，采用 [GNU AGPL v3](LICENCE) 许可，保留 RustDesk 的版权声明和提交历史。[隐私与数据](docs/PRIVACY.md) · [安全反馈](SECURITY.md) · [上游资料归档](docs/upstream/README.md)
