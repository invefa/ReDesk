# Remote input

[简体中文](remote.md) · [Handbook](README.en.md)


## Move and drag

In mouse mode, move one finger on the screen to position the pointer. Hold the left button with one finger, move the pointer with another and release over the destination. If the button itself moves, check its hold binding. Pull the wheel away from the center to scroll continuously. A larger displacement scrolls faster.

Open **Screen gestures** in Mouse and touch or in Control layout defaults. Mouse and touch modes keep separate bindings. Try a gesture in the practice area to see its action, timing and displacement without scrolling the page.

By default you have 100 ms after lifting the first finger to press again. Continue holding or dragging after that. A recognized combo holds the left button without sending the first click. Assigning a separate double tap adds a 250 ms recognition window. Immediate mode sends the first click on release. Timing and distance settings also cover hold time, the gap between fingers, tap movement, repeated taps and drag thresholds.

<img src="assets/gestures.png" width="280" alt="Gesture practice and bindings">

## Scroll and zoom

Move two fingers together to scroll. Pinch or spread to zoom. Lift before switching from scrolling to zooming. Reduce the starting distance if slow scrolling feels delayed. Adjust tolerance if the two gestures interfere. Disable velocity scrolling for finer positioning.

## Type without hiding the target

Choose the system keyboard, extended keys or both in Keyboard and input. Hold a key to move it within or across rows. Pin the extended keyboard to keep shortcuts visible after hiding the system keyboard. Hardware shortcuts have separate settings.

Display settings can follow the pointer while typing. Clearance defaults to 12 dp and ranges from 0 to 80 dp. Reduce it if there is too much space. Free pan can be enabled only while typing or at all times. Following uses the mouse pointer, so move it to the text field if you changed focus with the keyboard.

## Recovery and monitoring

The retry timer pauses by default while the app is in the background or the network is down. Under Background retries, choose whether to keep counting in the background, restart the timer on return, or require a manual retry after returning.

In Settings > Connection monitor, enable metrics with their switches and drag the handles to reorder them. Tap Value to show a chart. Charts appear above numeric rows, preserving the order within each group. Connection type, codec, chroma and resolution are text only.

Charts share a 10, 30, 60 or 120 second window. Adjust height, grid lines, fill and value colors under Values and charts. Choose Curve > Chart settings to change a metric’s color or set a fixed upper limit. The readout still shows the actual value when the line reaches that limit. Freeze the graph in Connection info to compare samples while monitoring continues.

Tap a metric name to edit its value color. Bands switch at each threshold. Gradients interpolate between stops. Receive rate thresholds use kB/s. Copy color rules between metrics that share a unit, or assign separate colors to direct, relay and unknown connections.

In the session monitor settings, tap or drag across a chart to freeze it at a sample. Switch metrics to inspect the same instant. Press Play to resume live updates.

Queue and conversion times are averages per sample on the phone. Gesture and dispatch times use the last input in each interval. Gaps indicate missing samples. Turning off monitoring clears history.

Compact mode shows values and the lock button. Enable Separate compact metrics to choose a different set and order, initially latency and FPS. Switch back to standard mode to restore your charts.

Connection recovery controls the retry window, maximum interval, retry on resume and keyboard restoration. When locked, all touches pass through to the remote screen except on the lock and settings buttons. In compact mode, unlock first and then double-tap the readings to open settings. Start with latency, FPS, receive rate and connection type. Add codec and render FPS when diagnosing stutter. Unlock the monitor to move it.

<img src="assets/recovery.png" width="270" alt="Recovery settings"> <img src="assets/monitor.png" width="270" alt="Connection metrics">
