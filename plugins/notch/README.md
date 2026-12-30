---
title: Subtransient Notch
tagline: One notch (band-stop) filter — five approximations, Q as the width of the cut.
order: 13
hosts: [live, move]
formats: [VST3]
engine: engines/single-filter
crates: [sf-core, sf-capi, sf-move, sf-move-notch]
tests: [sf_core_rs, sf_move_rs, sf_core, sf_render_ab, sf_processor, sf_rt, sf_host_notch]
---

# Subtransient Notch

A **notch** (band-stop) filter takes away a band around its centre frequency
and leaves the rest: mains hum, a feedback ring, a resonance in a room or a
snare. One Subtransient Filter Designer filter as a plugin of its own.

It is the same filter, sample for sample, as a notch in
[Subtransient Filter Designer](../filter-designer/README.md): the same design, the
same glides and crossfades, the same words for every value. A VST3 for macOS
with a native editor, and a Schwung module for the Ableton Move.

- [In Live](docs/live.md): the window, every control, and worked examples.
- [On the Move](docs/schwung.md): the knobs.
- [Filter reference](../filter-designer/docs/filters.md): the formulas behind
  every filter type and approximation.

## How it is built

Subtransient Notch is one of nine single filters (Subtransient High Pass, Subtransient Low Pass, Subtransient Band
Pass, Subtransient Notch, Subtransient Bell, Subtransient Low Shelf, Subtransient High Shelf, Subtransient Tilt, Subtransient All Pass)
built on one Rust engine, `engines/single-filter`. Its filter is Subtransient Filter
Designer's own node (`engines/shared/crates/st-filter-node`): a cascade of
TPT state-variable sections designed in `st-filter`, whose numbers glide,
whose design morphs when its family changes and crossfades when its slope or
channel does, so nothing clicks. The plugin is the shared JUCE shell in
`plugins/_shared/single-filter` with this product's shape in it; the Move
module is `sf-move` with this product's knobs.
