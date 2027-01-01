#!/bin/sh
# Build the ARM64 Android Vulkan shim and package both .zip deliverables:
#   dist/PowerVR-BXM-8-256-Emulator-Driver-v1.zip  (meta.json + .so)
#   dist/PowerVR-BXM-8-256-Magisk-Driver-v1.zip    (installer/backup/restore,
#                                                   NO proprietary payload)
# Requires Android NDK: set ANDROID_NDK_HOME (or ANDROID_NDK_ROOT).
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"
NDK=${ANDROID_NDK_HOME:-${ANDROID_NDK_ROOT:-}}
[ -n "$NDK" ] || { echo "ERROR: set ANDROID_NDK_HOME to your Android NDK" >&2; exit 1; }
API=${ANDROID_API:-26}
# Locate the aarch64 clang for the host OS.
HOST_TAG=$(ls "$NDK/toolchains/llvm/prebuilt" | head -n 1)
CLANG="$NDK/toolchains/llvm/prebuilt/$HOST_TAG/bin/aarch64-linux-android${API}-clang"
[ -x "$CLANG" ] || { echo "ERROR: clang not found: $CLANG" >&2; exit 1; }
echo "NDK: $NDK"
echo "clang: $CLANG"
"$CLANG" --version | head -n 1

mkdir -p dist build
SO=build/libvulkan_powervr_bxm_shim.so
"$CLANG" -O2 -fPIC -shared -fvisibility=hidden -Wall -Wextra \
  -Wl,-soname,libvulkan_powervr_bxm_shim.so \
  -o "$SO" src/powervr_shim.c -ldl -llog
STRIP="$NDK/toolchains/llvm/prebuilt/$HOST_TAG/bin/llvm-strip"
[ -x "$STRIP" ] && "$STRIP" "$SO" || true
file "$SO" || true

# 1) Emulator-importable zip: meta.json + libraryName .so at zip root.
EMU_STAGE=$(mktemp -d)
trap 'rm -rf "$EMU_STAGE" "$MAG_STAGE"' EXIT
cp emulator/meta.json "$EMU_STAGE/meta.json"
cp "$SO" "$EMU_STAGE/libvulkan_powervr_bxm_shim.so"
rm -f dist/PowerVR-BXM-8-256-Emulator-Driver-v1.zip
(cd "$EMU_STAGE" && zip -q -r "$ROOT/dist/PowerVR-BXM-8-256-Emulator-Driver-v1.zip" meta.json libvulkan_powervr_bxm_shim.so)

# 2) Magisk zip: installer/check/backup/restore, deliberately no payload.
MAG_STAGE=$(mktemp -d)
cp -a magisk/. "$MAG_STAGE/"
cp tools/restore_backup.sh "$MAG_STAGE/restore_backup.sh"
chmod 0755 "$MAG_STAGE/META-INF/com/google/android/update-binary" \
           "$MAG_STAGE/customize.sh" "$MAG_STAGE/post-fs-data.sh" \
           "$MAG_STAGE/uninstall.sh" "$MAG_STAGE/restore_backup.sh"
rm -f dist/PowerVR-BXM-8-256-Magisk-Driver-v1.zip
(cd "$MAG_STAGE" && zip -q -r "$ROOT/dist/PowerVR-BXM-8-256-Magisk-Driver-v1.zip" .)

echo "== dist =="
ls -l dist/
sha256sum dist/*.zip
unzip -l dist/PowerVR-BXM-8-256-Emulator-Driver-v1.zip
unzip -l dist/PowerVR-BXM-8-256-Magisk-Driver-v1.zip
