import SwiftUI

/// How one sheet of the Víz theme lives in the water.
struct SeaAnimal {
    enum Move { case fish, paddle, float, walk, sit }

    let sheet: String
    let label: String
    /// The way it looks on the sheet: 1 = right, -1 = left, 0 = at the child. So nobody swims backwards.
    let face: CGFloat
    let move: Move
    /// The longer side, in points on a screen with a 768 point short side.
    let size: CGFloat
    /// The mouth under the middle, as a share of the height.
    var mouth: CGFloat = 0.04

    var low: Bool { move == .walk || move == .sit }

    static let themeID = "viz"
    /// In the order of the tray. The other sheets of the theme (shell, lighthouse, gull, ship, swan) do not swim.
    static let all = [
        SeaAnimal(sheet: "viz-01-hal", label: "Hal", face: -1, move: .fish, size: 190),
        SeaAnimal(sheet: "viz-10-gombahal", label: "Gömbhal", face: -1, move: .fish, size: 180),
        SeaAnimal(sheet: "viz-11-bohochal", label: "Bohóchal", face: 1, move: .fish, size: 175),
        SeaAnimal(sheet: "viz-15b-capa", label: "Cápa", face: -1, move: .fish, size: 255, mouth: 0.2),
        SeaAnimal(sheet: "viz-02b-teknos", label: "Teknős", face: 1, move: .paddle, size: 215, mouth: -0.15),
        SeaAnimal(sheet: "viz-05b-polip", label: "Polip", face: 0, move: .float, size: 215, mouth: 0),
        SeaAnimal(sheet: "viz-07-medusza", label: "Medúza", face: 0, move: .float, size: 200, mouth: 0),
        SeaAnimal(sheet: "viz-06b-csikohal", label: "Csikóhal", face: 1, move: .float, size: 195, mouth: -0.12),
        SeaAnimal(sheet: "viz-03-rak", label: "Rák", face: 0, move: .walk, size: 165, mouth: 0.2),
        SeaAnimal(sheet: "viz-04b-tengericsillag", label: "Tengeri csillag", face: 0, move: .sit, size: 135),
    ]
    static let bySheet = Dictionary(uniqueKeysWithValues: all.map { ($0.sheet, $0) })
    /// Who swims, still white, while none of her own is in the water: the tank is never empty.
    static let firstWhite = ["viz-01-hal", "viz-02b-teknos", "viz-05b-polip"]
}

/// Which of her sea animals are in the water. Kept on the iPad.
@MainActor final class AquariumModel: ObservableObject {
    static let most = 12
    private static let wetKey = "aquarium.wet", seenKey = "aquarium.seen", goneKey = "aquarium.gone"

    struct Drawing: Identifiable, Equatable {
        let id: String
        let animal: SeaAnimal
        let job: FigureCut.Job
        static func == (a: Drawing, b: Drawing) -> Bool { a.job.key == b.job.key }
    }

    /// Her finished sea animals, newest first.
    @Published private(set) var drawings: [Drawing] = []
    /// The ids in the water, the oldest guest first.
    @Published private(set) var wet: [String] = []

    let scene = AquariumScene()
    private var loading: Set<String> = []
    /// Drawings whose picture could not be cut, so they do not count as being in the water.
    private var broken: Set<String> = []
    private var white: [(id: String, animal: SeaAnimal, job: FigureCut.Job)] = []
    private var hasOwn: Bool { wet.contains { !broken.contains($0) } }

    init() {
        scene.onBin = { [weak self] id in self?.remove(id) }
    }

