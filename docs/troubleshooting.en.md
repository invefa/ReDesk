# Troubleshooting

[简体中文](troubleshooting.md) · [Handbook](README.en.md)


## Connection fails

Confirm that the computer is online and accepting connections. Check the ID, server address, port and public key on both devices. A server key and a connection password have different purposes. See [first connection](getting-started.en.md).

## Scrolling stutters

Double-tap the connection monitor and record latency, receive rate, FPS, codec and connection type.

| Observation | Next check |
| --- | --- |
| Relayed traffic slows at peak hours | Lower image quality or resolution and compare with off-peak relay bandwidth |
| A direct LAN connection still stutters | Check the computer locally and compare available codecs |
| Panning a still image is smooth but remote scrolling stalls | Record local panning and remote video updates separately |
| Only the first movement feels slow | Reduce the starting distance in Advanced gestures |

## Keyboard covers the text field

Move the pointer near the remote text caret. Check pointer following and free pan. When reporting, include orientation, keyboard visibility, pinned keys and whether closing the keyboard restores movement.

## Missing tools or failed import

Press Back twice and open layout settings at the lower left of the exit dialog. Check the expansion direction. Copy the complete `ReDesk/1` JSON including braces. Rename duplicate presets. Restore full preferences through Preferences instead of the preset importer.

## Update fails

Retry with a working connection or download the matching APK from Releases. Verify the digest and signing source. Keep your existing installation and export settings before troubleshooting signature conflicts.

## Broken controls

Retry the affected area and record the shortest steps. Tap the app logo seven times in About ReDesk and open the UI gallery menu for recent UI errors. Share only relevant entries after cropping private information.
