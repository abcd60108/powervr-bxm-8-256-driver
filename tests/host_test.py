#!/usr/bin/env python3
"""Host-side smoke test: compile the shim for the host and exercise the
ICD negotiation + proc-addr entry points via ctypes. No GPU required;
with no vendor driver present, unknown functions must return NULL and
negotiation must cap the interface version at 5 (never inflate)."""
import ctypes, subprocess, sys, os

root = os.path.join(os.path.dirname(__file__), "..")
so = "/tmp/libpowervr_shim_host.so"
subprocess.check_call(["gcc", "-O2", "-fPIC", "-shared", "-fvisibility=hidden",
                       "-o", so, os.path.join(root, "src/powervr_shim.c"), "-ldl"])
lib = ctypes.CDLL(so)

ver = ctypes.c_uint32(99)
rc = lib.vk_icdNegotiateLoaderICDInterfaceVersion(ctypes.byref(ver))
assert rc == 0 and ver.value == 5, (rc, ver.value)
print("negotiate: 99 ->", ver.value, "rc", rc)

lib.vkGetInstanceProcAddr.restype = ctypes.c_void_p
lib.vkGetInstanceProcAddr.argtypes = [ctypes.c_void_p, ctypes.c_char_p]
assert lib.vkGetInstanceProcAddr(None, b"vkCreateInstance"), "vkCreateInstance wrapper missing"
assert lib.vkGetInstanceProcAddr(None, b"vkGetInstanceProcAddr"), "GIPA self missing"
unknown = lib.vkGetInstanceProcAddr(None, b"vkDefinitelyNotARealFunctionXYZ")
assert unknown is None, unknown
print("GIPA: vkCreateInstance ok, unknown -> NULL")

lib.pvr_bxm_shim_version.restype = ctypes.c_char_p
print("version:", lib.pvr_bxm_shim_version().decode())
print("HOST TEST PASS")
