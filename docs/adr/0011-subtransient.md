# 0011. Neon Ingvy becomes Subtransient

- Status: accepted, 2026-12-31 (the owner's decision)
- Decided by: Torben Gräber
- For: every product, crate and script in this repository

## Decision

The publisher is **Subtransient**. The product prefix "NI" becomes the whole
word: NI Trance Gate is Subtransient Trance Gate, `NITranceGate.vst3` is
`SubtransientTranceGate.vst3`. In code the short prefix is `st`: `ni-dsp` is
`st-dsp`, `ni::` is `st::`, `NI_X` is `ST_X`. The repository becomes
`subtransient-audio-plugins`, and its site moves with it.

Earlier ADRs, the released entries of the changelog and the iPlug2 fixtures
are records and keep the names they were written with.

## What keeps the old name, and why

| What | Why |
|---|---|
| The maker code `Grbe`, the plugin codes, the VST3 classes, the parameter IDs | A saved set finds its plugin and parameters by them. None held the name; `tests/fixtures/vst3-classes.json` pins the classes |
| The default state's root tag, `NeonIngvy` | Every set saved with nine or more of the products holds it, and an older build opens what a newer one saves |
| `/nia.bus.NN`, `NIB1`, `NIA_BUS_NS` | A Listen-In and a reader built before and after the rename meet on these names |
| `"ni-trance-gate-slot"`, `"ni-trance-gate-bank"`, `.nitgslot`, `.nitgbank` | Files on users' disks and text in their notes |
| The module IDs `ni-side-chain` and `ni-bit-crusher`, and their release files | Released: the ID is the module's folder on a Move and what saved chains name. The modules never released take `st-` |
| `design/designs` and `design/scheme` | Mirrors of two artifacts, byte for byte. They change when the artifacts do |

## Consequences

- A `NI….vst3` and its successor are one plugin to a host. The manuals and the
  changelog say to delete the old bundle.
- The bundle identifiers, the app's included, follow the new names. Nothing is
  stored under them.
- The proof a release needs is under `refs/notes/st-tests`, no longer
  `refs/notes/ni-tests`; the build log and the Schwung cache are in folders
  named `subtransient`. The cache is fetched again once.
- Crates that other repositories take from this one by revision keep their old
  names at the old revisions; moving the pin means `st-` names.
- The old site address stops working when the repository is renamed: GitHub
  redirects a repository, not its Pages.
