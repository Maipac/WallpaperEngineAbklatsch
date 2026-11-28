import AppKit
import Metal
import MetalKit

/// Ein fertig kompilierter Shader, bereit zum Zeichnen.
/// Wird einmal gebaut und von allen Bildschirmen gemeinsam benutzt.
final class ShaderProgram {
    static let pixelFormat: MTLPixelFormat = .bgra8Unorm

    let device: MTLDevice
    let commandQueue: MTLCommandQueue
    let pipeline: MTLRenderPipelineState

    init(shader: ShaderInfo) throws {
        guard let device = MTLCreateSystemDefaultDevice(),
              let commandQueue = device.makeCommandQueue() else {
            throw TapeteError.metalUnavailable
        }

        let library: MTLLibrary
        do {
            library = try device.makeLibrary(source: ShaderLibrary.fullSource(for: shader), options: nil)
        } catch {
            throw TapeteError.shaderCompileFailed(name: shader.name, log: error.localizedDescription)
        }

        guard let vertexFunction = library.makeFunction(name: "tapete_vertex"),
              let fragmentFunction = library.makeFunction(name: "tapete_fragment") else {
            throw TapeteError.shaderCompileFailed(name: shader.name, log: "Die Einstiegsfunktionen fehlen.")
        }

        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = vertexFunction
        descriptor.fragmentFunction = fragmentFunction
        descriptor.colorAttachments[0].pixelFormat = Self.pixelFormat

        do {
            pipeline = try device.makeRenderPipelineState(descriptor: descriptor)
        } catch {
            throw TapeteError.shaderCompileFailed(name: shader.name, log: error.localizedDescription)
        }

        self.device = device
        self.commandQueue = commandQueue
    }
}

/// Muss genau zu `TapeteUniforms` im Metal-Header passen (16 Bytes).
private struct ShaderUniforms {
    var resolution: SIMD2<Float>
    var time: Float
    var padding: Float = 0
}

/// Zeichnet einen Shader bildschirmfüllend mit Metal.
final class ShaderWallpaperView: MTKView, WallpaperRendering {
    /// `time` im Shader springt nach so vielen Sekunden zurück auf 0,
    /// damit Floats auch nach Tagen Laufzeit noch genau genug sind.
    private static let timeWrap: Double = 4 * 60 * 60

    private let program: ShaderProgram
    private var elapsed: Double = 0
    private var lastTimestamp: CFTimeInterval?

    init(frame frameRect: NSRect, program: ShaderProgram, fps: Int) {
        self.program = program
        super.init(frame: frameRect, device: program.device)

        colorPixelFormat = ShaderProgram.pixelFormat
        framebufferOnly = true
        autoResizeDrawable = false
        preferredFramesPerSecond = fps
        clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        updateDrawableSize()
    }

    required init(coder: NSCoder) {
        fatalError("init(coder:) wird nicht unterstützt")
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        updateDrawableSize()
    }

    /// Shader rechnen in Punkt-Auflösung statt Retina, also mit einem Viertel der Pixel.
    /// Weiche Animationen sehen dabei gleich aus, der Akku freut sich aber sehr.
    private func updateDrawableSize() {
        drawableSize = CGSize(width: max(bounds.width, 1), height: max(bounds.height, 1))
    }

    override func draw(_ dirtyRect: NSRect) {
        let now = CACurrentMediaTime()
        if let lastTimestamp {
            elapsed += min(now - lastTimestamp, 0.25)
        }
        lastTimestamp = now
        if elapsed > Self.timeWrap {
            elapsed -= Self.timeWrap
        }

        guard let drawable = currentDrawable,
              let passDescriptor = currentRenderPassDescriptor,
              let commandBuffer = program.commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: passDescriptor) else {
            return
        }

        var uniforms = ShaderUniforms(
            resolution: SIMD2(Float(drawableSize.width), Float(drawableSize.height)),
            time: Float(elapsed)
        )

        encoder.setRenderPipelineState(program.pipeline)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<ShaderUniforms>.stride, index: 0)
        // Ein einziges großes Dreieck deckt den ganzen Bildschirm ab.
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()

        commandBuffer.present(drawable)
        commandBuffer.commit()
    }

    func setWallpaperPaused(_ paused: Bool) {
        isPaused = paused
        if paused {
            // Nach dem Fortsetzen macht die Animation keinen Sprung.
            lastTimestamp = nil
        }
    }

    func tearDownWallpaper() {
        isPaused = true
        releaseDrawables()
    }
}
