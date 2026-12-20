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
| 7. User presets | Component/layout presets, import/export, rename, duplicate, delete and validation | Core functionality and malformed input validation are covered. Duplicate-name normalization and malformed positions, map fields, records, and unknown Lua schema fields have regression tests. Interchange format remains ReDesk/1. Phone import/editing acceptance remains open. |
| 8. Integration | Orientation, keyboard occlusion, multi-touch timing, performance, ARM64 device verification and full regression | Full Flutter regression passes 360 tests with 3 conditionally skipped. The ARM64 release APK builds with the installed SDK and NDK and was installed over the existing Redmi K80 Ultra app with matching signing certificate. The app launches, connects to a saved Windows device, and portrait automatic arrangement, edit/undo/cancel, landscape session, and keyboard show/hide were checked. Full gesture and performance acceptance remains open. |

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

## Validation

Last verified full run used the repository-pinned Flutter SDK and passed 360 tests with 3 conditional skips. The control program suite passed 15 tests, and floating control pad plus settings suites passed 66 tests. On 2026-12-20, the ARM64 release APK built successfully with the available SDK 36 and NDK 28.2.13676358. Its signer matched the installed app, so it was installed as an in-place update without uninstalling or clearing app data. The phone launched it, opened a saved Windows remote session, applied portrait automatic arrangement, exercised edit/undo/cancel, and checked landscape plus keyboard show/hide. The full gesture matrix, user preset import/edit flow, and sustained remote performance measurements remain to be verified before phase 8 is complete.
