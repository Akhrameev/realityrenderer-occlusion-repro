# Claim: entity order and `AnchorEntity` parenting do not change the `offscreen` result

README says "the order the entities are added to the renderer, and parenting them under an
`AnchorEntity`" were both tried.

## What changed

Same instrumented variant as the other `findings/*` branches, with `--reverse-order` (reverses the
array of model entities before appending them) and `--anchor` (parents all four quads under a
single `AnchorEntity(world: .zero)` and appends the anchor + camera to the renderer, instead of
appending the four quads directly).

## Commands and output

```
$ offscreen --output=offscreen.png   (default order, no anchor)
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.

$ offscreen --reverse-order --output=offscreen.png
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.

$ offscreen --anchor --output=offscreen.png
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.

$ offscreen --reverse-order --anchor --output=offscreen.png
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.
```

All four combinations (default/reversed × direct/anchored) give identical readings.

## Result

**Confirmed.** Neither entity order nor `AnchorEntity` parenting changes the result.

## Fixes carried over from `main`

This branch's harness was rebuilt from the current, fixed `main`/`offscreen`: safe `--output`
parsing (no crash on a missing filename), a throwing render path (no `try!`), explicit PNG export
error handling (no `try?`), a PASS that requires the red control quad to actually render red *and*
the hole to match a background-only corner probe, and an `isRed` check that compares channel
ratios rather than an absolute threshold (see `findings/pixel-formats`). Re-running all four
order/anchor combinations with the fixed harness reproduces the same BUG result every time. See
`FINDINGS.md` on `main` for the full writeup of the `main`/`offscreen` fixes.
