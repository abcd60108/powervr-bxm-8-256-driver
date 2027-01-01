#!/bin/sh
# Assemble a Magisk .zip from blobs YOU extracted from YOUR OWN phone/firmware.
# This repo ships no proprietary blobs; this script only packages yours.
#
# Usage: API=36 sh tools/build_magisk_from_blobs.sh [blob_dir] [out.zip]
#   blob_dir layout: vendor/lib64/hw/vulkan.mtk.so etc. (see docs/BLOBS.md)
#   API defaults to api= in blob_dir/manifest.txt if present.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
BLOBS=${1:-blobs}
OUT=${2:-dist/PowerVR-BXM-8-256-Magisk-Driver-v1-own-blobs.zip}
case "$BLOBS" in /*) ;; *) BLOBS=$PWD/$BLOBS ;; esac
case "$OUT" in /*) ;; *) OUT=$PWD/$OUT ;; esac

[ -s "$BLOBS/vendor/lib64/hw/vulkan.mtk.so" ] || {
  echo "ERROR: $BLOBS/vendor/lib64/hw/vulkan.mtk.so missing/empty" >&2
  echo "Extract first: sh tools/extract_blobs_from_phone.sh" >&2
  exit 1
}
if [ -z "${API:-}" ] && [ -f "$BLOBS/manifest.txt" ]; then
  API=$(grep '^api=' "$BLOBS/manifest.txt" | cut -d= -f2 || true)
fi
[ -n "${API:-}" ] || { echo "ERROR: set API=<your Android API, e.g. 36>" >&2; exit 1; }

# Validate ELF + architecture of 64-bit libs when tools are available.
for so in $(find "$BLOBS/vendor/lib64" -type f -name '*.so' 2>/dev/null); do
  MAGIC=$(head -c 4 "$so" | od -An -tx1 | tr -d ' \n')
  [ "$MAGIC" = "7f454c46" ] || { echo "ERROR: not ELF: $so" >&2; exit 1; }
  if command -v readelf >/dev/null 2>&1; then
    readelf -h "$so" 2>/dev/null | grep -q 'AArch64' || {
      echo "ERROR: lib64 file is not AArch64: $so" >&2; exit 1; }
  fi
done

STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
cp -a "$ROOT/magisk/." "$STAGE/"
cp "$ROOT/tools/restore_backup.sh" "$STAGE/restore_backup.sh"
mkdir -p "$STAGE/payload"
cp -a "$BLOBS/vendor" "$STAGE/payload/vendor"
printf 'device=beryl/citrine\nplatform=mt6855\napi=%s\nsource=user-extracted-own-blobs\n' "$API" \
  > "$STAGE/payload/manifest.txt"
(cd "$STAGE/payload" && find vendor -type f -exec sha256sum {} \; | sort -k2 > manifest.sha256)
mkdir -p "$(dirname "$OUT")"
rm -f "$OUT"
(cd "$STAGE" && zip -r -q "$OUT" .)
echo "built: $OUT"
unzip -l "$OUT"
sha256sum "$OUT"
echo "WARNING: contains YOUR proprietary blobs - do not publish this zip on GitHub."
