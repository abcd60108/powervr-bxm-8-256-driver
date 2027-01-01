/*
 * PowerVR B-Series BXM-8-256 Vulkan shim (wrapper) for Redmi Note 14 5G
 * (beryl/citrine, MT6855 / Dimensity 7025).
 *
 * Honest scope: this is NOT a new GPU driver and contains NO proprietary
 * MediaTek / Imagination / Xiaomi code or blobs. It is a thin, open-source
 * Vulkan ICD wrapper that dlopen()s the phone's own vendor Vulkan driver
 * (vulkan.mtk.so, falling back to the system libvulkan.so loader) and
 * forwards every call to it unchanged:
 *
 *   - Vulkan version, extensions and features reported to apps are exactly
 *     whatever the vendor driver reports. Nothing is inflated or faked.
 *   - Performance is the vendor driver's performance.
 *   - Its purpose is a safe, importable .zip package for emulator apps
 *     that accept AdrenoTools-style driver zips, plus a logging /
 *     compatibility base that future, real fixes can be added to.
 *
 * Mesa's open-source PowerVR Vulkan driver is not Vulkan-conformant on
 * BXM-8-256 (see https://docs.mesa3d.org/drivers/powervr.html), so shipping
 * it as a drop-in phone driver would be dishonest and unsafe. This shim
 * over the vendor driver is the buildable, truthful route.
 *
 * Environment override (debugging): PVR_SHIM_VENDOR_LIB=/path/to/vendor.so
 */

#define _GNU_SOURCE
#include <dlfcn.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifdef __ANDROID__
#include <android/log.h>
#define SHIM_LOG(...) __android_log_print(ANDROID_LOG_INFO, "PowerVR-BXM-Shim", __VA_ARGS__)
#else
#define SHIM_LOG(...) do { fprintf(stderr, "[PowerVR-BXM-Shim] " __VA_ARGS__); fputc('\n', stderr); } while (0)
#endif

/* Minimal Vulkan types (avoid depending on full headers for the ABI we use). */
typedef int32_t VkResult;
typedef struct VkInstance_T *VkInstance;
typedef struct VkDevice_T *VkDevice;
typedef void (*PFN_vkVoidFunction)(void);
typedef PFN_vkVoidFunction (*PFN_vkGetInstanceProcAddr)(VkInstance, const char *);
typedef PFN_vkVoidFunction (*PFN_vkGetDeviceProcAddr)(VkDevice, const char *);
typedef VkResult (*PFN_vkNegotiateLoaderICDInterfaceVersion)(uint32_t *);

#define VK_SUCCESS 0
#define VK_ERROR_INITIALIZATION_FAILED (-3)

/* Highest loader/ICD interface version this shim itself implements.
 * Version 5 adds vk_icdGetPhysicalDeviceProcAddr, which we forward.
 * We deliberately do not claim 6/7 (adapter enumeration etc.). */
#define SHIM_MAX_ICD_INTERFACE_VERSION 5u

static void *g_vendor_handle = NULL;
static PFN_vkGetInstanceProcAddr g_vendor_gipa = NULL;
static PFN_vkGetDeviceProcAddr g_vendor_gdpa = NULL;
static VkInstance g_instance = NULL;
static pthread_once_t g_once = PTHREAD_ONCE_INIT;

PFN_vkVoidFunction vkGetInstanceProcAddr(VkInstance instance, const char *pName);
PFN_vkVoidFunction vkGetDeviceProcAddr(VkDevice device, const char *pName);

static const char *const kVendorCandidates[] = {
    /* Direct vendor ICD first (works when the loading app, e.g. an
     * AdrenoTools-style loader, grants a linker namespace that can see
     * /vendor). */
    "/vendor/lib64/hw/vulkan.mtk.so",
    "/vendor/lib64/hw/vulkan.powervr.so",
    "vulkan.mtk.so",
    "vulkan.powervr.so",
    /* Fall back to the Android Vulkan loader, which dispatches to the
     * same vendor driver. */
    "libvulkan.so",
    NULL,
};

static PFN_vkGetInstanceProcAddr find_gipa(void *handle) {
    PFN_vkGetInstanceProcAddr fn;
    fn = (PFN_vkGetInstanceProcAddr)dlsym(handle, "vk_icdGetInstanceProcAddr");
    if (fn) return fn;
    return (PFN_vkGetInstanceProcAddr)dlsym(handle, "vkGetInstanceProcAddr");
}

