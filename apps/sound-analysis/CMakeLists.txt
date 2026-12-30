# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Torben Gräber
#
# Subtransient Sound Analysis (docs/adr/0009): a standalone application on the
# Listen-In buses, not a plugin -- `Subtransient Sound Analysis.app`, built with
# juce_add_gui_app the way the kit's gallery is.
#
#   src/   the window: the Model interface, FakeModel, the Session and every
#          view. st_app_sound_analysis, an interface library like the kit's
#          (plugins/_shared/ui/CMakeLists.txt says why), which the
#          application and tests/ui both compile in. It knows no engine.
#   app/   the application: Main.cpp (--demo, --smoke) and EngineModel, the
#          Model over sa_capi.h. Only the application links the engine.
#
#   "Subtransient Sound Analysis" [--demo] [--smoke]
#
# NOT SANDBOXED (the ADR): a sandboxed process cannot open the buses'
# shared memory. The version is versions.json's "sound-analysis", spelled
# for the bundle as a plugin's is (st_juce_version, cmake/StJucePlugin.cmake).
# The notices travel inside the bundle and it is signed ad hoc last, as a
# plugin bundle is; a copy lands in build/out.

st_juce_version(sound-analysis version_string version_numbers version_build)

file(GLOB ST_SA_VIEW_SOURCES CONFIGURE_DEPENDS ${CMAKE_CURRENT_SOURCE_DIR}/src/*.cpp)
add_library(st_app_sound_analysis INTERFACE)
target_sources(st_app_sound_analysis INTERFACE ${ST_SA_VIEW_SOURCES})
target_include_directories(st_app_sound_analysis INTERFACE ${CMAKE_CURRENT_SOURCE_DIR}/src)
target_link_libraries(st_app_sound_analysis INTERFACE st_ui)

juce_add_gui_app(SubtransientSoundAnalysis
    PRODUCT_NAME "Subtransient Sound Analysis"
    COMPANY_NAME "Subtransient"
    COMPANY_COPYRIGHT "Copyright (C) 2026 Torben Gräber. GPL-3.0-or-later."
    COMPANY_WEBSITE "https://github.com/graebe/subtransient-audio-plugins"
    BUNDLE_ID com.subtransient.st-sound-analysis
    VERSION ${version_numbers}
    BUILD_VERSION ${version_build}
    HARDENED_RUNTIME_ENABLED FALSE
    APP_SANDBOX_ENABLED FALSE)
target_sources(SubtransientSoundAnalysis PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/app/Main.cpp
    ${CMAKE_CURRENT_SOURCE_DIR}/app/EngineModel.cpp)
target_include_directories(SubtransientSoundAnalysis PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/app)
target_compile_definitions(SubtransientSoundAnalysis PRIVATE
    "ST_VERSION_STRING=\"${version_string}\"")
target_link_libraries(SubtransientSoundAnalysis PRIVATE
    st_app_sound_analysis
    sa_engine
    juce::juce_recommended_config_flags
    juce::juce_recommended_warning_flags)
if (ST_LTO)
    target_link_libraries(SubtransientSoundAnalysis PRIVATE juce::juce_recommended_lto_flags)
endif()

# The notices in, signed last, then a copy in build/out.
set(_sa_notices ${ST_BUNDLE_NOTICES}
    ${CMAKE_SOURCE_DIR}/licenses/AGPL-3.0.txt
    ${CMAKE_SOURCE_DIR}/licenses/Apache-2.0.txt
    ${ST_UI_FONT_LICENSE})
set_property(TARGET SubtransientSoundAnalysis APPEND PROPERTY LINK_DEPENDS ${_sa_notices})
set(_sa_steps
    COMMAND ${CMAKE_COMMAND} -E make_directory "$<TARGET_BUNDLE_CONTENT_DIR:SubtransientSoundAnalysis>/Resources"
    COMMAND ${CMAKE_COMMAND} -E copy ${_sa_notices} "$<TARGET_BUNDLE_CONTENT_DIR:SubtransientSoundAnalysis>/Resources/")
if (APPLE)
    list(APPEND _sa_steps
        COMMAND codesign --force --sign - --timestamp=none "$<TARGET_BUNDLE_DIR:SubtransientSoundAnalysis>")
endif()
list(APPEND _sa_steps
    COMMAND ${CMAKE_COMMAND} -E rm -rf "${CMAKE_BINARY_DIR}/out/Subtransient Sound Analysis.app"
    COMMAND ${CMAKE_COMMAND} -E copy_directory "$<TARGET_BUNDLE_DIR:SubtransientSoundAnalysis>" "${CMAKE_BINARY_DIR}/out/Subtransient Sound Analysis.app")
if (APPLE)
    add_custom_command(TARGET SubtransientSoundAnalysis POST_BUILD ${_sa_steps}
        COMMENT "Subtransient Sound Analysis.app: notices, signature, build/out"
        VERBATIM)
endif()

# THE COMMAND LINE AND THE MCP SERVER (docs/adr/0010): `st-sound-analysis`,
# the sa-cli crate, a Rust program on sa-core with no C ABI and no JUCE.
#
#   cmake --build build --target st_sound_analysis_cli
#
# A custom target outside `all`, as the Schwung modules are: an independent
# artefact, built only when asked, and the app does not wait for it. Cargo
# builds it (release, --locked, in a target directory of its own so it never
# invalidates Corrosion's), and a copy lands in build/out.
add_custom_target(st_sound_analysis_cli
    COMMAND ${RUST_ENV} ${RUST_CARGO} build --release --locked -p sa-cli
            --manifest-path ${CMAKE_SOURCE_DIR}/Cargo.toml
            --target-dir ${CMAKE_BINARY_DIR}/cargo-cli
    COMMAND ${CMAKE_COMMAND} -E make_directory ${CMAKE_BINARY_DIR}/out
    COMMAND ${CMAKE_COMMAND} -E copy_if_different
            ${CMAKE_BINARY_DIR}/cargo-cli/release/st-sound-analysis ${CMAKE_BINARY_DIR}/out/
    WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
    COMMENT "st-sound-analysis: the command line and MCP server -> build/out"
    USES_TERMINAL
    VERBATIM)
