# Privacy and data

[简体中文](PRIVACY.md) · [Handbook](README.en.md)


Applies to ReDesk Android 1.10.0, December 23, 2026.

- Device history, favorites, preferences, layouts, scripts and saved credentials can be stored on the device. Exported presets can include code. The UI gallery stores the last 20 local errors with their types and locations. You can clear them.
- Default discovery uses RustDesk services. Connections involve device IDs, network addresses and connection state. A relay may carry session data. Check the operator and public key of any self-hosted service.
- Remote sessions can carry screen content, input, audio, chat, files and clipboard data. Screen capture and accessibility permissions support incoming control where enabled. Manage permissions in Android settings.
- Version checks contact GitHub Releases and may read the stable manifest. GitHub receives network and request information. Startup checks and automatic Wi-Fi downloads are configurable. Android handles background downloads. If you choose a foreground download, ReDesk fetches the package directly from GitHub. ReDesk verifies it locally and asks Android to confirm installation.
- The last imported settings can be undone using a local backup. Exported .redesk files may contain scripts. Monitor samples and Lua preview recordings are kept in memory.
- Removing records or clearing app data removes local settings. Review exports before sharing. Keep private IDs, keys, credentials and unreviewed logs out of public reports. [Report an issue](https://github.com/invefa/ReDesk/issues/new/choose)
