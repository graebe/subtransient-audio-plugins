# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Torben Gräber
#
# THE SINGLE FILTERS' SHELL: the processor and the editor the nine products
# share (Subtransient High Pass ... Subtransient All Pass, the root build's ST_SINGLE_FILTERS),
# each product's plugins/<product> being its build and one line that names
# its shape. Interface libraries that carry their sources, for the kit's
# reason (plugins/_shared/ui/CMakeLists.txt): compiled once in each binary
# that links them, beside the JUCE it links.
#
#   st_editor_single_filter   the editor (editor/*.cpp) on the kit -- what
#                             the editor's tests link, with fakes for the
#                             model (tests/ui/single-filter_*)
#   st_single_filter          the processor (SingleFilter.cpp) with the
#                             editor and the engine: what a product's
#                             st_add_juce_plugin takes as its SHARED_SHELL

file(GLOB _sf_editor CONFIGURE_DEPENDS ${CMAKE_CURRENT_SOURCE_DIR}/editor/*.cpp)
add_library(st_editor_single_filter INTERFACE)
target_sources(st_editor_single_filter INTERFACE ${_sf_editor})
target_include_directories(st_editor_single_filter INTERFACE ${CMAKE_CURRENT_SOURCE_DIR}/editor)
target_link_libraries(st_editor_single_filter INTERFACE st_ui)

add_library(st_single_filter INTERFACE)
target_sources(st_single_filter INTERFACE ${CMAKE_CURRENT_SOURCE_DIR}/SingleFilter.cpp)
target_include_directories(st_single_filter INTERFACE ${CMAKE_CURRENT_SOURCE_DIR})
target_link_libraries(st_single_filter INTERFACE st_editor_single_filter sf_engine)
