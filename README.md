# RealityRenderer ignores OcclusionMaterial: geometry behind the hole is still drawn

A minimal Swift package showing that `OcclusionMaterial` does not hide the geometry behind it when
a scene is drawn with `RealityRenderer` into a Metal texture, while the same scene in an on-screen
`ARView` (non-AR mode) does hide it.

`OcclusionMaterial` is documented as "an invisible material that hides objects rendered behind
it". The documentation says nothing about offscreen rendering or `RealityRenderer`.

## Summary

Scene: a red unlit quad, and an `OcclusionMaterial` quad in front of it that covers most of it.
Two more quads are controls: an occlusion quad with nothing behind it, and a red quad on its own.

| Renderer | What is seen where the hole is in front of the red quad |
|---|---|
| `ARView`, on screen (`onscreen`) | the background (the red quad is hidden) |
| `RealityRenderer` into a texture (`offscreen`) | **the red quad, fully opaque** (not hidden) |

## Steps to reproduce

```sh
swift run offscreen      # RealityRenderer into a texture, no window
swift run onscreen       # ARView in a small window, snapshotted (the window is not activated)
```

Each prints `PASS` or `BUG` and exits 0 or 1. If the scene didn't render as expected (the red
control quad isn't red, or the hole shows neither red nor the background), it prints
`INCONCLUSIVE` and exits 2 instead of guessing. `offscreen` writes `offscreen.png` and `onscreen`
writes `onscreen.png` (the pictures from the machine below are in `images/`).

## Expected results

In both programs, the red quad is not visible where the `OcclusionMaterial` quad is in front of it.

## Actual results

- `onscreen`: PASS. The hole shows the ARView's background colour and the red quad is hidden.
- `offscreen`: BUG. The red quad shows through the hole at full opacity (alpha 255). The hole with
  nothing behind it is transparent, as expected, so the material draws nothing, and it does not
  hide anything either.

Normal depth testing works in the same offscreen renderer: replacing the occlusion quad with an
opaque blue unlit quad hides the red quad behind it.

## What does not change the offscreen result

Each of these was tried on the same scene, and the red quad stayed fully visible every time:

- a transparent background, an opaque background, and `.outputTexture()` as the background (with the
  texture pre-filled transparent, and pre-filled opaque)
- the colour texture's pixel format (`bgra8Unorm`, `bgra8Unorm_srgb`, `rgba8Unorm`,
  `rgba8Unorm_srgb`, `rgba16Float`) and its storage mode (shared, private)
- rendering one frame, ten frames, and three frames with a one second delay between them
- the order the entities are added to the renderer, and parenting them under an `AnchorEntity`
- a plane or a box for the occluder, and the distance between the occluder and the quad behind it
- tone mapping on or off
- `OcclusionMaterial.readsDepth` true or false
- `ModelSortGroupComponent` with a depth pre-pass on the occluder, a post-pass on the quad behind,
  and an explicit sort order
- replacing the occluder with an unlit or physically based material that is fully transparent and
  has `writesDepth = true`

`RealityRenderer.CameraOutput` takes colour textures only, so there is no depth texture to supply.

## Related reports

- [Building a custom render pipeline with RealityKit](https://developer.apple.com/forums/thread/761846):
  `RealityRenderer` described as only rendering colour, "missing depth and stencil". No reply from
  Apple.
- [OcclusionMaterial renders plain black when custom skybox environment is set](https://developer.apple.com/forums/thread/763403)
  (FB15081053): occlusion trouble in `ARView` with a skybox background. A different path, and no
  reply from Apple either.

## Workaround

Depth testing works, so the hole can be made without the occlusion material: draw the scene twice,
the second time as a matte (every surface flat black with tone mapping off, the screens flat
white), then clear the first pass wherever the matte is white. A small Metal compute kernel does
that, anti-aliased edges included.

## Environment

- macOS 26.6.2 (25G83), Apple M1 Max, one GPU
- Xcode 27.2 (27B52), Swift 6.4.2, built with `swift build` for macOS 15 and later
- The result was the same when the scene was drawn through the same API in a larger app, with a
  skinned model and image-based lighting

Not tested: other macOS versions, other GPUs.
