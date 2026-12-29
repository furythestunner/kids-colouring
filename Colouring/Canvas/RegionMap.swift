import CoreGraphics
import Foundation

/// The closed areas of a sheet, found from its black line art.
/// Tap fill paints a whole area; assisted colouring keeps a stroke inside the area it started in.
///
/// Every pixel gets an area number (0 = none). Line pixels join the nearest area, up to `reach`
/// pixels deep, so paint goes under the soft edge of the lines and leaves no white rim.
/// Very tiny areas join their neighbours (see `tinyShare`).
final class RegionMap {
    let width: Int
    let height: Int
    private var labels: [Int32]
    private var minX: [Int32] = [], minY: [Int32] = [], maxX: [Int32] = [], maxY: [Int32] = []
    private(set) var pixelCount: [Int32] = []
    /// Pixels of each area before it grew into the lines.
    private var openCount: [Int] = []
    private var cached: (label: Int32, rect: CGRect, image: CGImage)?

    private init(width: Int, height: Int, labels: [Int32]) {
        self.width = width
        self.height = height
        self.labels = labels
    }

    /// An open area smaller than 1/`tinyShare` of the sheet (about 32 x 32 px on a 2048 x 1536 sheet)
    /// joins its neighbours: a finger cannot hit it. The white of an eye (`MapColour.eye`) never joins.
    static let tinyShare = 3000

    /// Touching areas with the same real colour in the sheet's colour map join into one, when each is
    /// smaller than 1/`sameColourShare` of the sheet. A lock of hair, a braid piece or a cuff then fills
    /// with one tap. Big areas (the dress, the background) never join.
    static let sameColourShare = 33

