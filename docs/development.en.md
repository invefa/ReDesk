# Development and testing

[简体中文](development.md) · [Handbook](README.en.md)


[Android setup](ANDROID.en.md) · [Contributing](../CONTRIBUTING.en.md) · [Control history](control-components-roadmap.en.md)

## Find the relevant code

| Area | Sources |
| --- | --- |
| Pages and sessions | [Mobile pages](../flutter/lib/mobile/pages/), including settings, remote sessions and software updates |
| Shared controls | [UI components](../flutter/lib/mobile/ui/) and [sheet and settings widgets](../flutter/lib/mobile/widgets/rd_ui.dart) |
| Layouts and persistence | [Editor](../flutter/lib/mobile/widgets/control_layout_editor.dart), [runtime](../flutter/lib/mobile/widgets/floating_control_pad.dart), [layout model](../flutter/lib/models/control_pad_settings.dart), [preset validation](../flutter/lib/models/control_share.dart) |
| Scripts | [Gestures](../flutter/lib/mobile/widgets/control_surface.dart), [action model](../flutter/lib/models/control_program.dart), [Lua runtime](../flutter/android/app/src/main/control/control.c) |

Daily builds use [the packaging script](versioning.en.md). Record user-visible changes under Unreleased. Keep UI labels separate from saved names and routing keys. See [ReDesk translations](../flutter/lib/mobile/ui/strings.dart). Maintain language links in both directions.

## Run the suite

Build a host Lua library after generating the bridge. Run this Linux example from the repository root.

```bash
cmake -S flutter/android/app/src/main/control -B build/control-host -G Ninja
cmake --build build/control-host
export REDESK_CONTROL_LIB="$PWD/build/control-host/libredesk_control.so"
cd flutter
flutter test --no-pub test/control_program_test.dart test/lua_editor_test.dart
flutter test --no-pub test/control_pad_settings_test.dart test/floating_control_pad_test.dart
flutter test --no-pub
```

On Windows point REDESK_CONTROL_LIB to the absolute path of the host DLL. Review conditional skips. [CI](../.github/workflows/android-checks.yml) covers selected form tests. Check IME, rotation, remote video and multitouch separately on devices.

## Gallery and screenshots

Tap the About logo seven times. The gallery supports narrow layouts, larger text, theme changes, local code simulation and layout comparison. Reuse its controls. Add interactive examples to [the gallery](../flutter/lib/mobile/widgets/component_gallery.dart) and [tests](../flutter/test/rd_controls_test.dart) at normal width and 320 dp with large text. Keep touch previews isolated from parent scrolling.

Use `./redesk.ps1 build -Showcase` for an offline sample with its own package. Use fictional data, crop out the keyboard, system UI and identifiers, and strip metadata. Preview actions locally without sending input to a real desktop.
