// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "realityrenderer-occlusion-repro",
    platforms: [.macOS(.v15)],
    targets: [
        // Draws the scene with RealityRenderer into a Metal texture, with no window.
        .executableTarget(name: "offscreen"),
        // Draws the same scene in an on-screen ARView and snapshots it.
        .executableTarget(name: "onscreen"),
    ],
    swiftLanguageModes: [.v5]
)
