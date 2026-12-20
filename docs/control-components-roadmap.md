# Control Components Roadmap

This roadmap tracks ongoing control component work. Feature increments are committed and pushed after focused tests pass. Development builds do not change the app version or create a release unless requested.

## Phases

| Phase | Scope | Status and evidence |
|---|---|---|
| 1. Composition | Nested groups, stacked controls, member editing, draft save and restore | Implemented. Group and stack widget tests pass. |
| 2. Gestures | Tap, double tap, hold, drag, secondary-finger drag, release and cancellation cleanup | Implemented with ongoing edge-case work. Tests cover secondary drag, replacement after secondary cancellation and release after held-pointer cancellation. |
| 3. Linked state | Shared variables, state-driven appearance and preset trial | Implemented. Control program and preset tests pass. |
| 4. Touch input | Touchpad and joystick modes, speed, dead zone, relative/absolute movement and tap | Implemented. Joystick tests pass and an earlier build was installed and launched on the phone. |
| 5. Script components | Bounded Lua runtime, events, state, drawing, editor, preview and action ordering | Core implemented. Secondary-drag events and action reordering are included. Script tests cover limits, ordering and cancellation. |
| 6. Layout editing | Component and group ordering, shape, size, behavior constraints and recovery | Core editor and recovery entry points are covered by widget tests. Automatic arrangement is reachable from the position section, tested for portrait/landscape coordinate isolation, left-to-right split order, edge-position spacing and insufficient-space rejection. Movement-conflict explanations, explicit override confirmation, fixed-control collision protection, and nested edit undo/redo have regression coverage. |
| 7. User presets | Component/layout presets, import/export, rename, duplicate, delete and validation | ReDesk/1 import tests cover invalid positions, map fields, records and unknown Lua fields. On the phone, a temporary layout was saved, copied, rejected under its existing name, imported under a new name and removed along with the original test preset. |
| 8. Integration | Orientation, keyboard occlusion, multi-touch timing, performance, ARM64 device verification and full regression | See the device checks and sampling limits below. |

## Recent increments

- 74a12e67c supports a secondary-finger drag event after a primary hold.
- e1c97e9a3 keeps the touchpad/joystick shared tap setting in one stable position.
- a286d880f preserves the primary hold when the secondary finger is cancelled.
- 63b2c2780 verifies that each discrete secondary drag event remains distinct.
- f8228e934 sends one release action when a held primary pointer is cancelled.
- 7afc4458b adds drag and move controls for script action ordering.
- 1d161d81f tests Lua action reordering through editor save and runtime evaluation.
- a5461a8be validates preset rename normalization and imported control records.
- 438d1888b verifies movable groups do not displace fixed controls.
- 54612ebfb explains movement conflicts in the component editor.
- ff5afa520 normalizes malformed layout import errors to FormatException.
- e7805c9d6 exposes and widget-tests automatic control arrangement.
- 95fd93771 rejects unknown Lua preset schema fields.
- 61bb8c835 prevents automatic arrangement from applying when components cannot fit.
- a60f951a4 tests left-to-right split order and the automatic arrangement space guard.
- 85dfaf3cd verifies edge-position automatic arrangement preserves component spacing.
- 684cdb4a5 verifies landscape automatic arrangement preserves portrait positions.

The visual direction references HyperOS 2 through restrained hierarchy, spacing, text contrast and touch feedback. ReDesk should retain its Rd controls, theme colors and information architecture instead of reproducing system screens.

## Mobile refinement pass, 2026-12-20

1. Movement participates in gesture binding. The default supports immediate drag, hold to move and editor-only positioning. Explicit bindings take precedence. Tests cover conflicting actions, interrupted holds and incremental panel movement.
2. Device references included HyperOS 2 Settings, Display, Sound, Accessibility, App info and Calculator. Typical settings rows measured about 55 dp with 12 dp outer and 16 dp inner spacing.
3. Shared mobile styles cover surfaces, text, spacing, switch geometry, selection feedback and transitions.
4. Devices, local device and settings use the shared hierarchy. Search filters visible entries by name and keywords and offers shortcuts to gesture settings, component defaults and presets.
5. Component editing clarifies action selection, movement conflicts and preset management.
6. Remote sheets, floating surfaces, menus, messages and keyboard previews use shared controls. The monitor avoids the exit control while panning.
7. Stack selection highlights the incoming card at the threshold. Joysticks maintain speed outside the rim and suppress taps after dragging. The Lua editor includes examples and checks enabled events before saving.
8. Device testing exposed duplicate full-size pointer delivery. After removing the extra dispatch, a two-pointer UIAutomator gesture produced two presses and visibly zoomed the desktop in and out.

## Validation

The full Flutter suite with the native Lua host enabled passed 367 tests with 3 conditional skips. The ARM64 release build used SDK 36 and NDK 28.2.13676358. It was installed in place on a Redmi K80 Ultra running HyperOS 2. Checks across development builds included a saved Windows LAN session, portrait arrangement, edit/undo/cancel, landscape rotation, keyboard show/hide, preset round-trip and injected multi-touch. Automated tests cover additional joystick, stack and Lua interactions.

The final on-device pass verified that returning from a search result kept the keyboard dismissed. In a Windows LAN session, the monitor moved clear of the pan exit and returned after panning. Pinch zoom in both directions, landscape keyboard show/hide, return to portrait and double-back exit were repeated on this build.

In the zoomed session, eight 1.25-second local pans yielded 1,005 within-swipe SurfaceFlinger presentation intervals. The median was 8.31 ms, P95 was 8.42 ms and the maximum was 41.57 ms. Each sample used the layer's limited frame history. Remote video rate, application scrolling and WAN latency require separate measurements.
