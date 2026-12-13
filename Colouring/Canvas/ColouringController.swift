import SwiftUI
import UIKit

/// Holds one open picture: the canvas, the tool and colour choice, and autosave.
@MainActor
final class ColouringController: ObservableObject {
    @Published var tool: Tool = .crayon { didSet { toolChanged() } }
    @Published private(set) var colourIndex: Int = 0
    @Published var showColours = false
    @Published var showStickers = false
    @Published private(set) var sticker: String = Stickers.all[0]
    @Published private(set) var canUndo = false
    @Published var askClear = false
    /// The party after the green "done" button; nil when none is playing.
    @Published private(set) var celebration: Celebration?
    @Published private(set) var zoomed = false
    /// True while the dots are not joined yet: the tools stay hidden.
    @Published private(set) var dotsActive = false
    @Published var brushSize: BrushSize =
        BrushSize(rawValue: UserDefaults.standard.object(forKey: "brush.size") as? Int ?? 1) ?? .medium {
        didSet {
            canvas.widthScale = brushSize.scale
            UserDefaults.standard.set(brushSize.rawValue, forKey: "brush.size")
        }
    }

    let canvas: CanvasView
    let mode: GameMode
    private var meta: ArtworkMeta
    private let lineArt: CGImage
    private weak var store: ArtworkStore?
    private var hasChanges = false
    private var saveTask: Task<Void, Never>?
    private var lastColourTool: Tool = .crayon

    var colour: Color { Palette.colors[colourIndex] }

    init?(ref: ColouringRef, library: ThemeLibrary, store: ArtworkStore) {
        var paint: CGImage?
        let meta: ArtworkMeta
        switch ref {
        case .new(let themeID, let sheetID, let mode):
            meta = ArtworkMeta(id: UUID(), themeID: themeID, sheetID: sheetID, mode: mode,
                               created: Date(), updated: Date(), stickers: [], glitter: [])
        case .existing(let id):
            guard let found = store.meta(id) else { return nil }
            meta = found
            paint = store.loadPaint(id)
        }
        // A new dot picture starts with the game; a saved one is already joined.
        var dotCount = 0
        var partsGame = false
        if case .new = ref, meta.mode == .dots {
            dotCount = min(max(UserDefaults.standard.object(forKey: "dots.count") as? Int ?? 10, 5), 40)
        }
        if case .new = ref, meta.mode == .parts { partsGame = true }
        guard let theme = library.theme(id: meta.themeID),
              let sheet = theme.sheet(id: meta.sheetID),
              let line = UIImage(contentsOfFile: theme.url(for: sheet.image).path)?.cgImage,
              let canvas = CanvasView(lineArt: line, paint: paint, glitter: meta.glitter, stickers: meta.stickers,
                                      mode: meta.mode, dotCount: dotCount, partsGame: partsGame)
        else { return nil }

        self.meta = meta
        self.lineArt = line
        self.store = store
        self.canvas = canvas
        self.mode = meta.mode
        tool = meta.mode.startTool
        lastColourTool = tool
        canvas.tool = tool
        canvas.color = Palette.uiColors[colourIndex]
        canvas.widthScale = brushSize.scale
        canvas.stickerEmoji = sticker
        canvas.onChange = { [weak self] in self?.changed() }
        canvas.onZoomChange = { [weak self] in self?.zoomed = $0 }
        dotsActive = canvas.dotsActive
        canvas.onDotsFinished = { [weak self] in self?.dotsActive = false }
    }

    private func toolChanged() {
        Sound.tap.play()
        canvas.tool = tool
        if tool.usesColour { lastColourTool = tool }
        showStickers = tool == .sticker
        showColours = false
    }

    func nextBrushSize() {
        Sound.tap.play()
        brushSize = brushSize.next
    }

    func toggleColours() {
        Sound.tap.play()
        showStickers = false
        showColours.toggle()
    }

    func pickColour(_ index: Int) {
        Sound.colour.play()
        colourIndex = index
        canvas.color = Palette.uiColors[index]
        showColours = false
        if !tool.usesColour { tool = lastColourTool }
    }

    func pickSticker(_ emoji: String) {
        Sound.tap.play()
        sticker = emoji
        canvas.stickerEmoji = emoji
        showStickers = false
    }

    func closePanels() {
        showColours = false
        showStickers = false
    }

    func undo() {
        guard canvas.canUndo else { return }
        Sound.undo.play()
        canvas.undo()
    }

    func resetZoom() { canvas.resetZoom() }

    func clearAll() {
        Sound.clear.play()
        askClear = false
        canvas.clearAll()
    }

    /// Green check: the picture is done. Saves it and starts a random party; after it the picture closes.
    func finish() {
        closePanels()
        saveNow()
        celebration = Celebration.random()
        Sound.fanfare.play()
    }

    /// Ends the party once (a tap and the timer may both ask). True when this call ended it.
    @discardableResult
    func endCelebration(_ id: UUID) -> Bool {
        guard celebration?.id == id else { return false }
        celebration = nil
        return true
    }

    private func changed() {
        hasChanges = true
        canUndo = canvas.canUndo
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    /// Saves only when something changed, so an untouched new sheet never reaches the gallery.
    func saveNow() {
        saveTask?.cancel()
        guard hasChanges, let store, let paint = canvas.paintCopy() else { return }
        hasChanges = false
        meta.updated = Date()
        meta.stickers = canvas.stickers
        meta.glitter = canvas.glitterFlat
        store.save(meta: meta, paint: paint, lineArt: lineArt)
    }
}
