<p align="center"><img src="flutter/assets/redesk_mark.png" width="84" alt="ReDesk"></p>
<h1 align="center">ReDesk</h1>
<p align="center"><strong>Remote desktop controls built for touch</strong></p>
<p align="center">
  <a href="https://github.com/invefa/ReDesk/releases"><img alt="Stable release" src="https://img.shields.io/github/v/release/invefa/ReDesk?label=stable&color=215fc4"></a>
  <a href="https://github.com/invefa/ReDesk/releases"><img alt="Downloads" src="https://img.shields.io/github/downloads/invefa/ReDesk/total?color=215fc4"></a>
  <a href="https://github.com/invefa/ReDesk/actions/workflows/android-checks.yml"><img alt="Android UI checks" src="https://github.com/invefa/ReDesk/actions/workflows/android-checks.yml/badge.svg"></a>
  <a href="LICENCE"><img alt="AGPL-3.0" src="https://img.shields.io/badge/license-AGPL--3.0-46556d"></a>
</p>
<p align="center">
  <a href="https://github.com/invefa/ReDesk/releases/latest"><strong>Download APK</strong></a> ·
  <a href="docs/getting-started.en.md">Get started</a> ·
  <a href="docs/README.en.md">Handbook</a> ·
  <a href="docs/scripting.en.md">Lua API</a> ·
  <a href="https://github.com/invefa/ReDesk/issues/new/choose">Feedback</a> ·
  <a href="README.md">简体中文</a>
</p>

Use your phone as a trackpad, keep a mouse button under your thumb and put shortcuts beside it. ReDesk is an Android client based on [RustDesk](https://github.com/rustdesk/rustdesk). It connects to your existing desktop client and works with self-hosted servers.

![Connection monitor, shortcut stack and screen gestures](docs/assets/overview.png)

## Connect to a computer

| Android device | Download |
| --- | --- |
| Most phones and tablets | [ARM64 APK](https://github.com/invefa/ReDesk/releases/download/v1.11.1/ReDesk-1.11.1-arm64.apk) |
| x86_64 devices and emulators | [x86_64 APK](https://github.com/invefa/ReDesk/releases/download/v1.11.1/ReDesk-1.11.1-x86_64.apk) |

Open RustDesk on the computer. Tap **+** on the Devices page and enter its ID. Accept the connection on the computer or enter its password. If you run your own server, configure the same address and public key on both devices.

[Setup and verification](docs/getting-started.en.md) · [Release notes](CHANGELOG.en.md) · [Connection help](docs/troubleshooting.en.md)

## Four shortcuts under one thumb

Add the editing stack to your layout. Swipe from Copy to Paste, lift your finger, then tap to paste. Hold the stack to see the other actions and slide straight to Undo.

<p align="center"><img src="docs/assets/stack.gif" width="460" alt="Switching and expanding the shortcut stack"></p>

| Task | Try this |
| --- | --- |
| Drag a file | Hold the left button with one finger and move the pointer with another. |
| Read a long page | Pull the wheel away from its center for continuous scrolling. Pull farther to speed up. |
| Edit a document | Pin arrows and modifiers above the keyboard. Hide the keyboard and keep those keys visible. |
| Free up screen space | Dock a toolbar or expand a fan from a corner. Save a different layout for each computer. |

[Remote input](docs/remote.en.md) · [Design a layout](docs/controls.en.md) · [Import a preset](examples/README.en.md)

## Build your own controls

Start with a button or group, bind an action and test it in the local preview. Lua adds state, timers and drawing commands. The [examples](examples/README.en.md) include a drag indicator and a button that copies on one tap and pastes on two.

[Lua reference](docs/scripting.en.md) · [Build Android](docs/ANDROID.en.md) · [Development](docs/development.en.md) · [Contribute](CONTRIBUTING.en.md) · [Roadmap](ROADMAP.en.md)

ReDesk is maintained by invefa under the [GNU AGPL v3](LICENCE). It retains RustDesk’s copyright notices and Git history. [Privacy](docs/PRIVACY.en.md) · [Security](SECURITY.en.md) · [Upstream archive](docs/upstream/README.md)
