#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Torben Gräber
#
# Build a CMake plugin project for Linux in tools/docker/linux, run its ctest,
# and validate every VST3 it built with pluginval at strictness 10 under Xvfb,
# editor tests included.
#
#   scripts/build-linux.sh [--arch amd64|arm64] [--juce <dir>] <cmake-project-dir> [-- <ctest args>]
#
# amd64, the default, is the platform that is built and validated. arm64
# builds and runs ctest from the same Dockerfile, but pluginval publishes no
# arm64 Linux binary, so its bundles are reported as NOT VALIDATED -- never as
# passed.
#
# Build directory: <project>/build-linux-<arch>. The image is built on first
# use and again whenever tools/docker/linux/Dockerfile changes; the build runs
# as the invoking user, so nothing in the checkout ends up owned by root.
# scripts/cross-common.sh has the contract every build-<platform>.sh keeps;
# docs/tech/cross-build.md the walk-through.
set -euo pipefail

# shellcheck source=scripts/cross-common.sh
. "$(dirname "$0")/cross-common.sh"
ST_ARCHES="amd64 arm64"
ST_ARCH=amd64
st_parse_args "$@"
PLATFORM="linux/$ST_ARCH"
BUILD="$ST_PROJECT/build-linux-$ST_ARCH"

# ---------------------------------------------------------------- on the host
if [ "${ST_INSIDE:-}" != 1 ]; then
    start=$SECONDS
    st_result_begin "$BUILD"
    st_stage image st_image st-cross-linux "$PLATFORM" "$ST_ROOT/tools/docker/linux" || exit 1
    st_claim_build_dir "$BUILD"
    st_ctest_forward
    status=0
    st_docker_run "$ST_IMAGE" "$PLATFORM" "$BUILD" \
        scripts/build-linux.sh --arch "$ST_ARCH" --juce /juce "$ST_MOUNT/$ST_PROJECT_REL" \
        ${ST_CTEST_FORWARD[@]+"${ST_CTEST_FORWARD[@]}"} || status=$?
    st_record time total "$((SECONDS - start))"
    exit "$status"
fi

# ----------------------------------------------------- inside the container
ST_RESULT="$BUILD/cross-result.tsv"
# One X server for the whole ctest run: a test that opens an editor (a hosted
# bundle's, a kit page's) needs a display, as pluginval's editor tests do.
ST_CTEST_RUNNER=(xvfb-run -a -s "-screen 0 1920x1080x24")
if st_build_and_test "$BUILD"; then
    if [ -x /opt/pluginval/pluginval ]; then
        st_validate "$BUILD" ", editor tests under Xvfb" \
            xvfb-run -a -s "-screen 0 1920x1080x24" /opt/pluginval/pluginval || true
    else
        st_unvalidated "$BUILD" "not validated: pluginval has no $PLATFORM build"
    fi
fi
st_finish
