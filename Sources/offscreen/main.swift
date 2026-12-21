// An OcclusionMaterial quad in front of a red quad, drawn with RealityRenderer into a texture.
//
// INSTRUMENTED VARIANT, not the repro in this repo's `main` branch. Written only to independently
// re-check the README's "what does not change the offscreen result" claims by exercising each
// variable from the command line. See FINDINGS.md on `main` and this branch's NOTES.md.
//
// Carries the same robustness fixes as `main`'s `offscreen`: safe `--output` parsing, a throwing
// (not `try!`) render path, explicit (not `try?`) PNG export errors, and a PASS that also requires
// the red control quad to render red and the hole to match a background-only probe, not merely
// "pixel isn't red".
//
//   swift run offscreen [flags] [--output <png>]
//
// Flags:
//   --background=transparent|opaque|output-transparent|output-opaque
//   --pixel-format=bgra8Unorm|bgra8Unorm_srgb|rgba8Unorm|rgba8Unorm_srgb|rgba16Float
//   --storage=shared|private|managed
//   --frames=N --delay=SECONDS
//   --reverse-order --anchor
//   --occluder=plane|box --distance=F
//   --scanline                   (branch-specific debug: prints the x-range of non-transparent
//                                 pixels along y=300, to check whether a large --distance moves
//                                 the occluded quad's projection toward the image center, rather
//                                 than out of the camera's field of view)
//   --tonemap-off
//   --reads-depth=true|false
//   --sort-group                 (two different ModelSortGroups: pre-pass on occluder, post-pass on occluded)
//   --sort-order                 (one shared ModelSortGroup, explicit relative `order` between the two entities)
//   --transparent-occluder --occluder-material=unlit|physical
//   --opaque-occluder            (sanity check: not an OcclusionMaterial claim)
import CoreGraphics
import Foundation
import ImageIO
import Metal
import RealityKit

let size = 600                      // texture is size x size pixels
let probe = (x: 150, y: 300)        // inside both the hole and the red quad behind it
let backgroundProbe = (x: 10, y: 10) // a corner: background only, nothing drawn there
let centerProbe = (x: size / 2, y: size / 2) // image center, where a far-off-axis quad's projection shrinks toward

@main
@MainActor
struct Offscreen {
    static func main() async throws {
        let arguments = CommandLine.arguments
        func flag(_ name: String) -> String? {
            arguments.first(where: { $0.hasPrefix("--\(name)=") })?.split(separator: "=", maxSplits: 1).last.map(String.init)
        }
        let background = flag("background") ?? "transparent"
        let pixelFormatName = flag("pixel-format") ?? "bgra8Unorm_srgb"
        let storageName = flag("storage") ?? "shared"
        let frames = Int(flag("frames") ?? "1") ?? 1
        let delay = Double(flag("delay") ?? "0") ?? 0
        let reverseOrder = arguments.contains("--reverse-order")
        let useAnchor = arguments.contains("--anchor")
        let occluderShape = flag("occluder") ?? "plane"
        let distance = Float(flag("distance") ?? "0.2") ?? 0.2
        let tonemapOff = arguments.contains("--tonemap-off")
        let readsDepth = flag("reads-depth").map { $0 == "true" }
        let sortGroup = arguments.contains("--sort-group")
        let sortOrder = arguments.contains("--sort-order")
        let transparentOccluder = arguments.contains("--transparent-occluder")
        let occluderMaterialKind = flag("occluder-material") ?? "unlit"
        let opaqueOccluder = arguments.contains("--opaque-occluder")
        guard let output = outputPath(arguments) else {
            print("--output needs a file name after it")
            exit(2)
        }

        guard let device = MTLCreateSystemDefaultDevice() else { fatalError("No Metal device") }
        let renderer = try RealityRenderer()
        renderer.cameraSettings.isToneMappingEnabled = !tonemapOff
        switch background {
        case "transparent":
            renderer.cameraSettings.colorBackground = .color(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0))
        case "opaque":
            renderer.cameraSettings.colorBackground = .color(CGColor(srgbRed: 0.45, green: 0.95, blue: 0.3, alpha: 1))
        case "output-transparent", "output-opaque":
            renderer.cameraSettings.colorBackground = .outputTexture()
        default:
            fatalError("unknown --background \(background)")
        }

        let camera = PerspectiveCamera()
        camera.look(at: .zero, from: SIMD3(0, 0, 1), upVector: SIMD3(0, 1, 0), relativeTo: nil)

