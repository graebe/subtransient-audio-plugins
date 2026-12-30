# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Torben Gräber
#
# shellcheck shell=bash
# shellcheck disable=SC2034 # it sets variables its callers read
# What scripts/build-{macos,linux,windows}.sh share, and build-all.sh reads.
# Source it, do not run it. docs/tech/cross-build.md is the walk-through.
#
# EVERY build-<platform>.sh KEEPS ONE CONTRACT, so build-all.sh can line any of
# them up:
#
#   build-<platform>.sh [--juce <dir>] <cmake-project-dir> [-- <ctest args>]
#
#   - configures the project into <project>/build-<platform>/ (Release, Ninja)
#     with -DNI_JUCE_DIR=<dir>; <dir> defaults to external/JUCE, the
#     repository's JUCE submodule
#   - builds it, runs its ctest -- all of it, or what the <ctest args> after
#     `--` select (-L, -LE, -E ...) -- and runs pluginval on every .vst3
#     bundle the build produced: the ones in <build>/out when the project
#     collects them there (as this repository's st_add_juce_plugin does),
#     otherwise every one under the build directory
#   - writes <project>/build-<platform>/cross-result.tsv, one tab-separated
#     record per line:
#       stage   <name>  passed|FAILED  <seconds>
#       bundle  <path from the repository root>  <KiB>  <pluginval verdict>  <seconds>
#       note    <why a stage could not run>
#       time    total  <seconds>
#   - exits non-zero if any of it failed -- after running all of it, so one
#     failure does not hide the next
#   - in a container, names the image it built in, in
#     <project>/build-<platform>/cross-image, and empties a build directory
#     another image (or another mount) built first (see st_claim_build_dir)
#
# The project must lie inside this repository: a container sees the repository
# through one bind mount, at ST_MOUNT.
#
# Runs under macOS's bash 3.2 as well as the containers' bash 5: no
# associative arrays, and no array expanded before it is known not to be empty
# (bash 3.2 calls an empty one unbound under set -u).

ST_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# Every stage is timed into the timing log as well as the result file.
# shellcheck source=scripts/timing.sh
. "$ST_ROOT/scripts/timing.sh"

# Every platform validates at this strictness. The pluginval RELEASE is pinned
# in scripts/validate-plugins.sh for every platform (build-macos.sh reads the
# macOS pin from there) and again in the two Dockerfiles, by the same digests
# -- one release.
ST_PLUGINVAL_STRICTNESS=10

# Where a container sees the repository. NOT A DIRECTORY AT THE ROOT, such as
# /work: Corrosion (0.6.1, and its master branch) names cargo's target
# directory after the cargo workspace's directory relative to that one's
# parent, and for a workspace at /work the parent is / and the name comes out
# absolute -- cargo is then told to build in /work_<hash>, which no one may
# write. One level deeper, the workspace is "repo" and the target directory
# lands in the build directory as it does on a Mac.
ST_MOUNT=/work/repo

st_die() { echo "error: $*" >&2; exit 2; }

