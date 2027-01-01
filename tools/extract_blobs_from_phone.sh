#!/bin/sh
# Extract YOUR OWN phone's vendor GPU driver blobs over adb.
# These are proprietary MediaTek/Imagination/Xiaomi binaries: keep them
# for your own use, do not redistribute / do not commit them to GitHub.
#
# Usage: sh tools/extract_blobs_from_phone.sh [output_dir]
# Requires: adb, USB debugging on, phone = Redmi Note 14 5G (beryl/citrine).
set -eu
OUT=${1:-blobs}
command -v adb >/dev/null 2>&1 || { echo "adb not found" >&2; exit 1; }
DEVICE=$(adb shell getprop ro.product.device | tr -d '\r')
PLATFORM=$(adb shell getprop ro.board.platform | tr -d '\r')
API=$(adb shell getprop ro.build.version.sdk | tr -d '\r')
echo "device=$DEVICE platform=$PLATFORM api=$API"
case "$DEVICE" in
  beryl|citrine) ;;
  *) echo "ERROR: not beryl/citrine (Redmi Note 14 5G), refusing" >&2; exit 1 ;;
esac
case "$PLATFORM" in
  mt6855|"") ;;
  *) echo "ERROR: platform $PLATFORM is not mt6855, refusing" >&2; exit 1 ;;
esac

BLOB_LIST="
vendor/lib64/hw/vulkan.mtk.so
vendor/lib64/egl/mt6855/libEGL_mtk.so
vendor/lib64/egl/mt6855/libGLESv1_CM_mtk.so
vendor/lib64/egl/mt6855/libGLESv2_mtk.so
vendor/lib64/libsrv_um.so
vendor/lib64/libufwriter.so
vendor/lib/hw/vulkan.mtk.so
vendor/lib/egl/mt6855/libEGL_mtk.so
vendor/lib/egl/mt6855/libGLESv1_CM_mtk.so
vendor/lib/egl/mt6855/libGLESv2_mtk.so
vendor/lib/libsrv_um.so
vendor/lib/libufwriter.so
"
mkdir -p "$OUT"
GOT=0
for rel in $BLOB_LIST; do
  mkdir -p "$OUT/$(dirname "$rel")"
  if adb pull "/$rel" "$OUT/$rel" >/dev/null 2>&1; then
    echo "pulled /$rel"
    GOT=$((GOT + 1))
  else
    echo "skip (not present / not readable): /$rel"
    rm -f "$OUT/$rel"
  fi
done
[ -s "$OUT/vendor/lib64/hw/vulkan.mtk.so" ] || { echo "ERROR: vulkan.mtk.so missing, cannot build" >&2; exit 1; }
printf 'device=%s\nplatform=%s\napi=%s\n' "$DEVICE" "$PLATFORM" "$API" > "$OUT/manifest.txt"
echo "done: $GOT files in $OUT (api=$API). Next:"
echo "  API=$API sh tools/build_magisk_from_blobs.sh $OUT"
