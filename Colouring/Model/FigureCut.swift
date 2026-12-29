import UIKit

/// Cuts the figure out of a coloured picture: the paper around it goes, and it gets a white rim like a sticker.
/// Used by the sticker scene and the aquarium. The pictures are cut once and kept in the Caches folder.
enum FigureCut {
    /// What is needed to cut one finished drawing. Worked out on the main thread, used off it.
    struct Job {
        let key: String
        let meta: ArtworkMeta
        /// nil: the sheet as it is, still white.
        let paint: URL?
        /// The sheet's lines and its invisible barrier; nil for blank paper.
        let line: URL?
        let barrier: URL?
        /// Mosaic sheets: the same sheet without the wavy lines, which gives the outline of the figure.
        let outline: URL?
        /// Only the figure itself, nothing that stands beside it (the weeds next to the seahorse).
        var alone = false

        /// The name of the kept picture.
        var file: String { key + (alone ? "-alone" : "") + "-v1.png" }
    }

    /// A sheet nobody painted yet.
    static func blank(_ sheet: SheetInfo, of theme: Theme) -> Job {
        let now = Date()
        let meta = ArtworkMeta(id: UUID(), themeID: theme.id, sheetID: sheet.id, mode: .free, created: now, updated: now, stickers: [], glitter: [])
        return Job(key: "blank-\(sheet.id)", meta: meta, paint: nil, line: theme.url(for: sheet.image),
                   barrier: sheet.barrier.map { theme.url(for: $0) }, outline: nil, alone: true)
    }

    static func job(_ art: ArtworkMeta, store: ArtworkStore, library: ThemeLibrary) -> Job? {
        let key = "\(art.id.uuidString)-\(Int(art.updated.timeIntervalSince1970 * 1000))"
        if BlankPaper.paper(themeID: art.themeID, sheetID: art.sheetID) != nil {
            return Job(key: key, meta: art, paint: store.paintURL(art.id), line: nil, barrier: nil, outline: nil)
        }
        guard let theme = library.theme(id: art.themeID), let sheet = theme.sheet(id: art.sheetID) else { return nil }
        var outline: URL?
        if let ending = ["-rejtett-mozaik", "-mozaik"].first(where: { theme.id.hasSuffix($0) }), sheet.id.hasPrefix(theme.id + "-"),
           let plain = library.theme(id: String(theme.id.dropLast(ending.count))),
           let same = plain.sheet(id: String(sheet.id.dropFirst(theme.id.count + 1))) {
            outline = plain.url(for: same.image)
        }
        return Job(key: key, meta: art, paint: store.paintURL(art.id), line: theme.url(for: sheet.image),
                   barrier: sheet.barrier.map { theme.url(for: $0) }, outline: outline)
    }

    /// The figure, at most 640 pixels on its longer side. nil: a file is missing, or nothing is drawn on the paper.
    static func picture(_ job: Job) async -> UIImage? { await Cutter.shared.picture(job) }

    /// One at a time: a sheet needs much memory.
    private actor Cutter {
        static let shared = Cutter()
        private let folder = URL.cachesDirectory.appendingPathComponent("Figures", isDirectory: true)

        func picture(_ job: Job) -> UIImage? {
            guard !Task.isCancelled else { return nil }
            let file = folder.appendingPathComponent(job.file)
            if let kept = UIImage(contentsOfFile: file.path)?.preparingForDisplay() { return kept }
            return autoreleasepool {
                guard let image = FigureCut.cut(job) else { return nil }
                try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                removeOlder(job)
                try? image.pngData()?.write(to: file, options: .atomic)
                return image
            }
        }

        /// The cut picture of the same drawing from before she painted on it again.
        private func removeOlder(_ job: Job) {
            let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
            for name in names where name.hasPrefix(job.meta.id.uuidString) && !name.hasPrefix(job.key) {
                try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
            }
        }
    }

    // MARK: Cutting

    private static let workSide: CGFloat = 1024
    private static let resultSide: CGFloat = 640
    private static let rim = 8