# st_parse_args "$@": sets ST_PROJECT and ST_JUCE (absolute paths),
# ST_PROJECT_REL (from the repository root) and ST_CTEST_ARGS (what follows
# `--`, for ctest). --arch is accepted where the script lists its choices in
# ST_ARCHES.
st_parse_args() {
    ST_JUCE="$ST_ROOT/external/JUCE"
    ST_PROJECT=""
    ST_CTEST_ARGS=()
    while [ $# -gt 0 ]; do
        case "$1" in
            --) shift; ST_CTEST_ARGS=("$@"); break ;;
            --juce)
                [ $# -ge 2 ] || st_die "--juce needs a directory"
                ST_JUCE=$2; shift 2 ;;
            --arch)
                [ $# -ge 2 ] || st_die "--arch needs a value"
                case " ${ST_ARCHES:-} " in
                    *" $2 "*) ST_ARCH=$2 ;;
                    *) st_die "--arch $2: this script builds ${ST_ARCHES:-one architecture only}" ;;
                esac
                shift 2 ;;
            -h|--help) sed -n '2,/^set -euo/p' "$0" | sed '$d; s/^# \{0,1\}//'; exit 0 ;;
            -*) st_die "unknown option $1 (see --help)" ;;
            *)
                [ -z "$ST_PROJECT" ] || st_die "one project at a time"
                ST_PROJECT=$1; shift ;;
        esac
    done
    [ -n "$ST_PROJECT" ] || st_die "usage: $(basename "$0") [--juce <dir>] <cmake-project-dir> [-- <ctest args>]"
    [ -f "$ST_PROJECT/CMakeLists.txt" ] || st_die "$ST_PROJECT has no CMakeLists.txt"
    [ -f "$ST_JUCE/CMakeLists.txt" ] || st_die "no JUCE checkout at $ST_JUCE (pass --juce <dir>)"
    ST_PROJECT="$(cd "$ST_PROJECT" && pwd)"
    ST_JUCE="$(cd "$ST_JUCE" && pwd)"
    # The repository itself is a project too: its products are built by it.
    case "$ST_PROJECT/" in
        "$ST_ROOT"/) ST_PROJECT_REL=. ;;
        "$ST_ROOT"/*) ST_PROJECT_REL=${ST_PROJECT#"$ST_ROOT"/} ;;
        *) st_die "$ST_PROJECT is outside the repository ($ST_ROOT)" ;;
    esac
}

# st_result_begin <build-dir>: start a fresh result file there.
st_result_begin() {
    mkdir -p "$1"
    ST_RESULT="$1/cross-result.tsv"
    : > "$ST_RESULT"
}

# st_record <fields...>: one tab-separated record in the result file.
st_record() {
    local IFS=$'\t'
    echo "$*" >> "$ST_RESULT"
}

# st_stage <name> <command...>: run it, time it, record whether it passed --
# in the result file and in the timing log (scripts/timing.sh), in this shell,
# so a function it runs can set what its caller reads (st_image's ST_IMAGE).
# ST_STAGE_BUILD names the build directory a stage builds in, for the log.
st_stage() {
    local name=$1 start=$SECONDS status=passed
    shift
    echo "=== $name: $*"
    st_time_stage "$name" ${ST_STAGE_BUILD:+--build "$ST_STAGE_BUILD"} --here -- "$@" || status=FAILED
    st_record stage "$name" "$status" "$((SECONDS - start))"
    [ "$status" = passed ]
}

# st_finish: the exit status the result file adds up to. A bundle with no
# validator is not a failure of the build, and is not called a pass either.
st_finish() {
    if grep -q $'\tFAILED' "$ST_RESULT"; then
        echo "=== FAILED: $(grep $'\tFAILED' "$ST_RESULT" | cut -f2 | tr '\n' ' ')" >&2
        return 1
    fi
    if grep -q $'\tnot validated' "$ST_RESULT"; then
        echo "=== built and tested, NOT validated (${ST_RESULT#"$ST_ROOT"/})"
    else
        echo "=== all passed (${ST_RESULT#"$ST_ROOT"/})"
    fi
}

# How many compilers to run at once. JUCE's module translation units are big
# (one of them is all of juce_gui_basics), so where memory is the tighter limit
# -- a container on an 8 GB Docker VM -- it decides, at one job per GiB.
# CMAKE_BUILD_PARALLEL_LEVEL overrides.
st_jobs() {
    if [ -n "${CMAKE_BUILD_PARALLEL_LEVEL:-}" ]; then
        echo "$CMAKE_BUILD_PARALLEL_LEVEL"
    elif [ -r /proc/meminfo ]; then
        local cpus gib
        cpus=$(nproc)
        gib=$(awk '/^MemTotal:/ { print int($2 / 1048576) }' /proc/meminfo)
        [ "$gib" -ge 1 ] || gib=1
        echo $((gib < cpus ? gib : cpus))
    else
        getconf _NPROCESSORS_ONLN
    fi
}

# st_build_and_test <build-dir> [cmake args...]: configure, build, ctest. A
# failed configure or build stops here (there is nothing to test); a failed
# ctest is recorded and validation still runs. ctest runs ST_CTEST_ARGS'
# selection, as many at once as compiles (st_jobs), under ST_CTEST_RUNNER
# when the platform sets one (Xvfb on Linux, for the tests that open an
# editor).
st_build_and_test() {
    local build=$1
    shift
    ST_STAGE_BUILD=$build st_stage configure cmake -S "$ST_PROJECT" -B "$build" -G Ninja \
        -DCMAKE_BUILD_TYPE=Release -DNI_JUCE_DIR="$ST_JUCE" "$@" || return 1
    ST_STAGE_BUILD=$build st_stage build cmake --build "$build" --parallel "$(st_jobs)" || return 1
    st_stage ctest ${ST_CTEST_RUNNER[@]+"${ST_CTEST_RUNNER[@]}"} \
        ctest --test-dir "$build" --output-on-failure --parallel "$(st_jobs)" \
        ${ST_CTEST_ARGS[@]+"${ST_CTEST_ARGS[@]}"} || true
}

# st_ctest_forward: `-- <ctest args>` again, for a script that hands its
# arguments on (to the container, or build-all.sh to each platform). Sets
# ST_CTEST_FORWARD, empty when there were none.
st_ctest_forward() {
    ST_CTEST_FORWARD=()
    if [ ${#ST_CTEST_ARGS[@]} -gt 0 ]; then ST_CTEST_FORWARD=(-- "${ST_CTEST_ARGS[@]}"); fi
}

# st_bundles <build-dir>: set ST_BUNDLES to every .vst3 bundle the build
# produced (a bundle is a directory, on Windows too); none is a failure. A
# project that collects its bundles in <build>/out (st_add_juce_plugin copies
# each there, signed) is taken at its word, so JUCE's own copy in the
# artefacts directory is not validated twice.
st_bundles() {
    local bundle where=$1
    ST_BUNDLES=()
    if [ -n "$(find "$1/out" -maxdepth 1 -name '*.vst3' -type d 2>/dev/null)" ]; then where=$1/out; fi
    while IFS= read -r -d '' bundle; do ST_BUNDLES+=("$bundle"); done \
        < <(find "$where" -name '*.vst3' -type d -prune -print0 | sort -z)
    if [ ${#ST_BUNDLES[@]} -eq 0 ]; then
        echo "no .vst3 bundle under $1" >&2
        st_record stage bundles FAILED 0
        return 1
    fi
}

# st_unvalidated <build-dir> <verdict>: record the bundles with no validator
# run -- the verdict says why, and never says passed.
st_unvalidated() {
    local bundle
    st_bundles "$1" || return 1
    for bundle in "${ST_BUNDLES[@]}"; do
        st_record bundle "${bundle#"$ST_ROOT"/}" "$(du -sk "$bundle" | cut -f1)" "$2" 0
        echo "=== $(basename "$bundle"): $2"
    done
}

# st_validate <build-dir> <verdict note> <pluginval command...>: pluginval on
# every .vst3 bundle the build produced, each with its own log beside it.
# ST_PLUGINVAL_PATH, if set, names a function that turns a bundle's path into
# the one pluginval is given (a Windows path, under Wine).
st_validate() {
    local build=$1 note=$2 bundle failed=0
    shift 2
    st_bundles "$build" || return 1
    for bundle in "${ST_BUNDLES[@]}"; do
        local name log arg start verdict
        name=$(basename "$bundle" .vst3)
        log="$build/pluginval-$name.log"
        arg=$bundle
        if [ -n "${ST_PLUGINVAL_PATH:-}" ]; then arg=$("$ST_PLUGINVAL_PATH" "$bundle"); fi
        echo "=== pluginval: $name.vst3, strictness $ST_PLUGINVAL_STRICTNESS$note (log: ${log#"$ST_ROOT"/})"
        start=$SECONDS
        # The verdict is pluginval's exit status AND its closing SUCCESS line:
        # a wrapper (xvfb-run, wine) must not turn a crash into a pass.
        if st_time_stage "pluginval $name" --here -- "$@" --strictness-level "$ST_PLUGINVAL_STRICTNESS" \
                --timeout-ms 300000 --validate "$arg" > "$log" 2>&1 && grep -q '^SUCCESS' "$log"; then
            verdict="passed (strictness $ST_PLUGINVAL_STRICTNESS$note)"
        else
            verdict="FAILED (strictness $ST_PLUGINVAL_STRICTNESS$note)"
            failed=1
            tail -n 40 "$log" >&2
        fi
        st_record bundle "${bundle#"$ST_ROOT"/}" "$(du -sk "$bundle" | cut -f1)" "$verdict" "$((SECONDS - start))"
        echo "    $verdict"
    done
    return "$failed"
}

# st_image_tag <name> <platform> <dockerfile-dir> [docker build args...]: set
# ST_IMAGE to the tag the image built from that Dockerfile, with those
# arguments, for that platform has -- whether or not it exists yet.
#
# THE TAG IS THE DOCKERFILE'S CONTENT and the build arguments', so a missing
# tag means a changed Dockerfile: a moved pin builds a new image, and an
# unchanged one costs a `docker image inspect` rather than a `docker build`.
st_image_tag() {
    local name=$1 platform=$2 dir=$3
    shift 3
    local hash
    hash=$({ cat "$dir/Dockerfile"; printf '%s\n' "$@"; } | shasum -a 256 | cut -c1-12)
    ST_IMAGE="$name:$hash-${platform#linux/}"
}

st_image_exists() { docker image inspect "$1" >/dev/null 2>&1; }

# st_claim_build_dir <build-dir>: make the build directory ST_IMAGE's, with
# the repository at ST_MOUNT.
#
# A BUILD DIRECTORY BELONGS TO ONE IMAGE. Ninja rebuilds what changed in the
# sources or in the commands, and a moved pin changes neither: the new image's
# clang sits at the old one's path, so what the old image compiled would be
# linked, tested and validated as the new one's work. And to one mount: CMake
# refuses a cache configured from another source path. A build directory that
# names another image or mount -- or none, from before it was named -- is
# emptied first, all but this run's own logs.
st_claim_build_dir() {
    local build=$1 stamp="$1/cross-image" owner="$ST_IMAGE at $ST_MOUNT"
    [ "$(cat "$stamp" 2>/dev/null)" != "$owner" ] || return 0
    if [ -n "$(find "$build" -mindepth 1 -maxdepth 1 ! -name cross-result.tsv ! -name cross-build.log)" ]; then
        echo "=== ${build#"$ST_ROOT"/} holds a build from another image or mount: emptying it for $owner"
        find "$build" -mindepth 1 -maxdepth 1 ! -name cross-result.tsv ! -name cross-build.log -exec rm -rf {} +
    fi
    echo "$owner" > "$stamp"
}

# st_image <name> <platform> <dockerfile-dir> [docker build args...]: set
# ST_IMAGE (see st_image_tag), building the image first if it does not exist.
st_image() {
    local platform=$2 dir=$3
    st_image_tag "$@"
    shift 3
    st_image_exists "$ST_IMAGE" && return 0
    echo "=== building $ST_IMAGE (once per change to its Dockerfile)"
    docker build --platform "$platform" --progress=plain -t "$ST_IMAGE" "$@" \
        -f "$dir/Dockerfile" "$dir"
}

# st_docker_run <image> <platform> <build-dir> <command...>: run a command in
# a build image as the invoking user, the repository at ST_MOUNT and JUCE at
# /juce (read-only). Everything a run writes -- objects, CARGO_HOME, HOME with
# its caches and Wine prefix -- stays in the build directory, never the image.
# The timing log's directory is mounted too, so the stages inside are logged
# with the host's checkout, commit and machine rather than the container's.
st_docker_run() {
    local image=$1 platform=$2 build=$3
    shift 3
    local build_in=$ST_MOUNT/${build#"$ST_ROOT"/}
    local timing=() log
    if log=$(st_timing_log) && mkdir -p "$(dirname "$log")" 2>/dev/null; then
        [ -n "${ST_TIMING_RUN:-}" ] || ST_TIMING_RUN="$(date -u +%Y%m%dT%H%M%SZ)-$$"
        timing=(-v "$(dirname "$log"):/st-timing"
                -e "ST_TIMING_LOG=/st-timing/$(basename "$log")"
                -e "ST_TIMING_RUN=$ST_TIMING_RUN"
                -e "ST_TIMING_HOST=$(hostname -s 2>/dev/null || hostname)"
                -e "ST_TIMING_SHA=$(git -C "$ST_ROOT" rev-parse --short=12 HEAD 2>/dev/null || true)"
                -e "ST_TIMING_BRANCH=$(git -C "$ST_ROOT" rev-parse --abbrev-ref HEAD 2>/dev/null || true)"
                -e "ST_TIMING_WORKTREE=$ST_ROOT")
    fi
    docker run --rm --platform "$platform" \
        ${timing[@]+"${timing[@]}"} \
        -u "$(id -u):$(id -g)" \
        -v "$ST_ROOT:$ST_MOUNT" -v "$ST_JUCE:/juce:ro" -w "$ST_MOUNT" \
        -e HOME="$build_in/home" -e CARGO_HOME="$build_in/cargo-home" \
        ${CMAKE_BUILD_PARALLEL_LEVEL:+-e CMAKE_BUILD_PARALLEL_LEVEL="$CMAKE_BUILD_PARALLEL_LEVEL"} \
        -e ST_INSIDE=1 \
        "$image" "$@"
}
