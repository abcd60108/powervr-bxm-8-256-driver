# Vendor blob list / 原廠驅動檔案清單

These files are **proprietary** MediaTek / Imagination / Xiaomi binaries.
This repository does **not** contain or redistribute them. Extract them
from **your own** Redmi Note 14 5G (beryl/citrine, MT6855) or its official
firmware, for your own use only. Do not commit them to GitHub and do not
publish a Magisk zip that contains them.

這些是聯發科／Imagination／小米的**專有**原廠檔案，本專案不包含、不散布。
請從你自己的手機或官方韌體抽取，僅供自己使用，不要上傳 GitHub 公開。

## Paths (relative to `/`)

| Path | What |
|---|---|
| `vendor/lib64/hw/vulkan.mtk.so` | 64-bit Vulkan ICD (required) |
| `vendor/lib64/egl/mt6855/libEGL_mtk.so` | 64-bit EGL |
| `vendor/lib64/egl/mt6855/libGLESv1_CM_mtk.so` | 64-bit OpenGL ES 1.x |
| `vendor/lib64/egl/mt6855/libGLESv2_mtk.so` | 64-bit OpenGL ES 2/3 |
| `vendor/lib64/libsrv_um.so` | PowerVR user-mode services lib |
| `vendor/lib64/libufwriter.so` | PowerVR shader compiler lib |
| `vendor/lib/hw/vulkan.mtk.so` | 32-bit Vulkan ICD |
| `vendor/lib/egl/mt6855/libEGL_mtk.so` | 32-bit EGL |
| `vendor/lib/egl/mt6855/libGLESv1_CM_mtk.so` | 32-bit OpenGL ES 1.x |
| `vendor/lib/egl/mt6855/libGLESv2_mtk.so` | 32-bit OpenGL ES 2/3 |
| `vendor/lib/libsrv_um.so` | 32-bit PowerVR user-mode lib |
| `vendor/lib/libufwriter.so` | 32-bit shader compiler lib |

Some files may be absent on a given firmware; the extractor skips missing
ones but requires `vendor/lib64/hw/vulkan.mtk.so`.

## Deliberately NOT touched

- GPU firmware (`vendor/firmware/rgx.*` etc.): must match the kernel
  driver; replacing it can brick graphics/boot.
- Display HALs (gralloc, hwcomposer): not GPU API drivers; touching them
  risks a black screen with no benefit here.
- Kernel modules: not part of a Magisk overlay package.

## Workflow

```sh
# 1. Extract from your own phone (adb, USB debugging on)
sh tools/extract_blobs_from_phone.sh blobs

# 2. Assemble your own installable Magisk zip (API must match your phone)
API=36 sh tools/build_magisk_from_blobs.sh blobs

# 3. Install that zip in Magisk. customize.sh re-checks device/API,
#    backs up current libs to /data/adb/powervr-bxm-backup/<time>/,
#    verifies payload SHA256 + ELF, then overlays via Magisk only.
# 4. Restore = remove the module in Magisk + reboot.
```

Mixing blobs from a different phone/Android version is exactly how
bootloops happen; the API check exists to stop that. Even same-device
blobs from a newer firmware are **not guaranteed** to work with your
kernel/HAL — this project makes no such claim and has not device-tested it.