    /// Called when the screen shows, and again when a picture is saved meanwhile.
    func start(store: ArtworkStore, library: ThemeLibrary) {
        // Without the theme nothing can be shown, and nothing may be forgotten.
        guard let theme = library.theme(id: SeaAnimal.themeID) else { return }
        white = SeaAnimal.firstWhite.compactMap { id in
            guard let sheet = theme.sheet(id: id), let animal = SeaAnimal.bySheet[id] else { return nil }
            return ("white:" + id, animal, FigureCut.blank(sheet, of: theme))
        }
        broken = []
        let gone = Set(UserDefaults.standard.stringArray(forKey: Self.goneKey) ?? [])
        drawings = store.doneArtworks.compactMap { art in
            guard art.themeID == SeaAnimal.themeID, let animal = SeaAnimal.bySheet[art.sheetID],
                  var job = FigureCut.job(art, store: store, library: library) else { return nil }
            job.alone = true
            if gone.contains(job.key) { return nil }
            return Drawing(id: art.id.uuidString, animal: animal, job: job)
        }
        let ids = drawings.map(\.id), defaults = UserDefaults.standard
        let seen = defaults.stringArray(forKey: Self.seenKey)
        var fresh: [String] = []
        if let seen {
            wet = (defaults.stringArray(forKey: Self.wetKey) ?? []).filter(ids.contains)
            fresh = ids.reversed().filter { !seen.contains($0) }
            wet += fresh
        } else {
            wet = ids.reversed() // the first visit: everything she has finished so far
        }
        wet = Array(wet.suffix(Self.most))
        defaults.set(ids, forKey: Self.seenKey)
        save()

        if wet.isEmpty {
            scene.keep(only: Set(white.map(\.id)))
            showWhite(drop: false)
        } else {
            scene.keep(only: Set(wet))
            for (n, id) in wet.enumerated() {
                guard let drawing = drawings.first(where: { $0.id == id }) else { continue }
                // New ones drop in one after the other.
                bringIn(id, drawing.animal, drawing.job, drop: fresh.contains(id), delay: fresh.contains(id) ? 0.5 + Double(n % 4) * 0.7 : 0)
            }
        }
    }

    private func showWhite(drop: Bool) {
        for (n, one) in white.enumerated() {
            bringIn(one.id, one.animal, one.job, drop: drop, delay: drop ? 0.5 + Double(n) * 0.7 : 0)
        }
    }

    /// Cuts the picture (kept after the first time), then lets the animal in, or changes its picture.
    private func bringIn(_ id: String, _ animal: SeaAnimal, _ job: FigureCut.Job, drop: Bool, delay: Double) {
        guard !scene.has(id, key: job.key), !loading.contains(id) else { return }
        loading.insert(id)
        Task {
            let image = await FigureCut.picture(job)
            if delay > 0 { try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000)) }
            loading.remove(id)
            // Saved again meanwhile: the newer picture.
            if let now = drawings.first(where: { $0.id == id }), now.job.key != job.key, wet.contains(id) {
                return bringIn(id, animal, now.job, drop: drop, delay: 0)
            }
            let isWhite = id.hasPrefix("white:")
            guard let image else {
                if !isWhite {
                    broken.insert(id)
                    if !hasOwn { showWhite(drop: false) }
                }
                return
            }
            guard isWhite ? !hasOwn : wet.contains(id) else { return }
            scene.put(id, key: job.key, animal: animal, image: image, drop: drop)
        }
    }

    /// A tap in the tray: into the water, or out of it.
    func toggle(_ drawing: Drawing) {
        if wet.contains(drawing.id) {
            wet.removeAll { $0 == drawing.id }
            scene.leave(drawing.id)
            if !hasOwn { showWhite(drop: true) }
        } else {
            broken.remove(drawing.id)
            for one in white { scene.leave(one.id) }
            wet.append(drawing.id)
            while wet.count > Self.most { scene.leave(wet.removeFirst()) }
            bringIn(drawing.id, drawing.animal, drawing.job, drop: true, delay: 0)
        }
        save()
    }

    /// Dropped on the bin: it leaves the water and the tray for good. The drawing stays in Kész rajzok; when she paints on it
    /// again and finishes it, it has a new key, so it comes back.
    private func remove(_ id: String) {
        guard let drawing = drawings.first(where: { $0.id == id }) else { return }
        let defaults = UserDefaults.standard
        defaults.set((defaults.stringArray(forKey: Self.goneKey) ?? []).filter { !$0.hasPrefix(id) } + [drawing.job.key], forKey: Self.goneKey)
        drawings.removeAll { $0.id == id }
        wet.removeAll { $0 == id }
        defaults.set(drawings.map(\.id), forKey: Self.seenKey)
        save()
        if !hasOwn { showWhite(drop: true) }
    }

    private func save() { UserDefaults.standard.set(wet, forKey: Self.wetKey) }
}
