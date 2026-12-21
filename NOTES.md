# Claim: occluder shape and distance do not change the `offscreen` result

README says "a plane or a box for the occluder, and the distance between the occluder and the
quad behind it" were both tried.

## What changed

Same instrumented variant as the other `findings/*` branches, with `--occluder=plane|box` (the
occluder and the hole-alone quad use `MeshResource.generateBox` instead of `.generatePlane` when
`box` is given) and `--distance=F` (how far behind the occluder, along -z, the occluded red quad
sits; the README's own scene uses 0.2).

## Commands and output

```
$ offscreen --occluder=plane --output=offscreen.png   (default)
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG

$ offscreen --occluder=box --output=offscreen.png
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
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

$ offscreen --distance=0.8 / 1.0 / 1.5 / 2.0 --output=offscreen.png
pixel behind the hole : (r: 0.0, g: 0.0, b: 0.0, a: 0.0)      PASS, same as 0.5
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)   -- still red, unaffected
```

## Result, with a caveat

**Confirmed for shape**: plane vs. box occluder makes no difference, BUG either way.

**Confirmed for distance only up to ~0.3**: at `distance >= 0.5` the probe pixel goes fully
transparent `(0,0,0,0)` instead of red — but this is **not** the occlusion working. The
*red-alone control quad* (at a fixed position, unaffected by `--distance`) still reads red every
time, so the scene is rendering; what changed is that the *occluded* red quad has moved far enough
along -z, relative to this fixed camera at z=1 looking at the origin, that it falls outside the
camera's field of view and nothing is drawn there at all — the same reading you'd get by deleting
that quad entirely. This is a limitation of this harness's fixed camera framing, not a
re-confirmation of the README's claim at larger distances. The README's own scene uses 0.2, which
is comfortably inside the range that was actually tested (up to ~0.3, i.e. 50% more than the
original) and does show the bug.

This caveat belongs in the summary precisely because treating "distance=2.0 → PASS" as support for
the claim would have been the same mistake the `--output`/PASS-by-default review already flagged
elsewhere: not checking that the control (or, here, the geometry's visibility) is set up the way
the test assumes.
