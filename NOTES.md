# Claim: `ModelSortGroupComponent` with an explicit depth pass/order does not fix the `offscreen` bug

README says a depth pre-pass on the occluder, a post-pass on the quad behind it, and an explicit
sort order, were tried via `ModelSortGroupComponent`.

## What changed

Same instrumented variant as the other `findings/*` branches, with `--sort-group` adding
`ModelSortGroupComponent(group: ModelSortGroup(depthPass: .postPass), order: 0)` to the occluded
red quad and `ModelSortGroupComponent(group: ModelSortGroup(depthPass: .prePass), order: 0)` to
the occluder in front of it. `ModelSortGroup(depthPass:)`, `.prePass`/`.postPass`, and
`ModelSortGroupComponent(group:order:)` are all confirmed against
`RealityFoundation.swiftinterface` — see `FINDINGS.md` on `main`.

## Commands and output

```
$ offscreen --output=offscreen.png   (no sort group, default)
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.

$ offscreen --sort-group --output=offscreen.png
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.
```

Identical readings with and without the sort group.

## Result

**Confirmed.** Explicit pre-pass/post-pass sort grouping does not change the result.
