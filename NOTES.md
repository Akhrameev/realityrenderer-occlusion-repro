# Sanity check (not a README claim): ordinary opaque depth testing works in this exact renderer

README says, as a side note: "Normal depth testing works in the same offscreen renderer: replacing
the occlusion quad with an opaque blue unlit quad hides the red quad behind it." This isn't one of
the ten "does not change the result" claims, but it's the key piece of evidence that the bug is
specific to `OcclusionMaterial`, not a broken camera/geometry/depth-buffer setup in general — so
it's worth its own branch and its own re-check rather than being taken on faith.

## What changed

Same instrumented variant as the other `findings/*` branches, with `--opaque-occluder` replacing
the occluder material with `UnlitMaterial(color: .blue)` — opaque, not `OcclusionMaterial` at all
— in front of the same red quad.

## Commands and output

```
$ offscreen --opaque-occluder --output=offscreen.png
pixel behind the hole : (r: 0.0, g: 0.0, b: 0.81, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
PASS: the OcclusionMaterial hides the red quad behind it.
```

(The "PASS" wording comes from the shared harness's generic "not red" check, which is fine here
since this run isn't testing `OcclusionMaterial` at all; what matters is the actual colour: the
probe pixel comes back blue, matching the opaque occluder in front of it, while the control quad
is still red as expected.)

## Result

**Confirmed.** An ordinary opaque material correctly occludes the red quad behind it through
`RealityRenderer`, via normal depth testing. This isolates the bug to `OcclusionMaterial`
specifically — the renderer's depth buffer and depth test are not broken in general.
