import SwiftUI

/// One figure on a background. `x`: its middle, as a share of the width. `y`: its feet, as a share of the height above
/// the tray. `height`: in points on an iPad with a 768 point short side. So a turned iPad shows the same scene.
struct SceneFigure: Codable, Identifiable, Hashable {
    var id = UUID()
    /// The id of a finished drawing, or a picture that is always in the tray ("mascot_cat", "scene_tree").
    let art: String
    var x: Double
    var y: Double
    var height: Double
    var flipped = false
}

/// The three backgrounds, each with its own figures, and what is selected. Kept on the iPad.
@MainActor final class StickerSceneModel: ObservableObject {
    static let backgrounds: [(name: String, label: String)] = [("forest", "Erdő"), ("sea", "Tenger"), ("room", "Szoba")]
    /// A finished scene is saved as a drawing on blank paper with this sheet id. It is no figure for the next scene.
    static let sheetID = "scene"
    /// Always in the tray (Balázs, 2026-12-23). First, so she finds them without scrolling. With the height they start with.
    static let always: [(art: String, height: Double)] = [("mascot_cat", 230), ("mascot_princess", 230), ("scene_tree", 330), ("scene_house", 310), ("scene_flower", 130)]
    /// What the tray and its margins take from the bottom.
    static let trayZone: CGFloat = 138
    static let most = 20

    @Published private(set) var background: Int
    @Published private(set) var scenes: [[SceneFigure]]
    @Published var selected: UUID?
    /// The party: the figures dance.
    @Published var dancing = false
    /// The whole pictures of the figures on this background.
    @Published private(set) var images: [String: UIImage] = [:]
    /// What the tray offers: the mascots and the objects, then the finished drawings, newest first.
    @Published private(set) var tray: [String] = []

    private var jobs: [String: FigureCut.Job] = [:]
    private var solid: [String: [Bool]] = [:]
    private var loading: Set<String> = []

    private static let scenesKey = "scene.figures", backgroundKey = "scene.background", savedKey = "scene.saved"

    init() {
        let kept = UserDefaults.standard.data(forKey: Self.scenesKey)
            .flatMap { try? JSONDecoder().decode([[SceneFigure]].self, from: $0) } ?? []
        scenes = Self.backgrounds.indices.map { $0 < kept.count ? kept[$0] : [] }
        background = min(max(UserDefaults.standard.integer(forKey: Self.backgroundKey), 0), Self.backgrounds.count - 1)
    }

    private static func isAlways(_ art: String) -> Bool { always.contains { $0.art == art } }

    var figures: [SceneFigure] { scenes[background] }

    func start(store: ArtworkStore, library: ThemeLibrary) {
        let arts = store.doneArtworks.filter { $0.sheetID != Self.sheetID && $0.sheetID != DressPicture.sheetID }
        jobs = [:]
        var offer = Self.always.map(\.art)
        for art in arts {
            guard let job = FigureCut.job(art, store: store, library: library) else { continue }
            jobs[art.id.uuidString] = job
            offer.append(art.id.uuidString)
        }
        tray = offer
        // A deleted drawing leaves the scenes too. One whose theme is off the iPad only does not show.
        let known = Set(store.artworks.map(\.id.uuidString) + Self.always.map(\.art))
        for i in scenes.indices { scenes[i].removeAll { !known.contains($0.art) } }
        images = [:]
        loadImages()
    }

    // MARK: Pictures

    /// The cut picture of a figure; for the tray it is made small by the cell.
    func picture(_ art: String) async -> UIImage? {
        if Self.isAlways(art) { return UIImage(named: art) }
        guard let job = jobs[art] else { return nil }
        return await FigureCut.picture(job)
    }

    private func loadImages() {
        let needed = Set(figures.map(\.art))
        for art in images.keys where !needed.contains(art) { images[art] = nil }
        for art in needed where images[art] == nil && !loading.contains(art) {
            loading.insert(art)
            Task {
                let image = await picture(art)
                loading.remove(art)
                if let image, figures.contains(where: { $0.art == art }) { images[art] = image }
            }
        }
    }

