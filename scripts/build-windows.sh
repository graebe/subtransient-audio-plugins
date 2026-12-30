#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Torben Gräber
#
# Cross-compile a CMake plugin project for Windows x64 in tools/docker/windows,
# run its ctest under Wine, and smoke-test every VST3 it built with
# pluginval.exe under Wine.
#
#   XWIN_ACCEPT_LICENSE=yes scripts/build-windows.sh [--juce <dir>] <cmake-project-dir> [-- <ctest args>]
#
# THE LICENCE. The image carries Microsoft's C runtime and Windows SDK, which
# xwin downloads only once their licence is accepted -- by the owner, with
# XWIN_ACCEPT_LICENSE=yes. tools/docker/windows/README.md says what that means.
# It is needed only while the image is built (once per change to either
# Dockerfile); without it, and without a built image, this stops and says so.
#
# WINE IS A SMOKE TEST, NOT WINDOWS. pluginval.exe is set to load the DLL and
# drive it -- instantiation, audio at three sample rates and five block sizes,
# state, parameters, buses, the editor -- but through Wine's implementation of
# Windows, under x86_64 emulation on Apple silicon. A pass says the binary is
# sound enough to be worth the real run on Windows, which comes when Windows
# rejoins the releases (for now they are macOS only). It has NOT RUN ON A
# PLUGIN YET: that waits for the licence. docs/tech/cross-build.md lists what
# the Wine run does and does not cover.
#
# Build directory: <project>/build-windows-x64, with a Wine prefix of its own
# in it. scripts/cross-common.sh has the contract every build-<platform>.sh
# keeps.
set -euo pipefail

# shellcheck source=scripts/cross-common.sh
. "$(dirname "$0")/cross-common.sh"
st_parse_args "$@"
PLATFORM=linux/amd64
BUILD="$ST_PROJECT/build-windows-x64"

# ---------------------------------------------------------------- on the host
if [ "${ST_INSIDE:-}" != 1 ]; then
    start=$SECONDS
    st_result_begin "$BUILD"
    st_stage linux-image st_image st-cross-linux "$PLATFORM" "$ST_ROOT/tools/docker/linux" || exit 1
    base=$ST_IMAGE
    windows_dir="$ST_ROOT/tools/docker/windows"
    st_image_tag st-cross-windows "$PLATFORM" "$windows_dir" --build-arg "BASE_IMAGE=$base"
    if ! st_image_exists "$ST_IMAGE"; then
        if [ "${XWIN_ACCEPT_LICENSE:-}" != yes ]; then
            st_record stage licence FAILED 0
            st_record note "Microsoft's CRT/SDK licence not accepted: XWIN_ACCEPT_LICENSE=yes (tools/docker/windows/README.md)"
            {
                echo "The Windows image is not built yet, and building it downloads Microsoft's"
                echo "C runtime and Windows SDK, whose licence only the owner can accept."
                echo "Read tools/docker/windows/README.md, then run this again with"
                echo "XWIN_ACCEPT_LICENSE=yes in the environment."
            } >&2
            exit 1
        fi
        st_stage windows-image docker build --platform "$PLATFORM" --progress=plain --target sdk \
            -t "$ST_IMAGE" --build-arg "BASE_IMAGE=$base" --build-arg XWIN_ACCEPT_LICENSE=yes \
            -f "$windows_dir/Dockerfile" "$windows_dir" || exit 1
    fi
    st_claim_build_dir "$BUILD"
    st_ctest_forward
    status=0
    st_docker_run "$ST_IMAGE" "$PLATFORM" "$BUILD" \
        scripts/build-windows.sh --juce /juce "$ST_MOUNT/$ST_PROJECT_REL" \
        ${ST_CTEST_FORWARD[@]+"${ST_CTEST_FORWARD[@]}"} || status=$?
    st_record time total "$((SECONDS - start))"
    exit "$status"
fi

# ----------------------------------------------------- inside the container
ST_RESULT="$BUILD/cross-result.tsv"

# A Wine prefix of the build's own, made once: every later Wine start --
# ctest's, pluginval's -- then takes seconds rather than half a minute.
export WINEPREFIX="$BUILD/wine"
if [ ! -f "$WINEPREFIX/system.reg" ]; then
    st_stage wine-prefix wineboot --init || { st_finish; exit 1; }
fi

# pluginval.exe takes a Windows path: the bundle as Wine's Z: drive sees it.
windows_path() { winepath -w "$1"; }

if st_build_and_test "$BUILD" \
        -DCMAKE_TOOLCHAIN_FILE="$ST_MOUNT/tools/cross/windows-clang-cl.cmake" \
        -DCMAKE_CROSSCOMPILING_EMULATOR=wine; then
    ST_PLUGINVAL_PATH=windows_path
    st_validate "$BUILD" ", editor tests included, under Wine + Xvfb" \
        xvfb-run -a -s "-screen 0 1920x1080x24" wine /opt/pluginval/pluginval.exe || true
fi
st_finish
