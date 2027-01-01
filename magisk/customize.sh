#!/system/bin/sh
# PowerVR BXM-8-256 Magisk installer (Redmi Note 14 5G, beryl/citrine, MT6855)
#
# Safety contract:
#  1. Refuses to run on any other device / SoC / too-old Android.
#  2. Backs up the current vendor GPU libs (with SHA256) BEFORE any change.
#  3. Contains NO proprietary driver blobs. If payload/ (built by the user
#     from their own extracted blobs) is absent, it backs up and then
#     ABORTS without changing any driver. It never installs a fake/empty
#     "upgrade".
#  4. Replacement happens only via Magisk overlay ($MODPATH/system/vendor),
#     so uninstalling the module restores the original driver. The real
#     /vendor partition is never written.

ui_print "***********************************************"
ui_print " PowerVR BXM-8-256 Driver Package v1"
ui_print " Redmi Note 14 5G (beryl/citrine, MT6855)"
ui_print " Shim/installer only - no proprietary blobs,"
ui_print " no performance or Vulkan upgrade claimed."
ui_print "***********************************************"

DEVICE=$(getprop ro.product.device)
[ -z "$DEVICE" ] && DEVICE=$(getprop ro.build.product)
PLATFORM=$(getprop ro.board.platform)
HARDWARE=$(getprop ro.hardware)
API=$(getprop ro.build.version.sdk)
ui_print "- device=$DEVICE platform=$PLATFORM hardware=$HARDWARE api=$API"

case "$DEVICE" in
  beryl|citrine) ;;
  *) abort "! 裝置不符: $DEVICE (需要 beryl/citrine = Redmi Note 14 5G)，已停止，什麼都沒改" ;;
esac
case "$PLATFORM" in
  mt6855|"") ;;
  *) abort "! SoC 平台不符: $PLATFORM (需要 mt6855)，已停止，什麼都沒改" ;;
esac
case "$API" in
  ''|*[!0-9]*) abort "! 無法讀取 Android API 版本，已停止，什麼都沒改" ;;
esac
if [ "$API" -lt 34 ]; then
  abort "! Android API $API 太舊 (Redmi Note 14 5G 出廠 API 34)，已停止，什麼都沒改"
fi

# If the payload was built for a specific API, it must match exactly.
if [ -f "$MODPATH/payload/manifest.txt" ]; then
  PAYLOAD_API=$(grep '^api=' "$MODPATH/payload/manifest.txt" | cut -d= -f2)
  if [ -n "$PAYLOAD_API" ] && [ "$PAYLOAD_API" != "$API" ]; then
    abort "! payload 是 API $PAYLOAD_API 用的，這支手機是 API $API，不符，已停止，什麼都沒改"
  fi
fi

# ---- Backup current vendor GPU libs before any change -------------------
BACKUP_ROOT=/data/adb/powervr-bxm-backup
STAMP=$(date +%Y%m%d-%H%M%S 2>/dev/null)
[ -z "$STAMP" ] && STAMP=unknown-time
BACKUP_DIR="$BACKUP_ROOT/$STAMP"
mkdir -p "$BACKUP_DIR" || abort "! 無法建立備份目錄 $BACKUP_DIR，已停止，什麼都沒改"
getprop > "$BACKUP_DIR/props.txt" 2>/dev/null
[ -f "$MODPATH/restore_backup.sh" ] && cp "$MODPATH/restore_backup.sh" "$BACKUP_ROOT/restore_backup.sh" 2>/dev/null

# Documented blob list (see docs/BLOBS.md). Firmware (rgx.*) and display
# HALs (gralloc/hwcomposer) are deliberately NOT touched.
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
BACKED_UP=0
for rel in $BLOB_LIST; do
  if [ -f "/$rel" ]; then
    mkdir -p "$BACKUP_DIR/$(dirname "$rel")"
    cp -a "/$rel" "$BACKUP_DIR/$rel" && BACKED_UP=$((BACKED_UP + 1))
  fi
done
if command -v sha256sum >/dev/null 2>&1; then
  (cd "$BACKUP_DIR" && find vendor -type f -exec sha256sum {} \; > manifest.sha256 2>/dev/null)
fi
ui_print "- 已備份 $BACKED_UP 個現有驅動檔案到 $BACKUP_DIR"
if [ "$BACKED_UP" -eq 0 ]; then
  abort "! 找不到任何現有 vendor GPU 驅動可備份，為安全已停止，什麼都沒改"
fi

# ---- Payload (user's own blobs) is required to replace anything ---------
if [ ! -s "$MODPATH/payload/vendor/lib64/hw/vulkan.mtk.so" ]; then
  ui_print "!"
  ui_print "! 這個 .zip 沒有 payload 驅動檔案 (原廠驅動是專有軟體，本專案不散布)。"
  ui_print "! 已完成備份: $BACKUP_DIR"
  ui_print "! 未更換任何驅動，現在停止安裝。"
  ui_print "! 要做可安裝版: 先用 tools/extract_blobs_from_phone.sh 從你自己的"
  ui_print "! 手機/韌體抽出 blobs，再用 tools/build_magisk_from_blobs.sh 組裝。"
  abort "! 無 payload，拒絕安裝 (備份已保留)"
fi

# Verify payload integrity + ELF magic before copying anything.
if [ -f "$MODPATH/payload/manifest.sha256" ] && command -v sha256sum >/dev/null 2>&1; then
  if ! (cd "$MODPATH/payload" && sha256sum -c manifest.sha256 >/dev/null 2>&1); then
    abort "! payload SHA256 驗證失敗，已停止，未更換任何驅動 (備份: $BACKUP_DIR)"
  fi
  ui_print "- payload SHA256 驗證通過"
fi
for so in $(find "$MODPATH/payload/vendor" -type f -name '*.so' 2>/dev/null); do
  MAGIC=$(head -c 4 "$so" 2>/dev/null | od -An -tx1 2>/dev/null | tr -d ' \n')
  if [ "$MAGIC" != "7f454c46" ]; then
    abort "! payload 檔案不是 ELF: $so，已停止，未更換任何驅動"
  fi
done

# ---- Install via Magisk overlay only ------------------------------------
mkdir -p "$MODPATH/system"
cp -a "$MODPATH/payload/vendor" "$MODPATH/system/vendor" || abort "! 複製 payload 失敗，已停止"
rm -rf "$MODPATH/payload"
set_perm_recursive "$MODPATH/system" 0 0 0755 0644
set_perm_recursive "$MODPATH/system/vendor" 0 0 0755 0644 u:object_r:vendor_file:s0

ui_print "- 已安裝你自己 blobs 的驅動 (Magisk overlay，未寫入 /vendor 分區)"
ui_print "- 備份在: $BACKUP_DIR"
ui_print "- 還原: 在 Magisk 移除此模組並重開機，即回到原廠驅動"
ui_print "- 請重開機後自行確認；本專案未在你的手機上實測，不保證效果"
