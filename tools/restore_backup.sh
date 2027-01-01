#!/system/bin/sh
# Manual restore helper. Run as root ON THE PHONE (e.g. in a root shell):
#   sh /data/adb/powervr-bxm-backup/restore_backup.sh [backup_dir]
#
# Normal restore needs none of this: removing the Magisk module and
# rebooting removes the overlay and the original /vendor driver returns,
# because the vendor partition was never modified. This script only
# verifies a backup and tells you the exact steps; it deliberately does
# NOT write to /vendor (read-only / verified-boot protected on this phone).
BACKUP_ROOT=/data/adb/powervr-bxm-backup
DIR=${1:-}
if [ -z "$DIR" ]; then
  DIR=$(ls -dt "$BACKUP_ROOT"/20* 2>/dev/null | head -n 1)
fi
if [ -z "$DIR" ] || [ ! -d "$DIR" ]; then
  echo "找不到備份目錄 ($BACKUP_ROOT)"
  exit 1
fi
echo "備份目錄: $DIR"
if [ -f "$DIR/manifest.sha256" ] && command -v sha256sum >/dev/null 2>&1; then
  if (cd "$DIR" && sha256sum -c manifest.sha256); then
    echo "備份 SHA256 驗證通過"
  else
    echo "警告: 備份 SHA256 驗證失敗，不要用這份備份"
    exit 1
  fi
fi
echo ""
echo "還原步驟:"
echo " 1. Magisk App -> 模組 -> 移除 powervr_bxm_8_256_driver"
echo " 2. 重開機 (overlay 移除後原廠驅動自動回來，/vendor 分區從未被寫入)"
echo " 3. 若無法開機進系統: 用 TWRP/Recovery 刪除"
echo "    /data/adb/modules/powervr_bxm_8_256_driver 後重開機"
echo "備份檔案保留在 $DIR 供比對，不要直接覆寫 /vendor。"
