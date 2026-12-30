# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Torben Gräber
#
# Subtransient High Shelf: one Subtransient Filter Designer filter, the high shelf, as a plugin of its
# own -- it boosts or cuts above Freq. Its engine is the single filters'
# (engines/single-filter, sf_engine), its processor and window the shell the
# nine share (plugins/_shared/single-filter); HighShelf.cpp names its shape.
st_add_juce_plugin(high-shelf
    TARGET SubtransientHighShelf
    NAME "Subtransient High Shelf"
    CODE HiSh
    ENGINE sf_engine
    CATEGORIES Fx EQ
    SHARED_SHELL st_single_filter
    SOURCES HighShelf.cpp)
