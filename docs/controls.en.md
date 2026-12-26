# Design a control layout

[简体中文](controls.md) · [Handbook](README.en.md)


A control can be a button, a touch area or a group. Its shape sets its appearance, its arrangement determines where members open and its gestures select actions.

## Put editing shortcuts in one place

1. Open Control layout, add the editing stack and check the order of Copy, Paste, Cut and Undo under Members. Tap a member to change its action.
2. Select Stack and the Draw transition. Swipe in the preview. Both neighbors appear. Crossing the threshold moves one into the center and brings a replacement from behind the stack. Release, then tap to execute. Hold to browse the other actions.
3. Drag the bottom of the preview to resize it. Test wheels, touchpads and joysticks locally. Save the stack as a control preset to reuse it.

<img src="assets/stack.png" width="285" alt="Shortcut stack"> <img src="assets/appearance.png" width="285" alt="Button appearance">

Slide keeps cards in a straight line. By default the row opens and then narrows to three cards. You can keep the full row or open three immediately. Switch outlines are off by default. Hold selection has its own outline.

## Make room for the desktop

Use a strip along the right edge, a fan in a corner or a grid for simultaneous access. Limit automatic directions to keep strips horizontal. Adjust fan angle, radius and layers for larger groups. Drag a sheet grip to resize it, flick up to fill the screen, flick down to dismiss or double-tap to toggle height.

Controls inherit defaults until you override size, opacity or borders. Check the collapsed handle separately from the expanded members. Use layout editing to move controls that already use hold, drag or paging. Locked controls stay in place. Portrait and landscape positions are stored separately. Guides can be visible with snapping off.

## Position controls while typing

In Controls, open Default settings and choose Position and avoidance. Unobstructed controls keep their positions where possible. Covered controls move to free space. With Remember positions while typing enabled, dragging a control saves its distances from the nearest edges separately for portrait and landscape. Closing the keyboard restores the regular layout.

Choose Simulate keyboard to adjust keyboard height, rotate the preview and drag controls. Save applies the draft. Close discards it. Reset orientation clears the typing layout for the selected orientation.

The toolbar folds temporarily by default. Other groups keep their current state. Individual groups can hide or remember their expanded state separately. Group scale adjusts members and spacing. A custom folded button size takes precedence.

## Save and recover

A control preset adds one control or group. A layout preset replaces the arrangement after you apply it. Rotate the preview and hold to compare with the current layout first. Preferences include global controls, keyboard and gestures. Importing preferences replaces these settings.

Use Settings > Preferences and backups to transfer preferences through the clipboard or a .redesk file. Review the change counts and preview a changed layout before importing. ReDesk keeps one local backup of replaced settings. Restoring the backup also saves the values it replaces.

Review the actions and scripts before using a shared preset. [Try these examples](../examples/README.en.md). If every toolbar is gone, press Back twice and open layout settings from the lower left of the exit dialog. You can also edit the layout from the home screen.
