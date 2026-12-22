import CoreGraphics
import Foundation

/// One rectangle of pixels saved before a stroke, used for undo.
struct PaintPatch {
    let x: Int, y: Int, w: Int, h: Int
    let bytes: Data
}

/// The paint bitmap (RGBA, premultiplied). Drawing coordinates are top-left based:
/// canvas y == memory row.
final class PaintSurface {
    let width: Int
    let height: Int
    let context: CGContext
    private let byteCount: Int
    private let snapshot: UnsafeMutableRawPointer
    private static let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

    var bounds: CGRect { CGRect(x: 0, y: 0, width: width, height: height) }

    init?(width: Int, height: Int) {
        guard width > 0, height > 0,
              let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                  bytesPerRow: width * 4, space: PaintSurface.colorSpace,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        self.width = width
        self.height = height
        self.context = ctx
        self.byteCount = ctx.bytesPerRow * height
        self.snapshot = UnsafeMutableRawPointer.allocate(byteCount: ctx.bytesPerRow * height, alignment: 16)
        ctx.translateBy(x: 0, y: CGFloat(height))
        ctx.scaleBy(x: 1, y: -1)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
    }

    deinit { snapshot.deallocate() }

    /// Replaces the paint with a saved picture.
    func load(_ image: CGImage) {
        context.saveGState()
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: 1, y: -1)
        context.setBlendMode(.copy)
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        context.restoreGState()
    }

    /// Remembers every pixel before a stroke starts.
    func beginStroke() {
        guard let data = context.data else { return }
        memcpy(snapshot, data, byteCount)
    }

    /// Puts the pixels of `rect` back as they were before the stroke.
    func restoreSnapshot(_ rect: CGRect) {
        let r = rect.integral.intersection(bounds)
        guard !r.isNull, r.width >= 1, r.height >= 1, let base = context.data else { return }
        let x = Int(r.minX), y = Int(r.minY), w = Int(r.width), h = Int(r.height)
        let bpr = context.bytesPerRow
        for row in 0..<h {
            let offset = (y + row) * bpr + x * 4
            memcpy(base + offset, snapshot + offset, w * 4)
        }
    }

    /// The pixels of `rect` as they were before the stroke.
    func patch(for rect: CGRect) -> PaintPatch? {
        let r = rect.integral.intersection(bounds)
        guard !r.isNull, r.width >= 1, r.height >= 1 else { return nil }
        let x = Int(r.minX), y = Int(r.minY), w = Int(r.width), h = Int(r.height)
        let bpr = context.bytesPerRow
        var data = Data(count: w * 4 * h)
        data.withUnsafeMutableBytes { raw in
            guard let dst = raw.baseAddress else { return }
            for row in 0..<h {
                memcpy(dst + row * w * 4, snapshot + (y + row) * bpr + x * 4, w * 4)
            }
        }
        return PaintPatch(x: x, y: y, w: w, h: h, bytes: data)
    }

    func restore(_ p: PaintPatch) {
        guard p.x >= 0, p.y >= 0, p.w > 0, p.h > 0,
              p.x + p.w <= width, p.y + p.h <= height,
              p.bytes.count >= p.w * p.h * 4,
              let base = context.data else { return }
        let bpr = context.bytesPerRow
        p.bytes.withUnsafeBytes { raw in
            guard let src = raw.baseAddress else { return }
            for row in 0..<p.h {
                memcpy(base + (p.y + row) * bpr + p.x * 4, src + row * p.w * 4, p.w * 4)
            }
        }
    }

    /// True when there is paint at this point.
    func isPainted(at p: CGPoint) -> Bool {
        let x = Int(p.x), y = Int(p.y)
        guard x >= 0, y >= 0, x < width, y < height, let base = context.data else { return false }
        return base.load(fromByteOffset: y * context.bytesPerRow + x * 4 + 3, as: UInt8.self) > 127
    }

    /// Fast image for the screen.
    func displayImage() -> CGImage? { context.makeImage() }

    /// A full independent copy, safe to encode on a background queue.
    func copyImage() -> CGImage? {
        guard let base = context.data else { return nil }
        let data = Data(bytes: base, count: byteCount)
        guard let provider = CGDataProvider(data: data as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                       bytesPerRow: context.bytesPerRow, space: PaintSurface.colorSpace,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}
