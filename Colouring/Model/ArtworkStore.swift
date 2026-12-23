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
    /// true: colour by number with few colours on big areas (`EasyNumbers`), so it goes on that way. Missing: the full game.
    var easy: Bool? = nil

    /// The sticker of the green "done". It stays when she paints on a finished picture, so that one keeps its place in
    /// Kész rajzok while it is also on the "Folytasd" card.
    static func doneSticker(_ id: UUID) -> String { "art:\(id.uuidString)" }

    /// She still works on it. Older pictures have no mark, but the green "done" left a sticker for them.
    var unfinished: Bool { !(finished ?? StickerBook.items.contains(Self.doneSticker(id))) }
}

/// Saves each picture in Documents/Artworks/<id>/: meta.json, paint.png, thumb.jpg.
final class ArtworkStore: ObservableObject {
    @Published private(set) var artworks: [ArtworkMeta] = []

    let root: URL
    private let queue = DispatchQueue(label: "hu.family.colouring.save", qos: .userInitiated)
    private var pendingDeletes: Set<UUID> = []
    /// Pictures whose files are being written. Opened again meanwhile, a picture comes from here: the old file would
    /// lose the last strokes.
    private var writing: [UUID: (meta: ArtworkMeta, paint: CGImage)] = [:]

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

    /// The green "done" leaves a sticker since the evening of 2026-12-13. For pictures from before that (one more day for
    /// the update to reach the iPad) nobody can tell if they were done, so they stay in Kész rajzok.
    private static let stickerStart = Date(timeIntervalSince1970: 1_797_289_200)

    /// Kész rajzok: only the pictures that got the green "done", newest first. The older ones without it go to the bin
    /// too (Balázs, 2026-12-23).
    var doneArtworks: [ArtworkMeta] {
        let stickers = Set(StickerBook.items)
        return artworks.filter { $0.finished == true || $0.created < Self.stickerStart || stickers.contains(ArtworkMeta.doneSticker($0.id)) }
    }

    /// The "Folytasd" card: the newest picture she still works on (and whose sheet is still on the iPad).
    func continued(in library: ThemeLibrary) -> ArtworkMeta? {
        artworks.first { $0.unfinished && Self.hasSheet($0, in: library) }
    }

    /// Without its sheet (the theme is off the iPad) a picture cannot be opened.
    static func hasSheet(_ art: ArtworkMeta, in library: ThemeLibrary) -> Bool {
        BlankPaper.paper(themeID: art.themeID, sheetID: art.sheetID) != nil
            || library.theme(id: art.themeID)?.sheet(id: art.sheetID) != nil
    }

    /// The bin: every other unfinished picture. One that was finished once is never here.
    func binned(in library: ThemeLibrary) -> [ArtworkMeta] {
        let kept = Set(doneArtworks.map(\.id)), current = continued(in: library)?.id
        return artworks.filter { !kept.contains($0.id) && $0.id != current }
    }

    // MARK: The bin empties itself

    static let binDays = 7
    private static let binKey = "bin.entered"

    /// When each picture came into the bin. Counted from there, not from the last stroke: a picture that sat on the
    /// "Folytasd" card for two weeks must not vanish the moment she starts a new one.
    private static var binEntered: [String: Date] {
        get { UserDefaults.standard.dictionary(forKey: binKey) as? [String: Date] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: binKey) }
    }

    /// Days until the bin deletes this picture.
    static func binDaysLeft(_ id: UUID, now: Date = Date()) -> Int {
#if DEBUG
        if UserDefaults.standard.bool(forKey: "test.binExpired") { return 0 }
#endif
        guard let entered = binEntered[id.uuidString] else { return binDays }
        let left = Double(binDays) - now.timeIntervalSince(entered) / 86_400
        return min(binDays, max(0, Int(left.rounded(.up))))
    }

    /// Notes what came into the bin, and deletes what was in it for 7 days (Balázs, 2026-12-22).
    /// Called on the home screen only, so an open picture is never touched. A picture without its sheet has no clock:
    /// nobody can take it out, so it waits until the theme is back or the parent deletes it.
    func emptyBin(library: ThemeLibrary) {
        let binned = binned(in: library).filter { Self.hasSheet($0, in: library) }, old = Self.binEntered
        var entered: [String: Date] = [:]
        for art in binned { entered[art.id.uuidString] = old[art.id.uuidString] ?? Date() }
        if entered != old { Self.binEntered = entered }
        let expired = binned.filter { Self.binDaysLeft($0.id) == 0 }
        if !expired.isEmpty { delete(Set(expired.map(\.id))) }
    }

    /// Takes a picture out of the bin: it becomes the newest one, so it is on the "Folytasd" card.
    func takeFromBin(_ id: UUID) {
        guard let i = artworks.firstIndex(where: { $0.id == id }) else { return }
        artworks[i].updated = Date()
        let meta = artworks[i]
        artworks.sort { $0.updated > $1.updated }
        queue.async { [weak self] in
            guard let self, let data = try? JSONEncoder().encode(meta) else { return }
            try? data.write(to: self.metaURL(id), options: .atomic)
        }
    }

    func meta(_ id: UUID) -> ArtworkMeta? { writing[id]?.meta ?? artworks.first { $0.id == id } }

    func loadPaint(_ id: UUID) -> CGImage? {
        writing[id]?.paint ?? UIImage(contentsOfFile: paintURL(id).path)?.cgImage
    }

    /// Deletes pictures for good. Runs on the save queue, so a save still in progress finishes first.
    func delete(_ ids: Set<UUID>) {
        pendingDeletes.formUnion(ids)
        artworks.removeAll { ids.contains($0.id) }
        queue.async { [weak self] in
            guard let self else { return }
            for id in ids { try? FileManager.default.removeItem(at: self.folder(id)) }
            DispatchQueue.main.async { self.pendingDeletes.subtract(ids) }
        }
    }

    /// Writes the files on a background queue, then updates the list and reports success or failure.
    /// iPadOS lets the save finish when the app goes to the background meanwhile.
    @MainActor
    func save(meta: ArtworkMeta, paint: CGImage, lineArt: CGImage, onDone: ((Bool) -> Void)? = nil) {
        let hold = BackgroundHold()
        writing[meta.id] = (meta, paint)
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
                // A newer save of the same picture may wait already.
                if self.writing[meta.id]?.meta.updated == meta.updated { self.writing[meta.id] = nil }
                if ok, !self.pendingDeletes.contains(meta.id) {
                    // Only this picture changed: reading every saved picture again made the drawing stutter.
                    var list = self.artworks.filter { $0.id != meta.id }
                    list.append(meta)
                    self.artworks = list.sorted { $0.updated > $1.updated }
                }
                onDone?(ok)
                hold.end()
            }
        }
    }
}

/// Asks iPadOS for some more seconds when the app leaves the screen, until `end`.
@MainActor
private final class BackgroundHold {
    private var id = UIBackgroundTaskIdentifier.invalid

    init() {
        id = UIApplication.shared.beginBackgroundTask(withName: "save") { [weak self] in
            MainActor.assumeIsolated { self?.end() }
        }
    }

    func end() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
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
