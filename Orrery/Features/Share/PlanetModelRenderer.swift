//
//  PlanetModelRenderer.swift
//  Orrery
//
//  Draws a planet's model off screen for the share card: `ImageRenderer` can't draw the
//  on-screen `RealityView`.
//

import RealityKit
import CoreImage
import Metal

enum PlanetModelRenderer {
    enum RenderError: Error {
        case noGPU
        case noImage
    }
    
    /// The model turned and zoomed as `orientation` and `userScale` say, on a transparent
    /// background, framed and lit as `USDZRenderView` shows it.
    static func image(
        named name: String,
        orientation: simd_quatf,
        userScale: Float,
        width: Int,
        height: Int
    ) async throws -> CGImage {
        guard let device = MTLCreateSystemDefaultDevice() else { throw RenderError.noGPU }
        
        // Its own copy, so it doesn't matter whether the on-screen one has loaded yet.
        let model = try await USDZRenderView.loadContainer(named: name)
        model.container.transform.scale = SIMD3(repeating: model.baseScale * userScale)
        model.container.transform.rotation = orientation
        
        let renderer = try RealityRenderer()
        let rig = USDZRenderView.makeCameraAndLights()
        renderer.entities.append(contentsOf: [model.container, rig.camera] + rig.lights)
        renderer.activeCamera = rig.camera
        // The on-screen `RealityView` also has soft light from all around, which
        // `RealityRenderer` doesn't. This strength was matched to it by eye and by color.
        renderer.lighting.resource = try await EnvironmentResource(equirectangular: try whiteImage(), withName: nil)
        renderer.lighting.intensityExponent = 1.35
        renderer.cameraSettings.colorBackground = .color(CGColor(red: 0, green: 0, blue: 0, alpha: 0))
        renderer.cameraSettings.antialiasing = .multisample4X
        
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm_srgb, width: width, height: height, mipmapped: false
        )
        descriptor.usage = [.renderTarget, .shaderRead]
        descriptor.storageMode = .private
        guard let texture = device.makeTexture(descriptor: descriptor) else { throw RenderError.noImage }
        let output = try RealityRenderer.CameraOutput(.singleProjection(colorTexture: texture))
        
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            do {
                try renderer.updateAndRender(deltaTime: 0, cameraOutput: output, onComplete: { _ in
                    continuation.resume()
                })
            } catch {
                continuation.resume(throwing: error)
            }
        }
        // Nothing else holds the renderer while the GPU works.
        withExtendedLifetime(renderer) {}
        
        // Reads back through Core Image, which handles the texture's GPU-only storage.
        // Metal's rows run top down and Core Image's bottom up, hence the flip.
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let frame = CIImage(mtlTexture: texture, options: [.colorSpace: colorSpace]),
              let image = CIContext(mtlDevice: device).createCGImage(
                  frame.oriented(.downMirrored), from: CGRect(x: 0, y: 0, width: width, height: height),
                  format: .RGBA8, colorSpace: colorSpace
              )
        else { throw RenderError.noImage }
        return image
    }
    
    private static func whiteImage() throws -> CGImage {
        let context = CGContext(
            data: nil, width: 64, height: 32, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
        context?.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context?.fill(CGRect(x: 0, y: 0, width: 64, height: 32))
        guard let image = context?.makeImage() else { throw RenderError.noImage }
        return image
    }
}
