# Claim: a fully-transparent occluder with `writesDepth = true` does not hide the red quad either

README says: "replacing the occluder with an unlit or physically based material that is fully
transparent and has `writesDepth = true`" was tried, and it didn't hide the red quad either.

## What changed

Same instrumented variant as the other `findings/*` branches, with `--transparent-occluder`
replacing the `OcclusionMaterial()` occluder with:

```swift
var m = UnlitMaterial(color: .red.withAlphaComponent(0))
m.blending = .transparent(opacity: .init(floatLiteral: 0))
m.writesDepth = true
```

`UnlitMaterial.writesDepth` is confirmed as a real property against `RealityFoundation.swiftinterface`
(see `FINDINGS.md` on `main`) — the idea being: if `writesDepth` alone were enough to make ordinary
depth testing hide what's behind a fully invisible surface, this would act like a working
occlusion material built from scratch.

## Commands and output

```
$ offscreen --transparent-occluder --output=offscreen.png
pixel behind the hole : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
control (red alone)   : (r: 0.78, g: 0.13, b: 0.07, a: 1.0)
BUG: the red quad is visible through the OcclusionMaterial in front of it.
```

Same reading as with `OcclusionMaterial()` itself — the fully-transparent `writesDepth = true`
substitute does not hide the red quad either.

## Result

**Confirmed.** A transparent `writesDepth = true` occluder does not work around the bug.
