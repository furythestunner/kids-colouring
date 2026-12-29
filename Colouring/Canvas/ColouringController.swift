import SwiftUI
import UIKit

/// Holds one open picture: the canvas, the tool and colour choice, and autosave.
@MainActor
final class ColouringController: ObservableObject {
    @Published var tool: Tool = .crayon { didSet { toolChanged() } }
    @Published private(set) var colourIndex: Int = 0
    /// A colour picked on the gradient (nil: the swatch `colourIndex` is in use). `customPoint` is where, 0...1 each way.
    @Published private(set) var customColour: UIColor?
    @Published private(set) var customPoint: CGPoint?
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
    /// True while numbered areas are left (colour by number): numbers replace the colours.
    @Published private(set) var numbersActive = false
    @Published private(set) var numberPick = 1
    /// The colour of each number (index n - 1) and the numbers that still have an area to colour.
    @Published private(set) var numberColours: [Color] = NumberPalette.colors
    @Published private(set) var numbersLeft: [Int] = []
    /// Mirror drawing: 1 = off, 2, 4 or 6 copies. Blank paper goes up to 6, a sheet only to 2.
    @Published private(set) var mirrorFold = 1
    /// The mirror folds the button steps through: off, X2, X4, X6 on blank paper; off, X2 on a sheet.
    let mirrorSteps: [Int]
    @Published private(set) var patternIndex = 0
    /// The word card after the green check (pictures with a known word); nil when none shows.
    @Published private(set) var wordCard: Word?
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
    /// The picture is on disk (or on its way there), so it shows in the gallery.
    private var saved = false
    private var saveTask: Task<Void, Never>?
    private var lastColourTool: Tool = .crayon

    var colour: Color {
        if numbersActive, numberColours.indices.contains(numberPick - 1) { return numberColours[numberPick - 1] }
        if let customColour { return Color(uiColor: customColour) }
        return Palette.colors[colourIndex]
    }

    /// The colour the canvas draws with when no number is active.
    private var currentUIColor: UIColor { customColour ?? Palette.uiColors[colourIndex] }
    private var wordShown = false
    /// From the aquarium: no letter card and no party after "done", and the background takes no paint.
    private var quiet = false
    /// "Done" in a quiet picture: the screen steps back.
    @Published private(set) var closes = false
    private var finishedAlready = false
    /// Colour by number: every numbered area is coloured.
    private var numbersDone = false
    /// When the oldest change that is not saved yet was made.
    private var unsavedSince: Date?

