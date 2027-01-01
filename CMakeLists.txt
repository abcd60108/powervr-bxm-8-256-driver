cmake_minimum_required(VERSION 3.22)
project(powervr_bxm_8_256_shim C)

# Build with the Android NDK toolchain, e.g.:
#   cmake -S . -B build \
#     -DCMAKE_TOOLCHAIN_FILE=$ANDROID_NDK_HOME/build/cmake/android.toolchain.cmake \
#     -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=android-26
# scripts/build_local.sh does this (direct clang, no CMake needed).

add_library(vulkan_powervr_bxm_shim SHARED src/powervr_shim.c)
target_compile_options(vulkan_powervr_bxm_shim PRIVATE -O2 -fvisibility=hidden -Wall -Wextra)
target_link_libraries(vulkan_powervr_bxm_shim PRIVATE dl)
if(ANDROID)
  target_link_libraries(vulkan_powervr_bxm_shim PRIVATE log)
endif()
