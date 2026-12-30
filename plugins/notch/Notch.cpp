// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Torben Gräber

/*
 * Subtransient Notch: the single filters' shell (plugins/_shared/single-filter) with
 * a notch in it.
 */
#include "SingleFilter.h"

juce::AudioProcessor* JUCE_CALLTYPE createPluginFilter()
{
    return new st::sf::Processor (SF_SHAPE_NOTCH);
}
