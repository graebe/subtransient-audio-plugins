# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Torben Gräber
#
# Subtransient All Pass: one Subtransient Filter Designer filter, the all pass, as a plugin of its
# own -- it turns the phase about Freq and leaves the level. Its engine is the single filters'
# (engines/single-filter, sf_engine), its processor and window the shell the
# nine share (plugins/_shared/single-filter); AllPass.cpp names its shape.
st_add_juce_plugin(all-pass
    TARGET SubtransientAllPass
    NAME "Subtransient All Pass"
    CODE AlPs
    ENGINE sf_engine
    CATEGORIES Fx Filter
    SHARED_SHELL st_single_filter
    SOURCES AllPass.cpp)