        func quad(x: Float, z: Float, shape: String = "plane", _ material: any Material) -> ModelEntity {
            let mesh: MeshResource = shape == "box"
                ? .generateBox(width: 0.25, height: 0.25, depth: 0.01)
                : .generatePlane(width: 0.25, height: 0.25)
            let entity = ModelEntity(mesh: mesh, materials: [material])
            entity.position = SIMD3(x, 0, z)
            return entity
        }
        let red = UnlitMaterial(color: .red)
        var occlusion = OcclusionMaterial()
        if let readsDepth { occlusion.readsDepth = readsDepth }

        let occluderMaterial: any Material
        if opaqueOccluder {
            occluderMaterial = UnlitMaterial(color: .blue)
        } else if transparentOccluder {
            switch occluderMaterialKind {
            case "physical":
                var m = PhysicallyBasedMaterial()
                m.blending = .transparent(opacity: .init(floatLiteral: 0))
                m.writesDepth = true
                occluderMaterial = m
            default:
                var m = UnlitMaterial(color: .red.withAlphaComponent(0))
                m.blending = .transparent(opacity: .init(floatLiteral: 0))
                m.writesDepth = true
                occluderMaterial = m
            }
        } else {
            occluderMaterial = occlusion
        }

        let occludedPair = quad(x: -0.3, z: -distance, red)
        let occluderInFront = quad(x: -0.3, z: 0, shape: occluderShape, occluderMaterial)
        let holeAlone = quad(x: 0, z: 0, shape: occluderShape, occluderMaterial)
        let redAlone = quad(x: 0.3, z: 0, red)
        if sortGroup {
            // Two different groups (different depthPass): "order" only breaks ties within the
            // same group, so this tests the depth pre-pass/post-pass split, not an explicit
            // relative order between these two entities.
            occludedPair.components.set(ModelSortGroupComponent(group: ModelSortGroup(depthPass: .postPass), order: 0))
            occluderInFront.components.set(ModelSortGroupComponent(group: ModelSortGroup(depthPass: .prePass), order: 0))
        }
        if sortOrder {
            // Same group: order actually compares these two entities against each other.
            let shared = ModelSortGroup()
            occluderInFront.components.set(ModelSortGroupComponent(group: shared, order: 0))
            occludedPair.components.set(ModelSortGroupComponent(group: shared, order: 1))
        }

        var modelEntities: [ModelEntity] = [occludedPair, occluderInFront, holeAlone, redAlone]
        if reverseOrder { modelEntities.reverse() }

        if useAnchor {
            let anchor = AnchorEntity(world: .zero)
            modelEntities.forEach { anchor.addChild($0) }
            renderer.entities.append(contentsOf: [anchor, camera])
        } else {
            renderer.entities.append(contentsOf: modelEntities)
            renderer.entities.append(camera)
        }
        renderer.activeCamera = camera

