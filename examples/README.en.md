# ReDesk examples

[简体中文](README.md)


[Control layouts](../docs/controls.en.md) · [Lua reference](../docs/scripting.en.md)

## Presets

Copy the complete JSON, open Presets in Control layout, import from the clipboard and review the name and actions. Rename duplicates. Save the preset, then add it to your layout or apply the entire layout.

- [Editing shortcuts](components/editing.json) puts Copy, Paste, Cut and Undo in a stack. Swipe to select and tap to run.
- [Mouse and editing](layouts/mouse-edit.json) combines three mouse buttons and a stack. Save your current layout first. This example omits the toolbar. Press Back twice to reach layout settings.

## Scripts

Open custom behavior on a button, bind actions in order and paste a script into the Lua editor. Enable the events below and test locally before saving.

| Script | Events | Setup |
| --- | --- | --- |
| [Toggle](scripts/toggle.lua) | Tap | Bind one action. Each tap runs it and toggles a local green dot |
| [Drag scale](scripts/drag.lua) | Move, release | Drag horizontally to draw a blue bar and release to keep the green marker |
| [Copy and paste](scripts/alternate.lua) | Tap, double | Bind Ctrl+C first and Ctrl+V second. A double tap runs only the second action |
