# Claim: `ModelSortGroupComponent` with an explicit pre-pass/post-pass order does not change the result

README says a `ModelSortGroupComponent` with a depth pre-pass on the occluder, a post-pass on the
quad behind, and an explicit sort order, was tried.

## What changed

Same instrumented harness as the other `findings/*` branches (now carrying the same robustness
fixes as `main`'s `offscreen` — see "Fixes" below), with two flags that each test a different half
of this claim:

- `--sort-group`: puts the occluder in a `ModelSortGroup(depthPass: .prePass)` and the occluded
  quad in a `ModelSortGroup(depthPass: .postPass)`, both with `order: 0`.
- `--sort-order`: puts both entities in the *same* `ModelSortGroup()`, with the occluder at
  `order: 0` and the occluded quad at `order: 1`.

### Why two flags, not one

A prior pass at this branch tested only `--sort-group` (two different groups, both `order: 0`) and
called that "an explicit sort order". It isn't: `ModelSortGroup` is `Equatable` on `depthPass`
alone, and looking at `RealityFoundation.swiftinterface`, `order` is documented and typed as a
tie-breaker (`Int32`) on `ModelSortGroupComponent`, read together with `group`. Two entities in two
different groups aren't compared against each other by `order` at all — giving both `order: 0`
there doesn't demonstrate anything about relative ordering, only about the pre/post depth-pass
split. `--sort-order` is the actual test of "explicit sort order between these two entities": same
group, different `order` values.

## Commands and output

```
$ offscreen --output=offscreen.png                        (baseline, no sort group/order)
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
background (corner)   : (r: 0.0, g: 0.0, b: 0.0, a: 0.0)
BUG

$ offscreen --sort-group --output=offscreen.png            (two groups, pre/post depth pass)
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG

$ offscreen --sort-order --output=offscreen.png            (one group, explicit order 0 vs 1)
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG
```

## Result

**Confirmed, for both halves of the claim**: the depth pre-pass/post-pass split (`--sort-group`)
and an actual explicit relative order within one group (`--sort-order`) both still show the bug —
BUG in every case. Neither setting makes `OcclusionMaterial` hide the quad behind it.

## Fixes carried over from `main`

This branch's harness was rebuilt from the current, fixed `main`/`offscreen`: safe `--output`
parsing (no crash on a missing filename), a throwing render path (no `try!`), explicit PNG export
error handling (no `try?`), and a PASS that requires the red control quad to actually render red
*and* the hole to match a background-only corner probe — not merely "the hole isn't red" (which a
blank/failed render would also satisfy). See `FINDINGS.md` on `main` for the full writeup of those
fixes and why they mattered.
