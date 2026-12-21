# Sanity check (not a README claim): ordinary opaque depth testing works in this exact renderer

README says, as a side note: "Normal depth testing works in the same offscreen renderer: replacing
the occlusion quad with an opaque blue unlit quad hides the red quad behind it." This isn't one of
the ten "does not change the result" claims, but it's the key piece of evidence that the bug is
specific to `OcclusionMaterial`, not a broken camera/geometry/depth-buffer setup in general — so
it's worth its own branch and its own re-check rather than being taken on faith.

## What changed

Same instrumented harness as the other `findings/*` branches (now carrying the same robustness
fixes as `main`'s `offscreen` — see "Fixes" below), with `--opaque-occluder` replacing the
occluder material with `UnlitMaterial(color: .blue)` — opaque, not `OcclusionMaterial` at all —
in front of the same red quad.

## Commands and output

```
$ offscreen --opaque-occluder --output=offscreen.png
pixel behind the hole : (r: 0.0, g: 0.0, b: 0.81, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
background (corner)   : (r: 0.0, g: 0.0, b: 0.0, a: 0.0)
INCONCLUSIVE: the hole shows neither red nor the background; the scene did not render as expected.
(exit 2)
```

## Why "INCONCLUSIVE", and why that's fine here

This branch's run isn't testing `OcclusionMaterial` at all, so the harness's generic
BUG/PASS/INCONCLUSIVE verdict — built for the occlusion claim — doesn't really apply to it. With
the fixed harness, "not red and doesn't match the background" now correctly prints INCONCLUSIVE
rather than a fabricated PASS (a prior pass at this branch used the old, looser harness, which
printed "PASS" here purely because blue isn't red — the PASS wording was accurate-by-accident, not
because the check actually verified anything about this scene). Don't read the exit code or the
generic verdict line for this branch; read the three printed pixel values instead, which are what
actually demonstrate the claim:

- **pixel behind the hole is blue** `(0, 0, 0.81, 1.0)` — matching the opaque occluder placed in
  front of it, not the red quad behind it.
- **control (red alone) is red** `(0.78, 0.13, 0.07, 1.0)` — confirming the scene rendered as
  expected elsewhere.
- **background (corner) is transparent** `(0, 0, 0, 0)` — confirming nothing is drawn where
  nothing should be.

## Result

**Confirmed.** An ordinary opaque material correctly occludes the red quad behind it through
`RealityRenderer`, via normal depth testing — the probe pixel comes back blue, not red. This
isolates the bug to `OcclusionMaterial` specifically: the renderer's depth buffer and depth test
are not broken in general.

## Fixes carried over from `main`

This branch's harness was rebuilt from the current, fixed `main`/`offscreen`: safe `--output`
parsing (no crash on a missing filename), a throwing render path (no `try!`), explicit PNG export
error handling (no `try?`), a PASS that requires the red control quad to actually render red *and*
the hole to match a background-only corner probe, and an `isRed` check that compares channel
ratios rather than an absolute threshold (see `findings/pixel-formats`). See `FINDINGS.md` on
`main` for the full writeup of those fixes and why they mattered.
