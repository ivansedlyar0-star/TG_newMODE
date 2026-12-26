# План сборки TG_newMODE (RevolverTG) под Android / iOS

Архитектура изначально спроектирована так, чтобы **100% кода ядра (`core/`) и 100% UI (`app/qml/`)** переиспользовались на телефоне:

## Android (APK / AAB)

1. Установить Android SDK + NDK (r26+) + Qt 6 for Android (`android_arm64_v8a`).
2. Установить `cargo-ndk`:
   ```bash
   cargo install cargo-ndk
   rustup target add aarch64-linux-android armv7-linux-androideabi
   ```
3. Собрать `libtgcore.so` под Android:
   ```bash
   cargo ndk -t arm64-v8a -o app/android/libs build --release -p tgcore
   ```
4. Собрать Qt 6 проект тем же `app/CMakeLists.txt` через `qt-cmake` из Qt for Android:
   - В `Main.qml` добавить мобильный адаптивный режим (`width < 680` -> полноэкранный список чатов / револьвер свайпом влево-вправо к чату!).
   - Жесты `RevolverChatList` уже поддерживают touch-перетаскивание с инерцией и snap-физикой.
   - `tgcore.h` — чистый C ABI, линкуется напрямую в `libRevolverTG_arm64-v8a.so`.

## iOS (позже)

- `cargo build --release --target aarch64-apple-ios -p tgcore` (добавить `staticlib` в `core/Cargo.toml`)
- Тот же Qt 6 QML проект через Xcode / `qt-cmake`.
