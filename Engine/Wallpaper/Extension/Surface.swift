import IOSurface
import Metal
import QuartzCore

/// One place WallpaperAgent shows the wallpaper: a Space, the lock screen or a preview in
/// Settings. Used only on `Stage.queue`.
final class Surface {
    // Widest moving picture for each quality step. Stills are always full size.
    private static let widths: [CGFloat] = [1280, 1920, 2560, 3840]

    let contextID: UInt32
    var location: Location = .palma { didSet { if oldValue != location { requestStill() } } }
    var mode = "default"
    var active = true
    var teardown: DispatchWorkItem?
    private(set) var pixels = CGSize.zero
    private(set) var needsStill = true

    private let context: CAContext
    private let layer = CAMetalLayer()
    private let renderer: SCRenderer
    private var quality = 2
    private var ceiling = Surface.widths.count      // lowest step known to be too slow
    private var gpuTimes: [Double] = []

    /// When the scene should move. WallpaperAgent's presentation modes: "idle" is the screen
    /// saver, "locked" the lock screen, "default" the desktop.
    var wantsMotion: Bool {
        active && (mode == "idle" || (mode == "locked" && SCENE_SAVER_ONLY == 0)
                   || (mode == "default" && SCENE_DESKTOP_MOVES != 0))
    }

    init?(renderer: SCRenderer, displayID: UInt32?, size: CGSize, scale: CGFloat) {
        let options: [String: Any] = displayID.map { ["displayId": $0] } ?? [:]
        guard let context = CAContext.remoteContext(options: options), context.contextId != 0 else { return nil }
        self.context = context
        self.renderer = renderer
        contextID = context.contextId
        layer.device = renderer.device
        layer.pixelFormat = .bgra8Unorm
        layer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        layer.isOpaque = true
        resize(to: size, scale: scale)
        context.layer = layer
        CATransaction.flush()
    }

    func resize(to size: CGSize, scale: CGFloat) {
        let wanted = CGSize(width: max(1, (size.width * scale).rounded()), height: max(1, (size.height * scale).rounded()))
        guard wanted != pixels else { return }
        pixels = wanted
        needsStill = true
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.frame = CGRect(origin: .zero, size: size)
        layer.contentsScale = scale
        CATransaction.commit()
        CATransaction.flush()
    }

    /// One frame of the moving picture.
    func drawMoving(time: Float) {
        let shrink = min(1, Self.widths[quality] / pixels.width)
        layer.drawableSize = CGSize(width: (pixels.width * shrink).rounded(), height: (pixels.height * shrink).rounded())
        guard let drawable = layer.nextDrawable(), let buffer = renderer.commandBuffer() else { return }
        renderer.encode(into: drawable.texture, time: time, samples: 1, buffer: buffer)
        buffer.addCompletedHandler { [weak self] done in
            let seconds = done.gpuEndTime - done.gpuStartTime
            Stage.queue.async { self?.judge(seconds) }
        }
        buffer.present(drawable)
        buffer.commit()
        needsStill = true
    }

    func requestStill() { needsStill = true }

    /// The held frame: full resolution, full quality. Stays up without any further work.
    func drawStill(time: Float) {
        layer.drawableSize = pixels
        guard let drawable = layer.nextDrawable() else { return }      // needsStill stays set, so it is tried again
        guard let last = encodeStrips(into: drawable.texture, time: time) else { return }
        last.present(drawable)
        last.commit()
        last.waitUntilCompleted()
        needsStill = last.status != .completed
    }

    /// The same frame as shared memory, which WallpaperAgent uses while surfaces change over.
    /// Without it, transitions show grey.
    func snapshot(time: Float) -> IOSurface? {
        let width = Int(pixels.width), height = Int(pixels.height)
        let bytesPerRow = IOSurfaceAlignProperty(kIOSurfaceBytesPerRow, width * 4)
        guard let surface = IOSurface(properties: [
            .width: width, .height: height, .bytesPerElement: 4, .bytesPerRow: bytesPerRow,
            .pixelFormat: 0x4247_5241,      // 'BGRA'
        ]) else { return nil }
        if let space = CGColorSpace(name: CGColorSpace.sRGB)?.copyPropertyList() {
            IOSurfaceSetValue(surface, kIOSurfaceColorSpace, space)
        }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
        descriptor.usage = .renderTarget
        guard let texture = renderer.device.makeTexture(descriptor: descriptor, iosurface: surface, plane: 0),
              let last = encodeStrips(into: texture, time: time) else { return nil }
        last.commit()
        last.waitUntilCompleted()
        return last.status == .completed ? surface : nil
    }

    func invalidate() {
        teardown?.cancel()
        context.layer = nil
        context.invalidate()
        CATransaction.flush()
    }

    /// Draws in strips so a slow GPU never trips the system's limit on one job. All but the
    /// last are committed; the caller finishes that one.
    private func encodeStrips(into texture: MTLTexture, time: Float) -> MTLCommandBuffer? {
        var current: MTLCommandBuffer?
        for y in stride(from: 0, to: texture.height, by: 128) {
            current?.commit()
            guard let buffer = renderer.commandBuffer() else { return nil }
            renderer.encode(into: texture, time: time, samples: 3,
                            rows: NSRange(location: y, length: min(128, texture.height - y)), buffer: buffer)
            current = buffer
        }
        return current
    }

    /// Judges 30 frames at a time and steps resolution up or down.
    private func judge(_ seconds: Double) {
        gpuTimes.append(seconds)
        guard gpuTimes.count >= 30 else { return }
        let average = gpuTimes.reduce(0, +) / Double(gpuTimes.count)
        gpuTimes.removeAll()
        if average > 0.014, quality > 0 { ceiling = quality; quality -= 1 }
        else if average < 0.006, quality + 1 < ceiling { quality += 1 }
    }
}
