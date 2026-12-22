import UIKit

struct StickerItem: Codable, Hashable {
    var emoji: String
    var x: Double
    var y: Double
    var size: Double
}

struct ArtworkMeta: Codable, Identifiable, Hashable {
    let id: UUID
    let themeID: String
    let sheetID: String
    var mode: GameMode
    let created: Date
    var updated: Date
    var stickers: [StickerItem]
    /// Glitter twinkle positions, flat x,y pairs in canvas pixels.
    var glitter: [Float]
    /// Blank paper only: the paper colour (missing for sheets with line art, which are white).
    var paper: UInt32? = nil
    /// true after the green "done", false while she still works on it. Missing on pictures from before 2026-12-22.
    var finished: Bool? = nil

    /// She still works on it. Older pictures have no mark, but the green "done" left a sticker for them.
    var unfinished: Bool { !(finished ?? StickerBook.items.contains("art:\(id.uuidString)")) }
}

/// Saves each picture in Documents/Artworks/<id>/: meta.json, paint.png, thumb.jpg.
final class ArtworkStore: ObservableObject {
    @Published private(set) var artworks: [ArtworkMeta] = []

    let root: URL
    private let queue = DispatchQueue(label: "hu.family.colouring.save", qos: .userInitiated)
    private var pendingDeletes: Set<UUID> = []

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        root = docs.appendingPathComponent("Artworks", isDirectory: true)
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        reload()
    }

    func folder(_ id: UUID) -> URL { root.appendingPathComponent(id.uuidString, isDirectory: true) }
    func thumbURL(_ id: UUID) -> URL { folder(id).appendingPathComponent("thumb.jpg") }
    func paintURL(_ id: UUID) -> URL { folder(id).appendingPathComponent("paint.png") }
    func metaURL(_ id: UUID) -> URL { folder(id).appendingPathComponent("meta.json") }

    func reload() {
        let dirs = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        let decoder = JSONDecoder()
        let metas = dirs.compactMap { dir -> ArtworkMeta? in
            guard let data = try? Data(contentsOf: dir.appendingPathComponent("meta.json")),
                  let meta = try? decoder.decode(ArtworkMeta.self, from: data),
                  !pendingDeletes.contains(meta.id) else { return nil }
            return meta
        }
        artworks = metas.sorted { $0.updated > $1.updated }
    }

    func meta(_ id: UUID) -> ArtworkMeta? { artworks.first { $0.id == id } }

    func loadPaint(_ id: UUID) -> CGImage? {
        UIImage(contentsOfFile: paintURL(id).path)?.cgImage
    }

    /// Deletes pictures for good. Runs on the save queue, so a save still in progress finishes first.
    func delete(_ ids: Set<UUID>) {
        pendingDeletes.formUnion(ids)
        artworks.removeAll { ids.contains($0.id) }
        queue.async { [weak self] in
            guard let self else { return }
            for id in ids { try? FileManager.default.removeItem(at: self.folder(id)) }
            DispatchQueue.main.async {
                self.pendingDeletes.subtract(ids)
                self.reload()
            }
        }
    }

    /// Writes the files on a background queue, then refreshes the list and reports success or failure.
    func save(meta: ArtworkMeta, paint: CGImage, lineArt: CGImage, onDone: ((Bool) -> Void)? = nil) {
        queue.async { [weak self] in
            guard let self else { return }
            var ok = false
            do {
                let dir = self.folder(meta.id)
                try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                // No picture data: count it as failed, so the next save tries again.
                guard let png = UIImage(cgImage: paint).pngData() else { throw CocoaError(.fileWriteUnknown) }
                try png.write(to: self.paintURL(meta.id), options: .atomic)
                let thumb = Composer.composite(paint: paint, lineArt: lineArt, stickers: meta.stickers, maxSide: 520,
                                               paper: meta.paper)
                if let jpg = thumb.jpegData(compressionQuality: 0.85) {
                    try jpg.write(to: self.thumbURL(meta.id), options: .atomic)
                }
                let data = try JSONEncoder().encode(meta)
                try data.write(to: self.metaURL(meta.id), options: .atomic)
                ok = true
            } catch {
                ok = false
            }
            DispatchQueue.main.async {
                if ok { self.reload() }
                onDone?(ok)
            }
        }
    }
}

/// Builds a flat picture: white paper, paint, line art, stickers.
enum Composer {
    static func composite(paint: CGImage?, lineArt: CGImage, stickers: [StickerItem], maxSide: CGFloat,
                          paper: UInt32? = nil) -> UIImage {
        let w = CGFloat(lineArt.width), h = CGFloat(lineArt.height)
        let largest = max(w, h)
        guard largest > 0 else { return UIImage() }
        let scale = min(1, maxSide / largest)
        let size = CGSize(width: (w * scale).rounded(), height: (h * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let rect = CGRect(origin: .zero, size: size)
            (paper.map { UIColor(hex: $0) } ?? UIColor.white).setFill()
            ctx.fill(rect)
            if let paint { UIImage(cgImage: paint).draw(in: rect) }
            UIImage(cgImage: lineArt).draw(in: rect)
            for s in stickers {
                let side = CGFloat(s.size) * scale
                let r = CGRect(x: CGFloat(s.x) * scale - side / 2, y: CGFloat(s.y) * scale - side / 2,
                               width: side, height: side)
                SparkleArt.emojiImage(s.emoji).draw(in: r)
            }
        }
    }
}