static void load_vendor_once(void) {
    const char *override = getenv("PVR_SHIM_VENDOR_LIB");
    const char *candidates[8];
    int n = 0, i;
    if (override && override[0]) candidates[n++] = override;
    for (i = 0; kVendorCandidates[i] && n < 7; i++) candidates[n++] = kVendorCandidates[i];
    candidates[n] = NULL;

    for (i = 0; candidates[i]; i++) {
        void *handle = dlopen(candidates[i], RTLD_NOW | RTLD_LOCAL);
        PFN_vkGetInstanceProcAddr gipa;
        if (!handle) {
            SHIM_LOG("dlopen %s failed: %s", candidates[i], dlerror());
            continue;
        }
        gipa = find_gipa(handle);
        if (!gipa) {
            SHIM_LOG("%s has no vk_icdGetInstanceProcAddr/vkGetInstanceProcAddr", candidates[i]);
            dlclose(handle);
            continue;
        }
        if (gipa == (PFN_vkGetInstanceProcAddr)vkGetInstanceProcAddr) {
            /* Resolved back to ourselves: refuse to recurse. */
            SHIM_LOG("%s resolved to this shim itself, skipping", candidates[i]);
            dlclose(handle);
            continue;
        }
        g_vendor_handle = handle;
        g_vendor_gipa = gipa;
        SHIM_LOG("forwarding to vendor Vulkan driver: %s", candidates[i]);
        return;
    }
    SHIM_LOG("no vendor Vulkan driver could be loaded; calls will fail cleanly");
}

static int ensure_vendor(void) {
    pthread_once(&g_once, load_vendor_once);
    return g_vendor_gipa != NULL;
}

static PFN_vkGetDeviceProcAddr vendor_gdpa(void) {
    if (!g_vendor_gdpa && ensure_vendor()) {
        PFN_vkVoidFunction fn = NULL;
        if (g_instance) fn = g_vendor_gipa(g_instance, "vkGetDeviceProcAddr");
        if (!fn) fn = g_vendor_gipa(NULL, "vkGetDeviceProcAddr");
        if (!fn && g_vendor_handle)
            fn = (PFN_vkVoidFunction)dlsym(g_vendor_handle, "vkGetDeviceProcAddr");
        g_vendor_gdpa = (PFN_vkGetDeviceProcAddr)fn;
    }
    return g_vendor_gdpa;
}

/* Wrapper for vkCreateInstance so we can remember the instance (needed to
 * resolve vkGetDeviceProcAddr through the vendor driver) and log creation.
 * The create-info is passed through untouched: no version/extension edits. */
typedef VkResult (*PFN_vkCreateInstance)(const void *, const void *, VkInstance *);
static VkResult shim_vkCreateInstance(const void *pCreateInfo,
                                      const void *pAllocator,
                                      VkInstance *pInstance) {
    PFN_vkCreateInstance real_fn;
    VkResult r;
    if (!ensure_vendor()) return VK_ERROR_INITIALIZATION_FAILED;
    real_fn = (PFN_vkCreateInstance)g_vendor_gipa(NULL, "vkCreateInstance");
    if (!real_fn) return VK_ERROR_INITIALIZATION_FAILED;
    r = real_fn(pCreateInfo, pAllocator, pInstance);
    if (r == VK_SUCCESS && pInstance && *pInstance) {
        g_instance = *pInstance;
        g_vendor_gdpa = NULL; /* re-resolve against the new instance */
        SHIM_LOG("vkCreateInstance ok (vendor driver, unmodified)");
    } else {
        SHIM_LOG("vkCreateInstance failed in vendor driver: %d", (int)r);
    }
    return r;
}

__attribute__((visibility("default")))
PFN_vkVoidFunction vkGetInstanceProcAddr(VkInstance instance, const char *pName) {
    if (!pName) return NULL;
    /* Keep callers chained through this shim for the entry points we wrap. */
    if (strcmp(pName, "vkGetInstanceProcAddr") == 0)
        return (PFN_vkVoidFunction)vkGetInstanceProcAddr;
    if (strcmp(pName, "vk_icdGetInstanceProcAddr") == 0)
        return (PFN_vkVoidFunction)vkGetInstanceProcAddr;
    if (strcmp(pName, "vkGetDeviceProcAddr") == 0)
        return (PFN_vkVoidFunction)vkGetDeviceProcAddr;
    if (strcmp(pName, "vkCreateInstance") == 0)
        return (PFN_vkVoidFunction)shim_vkCreateInstance;
    if (!ensure_vendor()) return NULL;
    return g_vendor_gipa(instance, pName);
}

__attribute__((visibility("default")))
PFN_vkVoidFunction vk_icdGetInstanceProcAddr(VkInstance instance, const char *pName) {
    return vkGetInstanceProcAddr(instance, pName);
}

__attribute__((visibility("default")))
PFN_vkVoidFunction vkGetDeviceProcAddr(VkDevice device, const char *pName) {
    PFN_vkGetDeviceProcAddr gdpa;
    if (!pName) return NULL;
    if (strcmp(pName, "vkGetDeviceProcAddr") == 0)
        return (PFN_vkVoidFunction)vkGetDeviceProcAddr;
    gdpa = vendor_gdpa();
    if (!gdpa) return NULL;
    return gdpa(device, pName);
}

