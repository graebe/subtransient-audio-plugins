# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Torben Gräber
#
# One further slice of a universal macOS build: the engines' crates, imported
# by Corrosion exactly as cmake/StRust.cmake imports them, for one more target
# triple. StRust.cmake runs this as a sub-build per slice and joins what it
# leaves in ST_RUST_SLICE_DIR with lipo; it is not meant to be configured by
# hand. Corrosion builds one triple per CMake project, which is the whole
# reason this is a project of its own.
cmake_minimum_required(VERSION 3.22)
project(st_rust_slice LANGUAGES C)

foreach(var ST_SOURCE_DIR ST_RUST_CRATES ST_RUST_LIBS ST_RUST_SLICE_DIR Rust_CARGO_TARGET)
    if (NOT ${var})
        message(FATAL_ERROR "rust-slice: ${var} is not set -- this is cmake/StRust.cmake's sub-build")
    endif()
endforeach()

include(${ST_SOURCE_DIR}/cmake/StCorrosion.cmake)

corrosion_import_crate(MANIFEST_PATH ${ST_SOURCE_DIR}/Cargo.toml
    CRATES ${ST_RUST_CRATES}
    CRATE_TYPES staticlib
    PROFILE release
    LOCKED)
foreach(lib IN LISTS ST_RUST_LIBS)
    set_target_properties(${lib} PROPERTIES ARCHIVE_OUTPUT_DIRECTORY ${ST_RUST_SLICE_DIR})
    st_rust_quiet_cargo(${lib})
endforeach()
