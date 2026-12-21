// An OcclusionMaterial quad in front of a red quad, drawn with RealityRenderer into a texture.
//
// OcclusionMaterial is documented as "an invisible material that hides objects rendered behind
// it", so the red quad should not show where the hole is in front of it. Here it does.
//
//   swift run offscreen [--opaque-background] [--output <png>]
//
// Exits 0 when the hole hides the red quad (PASS), 1 when the red quad shows through it (BUG),
// 2 when the scene did not render as expected (INCONCLUSIVE: neither PASS nor BUG holds, or a
// setup/render/export step failed) — never silently counted as a PASS.
import CoreGraphics
import Foundation
import ImageIO
import Metal
import RealityKit

let size = 600                      // texture is size x size pixels
let probe = (x: 150, y: 300)        // inside both the hole and the red quad behind it
let backgroundProbe = (x: 10, y: 10) // a corner: background only, nothing drawn there

@main
@MainActor
struct Offscreen {
    static func main() async throws {
        let arguments = CommandLine.arguments
        let opaque = arguments.contains("--opaque-background")
        guard let output = outputPath(arguments) else {
            print("--output needs a file name after it")
            exit(2)
        }

        guard let device = MTLCreateSystemDefaultDevice() else { fatalError("No Metal device") }
        let renderer = try RealityRenderer()
        renderer.cameraSettings.colorBackground = .color(
            opaque ? CGColor(srgbRed: 0.45, green: 0.95, blue: 0.3, alpha: 1) : CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0))

        let camera = PerspectiveCamera()
        camera.look(at: .zero, from: SIMD3(0, 0, 1), upVector: SIMD3(0, 1, 0), relativeTo: nil)

        func quad(x: Float, z: Float, _ material: any Material) -> ModelEntity {
            let entity = ModelEntity(mesh: .generatePlane(width: 0.25, height: 0.25), materials: [material])
            entity.position = SIMD3(x, 0, z)
            return entity
        }
        let red = UnlitMaterial(color: .red)
        let entities: [Entity] = [
            quad(x: -0.3, z: -0.2, red),                  // left: red quad ...
            quad(x: -0.3, z: 0, OcclusionMaterial()),     // ... with a hole in front of it
            quad(x: 0, z: 0, OcclusionMaterial()),        // middle: a hole with nothing behind it
            quad(x: 0.3, z: 0, red),                      // right: a red quad on its own
            camera,
        ]
        entities.forEach { renderer.entities.append($0) }
        renderer.activeCamera = camera

        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm_srgb, width: size, height: size, mipmapped: false)
        descriptor.usage = [.renderTarget, .shaderRead]
        descriptor.storageMode = .shared
        guard let texture = device.makeTexture(descriptor: descriptor) else { fatalError("No texture") }
        let cameraOutput = try RealityRenderer.CameraOutput(.singleProjection(colorTexture: texture))
        do {
            try await render(renderer, cameraOutput: cameraOutput)
        } catch {
            print("could not render the scene: \(error)")
            exit(2)
        }

        var bytes = [UInt8](repeating: 0, count: size * size * 4)
        texture.getBytes(&bytes, bytesPerRow: size * 4, from: MTLRegionMake2D(0, 0, size, size), mipmapLevel: 0)
        func pixel(_ x: Int, _ y: Int) -> (r: UInt8, g: UInt8, b: UInt8, a: UInt8) {
            let i = (y * size + x) * 4
            return (bytes[i + 2], bytes[i + 1], bytes[i], bytes[i + 3])    // BGRA
        }
        let hidden = pixel(probe.x, probe.y)
        let control = pixel(size * 3 / 4, size / 2)             // the red quad on its own
        let background = pixel(backgroundProbe.x, backgroundProbe.y)  // nothing drawn here
        print("pixel behind the hole : \(hidden)")
        print("control (red alone)   : \(control)")
        print("background (corner)   : \(background)")
        do {
            try write(bytes, to: output)
        } catch {
            print("could not write \(output): \(error)")
            exit(2)
        }
        print("wrote \(output)")

        func isRed(_ p: (r: UInt8, g: UInt8, b: UInt8, a: UInt8)) -> Bool {
            p.r > 150 && p.g < 80 && p.b < 80
        }
        func matchesBackground(_ p: (r: UInt8, g: UInt8, b: UInt8, a: UInt8)) -> Bool {
            let tolerance: UInt8 = 4
            func close(_ a: UInt8, _ b: UInt8) -> Bool { a > b ? a - b <= tolerance : b - a <= tolerance }
            return close(p.r, background.r) && close(p.g, background.g) && close(p.b, background.b) && close(p.a, background.a)
        }

        guard isRed(control) else {
            print("INCONCLUSIVE: the red control quad did not render red; the scene did not render as expected.")
            exit(2)
        }
        if isRed(hidden) {
            print("BUG: the red quad is visible through the OcclusionMaterial in front of it.")
            exit(1)
        }
        guard matchesBackground(hidden) else {
            print("INCONCLUSIVE: the hole shows neither red nor the background; the scene did not render as expected.")
            exit(2)
        }
        print("PASS: the OcclusionMaterial hides the red quad behind it.")
    }

    static func outputPath(_ arguments: [String]) -> String? {
        guard let index = arguments.firstIndex(of: "--output") else { return "offscreen.png" }
        guard index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }

    static func render(_ renderer: RealityRenderer, cameraOutput: RealityRenderer.CameraOutput) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            do {
                try renderer.updateAndRender(deltaTime: 0, cameraOutput: cameraOutput, onComplete: { _ in continuation.resume() })
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }

    /// Saves the texture's bytes as a PNG, over a light grey so transparent pixels can be seen.
    static func write(_ bytes: [UInt8], to path: String) throws {
        var rgba = bytes
        for i in stride(from: 0, to: rgba.count, by: 4) { rgba.swapAt(i, i + 2) }
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let canvas = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                     bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue) else {
            throw ExportError.contextCreationFailed
        }
        canvas.setFillColor(CGColor(gray: 0.8, alpha: 1))
        canvas.fill(CGRect(x: 0, y: 0, width: size, height: size))
        guard let source = CGContext(data: &rgba, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4, space: space,
                                     bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue), let sourceImage = source.makeImage() else {
            throw ExportError.contextCreationFailed
        }
        canvas.draw(sourceImage, in: CGRect(x: 0, y: 0, width: size, height: size))
        guard let canvasImage = canvas.makeImage() else { throw ExportError.imageCreationFailed }
        let url = URL(fileURLWithPath: path) as CFURL
        guard let destination = CGImageDestinationCreateWithURL(url, "public.png" as CFString, 1, nil) else {
            throw ExportError.destinationCreationFailed
        }
        CGImageDestinationAddImage(destination, canvasImage, nil)
        guard CGImageDestinationFinalize(destination) else { throw ExportError.finalizeFailed }
    }

    enum ExportError: Error {
        case contextCreationFailed, imageCreationFailed, destinationCreationFailed, finalizeFailed
    }
}