    init?(ref: ColouringRef, library: ThemeLibrary, store: ArtworkStore) {
        var paint: CGImage?
        var meta: ArtworkMeta
        var startMirror = 1
        var fromAquarium = false
        switch ref {
        case .new(let themeID, let sheetID, let mode, let mirror, let quiet, let easy):
            startMirror = mirror
            fromAquarium = quiet
            meta = ArtworkMeta(id: UUID(), themeID: themeID, sheetID: sheetID, mode: mode,
                               created: Date(), updated: Date(), stickers: [], glitter: [])
            if easy { meta.easy = true }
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
        var numbersGame = false
        if meta.mode == .numbers {
            if case .new = ref { numbersGame = true } else { numbersGame = meta.unfinished } // left half way: go on
        }
        var paper = UIColor.white
        var colourMap: [MapColour]?
        var barrier: CGImage?
        var vector: URL?
        var reveal: URL?
        let lineImage: CGImage?
        if let blank = BlankPaper.paper(themeID: meta.themeID, sheetID: meta.sheetID) {
            // Blank paper: no line art, the paper has a colour.
            meta.paper = blank
            paper = UIColor(hex: blank)
            lineImage = BlankPaper.lineArt
        } else if let theme = library.theme(id: meta.themeID), let sheet = theme.sheet(id: meta.sheetID) {
            lineImage = UIImage(contentsOfFile: theme.url(for: sheet.image).path)?.cgImage
            colourMap = sheet.colours?.filter { $0.iris == nil } // numbers game and the hair join (RegionMap.sameColourShare)
            vector = sheet.vector.map { theme.url(for: $0) }
            reveal = sheet.reveal.map { theme.url(for: $0) }
            barrier = sheet.barrier.flatMap { UIImage(contentsOfFile: theme.url(for: $0).path)?.cgImage }
#if DEBUG
            if barrier == nil, UserDefaults.standard.bool(forKey: "test.barrier"), let line = lineImage {
                barrier = RegionMap.testBarrier(width: line.width, height: line.height)
            }
#endif
        } else {
            lineImage = nil
        }
        guard let line = lineImage,
              let canvas = CanvasView(lineArt: line, paint: paint, glitter: meta.glitter, stickers: meta.stickers,
                                      mode: meta.mode, dotCount: dotCount, partsGame: partsGame,
                                      numbersGame: numbersGame, easyNumbers: meta.easy == true, paper: paper, colourMap: colourMap,
                                      barrier: barrier, vector: vector, reveal: reveal, figureOnly: fromAquarium)
        else { return nil }

        self.meta = meta
        quiet = fromAquarium
        if case .existing = ref { saved = true }
        self.mirrorSteps = meta.paper != nil && meta.mode == .free ? [1, 2, 4, 6] : [1, 2]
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
        numbersActive = canvas.numbersActive
        canvas.onNumbersFinished = { [weak self] in self?.numbersFinished() }
        canvas.onNumbersChanged = { [weak self] in self?.numbersChanged() }
        // The mirror drawing menu opens blank paper with its mirror already on.
        if startMirror > 1, mirrorSteps.contains(startMirror) {
            mirrorFold = startMirror
            canvas.mirrorFold = startMirror
        }
        if numbersActive {
            canvas.numberPick = numberPick
            if canvas.numberColors.indices.contains(numberPick - 1) {
                canvas.color = canvas.numberColors[numberPick - 1]
            }
        }
    }

    private func toolChanged() {
        if !Sound.picked(tool) { Sound.tap.play() }
        canvas.tool = tool
        if tool.usesColour { lastColourTool = tool }
        showStickers = tool == .sticker || tool == .stamp
        showColours = false
    }

    /// A tool button: tapping the pattern tool again gives the next pattern.
    func select(_ t: Tool) {
        if t == .pattern, tool == .pattern {
            Sound.tap.play()
            patternIndex = (patternIndex + 1) % 4
            canvas.patternIndex = patternIndex
        } else {
            tool = t
        }
    }

    func toggleMirror() {
        Sound.tap.play()
        let i = mirrorSteps.firstIndex(of: mirrorFold) ?? 0
        mirrorFold = mirrorSteps[(i + 1) % mirrorSteps.count]
        canvas.mirrorFold = mirrorFold
    }

    /// Colour by number: the child picks a number; the voice says it.
    func pickNumber(_ n: Int) {
        Sound.colour.play()
        Speech.cueNumber(n)
        numberPick = n
        canvas.numberPick = n
        if canvas.numberColors.indices.contains(n - 1) { canvas.color = canvas.numberColors[n - 1] }
    }

    /// The canvas placed its badges, or a number has no area left: update the column.
    /// A used-up pick moves to the next higher number left, else the lowest left (no voice).
    private func numbersChanged() {
        numbersActive = canvas.numbersActive
        numberColours = canvas.numberColors.map { Color(uiColor: $0) }
        let left = canvas.numbersLeft
        numbersLeft = left
        if numbersActive, left.isEmpty {
            // The last area is coloured. Done already now: she may leave before the finish starts.
            numbersDone = true
            meta.finished = true
        }
        guard numbersActive, !left.isEmpty else {
            if !numbersActive { canvas.color = currentUIColor }
            return
        }
        if !left.contains(numberPick) {
            numberPick = left.first(where: { $0 > numberPick }) ?? left[0]
        }
        canvas.numberPick = numberPick
        if canvas.numberColors.indices.contains(numberPick - 1) { canvas.color = canvas.numberColors[numberPick - 1] }
    }

    /// All numbered areas are coloured: the picture is done. No painting on top; after the burst the normal finish
    /// (word card or party, then the picture closes) runs, as after the green "done" button.
    private func numbersFinished() {
        guard !finishedAlready else { return }
        finishedAlready = true
        canvas.isUserInteractionEnabled = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            guard let self, self.wordCard == nil, self.celebration == nil else { return }
            self.numbersActive = false
            self.canvas.color = self.currentUIColor
            self.finish()
        }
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
        customColour = nil
        customPoint = nil
        if !numbersActive { canvas.color = Palette.uiColors[index] }
        showColours = false
        if !tool.usesColour { tool = lastColourTool }
    }

