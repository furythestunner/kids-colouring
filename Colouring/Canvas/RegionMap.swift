import CoreGraphics
import Foundation

/// The closed areas of a sheet, found from its black line art.
/// Tap fill paints a whole area; assisted colouring keeps a stroke inside the area it started in.
///
/// Every pixel gets an area number (0 = none). Line pixels join the nearest area, up to `reach`
/// pixels deep, so paint goes under the soft edge of the lines and leaves no white rim.
final class RegionMap {
    let width: Int
    let height: Int
    private var labels: [Int32]
    private var minX: [Int32] = [], minY: [Int32] = [], maxX: [Int32] = [], maxY: [Int32] = []
    private(set) var pixelCount: [Int32] = []
    private var cached: (label: Int32, rect: CGRect, image: CGImage)?

    private init(width: Int, height: Int, labels: [Int32]) {
        self.width = width
        self.height = height
        self.labels = labels
    }

    /// Slow (a few hundred ms on the iPad): call off the main thread.
    static func build(lineArt: CGImage, reach: Int = 8) -> RegionMap? {
        let w = lineArt.width, h = lineArt.height, n = w * h
        guard w > 2, h > 2 else { return nil }

        // 1. Line art on white paper, in grey. Memory row 0 is the top of the sheet, as on the canvas.
        var gray = [UInt8](repeating: 255, count: n)
        let drawn = gray.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8,
                                      bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            ctx.setFillColor(gray: 1, alpha: 1)
            ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
            ctx.draw(lineArt, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard drawn else { return nil }

        // 2. Walls: dark pixels, widened by 1 px so hairline gaps in the lines do not leak.
        var wall = [UInt8](repeating: 0, count: n)
        gray.withUnsafeBufferPointer { g in
            wall.withUnsafeMutableBufferPointer { wl in
                for i in 0..<n where g[i] < 160 { wl[i] = 1 }
            }
        }
        var wide = wall
        wall.withUnsafeBufferPointer { src in
            wide.withUnsafeMutableBufferPointer { dst in
                for y in 0..<h {
                    let row = y * w
                    for x in 0..<w where src[row + x] == 1 {
                        for dy in -1...1 {
                            let yy = y + dy
                            guard yy >= 0, yy < h else { continue }
                            for dx in -1...1 {
                                let xx = x + dx
                                guard xx >= 0, xx < w else { continue }
                                dst[yy * w + xx] = 1
                            }
                        }
                    }
                }
            }
        }
        gray = []
        wall = []

        // 3. Number the open areas (4-connected flood fill).
        var labels = [Int32](repeating: 0, count: n)
        var next: Int32 = 0
        var stack: [Int32] = []
        stack.reserveCapacity(1 << 16)
        wide.withUnsafeBufferPointer { wl in
            labels.withUnsafeMutableBufferPointer { lb in
                for start in 0..<n where wl[start] == 0 && lb[start] == 0 {
                    next += 1
                    lb[start] = next
                    stack.append(Int32(start))
                    while let top = stack.popLast() {
                        let i = Int(top)
                        let x = i % w
                        if x > 0, wl[i - 1] == 0, lb[i - 1] == 0 { lb[i - 1] = next; stack.append(Int32(i - 1)) }
                        if x < w - 1, wl[i + 1] == 0, lb[i + 1] == 0 { lb[i + 1] = next; stack.append(Int32(i + 1)) }
                        if i >= w, wl[i - w] == 0, lb[i - w] == 0 { lb[i - w] = next; stack.append(Int32(i - w)) }
                        if i < n - w, wl[i + w] == 0, lb[i + w] == 0 { lb[i + w] = next; stack.append(Int32(i + w)) }
                    }
                }
            }
        }
        guard next > 0 else { return nil }

        // 4. Grow the areas into the lines, one pixel ring at a time.
        labels.withUnsafeMutableBufferPointer { lb in
            var frontier: [Int32] = []
            for i in 0..<n where lb[i] != 0 {
                let x = i % w
                if (x > 0 && lb[i - 1] == 0) || (x < w - 1 && lb[i + 1] == 0)
                    || (i >= w && lb[i - w] == 0) || (i < n - w && lb[i + w] == 0) {
                    frontier.append(Int32(i))
                }
            }
            for _ in 0..<reach where !frontier.isEmpty {
                var grown: [Int32] = []
                grown.reserveCapacity(frontier.count)
                for f in frontier {
                    let i = Int(f)
                    let x = i % w
                    let l = lb[i]
                    if x > 0, lb[i - 1] == 0 { lb[i - 1] = l; grown.append(Int32(i - 1)) }
                    if x < w - 1, lb[i + 1] == 0 { lb[i + 1] = l; grown.append(Int32(i + 1)) }
                    if i >= w, lb[i - w] == 0 { lb[i - w] = l; grown.append(Int32(i - w)) }
                    if i < n - w, lb[i + w] == 0 { lb[i + w] = l; grown.append(Int32(i + w)) }
                }
                frontier = grown
            }
        }

        // 5. Box and size of each area.
        let map = RegionMap(width: w, height: h, labels: labels)
        let count = Int(next) + 1
        var x0 = [Int32](repeating: Int32.max, count: count), y0 = x0
        var x1 = [Int32](repeating: -1, count: count), y1 = x1
        var size = [Int32](repeating: 0, count: count)
        labels.withUnsafeBufferPointer { lb in
            for y in 0..<h {
                let row = y * w
                for x in 0..<w {
                    let l = Int(lb[row + x])
                    guard l != 0 else { continue }
                    size[l] += 1
                    if Int32(x) < x0[l] { x0[l] = Int32(x) }
                    if Int32(x) > x1[l] { x1[l] = Int32(x) }
                    if Int32(y) < y0[l] { y0[l] = Int32(y) }
                    if Int32(y) > y1[l] { y1[l] = Int32(y) }
                }
            }
        }
        map.minX = x0; map.minY = y0; map.maxX = x1; map.maxY = y1; map.pixelCount = size
        return map
    }

    func label(at p: CGPoint) -> Int32 {
        let x = Int(p.x), y = Int(p.y)
        guard x >= 0, y >= 0, x < width, y < height else { return 0 }
        return labels[y * width + x]
    }

    /// The area under a finger. On a thick black part it looks around a little.
    func area(at p: CGPoint, search: Int = 30) -> Int32 {
        let l = label(at: p)
        if l != 0 { return l }
        let cx = Int(p.x), cy = Int(p.y)
        for r in stride(from: 3, through: search, by: 3) {
            for d in stride(from: -r, through: r, by: 3) {
                for (x, y) in [(cx + d, cy - r), (cx + d, cy + r), (cx - r, cy + d), (cx + r, cy + d)] {
                    guard x >= 0, y >= 0, x < width, y < height else { continue }
                    let found = labels[y * width + x]
                    if found != 0 { return found }
                }
            }
        }
        return 0
    }

    func bounds(of label: Int32) -> CGRect {
        let l = Int(label)
        guard l > 0, l < pixelCount.count, pixelCount[l] > 0 else { return .null }
        return CGRect(x: Int(minX[l]), y: Int(minY[l]),
                      width: Int(maxX[l] - minX[l]) + 1, height: Int(maxY[l] - minY[l]) + 1)
    }

    /// A clip mask of one area for the paint context. The paint context is flipped,
    /// so mask row k holds canvas row (maxY - k).
    func mask(for label: Int32) -> (rect: CGRect, image: CGImage)? {
        if let c = cached, c.label == label { return (c.rect, c.image) }
        let rect = bounds(of: label)
        guard !rect.isNull else { return nil }
        let bx = Int(rect.minX), bw = Int(rect.width), bh = Int(rect.height), bottom = Int(rect.maxY) - 1
        var data = Data(count: bw * bh)
        data.withUnsafeMutableBytes { raw in
            guard let dst = raw.bindMemory(to: UInt8.self).baseAddress else { return }
            labels.withUnsafeBufferPointer { lb in
                for k in 0..<bh {
                    let src = (bottom - k) * width + bx
                    let row = k * bw
                    for x in 0..<bw { dst[row + x] = lb[src + x] == label ? 255 : 0 }
                }
            }
        }
        guard let provider = CGDataProvider(data: data as CFData),
              let image = CGImage(width: bw, height: bh, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: bw,
                                  space: CGColorSpaceCreateDeviceGray(),
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { return nil }
        cached = (label, rect, image)
        return (rect, image)
    }

    // MARK: Dot game

    /// Dots for the dot game: corners of the outer edge of the biggest drawn shape,
    /// starting at its top and going clockwise. Empty if the sheet has no usable shape.
    func outlineDots(count: Int, minGap: CGFloat) -> [CGPoint] {
        let w = width, h = height, n = w * h
        guard count >= 3 else { return [] }

        // 1. Background: the most common area number along the sheet border.
        var tally: [Int32: Int] = [:]
        for x in stride(from: 0, to: w, by: 8) {
            tally[labels[x], default: 0] += 1
            tally[labels[(h - 1) * w + x], default: 0] += 1
        }
        for y in stride(from: 0, to: h, by: 8) {
            tally[labels[y * w], default: 0] += 1
            tally[labels[y * w + w - 1], default: 0] += 1
        }
        guard let bg = tally.max(by: { $0.value < $1.value })?.key else { return [] }

        // 2. The biggest piece of drawing (everything that is not background).
        var piece = [Int32](repeating: 0, count: n)
        var best: Int32 = 0, bestSize = 0, next: Int32 = 0
        var stack: [Int32] = []
        labels.withUnsafeBufferPointer { lb in
            piece.withUnsafeMutableBufferPointer { pc in
                for start in 0..<n where lb[start] != bg && pc[start] == 0 {
                    next += 1
                    var size = 0
                    pc[start] = next
                    stack.append(Int32(start))
                    while let top = stack.popLast() {
                        let i = Int(top)
                        size += 1
                        let x = i % w
                        if x > 0, lb[i - 1] != bg, pc[i - 1] == 0 { pc[i - 1] = next; stack.append(Int32(i - 1)) }
                        if x < w - 1, lb[i + 1] != bg, pc[i + 1] == 0 { pc[i + 1] = next; stack.append(Int32(i + 1)) }
                        if i >= w, lb[i - w] != bg, pc[i - w] == 0 { pc[i - w] = next; stack.append(Int32(i - w)) }
                        if i < n - w, lb[i + w] != bg, pc[i + w] == 0 { pc[i + w] = next; stack.append(Int32(i + w)) }
                    }
                    if size > bestSize { bestSize = size; best = next }
                }
            }
        }
        guard best != 0, bestSize > 2000 else { return [] }

        // 3. Walk around its outer edge (Moore neighbour tracing), clockwise from the top.
        func isIn(_ x: Int, _ y: Int) -> Bool { x >= 0 && y >= 0 && x < w && y < h && piece[y * w + x] == best }
        guard let first = piece.firstIndex(of: best) else { return [] }
        let dirs: [(Int, Int)] = [(-1, 0), (-1, -1), (0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1)]
        let sx = first % w, sy = first / w
        var cx = sx, cy = sy, back = 0, steps = 0
        var edge: [CGPoint] = [CGPoint(x: cx, y: cy)]
        repeat {
            var moved = false
            for k in 1...8 {
                let d = (back + k) % 8
                let nx = cx + dirs[d].0, ny = cy + dirs[d].1
                guard isIn(nx, ny) else { continue }
                let pd = (back + k - 1) % 8
                let px = cx + dirs[pd].0, py = cy + dirs[pd].1
                cx = nx
                cy = ny
                back = dirs.firstIndex { $0.0 == px - cx && $0.1 == py - cy } ?? 0
                edge.append(CGPoint(x: cx, y: cy))
                moved = true
                break
            }
            steps += 1
            if !moved { break }
        } while !(cx == sx && cy == sy) && steps < 4 * n
        if edge.count > 1, edge.last == edge.first { edge.removeLast() }
        guard edge.count > count * 4 else { return [] }

        // 4. Keep the corners: simplify the edge until about `count` points are left.
        func distance(_ p: CGPoint, _ a: CGPoint, _ b: CGPoint) -> CGFloat {
            let dx = b.x - a.x, dy = b.y - a.y
            let len2 = dx * dx + dy * dy
            guard len2 > 0 else { return hypot(p.x - a.x, p.y - a.y) }
            let t = min(max(((p.x - a.x) * dx + (p.y - a.y) * dy) / len2, 0), 1)
            return hypot(p.x - (a.x + dx * t), p.y - (a.y + dy * t))
        }
        let ring = edge + [edge[0]]
        let far = (1..<edge.count).max { hypot(edge[$0].x - edge[0].x, edge[$0].y - edge[0].y)
                                        < hypot(edge[$1].x - edge[0].x, edge[$1].y - edge[0].y) } ?? edge.count / 2
        func simplify(_ eps: CGFloat) -> [Int] {
            var keep = [Bool](repeating: false, count: ring.count)
            keep[0] = true
            keep[far] = true
            var ranges = [(0, far), (far, ring.count - 1)]
            while let range = ranges.popLast() {
                let (a, b) = range
                guard b - a > 1 else { continue }
                var worst = 0.0 as CGFloat, at = -1
                for i in (a + 1)..<b {
                    let d = distance(ring[i], ring[a], ring[b])
                    if d > worst { worst = d; at = i }
                }
                if at >= 0, worst > eps {
                    keep[at] = true
                    ranges.append((a, at))
                    ranges.append((at, b))
                }
            }
            return (0..<edge.count).filter { keep[$0] }
        }
        var lo: CGFloat = 0.5, hi: CGFloat = 600
        for _ in 0..<24 {
            let mid = (lo + hi) / 2
            if simplify(mid).count > count { lo = mid } else { hi = mid }
        }
        var picked = simplify(hi)

        // 5. Dots must not touch: drop ones too close to the one before.
        var spaced: [Int] = []
        for i in picked {
            if let last = spaced.last, hypot(edge[i].x - edge[last].x, edge[i].y - edge[last].y) < minGap { continue }
            spaced.append(i)
        }
        if spaced.count > 1, let last = spaced.last,
           hypot(edge[last].x - edge[0].x, edge[last].y - edge[0].y) < minGap { spaced.removeLast() }
        picked = spaced

        // 6. Too few: add dots in the middle of the longest stretches of edge.
        while picked.count < count {
            var longest = 0, at = -1
            for k in picked.indices {
                let a = picked[k], b = k + 1 < picked.count ? picked[k + 1] : picked[0] + edge.count
                if b - a > longest { longest = b - a; at = k }
            }
            guard at >= 0 else { break }
            let mid = (picked[at] + longest / 2) % edge.count
            let a = edge[picked[at]], m = edge[mid]
            let b = edge[at + 1 < picked.count ? picked[at + 1] : picked[0]]
            if hypot(m.x - a.x, m.y - a.y) < minGap || hypot(m.x - b.x, m.y - b.y) < minGap { break }
            picked.insert(mid, at: at + 1)
            if mid < picked[at] { picked.sort() }
        }
        return picked.count >= 3 ? picked.map { edge[$0] } : []
    }

    /// Random points inside one area, for glitter twinkles.
    func randomPoints(in label: Int32, count: Int) -> [CGPoint] {
        let rect = bounds(of: label)
        guard !rect.isNull, count > 0 else { return [] }
        var points: [CGPoint] = []
        var tries = 0
        while points.count < count && tries < count * 30 {
            tries += 1
            let p = CGPoint(x: CGFloat.random(in: rect.minX..<rect.maxX), y: CGFloat.random(in: rect.minY..<rect.maxY))
            if self.label(at: p) == label { points.append(p) }
        }
        return points
    }
}
