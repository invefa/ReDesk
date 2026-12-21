<p align="center"><img src="flutter/assets/redesk_mark.png" width="84" alt="ReDesk"></p>
<h1 align="center">ReDesk</h1>
<p align="center"><strong>为触控设计的远程桌面客户端</strong></p>
<p align="center">
  <a href="https://github.com/invefa/ReDesk/releases"><img alt="Pre-release" src="https://img.shields.io/github/v/release/invefa/ReDesk?include_prereleases&label=preview&color=215fc4"></a>
  <a href="https://github.com/invefa/ReDesk/releases"><img alt="Downloads" src="https://img.shields.io/github/downloads/invefa/ReDesk/total?color=215fc4"></a>
  <a href="https://github.com/invefa/ReDesk/actions/workflows/android-checks.yml"><img alt="Android UI checks" src="https://github.com/invefa/ReDesk/actions/workflows/android-checks.yml/badge.svg"></a>
  <a href="LICENCE"><img alt="AGPL-3.0" src="https://img.shields.io/badge/license-AGPL--3.0-46556d"></a>
</p>
<p align="center">
  <a href="https://github.com/invefa/ReDesk/releases"><strong>下载应用</strong></a> ·
  <a href="docs/getting-started.md">快速开始</a> ·
  <a href="docs/README.md">使用手册</a> ·
  <a href="docs/scripting.md">脚本开发</a> ·
  <a href="https://github.com/invefa/ReDesk/issues/new/choose">问题反馈</a> ·
  <a href="README.en.md">English</a>
</p>

![连接监测、堆叠快捷键长按预览与画面手势](docs/assets/overview.png)

ReDesk是一款基于[RustDesk](https://github.com/rustdesk/rustdesk)独立开发的Android远程桌面客户端。你可以把鼠标键放到拇指旁边，把复制、粘贴和撤销叠在同一处，或为不同的电脑保存各自的操作布局。

## 连接你的电脑

1. 从[发布页](https://github.com/invefa/ReDesk/releases)下载Android ARM64预览版APK，在手机上安装。
2. 在电脑上打开RustDesk。如果使用自建服务，在手机「设置 → 网络与服务器 → ID/中继服务器」填入对应地址和公钥。
3. 在手机「设备」页点加号，输入电脑的设备ID。由电脑端接受请求，或输入连接密码。

主分支包含开发中的功能。公开安装包以发布页为准。新版支持在「设置 → 关于 ReDesk」轻点版本号查看构建信息，长按复制。

[版本与发布](docs/versioning.md) · [安装与校验](docs/getting-started.md) · [更新记录](CHANGELOG.md) · [连接问题](docs/troubleshooting.md)

## 把四个快捷键放进一枚按键

在「设置 → 控制布局」里添加「编辑快捷键」。滑动切换复制、粘贴、剪切和撤销，松手后轻点执行。长按可以展开其余按键，直接选择。

<p align="center"><img src="docs/assets/stack.gif" width="480" alt="堆叠滑动切换到粘贴，再长按展开其余三个快捷键"></p>

想自己试试？复制[编辑快捷键预设](examples/components/editing.json)的完整内容，打开「控制布局 → 预设库 → 从剪贴板导入预设」。也可以从[示例库](examples/README.md)开始搭建整套布局。

## 在手机上操作桌面

| 想做什么 | 操作方式 |
| --- | --- |
| [拖动文件与滚动页面](docs/remote.md) | 一指按住左键，另一指移动指针。滚轮条拉得越远，滚动越快 |
| [编辑文字](docs/remote.md) | 把方向键、修饰键和组合键排成多行。固定扩展键盘后，可单独收起输入法 |
| [给画面腾出空间](docs/controls.md) | 将工具栏贴边折叠，在角落展开扇形，或让指针经过的按键自动淡化 |
| [观察连接质量](docs/troubleshooting.md) | 查看直连或中继、延迟、接收速率和绘制帧率，双击浮窗调整显示项 |

## 用Lua定义按键行为

在「自定义行为」中绑定第1个动作并启用单击。下面的脚本每次轻点都执行该动作，同时切换按键右上角的指示灯。

```lua
if event == "tap" then
  action(1)
  remember(1 - state)
end
if state == 1 then
  circle(0.8, 0.2, 0.08, 0xff65daab)
end
```

内置编辑器支持代码补全、接口查询和本地试用。[Lua开发指南](docs/scripting.md) · [脚本与布局示例](examples/README.md)

## 开发与参与

- [开发导览](docs/development.md) · [Android构建](docs/ANDROID.md) · [贡献指南](CONTRIBUTING.md) · [项目方向](ROADMAP.md)
- [隐私与数据](docs/PRIVACY.md) · [安全反馈](SECURITY.md) · [报告问题](https://github.com/invefa/ReDesk/issues/new/choose)

ReDesk由invefa独立维护，保留RustDesk的版权声明与提交历史。源码采用[GNU AGPL v3](LICENCE)许可。发行包对应同名Git标签，克隆时请递归获取子模块。[上游资料归档](docs/upstream/README.md)
