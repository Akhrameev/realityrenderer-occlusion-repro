# Independent re-check of the README's claims

The README makes two kinds of claims:

1. **Headline result**: `offscreen` shows the bug (the red quad shows through
   `OcclusionMaterial`), `onscreen` does not.
2. **"What does not change the offscreen result"**: a list of ten things that were varied without
   making the bug go away, plus the API used to vary each one.

Both were re-checked independently here — not just re-read — against the actual programs and
against the real Apple SDK interface, rather than trusting the prose. This file records how, and
what came back. The per-claim detail (exact commands and captured output) lives one git branch per
claim, listed in the table below; this file is the summary.

## Method

- **API claims** were checked against the Swift module interface files shipped in the SDK, not
  against documentation pages or memory. `RealityRenderer`, `OcclusionMaterial`,
  `ModelSortGroupComponent` and friends are not declared in `RealityKit.swiftinterface` itself —
  that module is a thin umbrella that `@_exported import`s the real implementation modules. The
  actual declarations are in:
  `.../MacOSX.sdk/System/Library/Frameworks/RealityFoundation.framework/.../RealityFoundation.swiftmodule/arm64e-apple-macos.swiftinterface`
  Every symbol the README names was confirmed to exist there, with the signature the README
  implies. Notably, `RealityRenderer.CameraOutput.Descriptor` has only `colorTextures` and
  `viewports` fields — no depth/stencil attachment of any kind — which is independent evidence for
  the related forum report that `RealityRenderer` is colour-only.
- **Behavioural claims** ("changing X doesn't change the result") were re-tested by building an
  instrumented variant of `offscreen` with a command-line flag for each variable the README lists,
  and running every value. This was not in the original repro; it was written for this check and
  lives only on the branches below (`main`'s `offscreen` is the original, unmodified program, now
  also fixed per the review below).
- Building and running required `dangerouslyDisableSandbox: true` — `swift build`/`swift run`
  invoke `sandbox-exec` themselves, which fails when nested inside this session's own sandbox
  ("Operation not permitted"), not because of anything wrong with the code.

## Headline result: confirmed

Running the actual, unmodified programs:

| Program | Pixel behind the hole | Result |
|---|---|---|
| `offscreen` | `(r: 199, g: 34, b: 19, a: 255)` — identical to the red-alone control | **BUG** (exit 1) |
| `onscreen` | `r 163 g 238 b 120` — matches the green background, not red | **PASS** (exit 0) |

## Is this the app's bug or Apple's?

Likely Apple's. Both programs build the scene the same way (same meshes, same
`OcclusionMaterial()`, same camera); the only structural difference is the render path. The
exhaustive list below rules out most "holding it wrong" explanations. The `CameraOutput.Descriptor`
finding above (no depth/stencil output at all) is consistent with `RealityRenderer` not giving
`OcclusionMaterial` what it needs to suppress geometry behind it, while ordinary opaque depth
testing — confirmed still working in this exact renderer, see the `sanity-opaque-depth-test`
branch — does not depend on that.

No existing Apple Feedback report or forum thread was found for this specific combination
(`RealityRenderer` + offscreen + `OcclusionMaterial`); the closest related threads are already
cited in the README.

## "Does not change the result": all ten claims hold, plus one caveat

| # | Claim (from README) | Branch with full transcript | Result |
|---|---|---|---|
| 1 | Transparent / opaque / `.outputTexture()` background (pre-filled transparent or opaque) | `findings/background-modes` | BUG in all 4 modes |
| 2 | Colour texture pixel format (`bgra8Unorm`, `_srgb`, `rgba8Unorm`, `_srgb`, `rgba16Float`) | `findings/pixel-formats` | BUG in all 5 formats |
| 3 | Storage mode (shared / private / managed) | `findings/storage-modes` | BUG in all 3 (private read back via a blit to a shared staging texture) |
| 4 | 1 frame / 10 frames / 3 frames with a 1s delay | `findings/frame-timing` | BUG in all 3 |
| 5 | Entity order, parenting under `AnchorEntity` | `findings/entity-order-anchor` | BUG with entities reversed and with an anchor |
| 6 | Plane or box occluder; distance to the quad behind it | `findings/occluder-shape-distance` | BUG for both shapes; BUG up to ~0.3 units of distance — **see caveat below** |
| 7 | Tone mapping on/off | `findings/tone-mapping` | BUG both ways |
| 8 | `OcclusionMaterial.readsDepth` true/false | `findings/reads-depth` | BUG both ways |
| 9 | `ModelSortGroupComponent` with explicit pre-pass/post-pass order | `findings/sort-group` | BUG |
| 10 | Occluder replaced by a fully-transparent unlit/PBR material with `writesDepth = true` | `findings/transparent-occluder` | BUG |
| — | (sanity, not a README claim) normal depth testing with an opaque occluder | `findings/sanity-opaque-depth-test` | **PASS** — confirms the renderer's ordinary depth test does work; the bug is specific to `OcclusionMaterial` |

### Caveat on claim 6 (distance)

Pushing the occluded red quad more than ~0.3 units behind the occluder moves it out of the
camera's narrow field of view entirely in this camera setup — the probe then reads transparent
background with nothing drawn there at all, which is a framing artifact of this test rig, not a
re-confirmation of the claim at that distance. Distances up to ~0.3 (covering the README's own
0.2-unit setup and a materially larger gap) do reproduce the bug. Distances beyond that were not
informative either way and should not be read as supporting or contradicting the README.

## Review findings fixed in the original repro

Independent review of `offscreen`/`onscreen` (not the instrumented variants) found three
robustness bugs, fixed in this repo's initial commit:

1. Both programs treated "pixel isn't red" as an automatic PASS, including a blank/transparent
   render with nothing drawn at all. They now also require the red control quad to actually render
   red, and the hole to match a background-only probe pixel sampled from the same frame; anything
   else (including a blank render) prints `INCONCLUSIVE` and exits 2 instead of PASS.
2. `--output` with no filename after it indexed past the end of `CommandLine.arguments` and
   crashed. Both programs now check the bound and print a message instead.
3. `offscreen` used `try!` on `updateAndRender` (crashes with no message on a setup-time render
   error) and `try?` on the PNG export (silently drops write/encode errors). Both are now handled
   explicitly and reported before exiting 2.

The `findings/*` branches below were all captured from code that includes these fixes.
