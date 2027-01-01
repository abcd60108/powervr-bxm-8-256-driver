# PowerVR BXM-8-256 Driver Package — Redmi Note 14 5G

自製 PowerVR B-Series BXM-8-256 驅動套件（Redmi Note 14 5G，beryl/citrine，MT6855／天璣 7025），三合一：

1. **模擬器匯入 .zip**（AdrenoTools 格式：`meta.json` + ARM64 `.so`）
2. **Magisk 系統驅動 .zip**（安全安裝／備份／還原）
3. **GitHub 原始碼自己編譯**（Android NDK + GitHub Actions）

> **誠實說明（重要）**：這不是從零寫的新 GPU 驅動，也不包含任何聯發科／Imagination／小米的原廠專有 `.so`。開源 Mesa PowerVR 驅動在 BXM-8-256 上尚未通過 Vulkan 認證（<https://docs.mesa3d.org/drivers/powervr.html>），硬包成手機驅動不安全也不誠實。本專案可編譯的部分是一個開源 **Vulkan shim（包裝層）**：它載入手機自己的原廠 Vulkan 驅動並原封不動轉發。Vulkan 版本、擴充功能、效能都跟原廠一模一樣，**沒有升級、沒有加速宣稱**。Magisk 包不含原廠檔案；沒有 payload 時它只備份並拒絕安裝，絕不裝假驅動。2027-01-01 已在 Redmi Note 14 5G 的 PocketNT 實測：模擬器版匯入成功、套用後 Windows 正常；Magisk 版未實測、遊戲效能與長時間穩定性未確認，使用風險自負。

---

## 繁體中文

### 1) 模擬器匯入 .zip
`PowerVR-BXM-8-256-Emulator-Driver-v1.zip`，根目錄含 `meta.json` 與 `libvulkan_powervr_bxm_shim.so`（ARM64）。在支援 AdrenoTools 格式自訂驅動的模擬器 App 裡匯入。shim 會依序嘗試載入 `/vendor/lib64/hw/vulkan.mtk.so`、`/vendor/lib64/hw/vulkan.powervr.so`，最後退回系統 `libvulkan.so`，並轉發 `vkGetInstanceProcAddr`／`vkGetDeviceProcAddr`／ICD 協商介面；log tag 為 `PowerVR-BXM-Shim`。已確認 PocketNT 可匯入並套用（Redmi Note 14 5G，2027-01-01）；其他模擬器是否接受未實測，保證不了。

### 2) Magisk 系統驅動 .zip
`PowerVR-BXM-8-256-Magisk-Driver-v1.zip` 是安裝器／備份／還原邏輯，**不含原廠驅動**：
- 檢查裝置必須 beryl/citrine、平台 mt6855、Android API ≥ 34，不符直接停止、什麼都不改。
- 先備份現有 vendor GPU 檔案（含 SHA256）到 `/data/adb/powervr-bxm-backup/<時間>/`。
- 沒有 payload 就拒絕安裝（備份保留），不裝空的／假的驅動。
- 要做可安裝版，用你自己的檔案組裝（見 `docs/BLOBS.md`）：

```sh
sh tools/extract_blobs_from_phone.sh blobs      # adb 從你自己的手機抽取
API=36 sh tools/build_magisk_from_blobs.sh blobs # API 要跟你的手機一致
```

組裝出的 zip 含專有檔案，**不要公開上傳 GitHub**。安裝只走 Magisk overlay，不寫 `/vendor` 分區；還原＝在 Magisk 移除模組＋重開機。混用別支手機／別版 Android 的驅動會開不了機，安裝器有 API 檢查擋，但同機新版韌體驅動也不保證能用。

### 3) 自己編譯（GitHub）
需要 Android NDK（r27c 驗證過）：

```sh
export ANDROID_NDK_HOME=/path/to/android-ndk-r27c
sh scripts/build_local.sh   # 產出 dist/ 兩個 .zip + SHA256
```

推上 GitHub 後，`.github/workflows/build.yml` 會用 NDK 編譯 ARM64、打包兩個 zip、上傳 artifact；打 `v*` tag 時自動附到 Release。

---

## 简体中文

> **诚实说明（重要）**：这不是从零写的新 GPU 驱动，也不包含任何联发科／Imagination／小米的原厂专有 `.so`。开源 Mesa PowerVR 驱动在 BXM-8-256 上尚未通过 Vulkan 认证（<https://docs.mesa3d.org/drivers/powervr.html>）。本项目可编译的是开源 **Vulkan shim（包装层）**：加载手机自己的原厂 Vulkan 驱动并原样转发。Vulkan 版本、扩展、性能与原厂完全一样，**没有升级、没有加速宣称**。Magisk 包不含原厂文件；没有 payload 时只备份并拒绝安装，绝不装假驱动。2027-01-01 已在 Redmi Note 14 5G 的 PocketNT 实测：模拟器版导入成功、套用后 Windows 正常；Magisk 版未实测、游戏性能与长时间稳定性未确认，使用风险自负。

