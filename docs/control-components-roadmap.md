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
| 6. Layout editing | Component and group ordering, shape, size, behavior constraints and recovery | Core editor and ordering exist. Remaining work includes auditing constraint guidance, nested group editing and recovery entry points. |
| 7. User presets | Component/layout presets, import/export, rename, duplicate, delete and validation | Core functionality exists. Remaining work includes malformed imports, duplicate names, script preset version edges and phone editing acceptance. |
| 8. Integration | Orientation, keyboard occlusion, multi-touch timing, performance, ARM64 device verification and full regression | In progress. A full test run exposed two existing failures: a test host missing Directionality and a server-address keyboard expectation that no longer matches the plain-text field. The phone disconnected before the latest build could be installed. |

## Recent increments

- 74a12e67c supports a secondary-finger drag event after a primary hold.
- e1c97e9a3 keeps the touchpad/joystick shared tap setting in one stable position.
- a286d880f preserves the primary hold when the secondary finger is cancelled.
- 63b2c2780 verifies that each discrete secondary drag event remains distinct.
- f8228e934 sends one release action when a held primary pointer is cancelled.
- 7afc4458b adds drag and move controls for script action ordering.

The visual direction references HyperOS 2 through restrained hierarchy, spacing, text contrast and touch feedback. ReDesk should retain its Rd controls, theme colors and information architecture instead of reproducing system screens.

## Validation

Run focused control tests from the Flutter directory with `flutter test --no-pub test/control_program_test.dart test/floating_control_pad_test.dart`. Keep real-device installation separate from test success. Verify package installation, app launch, the remote session, control editor and gesture interaction before marking phase 8 complete.
