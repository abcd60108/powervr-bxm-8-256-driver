#!/system/bin/sh
# Log-only boot check. Never blocks boot, never changes anything.
MODDIR=${0%/*}
LOG_DIR=/data/adb/powervr-bxm-backup
mkdir -p "$LOG_DIR" 2>/dev/null
{
  echo "boot check: $(date 2>/dev/null)"
  echo "device=$(getprop ro.product.device) platform=$(getprop ro.board.platform) api=$(getprop ro.build.version.sdk)"
  ls -l /vendor/lib64/hw/vulkan.mtk.so 2>&1
  ls -l "$MODDIR/system/vendor/lib64/hw/vulkan.mtk.so" 2>&1
} >> "$LOG_DIR/boot.log" 2>/dev/null
exit 0
