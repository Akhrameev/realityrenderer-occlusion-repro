# Claim: a fully-transparent occluder with `writesDepth = true` does not work around the bug

README says replacing the occluder with an unlit or physically based material that is fully
transparent and has `writesDepth = true` was tried (as a depth-only occluder, in place of
`OcclusionMaterial`).

## What changed

Same instrumented harness as the other `findings/*` branches (now carrying the same robustness
fixes as `main`'s `offscreen` — see "Fixes" below), with `--transparent-occluder` replacing the
occluder with a fully transparent (`opacity: 0`), `writesDepth = true` material, and
`--occluder-material=unlit|physical` choosing which material type:

- `unlit`: `UnlitMaterial(color: .red.withAlphaComponent(0))`, `blending = .transparent(opacity: 0)`, `writesDepth = true`.
- `physical`: `PhysicallyBasedMaterial()`, `blending = .transparent(opacity: 0)`, `writesDepth = true`.

### Why both

A prior pass at this branch tested only the `unlit` case. README's claim names both "unlit or
physically based" — `PhysicallyBasedMaterial` has its own `Blending`/`Opacity`/`writesDepth` API
(confirmed in `RealityFoundation.swiftinterface`) distinct from `UnlitMaterial`'s, so it isn't
covered by just testing one of the two.

## Commands and output

```
$ offscreen --transparent-occluder --occluder-material=unlit --output=offscreen.png
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG

$ offscreen --transparent-occluder --occluder-material=physical --output=offscreen.png
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG
```

## Result

**Confirmed for both material types.** A fully transparent occluder with `writesDepth = true`
still shows the red quad behind it — BUG — whether it's `UnlitMaterial` or
`PhysicallyBasedMaterial`. This rules out working around the bug with a depth-only occluder of
either material kind, not just one.

## Fixes carried over from `main`

This branch's harness was rebuilt from the current, fixed `main`/`offscreen`: safe `--output`
parsing (no crash on a missing filename), a throwing render path (no `try!`), explicit PNG export
error handling (no `try?`), and a PASS that requires the red control quad to actually render red
*and* the hole to match a background-only corner probe — not merely "the hole isn't red" (which a
blank/failed render would also satisfy). See `FINDINGS.md` on `main` for the full writeup of those
fixes and why they mattered.
