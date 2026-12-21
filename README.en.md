<p align="center"><img src="flutter/assets/redesk_mark.png" width="84" alt="ReDesk"></p>
<h1 align="center">ReDesk</h1>
<p align="center"><strong>Remote desktop controls built for touch</strong></p>
<p align="center">
  <a href="https://github.com/invefa/ReDesk/releases"><img alt="Pre-release" src="https://img.shields.io/github/v/release/invefa/ReDesk?include_prereleases&label=preview&color=215fc4"></a>
  <a href="https://github.com/invefa/ReDesk/releases"><img alt="Downloads" src="https://img.shields.io/github/downloads/invefa/ReDesk/total?color=215fc4"></a>
  <a href="https://github.com/invefa/ReDesk/actions/workflows/android-checks.yml"><img alt="Android UI checks" src="https://github.com/invefa/ReDesk/actions/workflows/android-checks.yml/badge.svg"></a>
  <a href="LICENCE"><img alt="AGPL-3.0" src="https://img.shields.io/badge/license-AGPL--3.0-46556d"></a>
</p>
<p align="center">
  <a href="https://github.com/invefa/ReDesk/releases"><strong>Download APK</strong></a> ·
  <a href="docs/getting-started.md">Get started</a> ·
  <a href="docs/README.md">Handbook</a> ·
  <a href="docs/scripting.md">Lua API</a> ·
  <a href="https://github.com/invefa/ReDesk/issues/new/choose">Feedback</a> ·
  <a href="README.md">简体中文</a>
</p>

![Connection monitor, expanded shortcut stack and screen gestures](docs/assets/overview.png)

ReDesk is an independently maintained Android remote desktop client based on [RustDesk](https://github.com/rustdesk/rustdesk). Put mouse buttons within thumb reach, stack editing shortcuts in one spot and save a separate layout for each computer. The app and detailed guides currently focus on Simplified Chinese.

## Connect to your computer

1. Install the Android ARM64 APK from [Releases](https://github.com/invefa/ReDesk/releases). Compare its SHA-256 digest with the release notes.
2. Start RustDesk on your computer. If you self-host, configure the same ID server, relay and public key under Settings → Network and servers on your phone.
3. Tap the plus sign on the Devices page, enter the computer's ID and request a connection. Accept on the computer or enter the connection password.

The main branch includes unreleased features. Use GitHub Releases for public builds. In newer builds, tap the version in Settings → About ReDesk for build details or hold to copy them. Preview updates include Beta, RC and stable releases. Turn previews off to receive stable releases only.

[Versioning and releases](docs/versioning.md) · [Installation](docs/getting-started.md) · [Changelog](CHANGELOG.md) · [Troubleshooting](docs/troubleshooting.md)

## Four shortcuts in one spot

Add the editing stack under Settings → Control layout. Swipe to switch between Copy, Paste, Cut and Undo. Lift your finger, then tap to run the selected shortcut. Hold to reveal the other three choices.

<p align="center"><img src="docs/assets/stack.gif" width="480" alt="Switching to Paste and holding to reveal the remaining shortcuts"></p>

Copy the complete [editing preset](examples/components/editing.json) and choose Import from clipboard in the preset library. The [examples](examples/README.md) also include a full layout with mouse buttons.

## Working on a desktop from a phone

| Task | Controls |
| --- | --- |
| [Drag files and scroll](docs/remote.md) | Hold the left mouse button with one finger and move the pointer with another. Pull the scroll control farther to scroll faster. |
| [Edit text](docs/remote.md) | Arrange arrows, modifiers and shortcuts in rows. Pin the extended keyboard and dismiss the system keyboard independently. |
| [Make room for the desktop](docs/controls.md) | Dock a collapsible toolbar, open a fan of buttons in a corner or fade controls near the pointer. |
| [Inspect the connection](docs/troubleshooting.md) | Compare direct and relayed sessions, latency, receive rate and rendering FPS. Double-tap the monitor to choose metrics. |

## Script a button in Lua

Bind the first action and enable taps in the behavior editor. Each tap runs that action and toggles a local indicator in the top right corner.

```lua
if event == "tap" then
  action(1)
  remember(1 - state)
end
if state == 1 then
  circle(0.8, 0.2, 0.08, 0xff65daab)
end
```

The built-in editor offers completions, an API reference and a local preview. [Lua guide](docs/scripting.md) · [Scripts and layouts](examples/README.md)

## Development and support

- [Code and tests](docs/development.md) · [Android build](docs/ANDROID.md) · [Contributing](CONTRIBUTING.md) · [Roadmap](ROADMAP.md)
- [Privacy](docs/PRIVACY.md) · [Security](SECURITY.md) · [Report an issue](https://github.com/invefa/ReDesk/issues/new/choose)

ReDesk is maintained by invefa and retains RustDesk's copyright notices and commit history under the [GNU AGPL v3](LICENCE). Check out the matching release tag with submodules to build a published version. [Upstream archive](docs/upstream/README.md)