    /// Slow (a few hundred ms on the iPad): call off the main thread.
    /// `sameColour`: the sheet's colour map (points as fractions of the sheet); nil or empty joins nothing.
    /// `forPicture`: the areas are for a finished picture (puzzle, memory, scratch), not for a finger. No
    /// very small area joins its neighbours then; `colouredPicture` gives each one a single colour.
    static func build(lineArt: CGImage, reach: Int = 8, barrier: CGImage? = nil,
                      sameColour: [MapColour]? = nil, forPicture: Bool = false) -> RegionMap? {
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
            // The sheet's invisible barrier counts as a line for the areas only.
            if let barrier {
                ctx.setBlendMode(.darken)
                ctx.draw(barrier, in: CGRect(x: 0, y: 0, width: w, height: h))
            }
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

        // 3. Number the open areas (4-connected flood fill), counting each area's pixels.
        var labels = [Int32](repeating: 0, count: n)
        var next: Int32 = 0
        var openSize: [Int] = [0]
        var stack: [Int32] = []
        stack.reserveCapacity(1 << 16)
        wide.withUnsafeBufferPointer { wl in
            labels.withUnsafeMutableBufferPointer { lb in
                for start in 0..<n where wl[start] == 0 && lb[start] == 0 {
                    next += 1
                    var count = 0
                    lb[start] = next
                    stack.append(Int32(start))
                    while let top = stack.popLast() {
                        count += 1
                        let i = Int(top)
                        let x = i % w
                        if x > 0, wl[i - 1] == 0, lb[i - 1] == 0 { lb[i - 1] = next; stack.append(Int32(i - 1)) }
                        if x < w - 1, wl[i + 1] == 0, lb[i + 1] == 0 { lb[i + 1] = next; stack.append(Int32(i + 1)) }
                        if i >= w, wl[i - w] == 0, lb[i - w] == 0 { lb[i - w] = next; stack.append(Int32(i - w)) }
                        if i < n - w, wl[i + w] == 0, lb[i + w] == 0 { lb[i + w] = next; stack.append(Int32(i + w)) }
                    }
                    openSize.append(count)
                }
            }
        }
        wide = []
        guard next > 0 else { return nil }

        // 3b. Very tiny areas (gaps in a jewel, ice patterns) are too small for a finger.
        // They lose their own number here and join the neighbours that grow into them in step 4.
        // A sheet with no area above the limit keeps all its areas.
        let tinyLimit = n / tinyShare
        let mergeTiny = !forPicture && openSize.dropFirst().contains { $0 >= tinyLimit }
        var tiny = [Bool](repeating: false, count: n)
        var ownLabel: [Int32] = []
        if mergeTiny {
            ownLabel = labels
            // Marked as big enough, so the loop below leaves them alone.
            for entry in sameColour ?? [] where entry.eye == true {
                guard let (x, y) = mapPixel(for: entry, width: w, height: h) else { continue }
                let l = Int(labels[y * w + x])
                if l != 0 { openSize[l] = max(openSize[l], tinyLimit) }
            }
            labels.withUnsafeMutableBufferPointer { lb in
                for i in 0..<n where lb[i] != 0 && openSize[Int(lb[i])] < tinyLimit {
                    lb[i] = 0
                    tiny[i] = true
                }
            }
        }

        // 4. Grow the areas into the lines, one pixel ring at a time; then on into the tiny
        // areas until they are full.
        labels.withUnsafeMutableBufferPointer { lb in
            var frontier: [Int32] = []
            for i in 0..<n where lb[i] != 0 {
                let x = i % w
                if (x > 0 && lb[i - 1] == 0) || (x < w - 1 && lb[i + 1] == 0)
                    || (i >= w && lb[i - w] == 0) || (i < n - w && lb[i + w] == 0) {
                    frontier.append(Int32(i))
                }
            }
            var ring = 0
            while !frontier.isEmpty {
                let onlyTiny = ring >= reach
                var grown: [Int32] = []
                grown.reserveCapacity(frontier.count)
                for f in frontier {
                    let i = Int(f)
                    let x = i % w
                    let l = lb[i]
                    if x > 0, lb[i - 1] == 0, !onlyTiny || tiny[i - 1] { lb[i - 1] = l; grown.append(Int32(i - 1)) }
                    if x < w - 1, lb[i + 1] == 0, !onlyTiny || tiny[i + 1] { lb[i + 1] = l; grown.append(Int32(i + 1)) }
                    if i >= w, lb[i - w] == 0, !onlyTiny || tiny[i - w] { lb[i - w] = l; grown.append(Int32(i - w)) }
                    if i < n - w, lb[i + w] == 0, !onlyTiny || tiny[i + w] { lb[i + w] = l; grown.append(Int32(i + w)) }
                }
                frontier = grown
                ring += 1
            }
            // A tiny area no neighbour reached (closed in by a very thick line) keeps its own label.
            if mergeTiny {
                for i in 0..<n where tiny[i] && lb[i] == 0 { lb[i] = ownLabel[i] }
            }
        }

        // 4b. Touching areas of the same real colour join (hair locks, braid pieces).
        if let sameColour, !sameColour.isEmpty {
            joinSameColour(&labels, width: w, height: h, count: Int(next), colours: sameColour)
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
        map.minX = x0; map.minY = y0; map.maxX = x1; map.maxY = y1; map.pixelCount = size; map.openCount = openSize
        return map
    }

    /// Joins touching areas that the colour map paints in the same colour, when both are small
    /// (see `sameColourShare`). The areas must already have grown into the lines, so touching areas
    /// meet along the line between them.
    /// Converts normalized colour-map coordinates into valid pixel coordinates, rejecting NaN/Inf/out-of-range.
    static func mapPixel(for entry: MapColour, width w: Int, height h: Int) -> (x: Int, y: Int)? {
        guard entry.at.count == 2, w > 0, h > 0,
              entry.at[0].isFinite, entry.at[1].isFinite,
              (0..<1).contains(entry.at[0]), (0..<1).contains(entry.at[1]) else { return nil }
        let x = Int(entry.at[0] * Double(w)), y = Int(entry.at[1] * Double(h))
        guard x >= 0, y >= 0, x < w, y < h else { return nil }
        return (x, y)
    }

    private static func joinSameColour(_ labels: inout [Int32], width w: Int, height h: Int, count: Int,
                                       colours: [MapColour]) {
        let n = w * h
        // The colour of each area: the first map point that lands in it wins.
        var hexOf = [UInt32?](repeating: nil, count: count + 1)
        // The white of an eye never joins white fur or clothes, also when another point lies in it.
        var isEye = [Bool](repeating: false, count: count + 1)
        for entry in colours where entry.eye == true {
            if let (x, y) = mapPixel(for: entry, width: w, height: h) { isEye[Int(labels[y * w + x])] = true }
        }
        for entry in colours {
            guard let hex = UInt32(entry.hex, radix: 16),
                  let (x, y) = mapPixel(for: entry, width: w, height: h) else { continue }
            let l = Int(labels[y * w + x])
            if l != 0, !isEye[l], hexOf[l] == nil { hexOf[l] = hex }
        }
        var size = [Int](repeating: 0, count: count + 1)
        let limit = n / sameColourShare
        var parent = Array(0...count)
        func root(_ a: Int) -> Int {
            var a = a
            while parent[a] != a { parent[a] = parent[parent[a]]; a = parent[a] }
            return a
        }
        var joined = false
        // Plain buffers and one cheap compare per pixel: the sheet has millions of pixels, and almost every
        // neighbour pair is the same area (a debug build on the simulator made the old loop slow).
        labels.withUnsafeBufferPointer { lab in
            for i in 0..<n where lab[i] != 0 { size[Int(lab[i])] += 1 }
            hexOf.withUnsafeBufferPointer { hex in
                func consider(_ p: Int32, _ q: Int32) {
                    let a = Int(p), b = Int(q)
                    guard let ha = hex[a], let hb = hex[b], ha == hb else { return }
                    let ra = root(a), rb = root(b)
                    guard ra != rb, size[ra] + size[rb] < limit else { return }
                    parent[ra] = rb
                    size[rb] += size[ra]
                    joined = true
                }
                for y in 0..<h {
                    let row = y * w
                    for x in 0..<w {
                        let l = lab[row + x]
                        if l == 0 { continue }
                        if x + 1 < w {
                            let r = lab[row + x + 1]
                            if r != l, r != 0 { consider(l, r) }
                        }
                        if y + 1 < h {
                            let d = lab[row + w + x]
                            if d != l, d != 0 { consider(l, d) }
                        }
                    }
                }
            }
        }
        guard joined else { return }
        for i in 0..<n where labels[i] != 0 { labels[i] = Int32(root(Int(labels[i]))) }
    }

#if DEBUG
    /// UI tests (-test.barrier YES): white, with one black line across the middle of the sheet.
    static func testBarrier(width: Int, height: Int) -> CGImage? {
        guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceGray(),
                                  bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        ctx.setFillColor(gray: 1, alpha: 1)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        ctx.setFillColor(gray: 0, alpha: 1)
        ctx.fill(CGRect(x: 0, y: height / 2 - 4, width: width, height: 8))
        return ctx.makeImage()
    }
#endif

    /// The sheet in the character's real colours: every area gets the colour of the first map point inside it
    /// (white when it has none), and the sheet's lines go on top. nil when the map paints no area.
    /// A very small area without a point takes the colour it touches most, so it never shows two colours.
    /// Last come the circles of very small irises (`MapColour.iris`).
    /// `paper`: a colour for the paper around the drawing (nil: white).
    func colouredPicture(lineArt: CGImage, colours: [MapColour], paper: UInt32? = nil) -> CGImage? {
        let w = width, h = height, n = w * h
        var hexOf = [UInt32?](repeating: nil, count: pixelCount.count + 1)
        var any = false
        for entry in colours where entry.iris == nil {
            guard let hex = UInt32(entry.hex, radix: 16),
                  let (x, y) = Self.mapPixel(for: entry, width: w, height: h) else { continue }
            let l = Int(labels[y * w + x])
            if l != 0, l < hexOf.count, hexOf[l] == nil { hexOf[l] = hex; any = true }
        }
        guard any else { return nil }
        colourSmallAreas(&hexOf)
        if let paper, let bg = backgroundLabel(), bg != 0, Int(bg) < hexOf.count { hexOf[Int(bg)] = paper }
        var rgba = [UInt8](repeating: 255, count: n * 4)
        func paint(_ i: Int, _ hex: UInt32) {
            rgba[i * 4] = UInt8((hex >> 16) & 255)
            rgba[i * 4 + 1] = UInt8((hex >> 8) & 255)
            rgba[i * 4 + 2] = UInt8(hex & 255)
        }
        for i in 0..<n {
            let l = Int(labels[i])
            guard l != 0, l < hexOf.count, let hex = hexOf[l] else { continue }
            paint(i, hex)
        }
        for entry in colours {
            guard let share = entry.iris, share > 0, share < 0.1, let hex = UInt32(entry.hex, radix: 16),
                  let (cx, cy) = Self.mapPixel(for: entry, width: w, height: h) else { continue }
            let r: Double = share * Double(w)
            let box = Int(r.rounded(.up))
            let small: Int = n / Self.tinyShare
            for y in max(0, cy - box)...min(h - 1, cy + box) {
                let dy = Double(y - cy)
                for x in max(0, cx - box)...min(w - 1, cx + box) {
                    let dx = Double(x - cx)
                    guard dx * dx + dy * dy <= r * r else { continue }
                    // Only inside the eye: the face around it is a big area.
                    let i: Int = y * w + x
                    let l = Int(labels[i])
                    if l < openCount.count, openCount[l] < small { paint(i, hex) }
                }
            }
        }
        return rgba.withUnsafeMutableBytes { raw -> CGImage? in
            guard let ctx = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8,
                                      bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            ctx.setBlendMode(.multiply)
            ctx.draw(lineArt, in: CGRect(x: 0, y: 0, width: w, height: h))
            return ctx.makeImage()
        }
    }

    /// Gives each very small unnamed area the colour of the named neighbour it touches most. The paper around the
    /// drawing has no colour here, so it never runs into the hair.
    private func colourSmallAreas(_ hexOf: inout [UInt32?]) {
        let w = width, h = height, limit = w * h / Self.tinyShare
        let background = Int(backgroundLabel() ?? 0)
        let small = openCount.indices.map { $0 != 0 && $0 != background && hexOf[$0] == nil && openCount[$0] < limit }
        guard small.contains(true) else { return }
        var touching: [Int: [UInt32: Int]] = [:]
        labels.withUnsafeBufferPointer { lab in
            func consider(_ a: Int, _ b: Int) {
                guard a != b, a != 0, b != 0, b != background, small[a], let hex = hexOf[b] else { return }
                touching[a, default: [:]][hex, default: 0] += 1
            }
            for y in 0..<h {
                let row = y * w
                for x in 0..<w {
                    let l = Int(lab[row + x])
                    if x + 1 < w {
                        let r = Int(lab[row + x + 1])
                        if r != l { consider(l, r); consider(r, l) }
                    }
                    if y + 1 < h {
                        let d = Int(lab[row + w + x])
                        if d != l { consider(l, d); consider(d, l) }
                    }
                }
            }
        }
        for (area, hexes) in touching {
            // The same picture every time: on a tie the lower colour number wins.
            hexOf[area] = hexes.max { ($0.value, $1.key) < ($1.value, $0.key) }?.key
        }
    }

    func label(at p: CGPoint) -> Int32 {
        let x = Int(p.x), y = Int(p.y)
        guard x >= 0, y >= 0, x < width, y < height else { return 0 }
        return labels[y * width + x]
    }

    /// The area under a finger. On a thick black part, or in an area it may not take (`closed`), it looks around a little.
    func area(at p: CGPoint, search: Int = 30, closed: Set<Int32> = []) -> Int32 {
        let l = label(at: p)
        if l != 0, !closed.contains(l) { return l }
        let cx = Int(p.x), cy = Int(p.y)
        for r in stride(from: 3, through: search, by: 3) {
            for d in stride(from: -r, through: r, by: 3) {
                for (x, y) in [(cx + d, cy - r), (cx + d, cy + r), (cx - r, cy + d), (cx + r, cy + d)] {
                    guard x >= 0, y >= 0, x < width, y < height else { continue }
                    let found = labels[y * width + x]
                    if found != 0, !closed.contains(found) { return found }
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

    /// A grey veil over the whole sheet with holes where `open` areas are (colour by number: only the
    /// areas of the picked number stay bright). Half size, to be quick; the layer scales it up.
    /// Memory row 0 is the top, so it can be a layer's contents. Safe to call off the main thread.
    func veilImage(open: Set<Int32>, alpha: UInt8 = 200) -> CGImage? {
        let n = width * height
        guard n > 0, labels.count == n else { return nil }
        let w = width / 2, h = height / 2
        guard w > 0, h > 0 else { return nil }
        let count = pixelCount.count
        var isOpen = [Bool](repeating: false, count: max(count, 1))
        for l in open where Int(l) >= 0 && Int(l) < count { isOpen[Int(l)] = true }
        // A clear mid grey (Balázs, 2026-12-23: the old light one was hard to tell from white), premultiplied:
        // each channel is value * alpha / 255.
        let channel = { (value: UInt32) -> UInt32 in value * UInt32(alpha) / 255 }
        let veil = channel(140) | channel(136) << 8 | channel(142) << 16 | UInt32(alpha) << 24
        var data = Data(count: w * h * 4)
        let width = self.width
        labels.withUnsafeBufferPointer { lb in
            isOpen.withUnsafeBufferPointer { open in
                data.withUnsafeMutableBytes { raw in
                    guard let out = raw.bindMemory(to: UInt32.self).baseAddress else { return }
                    for y in 0..<h {
                        let src = y * 2 * width, dst = y * w
                        for x in 0..<w {
                            let l = Int(lb[src + x * 2])
                            if l < 0 || l >= open.count || !open[l] { out[dst + x] = veil }
                        }
                    }
                }
            }
        }
        guard let provider = CGDataProvider(data: data as CFData) else { return nil }
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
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

    // MARK: Colour by number

    /// One numbered area: where its digit goes, and how much room the digit has (canvas pixels).
    struct NumberSpot {
        let label: Int32
        let point: CGPoint
        let room: CGFloat
    }

    /// Areas big enough for a digit, without the paper around the drawing. Each gets its most open
    /// spot: the sample point that is furthest from the area's edge in the 4 directions.
    /// Biggest areas first, at most `limit`.
    /// `withPaper`: the area along the sheet's border gets a digit too (hidden pictures have no paper).
    /// `labels` limits the search to these areas; `minPixels` (nil: width*height/1200) is the smallest area.
    func numberSpots(minRoom: CGFloat = 36, limit: Int = 24,
                     labels only: Set<Int32>? = nil, minPixels: Int32? = nil,
                     withPaper: Bool = false) -> [NumberSpot] {
        guard pixelCount.count > 1 else { return [] }
        let bg = withPaper ? nil : backgroundLabel()
        let minPixels = minPixels ?? Int32(width * height / 1200)
        var spots: [NumberSpot] = []
        labels.withUnsafeBufferPointer { lb in
            for l in 1..<pixelCount.count where pixelCount[l] >= minPixels && Int32(l) != bg {
                let label = Int32(l)
                if let only, !only.contains(label) { continue }
                let box = bounds(of: label)
                guard !box.isNull else { continue }
                var best: (CGPoint, CGFloat)?
                let steps = 14
                for sy in 1..<steps {
                    let y = Int(box.minY + box.height * CGFloat(sy) / CGFloat(steps))
                    for sx in 1..<steps {
                        let x = Int(box.minX + box.width * CGFloat(sx) / CGFloat(steps))
                        guard x >= 0, y >= 0, x < width, y < height, lb[y * width + x] == label else { continue }
                        let room = CGFloat(clearance(lb, x: x, y: y, label: label, limit: 160))
                        if room > (best?.1 ?? 0) { best = (CGPoint(x: x, y: y), room) }
                    }
                }
                // Thin or curved areas (ear rings, slivers) can slip between the coarse samples: look closer.
                if best == nil || best!.1 < minRoom {
                    let probe = max(2, Int((box.width * box.height / 6000).squareRoot()))
                    var y = Int(box.minY)
                    while y <= Int(box.maxY) {
                        var x = Int(box.minX)
                        while x <= Int(box.maxX) {
                            if x >= 0, y >= 0, x < width, y < height, lb[y * width + x] == label {
                                let room = CGFloat(clearance(lb, x: x, y: y, label: label, limit: 48))
                                if room > (best?.1 ?? 0) { best = (CGPoint(x: x, y: y), room) }
                            }
                            x += probe
                        }
                        y += probe
                    }
                }
                if let best, best.1 >= minRoom {
                    spots.append(NumberSpot(label: label, point: best.0, room: best.1))
                }
            }
        }
        spots.sort { pixelCount[Int($0.label)] > pixelCount[Int($1.label)] }
        return Array(spots.prefix(limit))
    }

    /// Steps from a point to the area's edge, the shortest of left, right, up, down and the 4 diagonals.
    private func clearance(_ lb: UnsafeBufferPointer<Int32>, x: Int, y: Int, label: Int32, limit: Int) -> Int {
        let dirs = [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)]
        var shortest = limit
        for (dx, dy) in dirs {
            var k = 1
            while k < shortest {
                let xx = x + dx * k, yy = y + dy * k
                if xx < 0 || yy < 0 || xx >= width || yy >= height || lb[yy * width + xx] != label { break }
                k += 1
            }
            shortest = min(shortest, k)
        }
        return shortest
    }

    // MARK: Dot game

    /// Dots for the dot game: corners of the outer edge of the biggest drawn shape,
    /// starting at its top and going clockwise. Empty if the sheet has no usable shape.
    func outlineDots(count: Int, minGap: CGFloat) -> [CGPoint] {
        let w = width, h = height, n = w * h
        guard count >= 3 else { return [] }

        // 1. Background: the most common area number along the sheet border.
        guard let bg = backgroundLabel() else { return [] }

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
        let edge = traceEdge(startX: first % w, startY: first / w, maxSteps: 4 * n, isIn: isIn)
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

    /// The areas that lie mostly outside a figure: the paper and the things beside it. `figure`: 1 = figure, w x h pixels
    /// for the whole sheet.
    func areas(outside figure: [UInt8], _ w: Int, _ h: Int) -> Set<Int32> {
        var all = [Int](repeating: 0, count: pixelCount.count), inside = all
        for y in 0..<h {
            for x in 0..<w {
                let l = Int(labels[(y * height / h) * width + x * width / w])
                guard l != 0, all.indices.contains(l) else { continue }
                all[l] += 1
                inside[l] += Int(figure[y * w + x])
            }
        }
        return Set(all.indices.filter { all[$0] > 0 && inside[$0] * 2 < all[$0] }.map { Int32($0) })
    }

    /// The most common area number along the sheet border: the paper around the drawing.
    func backgroundLabel() -> Int32? {
        let w = width, h = height
        var tally: [Int32: Int] = [:]
        for x in stride(from: 0, to: w, by: 8) {
            tally[labels[x], default: 0] += 1
            tally[labels[(h - 1) * w + x], default: 0] += 1
        }
        for y in stride(from: 0, to: h, by: 8) {
            tally[labels[y * w], default: 0] += 1
            tally[labels[y * w + w - 1], default: 0] += 1
        }
        return tally.max(by: { $0.value < $1.value })?.key
    }

    /// Walks around the outer edge of a shape (Moore neighbour tracing), clockwise.
    /// The start must be the shape's first pixel in reading order (top row, leftmost).
    private func traceEdge(startX sx: Int, startY sy: Int, maxSteps: Int, isIn: (Int, Int) -> Bool) -> [CGPoint] {
        let dirs: [(Int, Int)] = [(-1, 0), (-1, -1), (0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1)]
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
        } while !(cx == sx && cy == sy) && steps < maxSteps
        if edge.count > 1, edge.last == edge.first { edge.removeLast() }
        return edge
    }

    // MARK: Body-part dot game

    /// The parts of a picture for the body-part dot game, in drawing order.
    struct BodyParts {
        /// Outer edge of each part, along the middle of its line, clockwise from its top.
        let outlines: [[CGPoint]]
        /// Closed areas of at least 0.05% of the sheet. Many areas mean a busy picture.
        let areaCount: Int
        /// Simple enough for the game: at least 2 parts and at most 16 areas.
        var isSimple: Bool { outlines.count >= 2 && areaCount <= 16 }
    }

    /// Splits the picture into its closed areas and puts them in drawing order: first the highest big
    /// part (usually the head), then always a neighbour of what is drawn, the highest first (ears, then body).
    /// Small pieces and pieces inside another piece (eyes, wheel hubs, a belly) are left out.
    /// Slow (it walks the whole sheet): call off the main thread.
    func bodyParts(maxParts: Int = 8) -> BodyParts {
        let w = width, h = height, n = w * h
        let none = BodyParts(outlines: [], areaCount: 0)
        guard pixelCount.count > 1, let bg = backgroundLabel() else { return none }

        // 1. Candidates: areas of at least 0.25% of the sheet that do not touch its border.
        var areaCount = 0
        var cand: [Int32] = []
        for li in 1..<pixelCount.count where Int32(li) != bg {
            let size = Int(pixelCount[li])
            if size * 2000 >= n { areaCount += 1 }
            guard size * 400 >= n else { continue }
            if minX[li] == 0 || minY[li] == 0 || Int(maxX[li]) == w - 1 || Int(maxY[li]) == h - 1 { continue }
            cand.append(Int32(li))
        }

        // 2. Drop pieces that sit inside a bigger piece.
        func sample(_ l: Int32) -> (x: Int, y: Int)? {
            let li = Int(l)
            let y0 = Int(minY[li]), y1 = Int(maxY[li]), x0 = Int(minX[li]), x1 = Int(maxX[li])
            for y in y0...y1 {
                let row = y * w
                for x in x0...x1 where labels[row + x] == l { return (x, y) }
            }
            return nil
        }
        var nested = Set<Int32>()
        for a in cand {
            let ai = Int(a)
            let box = bounds(of: a)
            let inner = cand.filter { b in
                b != a && pixelCount[Int(b)] < pixelCount[ai] && box.contains(bounds(of: b))
            }
            guard !inner.isEmpty else { continue }
            // Flood the box from its rim over everything that is not area a: what is left over is inside a.
            let x0 = Int(minX[ai]), y0 = Int(minY[ai])
            let bw = Int(maxX[ai]) - x0 + 1, bh = Int(maxY[ai]) - y0 + 1
            var outside = [Bool](repeating: false, count: bw * bh)
            var stack: [Int] = []
            func push(_ x: Int, _ y: Int) {
                let k = y * bw + x
                if !outside[k], labels[(y0 + y) * w + x0 + x] != a {
                    outside[k] = true
                    stack.append(k)
                }
            }
            for x in 0..<bw { push(x, 0); push(x, bh - 1) }
            for y in 0..<bh { push(0, y); push(bw - 1, y) }
            while let k = stack.popLast() {
                let x = k % bw, y = k / bw
                if x > 0 { push(x - 1, y) }
                if x < bw - 1 { push(x + 1, y) }
                if y > 0 { push(x, y - 1) }
                if y < bh - 1 { push(x, y + 1) }
            }
            for b in inner {
                guard let p = sample(b) else { continue }
                let x = p.x - x0, y = p.y - y0
                if x >= 0, y >= 0, x < bw, y < bh, !outside[y * bw + x] { nested.insert(b) }
            }
        }
        cand.removeAll { nested.contains($0) }

        // 3. Keep the biggest parts: at least 3% of the biggest one, at most maxParts.
        guard let biggest = cand.map({ Int(pixelCount[Int($0)]) }).max() else {
            return BodyParts(outlines: [], areaCount: areaCount)
        }
        cand = cand.filter { Int(pixelCount[Int($0)]) * 100 >= biggest * 3 }
        cand = Array(cand.sorted { pixelCount[Int($0)] > pixelCount[Int($1)] }.prefix(maxParts))

        // 4. Order: the highest big part first, then neighbours, the highest first.
        var centreY: [Int32: CGFloat] = [:]
        for l in cand {
            let li = Int(l)
            var sum = 0, count = 0
            for y in Int(minY[li])...Int(maxY[li]) {
                let row = y * w
                for x in Int(minX[li])...Int(maxX[li]) where labels[row + x] == l {
                    sum += y
                    count += 1
                }
            }
            centreY[l] = CGFloat(sum) / CGFloat(max(count, 1))
        }
        let big = cand.filter { Int(pixelCount[Int($0)]) * 5 >= biggest }
        guard let first = big.min(by: { centreY[$0, default: 0] < centreY[$1, default: 0] }) else {
            return BodyParts(outlines: [], areaCount: areaCount)
        }
        var order = [first]
        var left = cand.filter { $0 != first }
        let pad = 0.02 * CGFloat(max(w, h))
        while !left.isEmpty {
            let touching = left.filter { l in
                order.contains { bounds(of: $0).insetBy(dx: -pad, dy: -pad).intersects(bounds(of: l)) }
            }
            let pool = touching.isEmpty ? left : touching
            guard let pick = pool.min(by: { centreY[$0, default: 0] < centreY[$1, default: 0] }) else { break }
            order.append(pick)
            left.removeAll { $0 == pick }
        }

        // 5. The outer edge of each part, from its top.
        let outlines = order.compactMap { l -> [CGPoint]? in
            guard let start = sample(l) else { return nil }
            let edge = traceEdge(startX: start.x, startY: start.y, maxSteps: 4 * n) { x, y in
                x >= 0 && y >= 0 && x < w && y < h && labels[y * w + x] == l
            }
            return edge.count >= 24 ? edge : nil
        }
        return BodyParts(outlines: outlines, areaCount: areaCount)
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
