import UIKit

/// Small images made in code: the sparkle star, sticker emoji, crayon paper grain.
enum SparkleArt {
    static let star: CGImage = makeStar(size: 64)

    private static func makeStar(size: CGFloat) -> CGImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: format).image { ctx in
            let c = ctx.cgContext
            let mid = size / 2
            let colors = [UIColor(white: 1, alpha: 0.9).cgColor, UIColor(white: 1, alpha: 0).cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                c.drawRadialGradient(gradient, startCenter: CGPoint(x: mid, y: mid), startRadius: 0,
                                     endCenter: CGPoint(x: mid, y: mid), endRadius: mid * 0.5, options: [])
            }
            let r = mid * 0.95, k = mid * 0.17
            let path = UIBezierPath()
            path.move(to: CGPoint(x: mid, y: mid - r))
            path.addLine(to: CGPoint(x: mid + k, y: mid - k))
            path.addLine(to: CGPoint(x: mid + r, y: mid))
            path.addLine(to: CGPoint(x: mid + k, y: mid + k))
            path.addLine(to: CGPoint(x: mid, y: mid + r))
            path.addLine(to: CGPoint(x: mid - k, y: mid + k))
            path.addLine(to: CGPoint(x: mid - r, y: mid))
            path.addLine(to: CGPoint(x: mid - k, y: mid - k))
            path.close()
            UIColor.white.setFill()
            path.fill()
        }
        return image.cgImage!
    }

    private static let emojiCache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 64
        return cache
    }()

    static func emojiImage(_ emoji: String) -> UIImage {
        if let cached = emojiCache.object(forKey: emoji as NSString) { return cached }
        let side: CGFloat = 200
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            let attrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: side * 0.78)]
            let text = emoji as NSString
            let ts = text.size(withAttributes: attrs)
            text.draw(at: CGPoint(x: (side - ts.width) / 2, y: (side - ts.height) / 2), withAttributes: attrs)
        }
        emojiCache.setObject(image, forKey: emoji as NSString)
        return image
    }

    private static var grainCache: [String: CGImage] = [:]

    static func clearGrainCache() { grainCache.removeAll() }

    /// Paper grain for the crayon: grey mask, 2x2 px blocks, about 25% low (paper shows through).
    /// Cached by sheet size so opening another sheet does not rebuild 3 MB of noise.
    static func makeGrain(width: Int, height: Int) -> CGImage? {
        guard width > 0, height > 0 else { return nil }
        let key = "\(width)x\(height)"
        if let cached = grainCache[key] { return cached }
        var data = Data(count: width * height)
        var seed: UInt64 = 0x9E37_79B9_7F4A_7C15
        data.withUnsafeMutableBytes { raw in
            guard let p = raw.bindMemory(to: UInt8.self).baseAddress else { return }
            var y = 0
            while y < height {
                var x = 0
                while x < width {
                    seed ^= seed << 13
                    seed ^= seed >> 7
                    seed ^= seed << 17
                    let r = Int(seed & 0xFF)
                    let v = UInt8(r < 64 ? r / 3 : 150 + (r * 105) / 255)
                    p[y * width + x] = v
                    if x + 1 < width { p[y * width + x + 1] = v }
                    if y + 1 < height {
                        p[(y + 1) * width + x] = v
                        if x + 1 < width { p[(y + 1) * width + x + 1] = v }
                    }
                    x += 2
                }
                y += 2
            }
        }
        guard let provider = CGDataProvider(data: data as CFData) else { return nil }
        let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: width,
                            space: CGColorSpaceCreateDeviceGray(),
                            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
                            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        if let image {
            if grainCache.count >= 4 { grainCache.removeAll() }
            grainCache[key] = image
        }
        return image
    }
}

/// Glitter that keeps twinkling: a pool of star layers that pop up on random glitter points.
final class TwinkleField {
    let layer = CALayer()
    private var stars: [CALayer] = []
    private var starts: [CFTimeInterval] = []
    private var durations: [CFTimeInterval] = []

    init(count: Int = 60) {
        for _ in 0..<count {
            let s = CALayer()
            s.contents = SparkleArt.star
            s.bounds = CGRect(x: 0, y: 0, width: 44, height: 44)
            s.opacity = 0
            layer.addSublayer(s)
            stars.append(s)
            starts.append(0)
            durations.append(1)
        }
    }

    func update(points: [CGPoint], now: CFTimeInterval) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let active = points.isEmpty ? 0 : min(stars.count, max(4, points.count / 3))
        for i in 0..<stars.count {
            let star = stars[i]
            guard i < active else {
                if star.opacity != 0 { star.opacity = 0 }
                continue
            }
            var t = (now - starts[i]) / durations[i]
            if t >= 1 {
                starts[i] = now + Double.random(in: 0...0.8)
                durations[i] = Double.random(in: 0.6...1.4)
                let p = points[Int.random(in: 0..<points.count)]
                star.position = CGPoint(x: p.x + CGFloat.random(in: -8...8), y: p.y + CGFloat.random(in: -8...8))
                t = (now - starts[i]) / durations[i]
            }
            guard t >= 0 else {
                star.opacity = 0
                continue
            }
            let a = CGFloat(sin(t * Double.pi))
            star.opacity = Float(a)
            let scale: CGFloat = 0.35 + 0.85 * a
            let angle = CGFloat(t * Double.pi / 2)
            star.transform = CATransform3DRotate(CATransform3DMakeScale(scale, scale, 1), angle, 0, 0, 1)
        }
        CATransaction.commit()
    }
}
