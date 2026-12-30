# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Torben Gräber
#
# Cross-compiling for Windows x64 (the MSVC ABI) from Linux: clang-cl compiles,
# lld-link links, llvm-lib archives, llvm-rc compiles resources and llvm-mt
# handles manifests, against the MSVC C runtime and the Windows SDK as xwin
# lays them out ("splats" them). tools/docker/windows is the image all of that
# is installed in; scripts/build-windows.sh is what uses this file.
#
#   cmake -DCMAKE_TOOLCHAIN_FILE=tools/cross/windows-clang-cl.cmake \
#         -DNI_XWIN_DIR=<splat> ...
#
# ST_XWIN_DIR is the splat's root (crt/ and sdk/); without -D it comes from the
# environment, which the Windows image sets. ST_MSVC_VERSION, likewise, is the
# compiler version the splat's CRT belongs to (19.44 for the 14.44 toolset):
# clang-cl reports it as _MSC_VER, so headers that test it see the compiler
# they were written for.
#
# WHY /imsvc AND /libpath, spelled out, rather than clang-cl's /winsysroot:
# the splat's default layout (lower-case, with symlinks for every casing the
# SDK's own headers use) is the one that works on a case-sensitive file
# system, and it is not the Visual Studio layout /winsysroot expects.
# /imsvc makes the CRT and SDK SYSTEM headers -- their warnings are not ours.

set(CMAKE_SYSTEM_NAME Windows)
set(CMAKE_SYSTEM_VERSION 10.0)
set(CMAKE_SYSTEM_PROCESSOR AMD64)

# try_compile() runs a fresh CMake that reads this file again: pass both on.
list(APPEND CMAKE_TRY_COMPILE_PLATFORM_VARIABLES ST_XWIN_DIR ST_MSVC_VERSION)
if (NOT ST_XWIN_DIR)
    set(ST_XWIN_DIR "$ENV{ST_XWIN_DIR}")
endif()
if (NOT ST_MSVC_VERSION)
    set(ST_MSVC_VERSION "$ENV{ST_MSVC_VERSION}")
endif()
if (NOT IS_DIRECTORY "${ST_XWIN_DIR}/crt/include" OR NOT IS_DIRECTORY "${ST_XWIN_DIR}/sdk/include/um")
    message(FATAL_ERROR "ST_XWIN_DIR is '${ST_XWIN_DIR}', which is not an xwin splat (crt/ and sdk/) "
                        "-- see tools/docker/windows/README.md")
endif()
if (NOT ST_MSVC_VERSION MATCHES "^19\\.[0-9]+$")
    message(FATAL_ERROR "ST_MSVC_VERSION is '${ST_MSVC_VERSION}': expected the splat's compiler "
                        "version, like 19.44")
endif()

# The tools by their unversioned names: the Windows image puts its LLVM's bin
# directory first on PATH. Absolute paths in the cache, found once.
find_program(ST_CLANG_CL clang-cl REQUIRED)
find_program(ST_LLD_LINK lld-link REQUIRED)
find_program(ST_LLVM_LIB llvm-lib REQUIRED)
find_program(ST_LLVM_RC llvm-rc REQUIRED)
find_program(ST_LLVM_MT llvm-mt REQUIRED)

set(CMAKE_C_COMPILER ${ST_CLANG_CL})
set(CMAKE_CXX_COMPILER ${ST_CLANG_CL})
set(CMAKE_C_COMPILER_TARGET x86_64-pc-windows-msvc)
set(CMAKE_CXX_COMPILER_TARGET x86_64-pc-windows-msvc)
set(CMAKE_LINKER ${ST_LLD_LINK})
set(CMAKE_AR ${ST_LLVM_LIB})
set(CMAKE_RC_COMPILER ${ST_LLVM_RC})
set(CMAKE_MT ${ST_LLVM_MT})

set(_st_includes
    ${ST_XWIN_DIR}/crt/include
    ${ST_XWIN_DIR}/sdk/include/ucrt
    ${ST_XWIN_DIR}/sdk/include/um
    ${ST_XWIN_DIR}/sdk/include/shared
    ${ST_XWIN_DIR}/sdk/include/winrt)
set(_st_libdirs
    ${ST_XWIN_DIR}/crt/lib/x86_64
    ${ST_XWIN_DIR}/sdk/lib/um/x86_64
    ${ST_XWIN_DIR}/sdk/lib/ucrt/x86_64)

list(TRANSFORM _st_includes PREPEND "/imsvc" OUTPUT_VARIABLE _st_compile)
list(APPEND _st_compile -fms-compatibility-version=${ST_MSVC_VERSION})
list(JOIN _st_compile " " _st_compile)
set(CMAKE_C_FLAGS_INIT "${_st_compile}")
set(CMAKE_CXX_FLAGS_INIT "${_st_compile}")

# llvm-rc preprocesses with clang, which takes plain -I: the version resource
# JUCE writes includes <windows.h>.
list(TRANSFORM _st_includes PREPEND "-I" OUTPUT_VARIABLE _st_rc)
list(JOIN _st_rc " " _st_rc)
set(CMAKE_RC_FLAGS_INIT "${_st_rc}")

list(TRANSFORM _st_libdirs PREPEND "/libpath:" OUTPUT_VARIABLE _st_link)
list(JOIN _st_link " " _st_link)
set(CMAKE_EXE_LINKER_FLAGS_INIT "${_st_link}")
set(CMAKE_SHARED_LINKER_FLAGS_INIT "${_st_link}")
set(CMAKE_MODULE_LINKER_FLAGS_INIT "${_st_link}")

# Libraries and headers come from the splat, never from the Linux host;
# programs (the tools above, cargo, juceaide) from the host.
set(CMAKE_FIND_ROOT_PATH ${ST_XWIN_DIR})
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
