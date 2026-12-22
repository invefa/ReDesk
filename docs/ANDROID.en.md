# Build ReDesk for Android

[简体中文](ANDROID.md) · [Handbook](README.en.md)


For an official source snapshot, check out the corresponding tag with submodules. On Windows see [release packaging](versioning.en.md). The Linux recipe assumes x86_64, Flutter 3.24.5, JDK 21, Android SDK 36, NDK r28c (28.2.13676358), Rust, Clang, CMake 3.22.1, Ninja, pkg-config and Protobuf. Configure ANDROID_HOME, ANDROID_NDK_HOME, ANDROID_NDK_ROOT and VCPKG_ROOT. Use vcpkg revision 9e593bb18ea69cc5095e012465dcd675a822ed0d. See the [upstream workflow](../.github/upstream-workflows/flutter-build.yml) for native patches.

## Source and bridge generation

```bash
git clone --recursive --branch v1.10.0 https://github.com/invefa/ReDesk.git
cd ReDesk
cargo install cargo-expand --version 1.0.95 --locked
cargo install flutter_rust_bridge_codegen --version 1.80.1 --features uuid --locked
cargo install cargo-ndk --version 3.1.2 --locked
rustup target add aarch64-linux-android x86_64-linux-android
(cd flutter && flutter pub get --enforce-lockfile)
flutter_rust_bridge_codegen --rust-input ./src/flutter_ffi.rs --dart-output ./flutter/lib/generated_bridge.dart --c-output ./flutter/macos/Runner/bridge_generated.h
```

## Native libraries

Keep both entries for a public release. For a local ARM64 build, keep only the first.

```bash
for entry in arm64-v8a:aarch64-linux-android:arm64 x86_64:x86_64-linux-android:x64; do
  IFS=: read -r abi target script <<< "$entry"
  bash flutter/build_android_deps.sh "$abi" || exit 1
  bash "flutter/ndk_$script.sh" || exit 1
  out="flutter/android/app/src/main/jniLibs/$abi"
  mkdir -p "$out"
  cp "target/$target/release/liblibrustdesk.so" "$out/librustdesk.so"
  cp "$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/sysroot/usr/lib/$target/libc++_shared.so" "$out/"
done
```

## Sign and package

Gradle builds [the control runtime](../flutter/android/app/src/main/control/CMakeLists.txt). It downloads Lua 5.4.8 or reads REDESK_LUA_ARCHIVE and verifies the archive digest. Configure storeFile, storePassword, keyAlias and keyPassword locally in `flutter/android/key.properties`. Keep signing material outside Git. Independently signed builds require their own installation.

```bash
cd flutter
flutter test --no-pub test/rd_form_test.dart test/keyboard_layout_test.dart test/touch_gesture_behavior_test.dart
flutter build apk --release --split-per-abi --target-platform android-arm64,android-x64 --no-pub
```

Check `app-arm64-v8a-release.apk` and `app-x86_64-release.apk` under `flutter/build/app/outputs/flutter-apk/`. Run `apksigner verify --print-certs` and confirm each ABI includes librustdesk.so, libc++_shared.so and libredesk_control.so. The Windows release uses prepared native libraries. The clean Linux recipe still needs independent reproduction.
