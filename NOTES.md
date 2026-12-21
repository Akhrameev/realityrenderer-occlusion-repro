# Claim: tone mapping on/off does not change the `offscreen` result

README says tone mapping on or off was tried.

## What changed

Same instrumented variant as the other `findings/*` branches, with `--tonemap-off` setting
`renderer.cameraSettings.isToneMappingEnabled = false` (confirmed to be a real property on
`RealityRenderer.CameraSettings` against `RealityFoundation.swiftinterface`; default is on).

## Commands and output

```
$ offscreen --output=offscreen.png   (tone mapping on, default)
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.

$ offscreen --tonemap-off --output=offscreen.png
pixel behind the hole : (r: 0.92, g: 0.20, b: 0.14, a: 1.0)
control (red alone)   : (r: 0.92, g: 0.20, b: 0.14, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.
```

Turning tone mapping off brightens both the hidden pixel and the red-alone control identically
(as expected — it changes how the unlit red is tonemapped, nothing occlusion-specific), and the
two stay equal to each other in both cases.

## Result

**Confirmed.** Tone mapping on/off does not change the result.