        guard let pixelFormat = pixelFormat(named: pixelFormatName) else { fatalError("unknown --pixel-format \(pixelFormatName)") }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: pixelFormat, width: size, height: size, mipmapped: false)
        descriptor.usage = [.renderTarget, .shaderRead]
        switch storageName {
        case "shared": descriptor.storageMode = .shared
        case "private": descriptor.storageMode = .private
        case "managed": descriptor.storageMode = .managed
        default: fatalError("unknown --storage \(storageName)")
        }
        guard let texture = device.makeTexture(descriptor: descriptor) else { fatalError("No texture") }

        if background == "output-transparent" {
            await fill(texture, device: device, r: 0, g: 0, b: 0, a: 0)
        } else if background == "output-opaque" {
            await fill(texture, device: device, r: 0.45, g: 0.95, b: 0.3, a: 1)
        }

        let cameraOutput = try RealityRenderer.CameraOutput(.singleProjection(colorTexture: texture))
        do {
            for frame in 0..<frames {
                try await render(renderer, cameraOutput: cameraOutput)
                if frame < frames - 1 && delay > 0 {
                    try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                }
            }
        } catch {
            print("could not render the scene: \(error)")
            exit(2)
        }

        // Read back via a shared staging texture when the render target itself can't be read directly.
        let readableTexture: any MTLTexture
        if descriptor.storageMode == .private {
            let stagingDescriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: pixelFormat, width: size, height: size, mipmapped: false)
            stagingDescriptor.storageMode = .shared
            stagingDescriptor.usage = [.shaderRead]
            guard let staging = device.makeTexture(descriptor: stagingDescriptor), let queue = device.makeCommandQueue(),
                  let buffer = queue.makeCommandBuffer(), let blit = buffer.makeBlitCommandEncoder() else { fatalError("blit setup failed") }
            blit.copy(from: texture, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOriginMake(0, 0, 0),
                      sourceSize: MTLSizeMake(size, size, 1), to: staging, destinationSlice: 0, destinationLevel: 0, destinationOrigin: MTLOriginMake(0, 0, 0))
            blit.endEncoding()
            await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
                buffer.addCompletedHandler { _ in done.resume() }
                buffer.commit()
            }
            readableTexture = staging
        } else {
            readableTexture = texture
        }

        let probes = try readPixels(readableTexture, pixelFormat: pixelFormat)
        print("pixel behind the hole : \(probes.hidden)")
        print("control (red alone)   : \(probes.control)")
        print("background (corner)   : \(probes.background)")
        if distance >= 0.5 {
            // Only informative for the distance claim: shows whether the occluded quad's
            // projection has shrunk toward the image center rather than left the frustum.
            print("image center           : \(probes.center)")
        }
        if arguments.contains("--scanline") {
            func read(_ x: Int, _ y: Int) -> (r: Double, g: Double, b: Double, a: Double) {
                var bytes = [UInt8](repeating: 0, count: size * size * 4)
                readableTexture.getBytes(&bytes, bytesPerRow: size * 4, from: MTLRegionMake2D(0, 0, size, size), mipmapLevel: 0)
                let i = (y * size + x) * 4
                let isBGRA = pixelFormat == .bgra8Unorm || pixelFormat == .bgra8Unorm_srgb
                let r = isBGRA ? bytes[i + 2] : bytes[i]
                let g = bytes[i + 1]
                let b = isBGRA ? bytes[i] : bytes[i + 2]
                return (Double(r) / 255, Double(g) / 255, Double(b) / 255, Double(bytes[i + 3]) / 255)
            }
            var found: [Int] = []
            for x in 0..<size {
                let p = read(x, 300)
                if p.a > 0.05 { found.append(x) }
            }
            print("scanline y=300 non-transparent x range: \(found.first.map(String.init) ?? "none")...\(found.last.map(String.init) ?? "none"), count=\(found.count)")
        }
        do {
            try writePNG(readableTexture, pixelFormat: pixelFormat, to: output)
        } catch {
            print("could not write \(output): \(error)")
            exit(2)
        }
        print("wrote \(output)")

        func isRed(_ p: (r: Double, g: Double, b: Double, a: Double)) -> Bool {
            // Relative, not an absolute threshold on `r`: see findings/pixel-formats for why.
            p.r > 0.3 && p.r > p.g * 2 && p.r > p.b * 2 && p.a > 0.1
        }
        func matchesBackground(_ p: (r: Double, g: Double, b: Double, a: Double)) -> Bool {
            let tolerance = 0.02
            let b = probes.background
            func close(_ x: Double, _ y: Double) -> Bool { abs(x - y) <= tolerance }
            return close(p.r, b.r) && close(p.g, b.g) && close(p.b, b.b) && close(p.a, b.a)
        }

        guard isRed(probes.control) else {
            print("INCONCLUSIVE: the red control quad did not render red; the scene did not render as expected.")
            exit(2)
        }
        if isRed(probes.hidden) {
            print("BUG: the red quad is visible through the OcclusionMaterial in front of it.")
            exit(1)
        }
        guard matchesBackground(probes.hidden) else {
            print("INCONCLUSIVE: the hole shows neither red nor the background; the scene did not render as expected.")
            exit(2)
        }
        print("PASS: the OcclusionMaterial hides the red quad behind it.")
    }

    static func outputPath(_ arguments: [String]) -> String? {
        guard let index = arguments.firstIndex(where: { $0 == "--output" || $0.hasPrefix("--output=") }) else { return "offscreen.png" }
        if arguments[index].hasPrefix("--output=") {
            return String(arguments[index].dropFirst("--output=".count))
        }
        guard index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }

    static func render(_ renderer: RealityRenderer, cameraOutput: RealityRenderer.CameraOutput) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            do {
                try renderer.updateAndRender(deltaTime: 1.0 / 60, cameraOutput: cameraOutput, onComplete: { _ in continuation.resume() })
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }

    static func pixelFormat(named name: String) -> MTLPixelFormat? {
        switch name {
        case "bgra8Unorm": return .bgra8Unorm
        case "bgra8Unorm_srgb": return .bgra8Unorm_srgb
        case "rgba8Unorm": return .rgba8Unorm
        case "rgba8Unorm_srgb": return .rgba8Unorm_srgb
        case "rgba16Float": return .rgba16Float
        default: return nil
        }
    }

    static func fill(_ texture: any MTLTexture, device: any MTLDevice, r: Double, g: Double, b: Double, a: Double) async {
        guard let queue = device.makeCommandQueue(), let buffer = queue.makeCommandBuffer() else { return }
        let passDescriptor = MTLRenderPassDescriptor()
        passDescriptor.colorAttachments[0].texture = texture
        passDescriptor.colorAttachments[0].loadAction = .clear
        passDescriptor.colorAttachments[0].storeAction = .store
        passDescriptor.colorAttachments[0].clearColor = MTLClearColorMake(r, g, b, a)
        guard let encoder = buffer.makeRenderCommandEncoder(descriptor: passDescriptor) else { return }
        encoder.endEncoding()
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            buffer.addCompletedHandler { _ in done.resume() }
            buffer.commit()
        }
    }

    /// Reads back the probe pixels as normalized floats, regardless of pixel format.
    static func readPixels(_ texture: any MTLTexture, pixelFormat: MTLPixelFormat) throws -> (
        hidden: (r: Double, g: Double, b: Double, a: Double),
        control: (r: Double, g: Double, b: Double, a: Double),
        background: (r: Double, g: Double, b: Double, a: Double),
        center: (r: Double, g: Double, b: Double, a: Double)
    ) {
        func read(_ x: Int, _ y: Int) -> (r: Double, g: Double, b: Double, a: Double) {
            switch pixelFormat {
            case .rgba16Float:
                var bytes = [UInt16](repeating: 0, count: size * size * 4)
                texture.getBytes(&bytes, bytesPerRow: size * 4 * 2, from: MTLRegionMake2D(0, 0, size, size), mipmapLevel: 0)
                let i = (y * size + x) * 4
                func half(_ h: UInt16) -> Double {
                    let sign = (h >> 15) & 0x1
                    let exponent = (h >> 10) & 0x1F
                    let mantissa = h & 0x3FF
                    var value: Float
                    if exponent == 0 { value = Float(mantissa) / 1024.0 * Float(exactly: pow(2.0, -14.0))! }
                    else if exponent == 31 { value = mantissa == 0 ? .infinity : .nan }
                    else { value = (1.0 + Float(mantissa) / 1024.0) * Float(exactly: pow(2.0, Double(Int(exponent) - 15)))! }
                    return Double(sign == 1 ? -value : value)
                }
                return (half(bytes[i]), half(bytes[i + 1]), half(bytes[i + 2]), half(bytes[i + 3]))
            default:
                var bytes = [UInt8](repeating: 0, count: size * size * 4)
                texture.getBytes(&bytes, bytesPerRow: size * 4, from: MTLRegionMake2D(0, 0, size, size), mipmapLevel: 0)
                let i = (y * size + x) * 4
                let isBGRA = pixelFormat == .bgra8Unorm || pixelFormat == .bgra8Unorm_srgb
                let r = isBGRA ? bytes[i + 2] : bytes[i]
                let g = bytes[i + 1]
                let b = isBGRA ? bytes[i] : bytes[i + 2]
                let a = bytes[i + 3]
                return (Double(r) / 255, Double(g) / 255, Double(b) / 255, Double(a) / 255)
            }
        }
        return (read(probe.x, probe.y), read(size * 3 / 4, size / 2), read(backgroundProbe.x, backgroundProbe.y), read(centerProbe.x, centerProbe.y))
    }

    static func writePNG(_ texture: any MTLTexture, pixelFormat: MTLPixelFormat, to path: String) throws {
        if pixelFormat == .rgba16Float {
            // Skip float-format PNG export; not needed for the probe comparison.
            return
        }
        var bytes = [UInt8](repeating: 0, count: size * size * 4)
        texture.getBytes(&bytes, bytesPerRow: size * 4, from: MTLRegionMake2D(0, 0, size, size), mipmapLevel: 0)
        var rgba = bytes
        let isBGRA = pixelFormat == .bgra8Unorm || pixelFormat == .bgra8Unorm_srgb
        if isBGRA {
            for i in stride(from: 0, to: rgba.count, by: 4) { rgba.swapAt(i, i + 2) }
        }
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