    private static func cut(_ job: Job) -> UIImage? {
        func load(_ url: URL?) -> CGImage? { url.flatMap { UIImage(contentsOfFile: $0.path)?.cgImage } }
        let paint = load(job.paint)
        guard paint != nil || job.paint == nil else { return nil }
        let line: CGImage
        if job.line == nil {
            line = BlankPaper.lineArt
        } else {
            guard let sheet = load(job.line) else { return nil }
            line = sheet
        }
        let whole = Composer.composite(paint: paint, lineArt: line, stickers: job.meta.stickers, maxSide: workSide,
                                       paper: job.meta.paper)
        guard let picture = whole.cgImage else { return nil }
        let w = picture.width, h = picture.height
        guard w > 8, h > 8 else { return nil }
        let scale = CGFloat(w) / CGFloat(line.width)

        var wall = [UInt8](repeating: 0, count: w * h)
        var gray = [UInt8](repeating: 255, count: w * h)
        if job.line != nil {
            gray = grayPicture([load(job.outline) ?? line], w, h)
            let closed = grayPicture([load(job.outline) ?? line, load(job.barrier)].compactMap { $0 }, w, h)
            for i in 0..<w * h where closed[i] < 170 { wall[i] = 1 }
        }
        if job.line == nil || !job.meta.stickers.isEmpty {
            // On blank paper the paint itself is the figure; stickers count on every sheet.
            let cover = coverage(paint: job.line == nil ? paint : nil, stickers: job.meta.stickers, scale: scale, w, h)
            for i in 0..<w * h where cover[i] > 50 { wall[i] = 1 }
        }
        guard let keep = figure(wall: wall, w, h, wholeDrawing: job.line == nil, alone: job.alone) else { return nil }
        return sticker(picture: picture, gray: gray, keep: keep, w, h)
    }

    /// The figure on a sheet nobody painted yet (1 = figure), for the drawing screen: only the animal can be coloured.
    static func figureOnly(line: CGImage, barrier: CGImage?) -> (figure: [UInt8], w: Int, h: Int)? {
        let k = min(1, workSide / CGFloat(max(line.width, line.height, 1)))
        let w = Int(CGFloat(line.width) * k), h = Int(CGFloat(line.height) * k)
        guard w > 8, h > 8 else { return nil }
        let wall = grayPicture([line, barrier].compactMap { $0 }, w, h).map { $0 < 170 ? UInt8(1) : 0 }
        guard let keep = figure(wall: wall, w, h, wholeDrawing: false, alone: true) else { return nil }
        return (keep, w, h)
    }

    /// Lines on white paper, in grey. Row 0 is the top.
    private static func grayPicture(_ images: [CGImage], _ w: Int, _ h: Int) -> [UInt8] {
        var gray = [UInt8](repeating: 255, count: w * h)
        gray.withUnsafeMutableBytes { raw in
            guard let ctx = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
            let all = CGRect(x: 0, y: 0, width: w, height: h)
            ctx.interpolationQuality = .high
            ctx.setFillColor(gray: 1, alpha: 1)
            ctx.fill(all)
            for (i, image) in images.enumerated() {
                if i > 0 { ctx.setBlendMode(.darken) }
                ctx.draw(image, in: all)
            }
        }
        return gray
    }

