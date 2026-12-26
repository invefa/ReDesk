# Changelog

[简体中文](CHANGELOG.md)


[Downloads](https://github.com/invefa/ReDesk/releases) · [Roadmap](ROADMAP.en.md)

## Unreleased

## [1.11.1](https://github.com/invefa/ReDesk/releases/tag/v1.11.1) · 2026-12-26

- Fix a layout error in 1.11.0 that could leave remote sessions unresponsive to touch.

## [1.11.0](https://github.com/invefa/ReDesk/releases/tag/v1.11.0) · 2026-12-26

- Keep unobstructed controls in place when the keyboard opens. Save typing layouts separately for portrait and landscape or edit them with a simulated keyboard.
- Scale control groups and choose whether they stay visible, fold, hide or remember a separate state while typing.
- Set colors, thresholds and precision for individual monitor readings. Tap or drag a chart to compare metrics at the same instant.

## [1.10.1](https://github.com/invefa/ReDesk/releases/tag/v1.10.1) · 2026-12-26

- Keep video FPS visible when latency updates arrive.
- Preserve folded toolbars across keyboard changes and keep them still when dragging another control.
- Remove the bounce when dismissing a sheet. Align monitor readings, preserve label sizes and round dragged rows.

## [1.10.0](https://github.com/invefa/ReDesk/releases/tag/v1.10.0) · 2026-12-23

- Plot several connection metrics on a shared timeline of 10, 30, 60 or 120 seconds. Reorder readings and customize chart colors and scales.
- Compact mode uses less space and can show a separate set of metrics. Lock either monitor to pass touches through to the remote screen.
- Automatic retries pause offline and, by default, in the background. Choose how to resume when returning to the app.
- Transfer preferences with a .redesk file. Review changes and preview the layout before importing, or restore the previous settings afterwards.
- Record gestures in the Lua preview and replay them against edited scripts.
- Updated file menus and settings controls. Added English labels for keyboard layouts, control editing and script tools.

## [1.9.1](https://github.com/invefa/ReDesk/releases/tag/v1.9.1) · 2026-12-22

- Aligned the retry sliders with the switches in Connection recovery. Tap a value to enter seconds or restore the default.
- Adjust coordinates in the Lua simulator in steps of 0.01 with the sliders or plus and minus buttons.
- Manage update preferences on the Software update page. Download directly while the system queue waits for a network.
- Refine the About page, download progress and recovery dialog.

## [1.9.0](https://github.com/invefa/ReDesk/releases/tag/v1.9.0) · 2026-12-22

- Download updates in ReDesk and verify the package and signature before installation.
- Downloads continue in the background. Automatic downloads on Wi-Fi are optional.
- Startup checks show a notice in Settings without interrupting remote sessions.
- Android x86_64 builds are available again alongside ARM64.
- English labels now cover device browsing, settings, updates and common controls.

## [1.8.0](https://github.com/invefa/ReDesk/releases/tag/v1.8.0) · 2026-12-21

The first stable ARM64 release added configurable reconnection, per-mode screen gestures, interactive previews, card transitions and resizable sheets. Lua gained contextual completion, simulation, diagnostics and draft recovery. About shows build details. Fixed input ordering when a deferred click coincides with a hold.

## [1.8.0-beta.4](https://github.com/invefa/ReDesk/releases/tag/v1.8.0-beta.4) · 2026-12-21

Added custom behavior, joysticks, nested groups, linked state, preset sharing and the Lua editor. Refined previews and settings. Fixed gray screens, lost pinch contacts and stuck inputs.

## [1.8.0-beta.3](https://github.com/invefa/ReDesk/releases/tag/v1.8.0-beta.3) · 2026-12-20

Stacks gained cycling, reversal and more ways to browse on hold.

## [1.8.0-beta.2](https://github.com/invefa/ReDesk/releases/tag/v1.8.0-beta.2) · 2026-12-20

Improved scrolling and prioritized H.264 for eligible direct LAN sessions.

## [1.8.0-beta.1](https://github.com/invefa/ReDesk/releases/tag/v1.8.0-beta.1) · 2026-12-19

Added editable groups, presets and layout assistance. The storage format changed. Record older layouts before upgrading from 1.7.

## [1.7.0-beta.1](https://github.com/invefa/ReDesk/releases/tag/v1.7.0-beta.1) · 2026-12-19

First public Android preview with floating buttons, continuous scrolling, keyboard layouts, pointer following and device sorting.