1. **模拟器导入 .zip**：`PowerVR-BXM-8-256-Emulator-Driver-v1.zip`（`meta.json` + ARM64 `.so`，AdrenoTools 格式）。shim 依次尝试 `/vendor/lib64/hw/vulkan.mtk.so`、`/vendor/lib64/hw/vulkan.powervr.so`，最后回退系统 `libvulkan.so`。已确认 PocketNT 可导入并套用（Redmi Note 14 5G，2027-01-01）；其他模拟器是否接受未实测。
2. **Magisk 系统驱动 .zip**：`PowerVR-BXM-8-256-Magisk-Driver-v1.zip` 为安装器／备份／还原逻辑，不含原厂驱动。检查 beryl/citrine、mt6855、API ≥ 34；先备份到 `/data/adb/powervr-bxm-backup/<时间>/`；无 payload 拒绝安装。用自己的文件组装：`sh tools/extract_blobs_from_phone.sh blobs` 后 `API=36 sh tools/build_magisk_from_blobs.sh blobs`（API 须与手机一致，组装包勿公开上传）。还原＝Magisk 移除模块＋重启。
3. **自己编译**：装 Android NDK 后 `export ANDROID_NDK_HOME=... && sh scripts/build_local.sh`；GitHub Actions 会自动编译打包，打 `v*` tag 附到 Release。详见 `docs/BLOBS.md`。

---

## English

> **Honesty note (important):** This is not a from-scratch GPU driver and contains no proprietary MediaTek/Imagination/Xiaomi `.so` blobs. Mesa's open-source PowerVR Vulkan driver is not Vulkan-conformant on BXM-8-256 (<https://docs.mesa3d.org/drivers/powervr.html>). The buildable part here is an open-source **Vulkan shim/wrapper** that loads the phone's own vendor Vulkan driver and forwards calls unchanged. Vulkan version, extensions and performance are exactly the vendor driver's — **no upgrade or speedup is claimed**. The Magisk zip ships no vendor libs; without a payload it backs up and refuses to install rather than installing a fake driver. Device-tested 2027-01-01 on a Redmi Note 14 5G in PocketNT: the emulator zip imported and applied, Windows ran normally. The Magisk zip, game performance and long-term stability are untested; use at your own risk.

1. **Emulator-importable zip** — `PowerVR-BXM-8-256-Emulator-Driver-v1.zip` (`meta.json` + ARM64 `.so`, AdrenoTools style). The shim tries `/vendor/lib64/hw/vulkan.mtk.so`, then `vulkan.powervr.so`, then system `libvulkan.so`, forwarding `vkGetInstanceProcAddr`/`vkGetDeviceProcAddr` and the ICD negotiation interface (log tag `PowerVR-BXM-Shim`). PocketNT import/apply is confirmed on Redmi Note 14 5G (2027-01-01); other emulators are untested.
2. **Magisk system-driver zip** — `PowerVR-BXM-8-256-Magisk-Driver-v1.zip` is installer/check/backup/restore logic with **no proprietary payload**. It requires beryl/citrine + mt6855 + API ≥ 34, backs up current vendor GPU libs with SHA256 to `/data/adb/powervr-bxm-backup/<time>/`, and aborts without changing anything if no payload is present. Build an installable zip from your own blobs (see `docs/BLOBS.md`):

   ```sh
   sh tools/extract_blobs_from_phone.sh blobs
   API=36 sh tools/build_magisk_from_blobs.sh blobs   # API must match your phone
   ```

   Never publish a zip containing proprietary blobs. Install uses Magisk overlay only (never writes `/vendor`); restore = remove module + reboot.
3. **Build it yourself** — install the Android NDK, then `export ANDROID_NDK_HOME=... && sh scripts/build_local.sh`. GitHub Actions (`.github/workflows/build.yml`) builds ARM64, packages both zips, uploads artifacts, and attaches them to a Release on `v*` tags.

## Layout

```
src/powervr_shim.c        Vulkan shim source (MIT)
emulator/meta.json        AdrenoTools-style driver metadata
magisk/                   Magisk module template (customize.sh = safety logic)
tools/                    extract / build-from-own-blobs / restore scripts
scripts/build_local.sh    NDK build + package both zips
docs/BLOBS.md             documented vendor blob paths (not included)
.github/workflows/        CI: NDK build, artifacts, Release on tag
```

## License

MIT for the original code in this repo (see `LICENSE`). Proprietary vendor
binaries are not included and remain their owners' property.
