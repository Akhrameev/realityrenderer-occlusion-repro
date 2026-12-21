# Claim: `OcclusionMaterial.readsDepth` true/false does not change the `offscreen` result

README says `OcclusionMaterial.readsDepth` true or false was tried.

## What changed

Same instrumented variant as the other `findings/*` branches, with `--reads-depth=true|false`
setting `occlusion.readsDepth` before assigning it to the occluder and hole-alone quads.
`readsDepth` is confirmed as a real property on `OcclusionMaterial` (added in the same SDK
extension as `faceCulling`) against `RealityFoundation.swiftinterface` — see `FINDINGS.md` on
`main`.

## Commands and output

```
$ offscreen --reads-depth=true --output=offscreen.png
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.

$ offscreen --reads-depth=false --output=offscreen.png
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.
```

Identical readings both ways.

## Result

**Confirmed.** `readsDepth` true or false does not change the result.

## Fixes carried over from `main`

This branch's harness was rebuilt from the current, fixed `main`/`offscreen`: safe `--output`
parsing (no crash on a missing filename), a throwing render path (no `try!`), explicit PNG export
error handling (no `try?`), a PASS that requires the red control quad to actually render red *and*
the hole to match a background-only corner probe, and an `isRed` check that compares channel
ratios rather than an absolute threshold (see `findings/pixel-formats`). Re-running `readsDepth`
true and false with the fixed harness reproduces the same BUG result both ways. See `FINDINGS.md`
on `main` for the full writeup of the `main`/`offscreen` fixes.