__attribute__((visibility("default")))
PFN_vkVoidFunction vk_icdGetPhysicalDeviceProcAddr(VkInstance instance, const char *pName) {
    PFN_vkVoidFunction fn;
    if (!pName || !ensure_vendor()) return NULL;
    if (g_vendor_handle) {
        typedef PFN_vkVoidFunction (*PFN_icd_gpdpa)(VkInstance, const char *);
        PFN_icd_gpdpa vendor_fn =
            (PFN_icd_gpdpa)dlsym(g_vendor_handle, "vk_icdGetPhysicalDeviceProcAddr");
        if (vendor_fn && vendor_fn != (PFN_icd_gpdpa)vk_icdGetPhysicalDeviceProcAddr)
            return vendor_fn(instance, pName);
    }
    fn = g_vendor_gipa(instance, pName);
    return fn;
}

__attribute__((visibility("default")))
VkResult vk_icdNegotiateLoaderICDInterfaceVersion(uint32_t *pSupportedVersion) {
    uint32_t version;
    if (!pSupportedVersion) return VK_ERROR_INITIALIZATION_FAILED;
    version = *pSupportedVersion;
    if (version > SHIM_MAX_ICD_INTERFACE_VERSION) version = SHIM_MAX_ICD_INTERFACE_VERSION;
    /* Never claim more than the vendor driver itself supports. */
    if (ensure_vendor() && g_vendor_handle) {
        PFN_vkNegotiateLoaderICDInterfaceVersion vendor_fn =
            (PFN_vkNegotiateLoaderICDInterfaceVersion)dlsym(
                g_vendor_handle, "vk_icdNegotiateLoaderICDInterfaceVersion");
        if (vendor_fn &&
            vendor_fn != (PFN_vkNegotiateLoaderICDInterfaceVersion)
                             vk_icdNegotiateLoaderICDInterfaceVersion) {
            uint32_t vendor_version = version;
            if (vendor_fn(&vendor_version) == VK_SUCCESS && vendor_version < version)
                version = vendor_version;
        }
    }
    *pSupportedVersion = version;
    SHIM_LOG("ICD interface version negotiated: %u", version);
    return VK_SUCCESS;
}

/* Some loaders look for this spelling. */
__attribute__((visibility("default")))
VkResult vkNegotiateLoaderICDInterfaceVersion(uint32_t *pSupportedVersion) {
    return vk_icdNegotiateLoaderICDInterfaceVersion(pSupportedVersion);
}

/* Direct exports for apps that dlsym() these instead of using GIPA.
 * All are pure pass-throughs to the vendor driver. */
__attribute__((visibility("default")))
VkResult vkCreateInstance(const void *pCreateInfo, const void *pAllocator, VkInstance *pInstance) {
    return shim_vkCreateInstance(pCreateInfo, pAllocator, pInstance);
}

__attribute__((visibility("default")))
VkResult vkEnumerateInstanceVersion(uint32_t *pApiVersion) {
    typedef VkResult (*PFN_fn)(uint32_t *);
    PFN_fn fn;
    if (!ensure_vendor()) return VK_ERROR_INITIALIZATION_FAILED;
    fn = (PFN_fn)g_vendor_gipa(NULL, "vkEnumerateInstanceVersion");
    if (!fn) {
        /* Vulkan 1.0 drivers may not export it; report 1.0, do not inflate. */
        if (pApiVersion) *pApiVersion = (1u << 22);
        return VK_SUCCESS;
    }
    return fn(pApiVersion);
}

__attribute__((visibility("default")))
VkResult vkEnumerateInstanceExtensionProperties(const char *pLayerName,
                                                uint32_t *pPropertyCount,
                                                void *pProperties) {
    typedef VkResult (*PFN_fn)(const char *, uint32_t *, void *);
    PFN_fn fn;
    if (!ensure_vendor()) return VK_ERROR_INITIALIZATION_FAILED;
    fn = (PFN_fn)g_vendor_gipa(NULL, "vkEnumerateInstanceExtensionProperties");
    if (!fn) return VK_ERROR_INITIALIZATION_FAILED;
    return fn(pLayerName, pPropertyCount, pProperties);
}

__attribute__((visibility("default")))
VkResult vkEnumerateInstanceLayerProperties(uint32_t *pPropertyCount, void *pProperties) {
    typedef VkResult (*PFN_fn)(uint32_t *, void *);
    PFN_fn fn;
    if (!ensure_vendor()) return VK_ERROR_INITIALIZATION_FAILED;
    fn = (PFN_fn)g_vendor_gipa(NULL, "vkEnumerateInstanceLayerProperties");
    if (!fn) return VK_ERROR_INITIALIZATION_FAILED;
    return fn(pPropertyCount, pProperties);
}

__attribute__((visibility("default")))
const char *pvr_bxm_shim_version(void) {
    return "powervr-bxm-8-256-shim v1 (wrapper over vendor driver, not a new GPU driver)";
}

__attribute__((constructor))
static void shim_init(void) {
    SHIM_LOG("PowerVR BXM-8-256 shim v1 loaded (wrapper, vendor driver unchanged)");
}
