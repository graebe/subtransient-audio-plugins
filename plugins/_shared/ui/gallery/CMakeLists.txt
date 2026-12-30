# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Torben Gräber
#
# The gallery: every kit component in each of its states, in one window, for a
# person to look at -- and, from the command line, as PNGs:
#
#   "Subtransient UI Gallery" --shots <dir> [--scale 2]    every page, then quit
#   "Subtransient UI Gallery" --page <name>                open on one page
#
# A page is a file in pages/, found by a CONFIGURE_DEPENDS glob and registered
# by itself (ST_GALLERY_PAGE in Gallery.h), so a new component adds its page
# without touching anything shared. The pages are also a library the test
# programs link: a page is a ready-made scene for a snapshot.
#
# Not shipped and not installed: nothing outside ui/CMakeLists.txt adds this
# directory.

file(GLOB ST_GALLERY_PAGES CONFIGURE_DEPENDS ${CMAKE_CURRENT_SOURCE_DIR}/pages/*.cpp)

add_library(st_ui_gallery_pages INTERFACE)
target_sources(st_ui_gallery_pages INTERFACE
    ${CMAKE_CURRENT_SOURCE_DIR}/Gallery.cpp
    ${ST_GALLERY_PAGES})
target_include_directories(st_ui_gallery_pages INTERFACE ${CMAKE_CURRENT_SOURCE_DIR})
target_link_libraries(st_ui_gallery_pages INTERFACE st_ui)

juce_add_gui_app(st_ui_gallery
    PRODUCT_NAME "Subtransient UI Gallery"
    COMPANY_NAME "Subtransient"
    BUNDLE_ID com.subtransient.st-ui-gallery)
target_sources(st_ui_gallery PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/Main.cpp)
target_link_libraries(st_ui_gallery PRIVATE
    st_ui_gallery_pages
    juce::juce_recommended_config_flags
    juce::juce_recommended_warning_flags)
