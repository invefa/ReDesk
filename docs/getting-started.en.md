# Install and connect

[简体中文](getting-started.md) · [Handbook](README.en.md)


## Choose the package

Open [Releases](https://github.com/invefa/ReDesk/releases/latest). Most Android phones and tablets use the file ending in `-arm64.apk`. For an x86_64 device or emulator choose `-x86_64.apk`. Match the architecture of the Android device running ReDesk.

Compare the result with the matching SHA-256 file. Substitute the actual filename when using another version or architecture.

```powershell
Get-FileHash ./ReDesk-1.9.0-arm64.apk -Algorithm SHA256
```

```sh
sha256sum ReDesk-1.9.0-arm64.apk
```

Install over the previous official build to retain data. A build signed with a different key cannot replace it. Export preferences before uninstalling, which clears app data.

## Connect

1. Open RustDesk on your computer and note its device ID.
2. In ReDesk, tap **+** in Devices and enter the ID. Search filters existing devices.
3. Accept the request on the computer or enter its connection password. Move the pointer and try a click before customizing controls.

For self-hosting, open Settings, then Network and servers. Use the same ID server, relay address where needed, port and public key as the computer. The public key identifies the server. The device password authorizes access. [Server setup](https://rustdesk.com/docs/en/self-host/)

The ID server helps peers find one another. Check Connection monitor to see if video travels directly or through a relay. Relay bandwidth matters when traffic passes through it.

## Update installed copies

Install 1.9.0 manually if you are on 1.8.0. For subsequent releases, open **Software update** under About ReDesk. The system handles background downloads. Return to check progress, cancel a download or remove a package. ReDesk verifies the digest, package name, architecture, version and signer before handing the APK to Android. If asked, allow installation from ReDesk and tap Install update again. Android asks for confirmation.

In development builds, Software update also contains the update preferences. If the system queue stalls, choose Download in this page and keep the page open until verification finishes.

Startup checks display a notice in Settings. Wi-Fi auto-download is optional. If the service is unreachable, retry or open Releases in a browser. Tap the version to see build details or hold to copy them. [Versioning](versioning.en.md)
