# Claim: occluder shape and distance do not change the `offscreen` result

README says "a plane or a box for the occluder, and the distance between the occluder and the
quad behind it" were both tried.

## What changed

Same instrumented harness as the other `findings/*` branches (now carrying the same robustness
fixes as `main`'s `offscreen` — see "Fixes" below), with `--occluder=plane|box` and
`--distance=F` (how far behind the occluder, along -z, the occluded red quad sits; the README's
own scene uses 0.2), plus a branch-specific `--scanline` debug flag (see below).

## Commands and output

```
$ offscreen --occluder=plane --output=offscreen.png   (default)
BUG
$ offscreen --occluder=box --output=offscreen.png
BUG

$ offscreen --distance=0.1 --output=offscreen.png
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)   BUG
$ offscreen --distance=0.2 --output=offscreen.png
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)   BUG
$ offscreen --distance=0.3 --output=offscreen.png
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)   BUG

$ offscreen --distance=0.5 --output=offscreen.png
pixel behind the hole : (r: 0.0, g: 0.0, b: 0.0, a: 0.0)      PASS
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)   -- still red, unaffected

$ offscreen --distance=0.8 / 1.0 / 1.5 / 2.0 / 5.0 / 20.0 --output=offscreen.png
pixel behind the hole : (r: 0.0, g: 0.0, b: 0.0, a: 0.0)      PASS, same as 0.5
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)   -- still red, unaffected
```

## Result, corrected

**Confirmed for shape**: plane vs. box occluder makes no difference, BUG either way.

**Confirmed for distance only up to ~0.3**: at `distance >= 0.5` the fixed probe pixel at
`(150, 300)` goes fully transparent `(0,0,0,0)` instead of red. This is **not** the occlusion
working, and a prior pass at this NOTES.md misdiagnosed why: it said the quad "falls outside the
camera's field of view entirely" at larger distances. That explanation is wrong. The camera looks
straight down -z at the origin from `(0,0,1)`; the occluded quad sits at a fixed world x offset
(-0.3) and only moves along -z. For an object at a fixed lateral offset, increasing its distance
from the camera *shrinks its angular size and moves its on-screen projection toward the image
center* — it does not, by itself, push the object outside the camera's frustum. A quick geometric
check confirms this: at distance 0.2 the camera-to-quad depth is 1.2 and the angular offset is
atan(0.3/1.2) ≈ 14°; at distance 20 the depth is 21 and the angular offset is atan(0.3/21) ≈ 0.8°
— shrinking toward dead center, never diverging toward the frustum's edge.

The `--scanline` flag (added for this branch only) confirms this empirically by scanning row
`y=300` for non-transparent pixels at each distance:

| distance | non-transparent x-range at y=300 | left edge moves toward center (x=300) as distance grows |
|---|---|---|
| 0.1 | 99…520 | |
| 0.3 | 130…520 | |
| 0.5 | 152…520 | |
| 1.0 | 189…520 | |
| 2.0 | 226…520 | |
| 5.0 | 263…520 | |
| 20.0 | 289…520 | converging toward x=300 (image center), not vanishing |

The right edge (≈520) is the fixed red-alone control quad, unaffected by `--distance`. The left
edge climbs steadily toward the image center as distance grows — exactly the shrinking-toward-center
behaviour of ordinary perspective projection, not a sudden disappearance consistent with leaving
the frustum or crossing a far clip plane. The occluded quad is visibly present right up to
`distance=0.3` and then its *projection* becomes too small and too close to center for the fixed
probe at `(150, 300)` to land on it — it is a limitation of this harness's fixed-position probe,
not evidence either way about the README's claim at distance beyond ~0.3.

The README's own scene uses 0.2, which is comfortably inside the range that was actually
confirmed (up to ~0.3, i.e. 50% more than the original) and does show the bug. Distances beyond
~0.3 remain untested by this probe and should not be read as supporting or contradicting the
claim at those distances.

## Fixes carried over from `main`

This branch's harness was rebuilt from the current, fixed `main`/`offscreen`: safe `--output`
parsing (no crash on a missing filename), a throwing render path (no `try!`), explicit PNG export
error handling (no `try?`), and a PASS that requires the red control quad to actually render red
*and* the hole to match a background-only corner probe — not merely "the hole isn't red" (which a
blank/failed render would also satisfy). See `FINDINGS.md` on `main` for the full writeup of those
fixes and why they mattered.