    /// How much paint and stickers cover each pixel (0 to 255).
    private static func coverage(paint: CGImage?, stickers: [StickerItem], scale: CGFloat, _ w: Int, _ h: Int) -> [UInt8] {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let size = CGSize(width: w, height: h)
        let drawn = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            if let paint { UIImage(cgImage: paint).draw(in: CGRect(origin: .zero, size: size)) }
            for s in stickers {
                let side = CGFloat(s.size) * scale
                SparkleArt.emojiImage(s.emoji).draw(in: CGRect(x: CGFloat(s.x) * scale - side / 2, y: CGFloat(s.y) * scale - side / 2,
                                                               width: side, height: side))
            }
        }
        guard let image = drawn.cgImage else { return [UInt8](repeating: 0, count: w * h) }
        let rgba = pixels(image, w, h)
        return (0..<w * h).map { rgba[$0 * 4 + 3] }
    }

    private static func pixels(_ image: CGImage, _ w: Int, _ h: Int) -> [UInt8] {
        var rgba = [UInt8](repeating: 0, count: w * h * 4)
        rgba.withUnsafeMutableBytes { raw in
            guard let ctx = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        return rgba
    }

    /// Which pixels belong to the figure: everything the paper at the edge cannot reach, without the ground lines and
    /// without small things far away (sun, clouds). Tried on all built-in and family sheets (2026-12-23).
    /// `wholeDrawing`: blank paper, so every painted thing stays. `alone`: only the biggest piece stays.
    static func figure(wall: [UInt8], _ w: Int, _ h: Int, wholeDrawing: Bool, alone: Bool = false) -> [UInt8]? {
        var inside = [UInt8](repeating: 1, count: w * h)
        var stack: [Int] = []
        func reach(_ i: Int) { if inside[i] == 1, wall[i] == 0 { inside[i] = 0; stack.append(i) } }
        for x in 0..<w { reach(x); reach((h - 1) * w + x) }
        for y in 0..<h { reach(y * w); reach(y * w + w - 1) }
        while let i = stack.popLast() {
            let x = i % w
            if x > 0 { reach(i - 1) }
            if x < w - 1 { reach(i + 1) }
            if i >= w { reach(i - w) }
            if i < (h - 1) * w { reach(i + w) }
        }

        if !wholeDrawing { cutGroundLines(&inside, w, h) }

        let parts = pieces(inside, w, h)
        guard let biggest = parts.boxes.indices.max(by: { parts.boxes[$0].count < parts.boxes[$1].count }),
              parts.boxes[biggest].count > 60 else { return nil }
        var stays = parts.boxes.map { $0.count > 60 }
        if !wholeDrawing {
            // Near the figure, or nearly as big as the figure (two characters on one sheet).
            var main = [UInt8](repeating: 0, count: w * h)
            for i in 0..<w * h where parts.label[i] == Int32(biggest + 1) { main[i] = 1 }
            let far = distance(to: main, w, h)
            var near = [Bool](repeating: false, count: stays.count)
            for i in 0..<w * h where parts.label[i] > 0 && far[i] <= 22 * 3 { near[Int(parts.label[i]) - 1] = true }
            let limit = parts.boxes[biggest].count * 2 / 5
            for k in stays.indices { stays[k] = parts.boxes[k].count >= limit || (near[k] && stays[k]) }
        }
        if alone { for k in stays.indices { stays[k] = k == biggest } }
        for i in 0..<w * h where inside[i] == 1 && !stays[Int(parts.label[i]) - 1] { inside[i] = 0 }
        return inside
    }

    /// Takes off the long thin lines that stick out of the figure to the side: ground, hills, water.
    /// Whiskers, antennae and tails are shorter, so they stay.
    private static func cutGroundLines(_ inside: inout [UInt8], _ w: Int, _ h: Int) {
        // The thick middle of the figure: more than 6 pixels away from the paper.
        let paper = inside.map { $0 == 1 ? UInt8(0) : UInt8(1) }
        let depth = distance(to: paper, w, h)
        let core = depth.map { $0 > 6 * 3 ? UInt8(1) : UInt8(0) }
        let cores = pieces(core, w, h)
        guard let body = cores.boxes.max(by: { $0.count < $1.count }) else { return }
        let left = body.minX - 11, right = body.maxX + 11
        let low = Double(body.minY) + Double(body.maxY - body.minY) * 0.55
        let away = distance(to: core, w, h)
        var thin = [UInt8](repeating: 0, count: w * h)
        for i in 0..<w * h where inside[i] == 1 && away[i] > 11 * 3 { thin[i] = 1 }
        let lines = pieces(thin, w, h)
        let width = Double(w)
        let off = lines.boxes.map { box -> Bool in
            let long = Double(box.maxX - box.minX + 1), high = Double(box.maxY - box.minY + 1)
            let beyond = min(Double(max(0, left - box.minX) + max(0, box.maxX - right)), long)
            let middle = Double(box.minY + box.maxY) / 2
            return long > width * 0.11 && high < long * 0.75 && beyond > min(long * 0.4, width * 0.04)
                && (middle > low || long > width * 0.25)
        }
        for i in 0..<w * h where lines.label[i] > 0 && off[Int(lines.label[i]) - 1] { inside[i] = 0 }
    }

    private struct Box {
        var minX: Int, minY: Int, maxX: Int, maxY: Int
        var count = 0
    }

    /// Numbers the connected pieces (8 neighbours) from 1, with the box and the size of each.
    private static func pieces(_ mask: [UInt8], _ w: Int, _ h: Int) -> (label: [Int32], boxes: [Box]) {
        var label = [Int32](repeating: 0, count: w * h)
        var boxes: [Box] = []
        var stack: [Int] = []
        for start in 0..<w * h where mask[start] == 1 && label[start] == 0 {
            var box = Box(minX: w, minY: h, maxX: 0, maxY: 0)
            let number = Int32(boxes.count + 1)
            label[start] = number
            stack.append(start)
            while let i = stack.popLast() {
                let x = i % w, y = i / w
                box.count += 1
                box.minX = min(box.minX, x); box.maxX = max(box.maxX, x)
                box.minY = min(box.minY, y); box.maxY = max(box.maxY, y)
                for yy in max(0, y - 1)...min(h - 1, y + 1) {
                    for xx in max(0, x - 1)...min(w - 1, x + 1) {
                        let k = yy * w + xx
                        if mask[k] == 1, label[k] == 0 { label[k] = number; stack.append(k) }
                    }
                }
            }
            boxes.append(box)
        }
        return (label, boxes)
    }

    /// Distance of every pixel to the nearest marked one, times 3 (a step to the side is 3, a diagonal one 4).
    private static func distance(to mask: [UInt8], _ w: Int, _ h: Int) -> [Int32] {
        var d = mask.map { $0 == 1 ? Int32(0) : Int32(1_000_000) }
        d.withUnsafeMutableBufferPointer { p in
            for y in 0..<h {
                for x in 0..<w {
                    let i = y * w + x
                    var v = p[i]
                    if x > 0 { v = min(v, p[i - 1] + 3) }
                    if y > 0 {
                        v = min(v, p[i - w] + 3)
                        if x > 0 { v = min(v, p[i - w - 1] + 4) }
                        if x < w - 1 { v = min(v, p[i - w + 1] + 4) }
                    }
                    p[i] = v
                }
            }
            for y in stride(from: h - 1, through: 0, by: -1) {
                for x in stride(from: w - 1, through: 0, by: -1) {
                    let i = y * w + x
                    var v = p[i]
                    if x < w - 1 { v = min(v, p[i + 1] + 3) }
                    if y < h - 1 {
                        v = min(v, p[i + w] + 3)
                        if x > 0 { v = min(v, p[i + w - 1] + 4) }
                        if x < w - 1 { v = min(v, p[i + w + 1] + 4) }
                    }
                    p[i] = v
                }
            }
        }
        return d
    }

    /// The figure with its white rim, cropped and scaled down.
    private static func sticker(picture: CGImage, gray: [UInt8], keep: [UInt8], _ w: Int, _ h: Int) -> UIImage? {
        // A margin, so the rim is whole where the figure touches the edge of the sheet.
        let m = rim + 2, ww = w + 2 * m, hh = h + 2 * m
        var mask = [UInt8](repeating: 0, count: ww * hh)
        for y in 0..<h { for x in 0..<w where keep[y * w + x] == 1 { mask[(y + m) * ww + x + m] = 1 } }
        let far = distance(to: mask, ww, hh)
        let source = pixels(picture, w, h)
        var out = [UInt8](repeating: 0, count: ww * hh * 4)
        var x0 = ww, y0 = hh, x1 = -1, y1 = -1
        for y in 0..<hh {
            for x in 0..<ww {
                let i = y * ww + x
                let alpha = min(255, max(0, (Int32(rim) * 3 + 3 - far[i]) * 85)) // 1 pixel soft edge
                guard alpha > 0 else { continue }
                x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y)
                let sx = x - m, sy = y - m
                let onSheet = sx >= 0 && sy >= 0 && sx < w && sy < h
                for c in 0..<3 {
                    var value: Int32 = 255
                    if onSheet, mask[i] == 1 {
                        value = Int32(source[(sy * w + sx) * 4 + c])
                    } else if onSheet, far[i] <= 6 {
                        value = Int32(gray[sy * w + sx]) // the soft outer edge of the line
                    }
                    out[i * 4 + c] = UInt8(value * alpha / 255)
                }
                out[i * 4 + 3] = UInt8(alpha)
            }
        }
        guard x1 > x0, y1 > y0 else { return nil }
        let full = out.withUnsafeMutableBytes { raw -> CGImage? in
            CGContext(data: raw.baseAddress, width: ww, height: hh, bitsPerComponent: 8, bytesPerRow: ww * 4,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.makeImage()
        }
        guard let cropped = full?.cropping(to: CGRect(x: x0, y: y0, width: x1 - x0 + 1, height: y1 - y0 + 1)) else { return nil }
        let k = min(1, resultSide / CGFloat(max(cropped.width, cropped.height)))
        let size = CGSize(width: (CGFloat(cropped.width) * k).rounded(), height: (CGFloat(cropped.height) * k).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            ctx.cgContext.interpolationQuality = .high
            UIImage(cgImage: cropped).draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
