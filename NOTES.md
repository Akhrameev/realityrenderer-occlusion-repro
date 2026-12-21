# Claim: the number/timing of rendered frames does not change the `offscreen` result

README says 1 frame, 10 frames, and 3 frames with a 1-second delay between them were all tried.

## What changed

Same instrumented variant as the other `findings/*` branches, with `--frames=N --delay=SECONDS`:
calls `updateAndRender` N times in a loop (instead of once), sleeping `SECONDS` between frames
when given, then reads the probe pixels back after the loop.

## Commands and output

```
$ offscreen --frames=1 --output=offscreen.png
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.

$ offscreen --frames=10 --output=offscreen.png
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.

$ offscreen --frames=3 --delay=1 --output=offscreen.png
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.
```

(The `--frames=3 --delay=1` run visibly took the expected ~2 extra seconds, confirming the delay
actually happened between frames rather than being a no-op.)

## Result

**Confirmed.** Rendering more frames, or spacing them out, does not change the result.