    /// A colour from the gradient square: x is the hue, y goes from white over the pure colour to black.
    /// `final` is true when the finger lifts: then the panel closes.
    func pickGradient(x: CGFloat, y: CGFloat, final: Bool) {
        let px = min(max(x, 0), 1), py = min(max(y, 0), 1)
        let sat = min(1, py * 2), bri = min(1, 2 - py * 2)
        let c = UIColor(hue: px, saturation: sat, brightness: bri, alpha: 1)
        if customColour == nil { Sound.colour.play() }
        customColour = c
        customPoint = CGPoint(x: px, y: py)
        if !numbersActive { canvas.color = c }
        if final {
            showColours = false
            if !tool.usesColour { tool = lastColourTool }
        }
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
        guard !numbersActive, canvas.canUndo else { return }
        Sound.undo.play()
        canvas.undo()
    }

    func resetZoom() { canvas.resetZoom() }

    func clearAll() {
        guard !numbersActive else { askClear = false; return }
        Sound.clear.play()
        askClear = false
        canvas.clearAll()
    }

    /// Green check: the picture is done. Saves it and starts a random party; after it the picture closes.
    func finish() {
        guard wordCard == nil, celebration == nil, !closes else { return }
        closePanels()
        // The mark takes the picture off the "Folytasd" card; an untouched new sheet is still not saved.
        if meta.finished != true, saved || hasChanges {
            meta.finished = true
            hasChanges = true
        }
        saveNow()
        StickerBook.add(ArtworkMeta.doneSticker(meta.id))
        if quiet {
            closes = true
        } else if !wordShown, let word = Words.forSheet(meta.sheetID) {
            wordShown = true
            wordCard = word
        } else {
            startParty()
        }
    }

    /// The word card is done (first letter tapped): now the party.
    func wordDone() {
        wordCard = nil
        startParty()
    }

    private func startParty() {
        celebration = Celebration.random()
        Sound.fanfare.play()
        if Speech.drawingOn { Speech.praise(.drawing, interrupt: false) }
    }

    /// Ends the party once (a tap and the timer may both ask). True when this call ended it.
    @discardableResult
    func endCelebration(_ id: UUID) -> Bool {
        guard celebration?.id == id else { return false }
        celebration = nil
        return true
    }

    private func changed() {
        if wordCard == nil, celebration == nil, !numbersDone { meta.finished = false }
        hasChanges = true
        canUndo = canvas.canUndo
        saveTask?.cancel()
        // 1.5 s after the last stroke, but at most 10 s after the first one: a child who never stops drawing would
        // otherwise never get a save.
        let since = unsavedSince ?? Date()
        unsavedSince = since
        let wait = min(1.5, max(0, 10 - Date().timeIntervalSince(since)))
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    /// Saves only when something changed, so an untouched new sheet never reaches the gallery.
    func saveNow() {
        saveTask?.cancel()
        guard hasChanges, let store, let paint = canvas.paintCopy() else { return }
        hasChanges = false
        unsavedSince = nil
        saved = true
        meta.updated = Date()
        meta.stickers = canvas.stickers
        meta.glitter = canvas.glitterFlat
        store.save(meta: meta, paint: paint, lineArt: lineArt) { [weak self] ok in
            if !ok { self?.hasChanges = true }
        }
    }
}
