# 构建 ReDesk Android

[English](ANDROID.en.md)

复现公开版本时，从对应发布标签开始，使用 Linux x86_64、Flutter 3.24.5、JDK 21、Android SDK 36 和 NDK r28c（28.2.13676358）。安装 Rust、Clang、CMake 3.22.1、Ninja、pkg-config 和 Protobuf，配置 ANDROID_HOME、ANDROID_NDK_HOME、ANDROID_NDK_ROOT 和 VCPKG_ROOT。使用 vcpkg 提交 9e593bb18ea69cc5095e012465dcd675a822ed0d。原生依赖补丁和工具环境可对照[上游 Android 构建步骤](../.github/upstream-workflows/flutter-build.yml)。

Windows 日常试装和发布准备请使用[版本与发布](versioning.md)中的脚本。下面的原始 Flutter 命令直接读取检出版本的版本号，适合复现标签。

## 获取源码和生成桥接代码

先进入准备存放仓库的目录。下列命令使用Bash，克隆后在仓库根目录执行。

```bash
git clone --recursive --branch v1.10.1 https://github.com/invefa/ReDesk.git
cd ReDesk
cargo install cargo-expand --version 1.0.95 --locked
cargo install flutter_rust_bridge_codegen --version 1.80.1 --features uuid --locked
cargo install cargo-ndk --version 3.1.2 --locked
rustup target add aarch64-linux-android x86_64-linux-android
(cd flutter && flutter pub get --enforce-lockfile)
flutter_rust_bridge_codegen --rust-input ./src/flutter_ffi.rs --dart-output ./flutter/lib/generated_bridge.dart --c-output ./flutter/macos/Runner/bridge_generated.h
```

## 编译原生库

以下循环构建两种ABI。只需 ARM64 时，在循环中保留第一项即可。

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

## 签名与打包

Gradle会通过[原生组件配置](../flutter/android/app/src/main/control/CMakeLists.txt)构建Lua运行库。首次构建会下载Lua 5.4.8源码，也可将环境变量`REDESK_LUA_ARCHIVE`指向对应的本地压缩包，构建会核对SHA-256。

在 flutter/android/key.properties 本地配置自己的 storeFile、storePassword、keyAlias 和 keyPassword。签名文件和配置请保存在版本控制之外。使用自己的签名无法覆盖项目签名的安装包。

```bash
cd flutter
flutter test --no-pub test/rd_form_test.dart test/keyboard_layout_test.dart test/touch_gesture_behavior_test.dart
flutter build apk --release --split-per-abi --target-platform android-arm64,android-x64 --no-pub
```

ARM64产物位于`flutter/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`。x86_64 产物位于同目录的 `app-x86_64-release.apk`。用`apksigner verify --print-certs`核对签名，并检查APK中对应架构的`librustdesk.so`、`libc++_shared.so`与`libredesk_control.so`。

首版在 Windows 上使用已有的 Rust 原生库、生成的桥接文件和本地签名构建，Linux 从零构建流程仍待独立复现。Flutter 依赖见 pubspec.lock，Rust 依赖见 Cargo.lock，许可见根目录 LICENCE 及应用内第三方许可页。

[开发与测试](development.md) · [返回手册](README.md)
