# Contributing to ReDesk

[简体中文](CONTRIBUTING.md)


Use this repository for Android client issues and pull requests. Chinese and English are welcome.

## Report an issue

Search [existing issues](https://github.com/invefa/ReDesk/issues) first. Include the build, steps, expected result and actual result. For gestures, record orientation, finger count, keyboard visibility and whether controls can move. For performance, mention direct or relayed connections, latency and FPS.

Crop screenshots to the affected area. Remove system bars, keyboard suggestions, identifiers, desktop content and credentials. For sensitive reports see [Security](SECURITY.en.md).

## Submit changes

1. Describe the use case and keep the change focused. Start from the latest master with submodules.
2. Follow [Android setup](docs/ANDROID.en.md). Check shared UI in settings, session sheets and previews. For layouts test saving, importing, reopening and canceling edits.
3. Run [the relevant checks](docs/development.en.md) and record device coverage separately from simulated input. Keep public version numbers for release commits. Update both changelogs and corresponding Chinese and English guides.
4. Use an English Conventional Commits subject and a body explaining the reason, impact and checks. Include limitations in the pull request. Keep signing files, caches and local paths out of Git.