    /// Is there something of the figure at this point (shares of its box)? The empty corners do not count.
    func isSolid(_ art: String, _ u: CGFloat, _ v: CGFloat) -> Bool {
        guard let image = images[art] else { return false }
        let n = 48
        if solid[art] == nil {
            var alpha = [UInt8](repeating: 0, count: n * n)
            alpha.withUnsafeMutableBytes { raw in
                guard let picture = image.cgImage,
                      let ctx = CGContext(data: raw.baseAddress, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n,
                                          space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)
                else { return }
                ctx.draw(picture, in: CGRect(x: 0, y: 0, width: n, height: n))
            }
            solid[art] = alpha.map { $0 > 30 }
        }
        let x = Int(u * CGFloat(n)), y = Int(v * CGFloat(n))
        guard x >= 0, y >= 0, x < n, y < n else { return false }
        return solid[art]?[y * n + x] ?? false
    }

    // MARK: Places

    static func scale(_ size: CGSize) -> CGFloat { min(size.width, size.height) / 768 }

    /// The box of a figure on a screen of this size; nil until its picture is there.
    func frame(_ figure: SceneFigure, in size: CGSize) -> CGRect? {
        guard let image = images[figure.art], image.size.height > 0 else { return nil }
        let h = CGFloat(figure.height) * Self.scale(size), w = h * image.size.width / image.size.height
        return CGRect(x: CGFloat(figure.x) * size.width - w / 2, y: CGFloat(figure.y) * (size.height - Self.trayZone) - h, width: w, height: h)
    }

    private func limited(_ height: Double, _ art: String) -> Double {
        guard let image = images[art], image.size.height > 0 else { return height }
        let wide = max(1, Double(image.size.width / image.size.height))
        return min(max(height, 84 / wide), 560 / wide)
    }

    // MARK: Changes

    func show(_ n: Int) {
        guard n != background, scenes.indices.contains(n) else { return }
        selected = nil
        background = n
        UserDefaults.standard.set(n, forKey: Self.backgroundKey)
        loadImages()
    }

    private func change(_ id: UUID, _ edit: (inout SceneFigure) -> Void) {
        guard let i = scenes[background].firstIndex(where: { $0.id == id }) else { return }
        edit(&scenes[background][i])
    }

    /// Puts a figure on the background with its middle at `point`. `image`: the picture of the tray, shown until the big one is there.
    @discardableResult
    func add(_ art: String, image: UIImage, at point: CGPoint, in size: CGSize) -> UUID {
        if scenes[background].count >= Self.most { scenes[background].removeFirst() }
        if images[art] == nil { images[art] = image }
        let wide = Double(image.size.width / max(1, image.size.height))
        let start = Self.always.first { $0.art == art }?.height ?? 230
        let height = wide > 1 ? start / wide : start
        let feet = point.y + CGFloat(height) * Self.scale(size) / 2
        let figure = SceneFigure(art: art, x: Double(point.x / size.width), y: Double(feet / (size.height - Self.trayZone)), height: height)
        scenes[background].append(figure)
        selected = figure.id
        // The big picture replaces the small one of the tray.
        Task {
            if let big = await picture(art), figures.contains(where: { $0.art == art }) { images[art] = big }
        }
        return figure.id
    }

    /// Free places for figures that were only tapped in the tray.
    func nextPlace(in size: CGSize) -> CGPoint {
        let n = figures.count
        return CGPoint(x: size.width * (0.3 + 0.17 * CGFloat(n % 4)), y: (size.height - Self.trayZone) * (0.72 - 0.05 * CGFloat(n % 3)))
    }

    func bringToFront(_ id: UUID) {
        guard let i = scenes[background].firstIndex(where: { $0.id == id }), i != scenes[background].count - 1 else { return }
        scenes[background].append(scenes[background].remove(at: i))
    }

    func move(_ id: UUID, to feet: CGPoint, in size: CGSize) {
        change(id) {
            $0.x = Double(min(max(feet.x, 20), size.width - 20) / size.width)
            $0.y = Double(feet.y / (size.height - Self.trayZone))
        }
    }

