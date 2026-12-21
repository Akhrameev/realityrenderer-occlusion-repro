// The same scene as `offscreen`, in an on-screen ARView (non-AR mode), snapshotted.
//
//   swift run onscreen [--output <png>]
//
// A small window opens for about three seconds (it is not activated). The ARView background is
// bright green, so a working hole shows green where it is in front of the red quad.
//
// Exits 0 when the hole hides the red quad (PASS), 1 when the red quad shows through it (BUG),
// 2 when the scene did not render as expected (INCONCLUSIVE: neither PASS nor BUG holds, or a
// setup/snapshot/export step failed) — never silently counted as a PASS.
import AppKit
import RealityKit

let arguments = CommandLine.arguments
func outputPath(_ arguments: [String]) -> String? {
    guard let index = arguments.firstIndex(of: "--output") else { return "onscreen.png" }
    guard index + 1 < arguments.count else { return nil }
    return arguments[index + 1]
}
guard let output = outputPath(arguments) else {
    print("--output needs a file name after it")
    exit(2)
}

let application = NSApplication.shared
application.setActivationPolicy(.accessory)

let side: CGFloat = 600
let view = ARView(frame: CGRect(x: 0, y: 0, width: side, height: side))
view.environment.background = .color(NSColor(srgbRed: 0.45, green: 0.95, blue: 0.3, alpha: 1))
let window = NSWindow(contentRect: CGRect(x: 40, y: 40, width: side, height: side), styleMask: [.titled], backing: .buffered, defer: false)
window.contentView = view
window.orderFront(nil)

let camera = PerspectiveCamera()
camera.look(at: .zero, from: SIMD3(0, 0, 1), upVector: SIMD3(0, 1, 0), relativeTo: nil)
let anchor = AnchorEntity(world: .zero)
anchor.addChild(camera)
func quad(x: Float, z: Float, _ material: any Material) -> ModelEntity {
    let entity = ModelEntity(mesh: .generatePlane(width: 0.25, height: 0.25), materials: [material])
    entity.position = SIMD3(x, 0, z)
    return entity
}
let red = UnlitMaterial(color: .red)
for entity in [quad(x: -0.3, z: -0.2, red), quad(x: -0.3, z: 0, OcclusionMaterial()),
               quad(x: 0, z: 0, OcclusionMaterial()), quad(x: 0.3, z: 0, red)] {
    anchor.addChild(entity)
}
view.scene.addAnchor(anchor)

func isRed(_ c: NSColor) -> Bool {
    c.redComponent > 0.6 && c.greenComponent < 0.3 && c.blueComponent < 0.3
}
func closeEnough(_ a: NSColor, _ b: NSColor, tolerance: CGFloat = 0.05) -> Bool {
    abs(a.redComponent - b.redComponent) <= tolerance
        && abs(a.greenComponent - b.greenComponent) <= tolerance
        && abs(a.blueComponent - b.blueComponent) <= tolerance
        && abs(a.alphaComponent - b.alphaComponent) <= tolerance
}

DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
    view.snapshot(saveToHDR: false) { image in
        guard let image, let tiff = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff) else {
            print("could not snapshot the view")
            exit(2)
        }
        do {
            guard let data = bitmap.representation(using: .png, properties: [:]) else {
                print("could not encode the snapshot as PNG")
                exit(2)
            }
            try data.write(to: URL(fileURLWithPath: output))
        } catch {
            print("could not write \(output): \(error)")
            exit(2)
        }
        print("wrote \(output)")

        // Probes: inside the hole over the red quad, over the red-alone quad, and a corner with
        // nothing drawn (background only). All at 600-wide scale; `scale` rescales to the actual
        // snapshot resolution (which may differ, e.g. on a Retina display).
        let scale = Double(bitmap.pixelsWide) / 600
        func colour(_ x: Double, _ y: Double) -> NSColor? {
            bitmap.colorAt(x: Int(x * scale), y: Int(y * scale))?.usingColorSpace(.sRGB)
        }
        guard let hidden = colour(150, 300), let control = colour(450, 300), let background = colour(10, 10) else {
            print("could not read back probe pixels")
            exit(2)
        }
        print("pixel behind the hole : r \(Int(hidden.redComponent * 255)) g \(Int(hidden.greenComponent * 255)) b \(Int(hidden.blueComponent * 255))")
        print("control (red alone)   : r \(Int(control.redComponent * 255)) g \(Int(control.greenComponent * 255)) b \(Int(control.blueComponent * 255))")
        print("background (corner)   : r \(Int(background.redComponent * 255)) g \(Int(background.greenComponent * 255)) b \(Int(background.blueComponent * 255))")

        guard isRed(control) else {
            print("INCONCLUSIVE: the red control quad did not render red; the scene did not render as expected.")
            exit(2)
        }
        if isRed(hidden) {
            print("BUG: the red quad is visible through the OcclusionMaterial in front of it.")
            exit(1)
        }
        guard closeEnough(hidden, background) else {
            print("INCONCLUSIVE: the hole shows neither red nor the background; the scene did not render as expected.")
            exit(2)
        }
        print("PASS: the OcclusionMaterial hides the red quad behind it.")
        exit(0)
    }
}
application.run()
