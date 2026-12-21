# Claim: the background mode does not change the `offscreen` result

README says: "a transparent background, an opaque background, and `.outputTexture()` as the
background (with the texture pre-filled transparent, and pre-filled opaque)" — none of these
changed the result.

## What changed

`Sources/offscreen/main.swift` on this branch is **not** the repro from `main`. It's an
instrumented variant, written only to re-run this specific claim from the command line, with a
`--background=` flag added for the four modes:

- `transparent` — `cameraSettings.colorBackground = .color(CGColor(... alpha: 0))` (what `main`'s
  repro already does)
- `opaque` — `.color(CGColor(... alpha: 1))` (what `main`'s repro does with `--opaque-background`)
- `output-transparent` — `.outputTexture()`, with the render target pre-cleared to transparent via
  a small Metal render pass before `updateAndRender`
- `output-opaque` — `.outputTexture()`, pre-cleared to the opaque green instead

`.outputTexture()` is a real `RealityRenderer.CameraSettings.ColorBackground` case, confirmed
against `RealityFoundation.swiftinterface` (see `FINDINGS.md` on `main`) — it tells the renderer to
draw over whatever is already in the output texture rather than clearing it itself.

## Commands and output

```
$ offscreen --output=offscreen.png   (transparent, default)
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.

$ offscreen --background=opaque --output=offscreen.png
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.

$ offscreen --background=output-transparent --output=offscreen.png
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.

$ offscreen --background=output-opaque --output=offscreen.png
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.
```

(Values are identical across all four modes, down to the floating-point noise — the hidden pixel
and the red-alone control pixel are the same reading in every run.)

## Result

**Confirmed.** The background mode does not change the result — the red quad shows through
`OcclusionMaterial` in all four background configurations the README lists.

## Fixes carried over from `main`

This branch's harness was rebuilt from the current, fixed `main`/`offscreen`: safe `--output`
parsing (no crash on a missing filename), a throwing render path (no `try!`), explicit PNG export
error handling (no `try?`), and a PASS that requires the red control quad to actually render red
*and* the hole to match a background-only corner probe — not merely "the hole isn't red" (which a
blank/failed render would also satisfy). Re-running all four background modes with the fixed
harness reproduces the same BUG result in every mode; the background-only corner probe (now
printed) also confirms each mode is actually rendering the background it claims (transparent,
opaque green, or the pre-filled output-texture colour). See `FINDINGS.md` on `main` for the full
writeup of those fixes and why they mattered.
