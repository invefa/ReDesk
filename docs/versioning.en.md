# Android versioning and releases

[简体中文](versioning.md) · [Handbook](README.en.md)


## Which build am I using?

Tap the version in About ReDesk for build details or hold to copy. Timestamps are UTC. A `-dirty` suffix indicates local source edits. The update channel describes future checks. Turning off previews does not downgrade an installation.

| Stage | Example | Purpose |
| --- | --- | --- |
| Dev | `1.8.0-beta.4.dev.26` | Local build after Beta 4 |
| Beta | `1.8.0-beta.5` | Public feature testing |
| RC | `1.8.0-rc.1` | Feature freeze and upgrade testing |
| Stable | `1.8.0` | Stable release with compatibility or migrations for published layouts, presets and scripts within the major version |

Preview checks include Beta, RC and stable. Stable checks exclude prereleases. Development builds are local. A new target starts with `1.9.0-0.dev.29` before its first beta. Existing previews append `.dev.N`. Increment the patch for fixes, minor for a feature set and major for breaking changes. Announce migration steps. Each stage starts at 1. After RC use another RC or stable. Keep published tags immutable.

## Local builds

Prepare [Android dependencies](ANDROID.en.md) and signing first. Use PowerShell 7.2 or later on Windows. Run one command from the root.

```powershell
./redesk.ps1 build -Plan
./redesk.ps1 build
./redesk.ps1 install
./redesk.ps1 build -Showcase
```

Plan prints the proposed build. Install builds again and requires one selected ADB device. Showcase uses an independent package. Local builds target ARM64. The script uses the greater of the public build in [pubspec.yaml](../flutter/pubspec.yaml) and the local `.work/version/last-build` counter, plus one. Builds share a workspace lock. Use `-BuildNumber` above the last distributed value when switching machines. ARM64 adds 2000 and x86_64 adds 4000 for Android version codes. After stable the default target is the next patch. Supply `-Target` for a new minor.

## Prepare a release

Example for the stable 1.9.0 release from 1.8.0. Use the actual previous tag and target for later versions.

```powershell
git fetch origin --tags
./redesk.ps1 release stable -Target 1.9.0 -Plan
```

Commit the planned version including the build number, both changelogs, compatibility notes and updated links. From that clean commit run the following.

```powershell
./redesk.ps1 release stable -FromTag v1.8.0
```

Check both APKs, hashes, `build/release.json` and the generated notes. Run [tests](development.en.md), verify upgrade, saved preferences, input and recovery. Record untested areas. Tag the exact build commit and attach both APKs, their checksums and the manifest to GitHub Releases. Select prerelease for Beta or RC. Check downloads and update channels. The script prepares local files. Publishing is a separate maintainer action.
