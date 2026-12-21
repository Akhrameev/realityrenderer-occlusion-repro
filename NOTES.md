# Claim: the colour texture's pixel format does not change the `offscreen` result

README says the pixel format (`bgra8Unorm`, `bgra8Unorm_srgb`, `rgba8Unorm`, `rgba8Unorm_srgb`,
`rgba16Float`) was tried and didn't change the result.

## What changed

`Sources/offscreen/main.swift` here is the same instrumented variant as on
`findings/background-modes` (not `main`'s repro), with a `--pixel-format=` flag that builds the
render-target `MTLTextureDescriptor` with each format and reads the probe pixels back correctly
for each one (BGRA vs. RGBA byte order; a manual IEEE-754 half-to-float conversion for
`rgba16Float`, since `getBytes` returns raw `UInt16` halfs for that format).

## Commands and output

```
$ offscreen --pixel-format=bgra8Unorm --output=offscreen.png
pixel behind the hole : (r: 0.57, g: 0.016, b: 0.008, a: 1.0)
control (red alone)   : (r: 0.57, g: 0.016, b: 0.008, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.

$ offscreen --pixel-format=bgra8Unorm_srgb --output=offscreen.png
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.

$ offscreen --pixel-format=rgba8Unorm --output=offscreen.png
pixel behind the hole : (r: 0.57, g: 0.016, b: 0.008, a: 1.0)
control (red alone)   : (r: 0.57, g: 0.016, b: 0.008, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.

$ offscreen --pixel-format=rgba8Unorm_srgb --output=offscreen.png
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.

$ offscreen --pixel-format=rgba16Float --output=offscreen.png
pixel behind the hole : (r: 0.574, g: 0.0162, b: 0.0067, a: 1.0)
control (red alone)   : (r: 0.574, g: 0.0162, b: 0.0067, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.
```

The linear (`bgra8Unorm`/`rgba8Unorm`) and sRGB-encoded (`_srgb`) variants of the same underlying
colour read back at different numeric values, as expected from gamma encoding — but within each
format, the hidden pixel exactly matches the red-alone control every time.

## Result

**Confirmed.** None of the five pixel formats change the result.
