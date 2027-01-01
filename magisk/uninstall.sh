#!/system/bin/sh
# Magisk overlay removal automatically restores the original /vendor libs
# (the real vendor partition was never modified). The backup under
# /data/adb/powervr-bxm-backup is intentionally KEPT for manual restore.
echo "powervr-bxm: module removed, original vendor driver restored by Magisk overlay removal" >> /data/adb/powervr-bxm-backup/boot.log 2>/dev/null
exit 0
