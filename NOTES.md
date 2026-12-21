# Claim: the render target's storage mode does not change the `offscreen` result

README says shared and private storage modes were both tried.

## What changed

Same instrumented variant as the other `findings/*` branches, with a `--storage=` flag
(`shared`/`private`/`managed`). On macOS, a `.storageModePrivate` texture cannot be read back
directly with `getBytes` — this variant blits it to a `.shared` staging texture first and reads
that, waiting on the blit command buffer's completion handler before reading.

## Commands and output

```
$ offscreen --storage=shared --output=offscreen.png
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.

$ offscreen --storage=private --output=offscreen.png
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.

$ offscreen --storage=managed --output=offscreen.png
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.
```

Identical readings in all three cases (the README only mentions shared/private; `managed` was
added here too since it's a third legitimate storage mode on macOS and costs nothing extra to
check).

## Result

**Confirmed.** Storage mode does not change the result.

## Fixes carried over from `main`

This branch's harness was rebuilt from the current, fixed `main`/`offscreen`: safe `--output`
parsing (no crash on a missing filename), a throwing render path (no `try!`), explicit PNG export
error handling (no `try?`), a PASS that requires the red control quad to actually render red *and*
the hole to match a background-only corner probe, and an `isRed` check that compares channel
ratios rather than an absolute threshold (see `findings/pixel-formats`). Re-running all three
storage modes with the fixed harness reproduces the same BUG result in every mode. See
`FINDINGS.md` on `main` for the full writeup of the `main`/`offscreen` fixes.
