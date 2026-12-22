# Lua controls

[简体中文](scripting.md) · [Handbook](README.en.md)


## First button

Add an action to a control, enable Tap and open its Lua editor. Bind a harmless shortcut as the first action. Tap twice in the preview to see the indicator turn on and off. A live session sends the bound action to the computer.

```lua
if event == Event.Tap then
  action(1)
  remember(1 - state)
end
if state == 1 then
  circle(0.8, 0.2, 0.08, 0xff65daab)
end
```

<img src="assets/editor.png" width="310" alt="Local simulation with state and action output">

## Editor and simulation

In the full-screen editor for a custom control, choose Try, then Record gestures. Use the preview and stop recording. Edit the code and choose Replay to compare the timing, coordinates, state and output. Replays run locally. Up to 600 script events are kept in memory until you leave the control behavior editor.

Drag the editor edge to resize or open full screen. The toolbar scrolls horizontally. It includes indentation, undo, redo, find and replace. Type `Event.`, `Action.`, `Curve.` or `param.` for suggestions. Arrow keys move the selection, Tab or Enter accepts it, and Escape dismisses it. The underlined parameter follows the caret. Tap the color option for an ARGB value.

The book opens a searchable API reference. Insert a snippet or load a complete example. A complete example replaces code and events while retaining bound actions. Undo restores the previous pair. Use Try to open the preview or simulate one event. Set coordinates and initial state, run once and reuse the resulting state for another pass. Drag the divider to resize the preview.

```lua
print(event, x, state)
remember((state + x) / 2)
circle(state, 0.5, 0.08, 0xff65daab)
```

Output shows requested actions, drawings, state changes and simulation time. Pause, copy or clear the log. Each call retains up to 2047 bytes of printed output in the simulator. Printing is ignored during live operation. Tap a diagnostic to jump to the line. Check calculated action indices manually after reordering actions.

## Events

Each invocation starts a fresh Lua environment. `event` is a string. `Event.Tap` equals `"tap"`. Coordinates `x` and `y` run from 0 to 1 from the top left. `dx`, `dy`, `width` and `height` are in dp, and `elapsed` is in milliseconds. Numeric `state` starts at zero. A session variable can link multiple controls.

| Event | When it fires |
| --- | --- |
| `down` | Primary finger touches the control |
| `tap`, `double` | Release after a tap, or a second tap that replaces the first within the configured interval |
| `hold` | Hold threshold reached without an early drag |
| `move` | Primary finger moves at least 6 dp and continues moving |
| `secondDrag` | A second finger moves after a primary hold. Enable hold as well |
| `release`, `cancel` | End a hold or drag, or handle an interrupted gesture |
| `timer` | The scheduled callback runs during a hold |

## Parameters and timing

Enable Down, Timer and Release for this example. Edit the parameters in the toolbar to change the literal values. You can undo the change.

```lua
local interval = param.number("Interval", 100, 50, 500)
local ink = param.color("Ink", 0xff65daab)
local enabled = param.boolean("Progress", true)
if event == Event.Down or event == Event.Timer then
  if enabled then arc(0.5, 0.5, 0.4, (elapsed % 1000) / 1000, 0.05, ink) end
  after(interval)
end
```

`after(ms)` schedules one callback in 16 to 60000 ms. A new call replaces it. Release, cancellation or leaving the foreground stops it. `memory(name, value)` stores a number. `memory(name)` returns it or zero. Each control has up to 16 names of 48 UTF-8 bytes each.

## Function reference

Drawing is clipped to the control. Colors use `0xAARRGGBB`. Positions and proportions are normalized. Radius and stroke width use the shorter side.

| Call | Effect |
| --- | --- |
| `action(n)` | Request the one-based bound action. Calls run in order with their configured delays |
| `remember(v)` | Store a number and update `state` immediately |
| `circle(x,y,r,color)` | Draw a circle |
| `rect(x,y,w,h,r,color)` | Draw a rounded rectangle from its upper left |
| `line(x1,y1,x2,y2,stroke,color)` | Draw a segment |
| `arc(x,y,r,progress,stroke,color)` | Draw clockwise from the top |
| `label(x,y,size,color,text)` | Draw up to 96 UTF-8 bytes of text |
| `transform(dx,dy,scale,angle)` | Translate up to 24 dp per axis, scale from 0.1 to 3 and rotate around the center by up to 6.29 radians in either direction |
| `animate(ms,curve)` | Transition for 0 to 2000 ms. Use 0 for linear, 1 for ease-out or 2 for ease-in-out |

Lua 5.4.8 exposes `math` and the control API. Scripts are limited to 8192 UTF-16 units without NUL. Each invocation has 256 KiB of Lua allocations, about 50,000 instructions and 64 output commands. A control can bind 16 actions, each delayed by 0 to 5000 ms. Check loop termination on an instruction limit error. Test boundary coordinates, rapid taps and shared state in preview.

[Examples](../examples/README.en.md) · [Runtime](../flutter/android/app/src/main/control/control.c) · [Action model](../flutter/lib/models/control_program.dart)