    /// Scales around the middle of the figure (two fingers).
    func setHeight(_ id: UUID, _ height: Double, in size: CGSize) {
        change(id) {
            let new = limited(height, $0.art)
            $0.y += (new - $0.height) / 2 * Double(Self.scale(size) / (size.height - Self.trayZone))
            $0.height = new
        }
    }

    /// The buttons: the feet stay where they are, unless the smaller figure would be behind the tray.
    func resize(_ id: UUID, by factor: Double, in size: CGSize) {
        change(id) { $0.height = limited($0.height * factor, $0.art) }
        settle(id, in: size)
    }

    func flip(_ id: UUID) {
        change(id) { $0.flipped.toggle() }
        save()
    }

    func remove(_ id: UUID) {
        scenes[background].removeAll { $0.id == id }
        if selected == id { selected = nil }
        save()
    }

    /// Empties this background; the other two keep their figures.
    func clear() {
        scenes[background] = []
        selected = nil
        save()
    }

    /// After a drag: the figure must stay in reach of a finger.
    func settle(_ id: UUID, in size: CGSize) {
        guard let figure = figures.first(where: { $0.id == id }) else { return }
        let tall = figure.height * Double(Self.scale(size) / (size.height - Self.trayZone))
        change(id) { $0.y = min(max($0.y, 0.1 + tall / 2), max(1, 0.85 + tall / 2)) }
        save()
    }

    func save() {
        if let data = try? JSONEncoder().encode(scenes) { UserDefaults.standard.set(data, forKey: Self.scenesKey) }
    }

    // MARK: Done

    /// Every figure that can show has its picture (one whose theme is off the iPad cannot).
    var ready: Bool {
        !figures.isEmpty && figures.allSatisfy { images[$0.art] != nil || (jobs[$0.art] == nil && !Self.isAlways($0.art)) }
    }

    /// Saves the scene among the finished drawings. The same scene is saved only once, unless that picture was deleted.
    func keepPicture(in store: ArtworkStore) {
        let mark = "\(background)|" + figures.map { "\(jobs[$0.art]?.key ?? $0.art),\($0.x),\($0.y),\($0.height),\($0.flipped)" }.joined(separator: "|")
        let last = UserDefaults.standard.stringArray(forKey: Self.savedKey) ?? []
        if last.count == 2, last[0] == mark, let id = UUID(uuidString: last[1]), store.meta(id) != nil { return }
        guard let paint = render() else { return }
        let now = Date()
        let meta = ArtworkMeta(id: UUID(), themeID: BlankPaper.themeID, sheetID: Self.sheetID, mode: .free, created: now, updated: now,
                               stickers: [], glitter: [], paper: 0xFFFFFF, finished: true)
        store.save(meta: meta, paint: paint, lineArt: BlankPaper.lineArt) { ok in
            if ok { UserDefaults.standard.set([mark, meta.id.uuidString], forKey: Self.savedKey) }
        }
        StickerBook.add(ArtworkMeta.doneSticker(meta.id)) // it stays in Kész rajzok when she paints on it later
    }

    /// The scene as a picture of the size of a sheet, always lying.
    private func render() -> CGImage? {
        let paper = BlankPaper.lineArt, size = CGSize(width: 1024, height: 768)
        let format = UIGraphicsImageRendererFormat()
        format.scale = CGFloat(paper.width) / size.width
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            UIImage(named: "scene_\(Self.backgrounds[background].name)_land")?.draw(in: CGRect(origin: .zero, size: size))
            for figure in figures {
                guard let image = images[figure.art], let box = frame(figure, in: size) else { continue }
                ctx.cgContext.saveGState()
                if figure.flipped {
                    ctx.cgContext.translateBy(x: 2 * box.midX, y: 0)
                    ctx.cgContext.scaleBy(x: -1, y: 1)
                }
                image.draw(in: box)
                ctx.cgContext.restoreGState()
            }
        }.cgImage
    }
}
