---
title: Subtransient Tilt
tagline: One tilt filter — the whole spectrum tipped about Freq, warmer or brighter in one move.
order: 17
hosts: [live, move]
formats: [VST3]
engine: engines/single-filter
crates: [sf-core, sf-capi, sf-move, sf-move-tilt]
tests: [sf_core_rs, sf_move_rs, sf_core, sf_render_ab, sf_processor, sf_rt, sf_host_tilt]
---

# Subtransient Tilt

A **tilt** filter tips the whole spectrum about one frequency like a seesaw:
lows up and highs down, or the other way, in one move. The quickest way to
make a mix warmer or brighter without touching its middle. One Subtransient Filter
Designer filter as a plugin of its own.

It is the same filter, sample for sample, as a tilt in
[Subtransient Filter Designer](../filter-designer/README.md): the same design, the
same glides and crossfades, the same words for every value. A VST3 for macOS
with a native editor, and a Schwung module for the Ableton Move.

- [In Live](docs/live.md): the window, every control, and worked examples.
- [On the Move](docs/schwung.md): the knobs.
- [Filter reference](../filter-designer/docs/filters.md): the formulas behind
  every filter type and approximation.

## How it is built

Subtransient Tilt is one of nine single filters (Subtransient High Pass, Subtransient Low Pass, Subtransient Band
Pass, Subtransient Notch, Subtransient Bell, Subtransient Low Shelf, Subtransient High Shelf, Subtransient Tilt, Subtransient All Pass)
built on one Rust engine, `engines/single-filter`. Its filter is Subtransient Filter
Designer's own node (`engines/shared/crates/st-filter-node`): a cascade of
TPT state-variable sections designed in `st-filter`, whose numbers glide,
whose design morphs when its family changes and crossfades when its slope or
channel does, so nothing clicks. The plugin is the shared JUCE shell in
`plugins/_shared/single-filter` with this product's shape in it; the Move
module is `sf-move` with this product's knobs.
