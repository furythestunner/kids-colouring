import SwiftUI
import UIKit

struct ColouringScreen: View {
    let ref: ColouringRef
    @EnvironmentObject private var library: ThemeLibrary
    @EnvironmentObject private var store: ArtworkStore
    @EnvironmentObject private var router: Router
    @State private var controller: ColouringController?
    @State private var failed = false

    var body: some View {
        ZStack {
            AppBackground()
            if let controller {
                ColouringBoard(controller: controller)
            } else if failed {
                VStack(spacing: 30) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 90))
                        .foregroundStyle(.orange)
                    RoundIconButton(symbol: "house.fill") { router.home() }
                }
            } else {
                ProgressView().scaleEffect(2)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            guard controller == nil, !failed else { return }
            controller = ColouringController(ref: ref, library: library, store: store)
            failed = controller == nil
        }
        .onDisappear { controller?.saveNow() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
            controller?.saveNow()
        }
    }
}

struct ColouringBoard: View {
    @ObservedObject var controller: ColouringController
    @EnvironmentObject private var router: Router
    /// Left-handed: the tools go to the right side, the colour and undo to the left.
    @AppStorage("hand.left") private var leftHanded = false
    @AppStorage("audio.muted") private var muted = false

    /// Where the tool panel opens: next to the tool rail.
    private var toolSide: Alignment { leftHanded ? .trailing : .leading }
    private var colourSide: Alignment { leftHanded ? .leading : .trailing }

    var body: some View {
        GeometryReader { geo in
            board(portrait: geo.size.height > geo.size.width)
                .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    /// Portrait iPad: the board takes the full width. Buttons sit in a slim row on top, the tools in one row
    /// at the bottom, and colour and undo in the bottom corners beside the sheet.
    private func portraitLayout() -> some View {
        VStack(spacing: 4) {
            topBar
            ZStack(alignment: .bottom) {
                CanvasHost(canvas: controller.canvas)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                HStack(alignment: .bottom) {
                    if leftHanded { undoButton } else { colourButton(size: 64) }
                    Spacer(minLength: 0)
                    if leftHanded { colourButton(size: 64) } else { undoButton }
                }
                .padding(.horizontal, 2)
            }
            bottomStrip
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }

    private func board(portrait: Bool) -> some View {
        ZStack {
            if portrait {
                portraitLayout()
            } else {
                HStack(spacing: 14) {
                    // While the tools are hidden (numbers, dot games) their rail takes no room: the sheet grows.
                    if leftHanded { rightRail } else if !hideTools { toolRail }
                    CanvasHost(canvas: controller.canvas)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    if leftHanded { if !hideTools { toolRail } } else { rightRail }
                }
                .padding(14)
            }

            if controller.showColours || controller.showStickers {
                Color.black.opacity(0.12)
                    .ignoresSafeArea()
                    .onTapGesture { controller.closePanels() }
            }
            if controller.showColours {
                if portrait {
                    colourPanel
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: leftHanded ? .bottomTrailing : .bottomLeading)
                        .padding(.bottom, 170)
                        .padding(.horizontal, 10)
                } else {
                    colourPanel
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: colourSide)
                        .padding(leftHanded ? .leading : .trailing, 110)
                }
            }
            if controller.askClear {
                clearCheck
            }
            if controller.showStickers {
                if portrait {
                    stickerPanel
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, 110)
                } else {
                    stickerPanel
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: toolSide)
                        .padding(leftHanded ? .trailing : .leading, railWidth + 26)
                }
            }
            if let word = controller.wordCard {
                WordCard(word: word) { controller.wordDone() }
                    .id(word.id)
            }
            if let party = controller.celebration {
                // After the party the picture closes, so the child can pick the next one.
                CelebrationOverlay(party: party) {
                    if controller.endCelebration(party.id) { router.back() }
                }
                    .id(party.id)
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: controller.showColours)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: controller.showStickers)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: controller.askClear)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: controller.zoomed)
    }

    /// Clear all asks first, with icons only: red bin = yes, grey cross = no.
    private var clearCheck: some View {
        ZStack {
            Color.black.opacity(0.3)
                .ignoresSafeArea()
                .onTapGesture { controller.askClear = false }
            HStack(spacing: 40) {
                RoundIconButton(symbol: "xmark", size: 120, fill: .gray) { controller.askClear = false }
                    .accessibilityIdentifier("clear-no")
                RoundIconButton(symbol: "trash.fill", size: 120, fill: .red) { controller.clearAll() }
                    .accessibilityIdentifier("clear-yes")
            }
            .padding(36)
            .background(RoundedRectangle(cornerRadius: 40).fill(Color.white))
            .transition(.scale(scale: 0.7).combined(with: .opacity))
        }
    }

    // MARK: Left: tools

    /// More than 9 tools do not fit one column on the iPad: then they sit in two columns, like a tool shelf.
    private var twoColumns: Bool { Tool.tools(for: controller.mode).count > 9 }
    private var railWidth: CGFloat { twoColumns ? 150 : 84 }

    /// The portrait bottom strip: all tools in one row (two rows when there are more than 12). Colour by number
    /// and the dot games hide the tools; the numbers take their place.
    private var bottomStrip: some View {
        let tools = Tool.tools(for: controller.mode)
        let rows = tools.count > 12 ? 2 : 1
        let cols = (tools.count + rows - 1) / rows
        return ZStack {
            VStack(spacing: 1) {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(56), spacing: 4), count: cols), spacing: 1) {
                    ForEach(tools) { tool in toolButton(tool, compact: true) }
                }
                .padding(.vertical, 5)
                .padding(.horizontal, 6)
                .background(ToolPouch())
            }
            .opacity(hideTools ? 0 : 1)
            .allowsHitTesting(!hideTools)
            if controller.numbersActive {
                numberColumn(horizontal: true)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: rows == 1 ? 92 : 160)
        .animation(.easeInOut(duration: 0.4), value: hideTools)
    }

    /// The slim top row: back, voice, clear, done, mirror, line size, zoom reset.
    private var topBar: some View {
        HStack(alignment: .top, spacing: 14) {
            backButton
            speakerButton
            Spacer(minLength: 0)
            if controller.numbersActive {
                EmptyView()
            } else {
                HStack(alignment: .top, spacing: 14) {
                    if !controller.mode.fillsByTap { sizeButton }
                    if !controller.mode.fillsByTap { mirrorButton }
                    clearButton
                    doneButton
                }
                .opacity(hideTools ? 0 : 1)
                .allowsHitTesting(!hideTools)
            }
            if controller.zoomed { zoomResetButton }
        }
        .frame(height: 76)
        .animation(.easeInOut(duration: 0.4), value: hideTools)
    }

    private var toolRail: some View {
        VStack(spacing: 1) {
            // The tools stand in a canvas pouch (#26).
            VStack(spacing: 1) {
                if twoColumns {
                    LazyVGrid(columns: [GridItem(.fixed(72), spacing: 4), GridItem(.fixed(72), spacing: 4)], spacing: 1) {
                        ForEach(Tool.tools(for: controller.mode)) { tool in
                            toolButton(tool)
                        }
                    }
                } else {
                    ForEach(Tool.tools(for: controller.mode)) { tool in
                        toolButton(tool)
                    }
                }
            }
            .padding(.vertical, 6)
            .background(ToolPouch().padding(.horizontal, twoColumns ? -2 : 2))
            if !controller.mode.fillsByTap {
                sizeButton
            }
            Spacer(minLength: 0)
        }
        .frame(width: railWidth)
        .opacity(hideTools ? 0 : 1)
        .allowsHitTesting(!hideTools)
        .animation(.easeInOut(duration: 0.4), value: hideTools)
    }

    /// The dot games and colour by number hide the tools until they are done.
    private var hideTools: Bool { controller.dotsActive || controller.numbersActive }

    /// Mirror drawing: each tap goes to the next fold. A sheet: off, X2. Blank paper: off, X2, X4, X6.
    /// X2 shows the left-right arrows, X4 a cross of four squares, X6 a snowflake.
    private var mirrorButton: some View {
        let fold = controller.mirrorFold
        let on = fold > 1
        let symbol: String
        switch fold {
        case 4: symbol = "square.grid.2x2.fill"
        case 6: symbol = "snowflake"
        default: symbol = "arrow.left.and.right.righttriangle.left.righttriangle.right.fill"
        }
        return Button { controller.toggleMirror() } label: {
            VStack(spacing: 2) {
                Image(systemName: symbol)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(on ? Color.white : Color.purple)
                    .frame(width: 56, height: 46)
                    .background(Capsule().fill(on ? Color.purple : Color.white))
                    .shadow(color: .black.opacity(0.12), radius: 2, y: 2)
                    .padding(.top, 6)
                Caption(text: fold > 2 ? "Tükör ×\(fold)" : "Tükör")
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("mirror")
    }

    /// One button: each tap makes the line thinner or thicker (thin, medium, thick, then thin again).
    private var sizeButton: some View {
        Button { controller.nextBrushSize() } label: {
            VStack(spacing: 2) {
                ZStack {
                    Capsule()
                        .fill(Color.white)
                        .shadow(color: .black.opacity(0.12), radius: 2, y: 2)
                    HStack(spacing: 5) {
                        ForEach(BrushSize.allCases, id: \.rawValue) { size in
                            Circle()
                                .fill(size == controller.brushSize ? controller.colour : Color.gray.opacity(0.3))
                                .frame(width: size.dot * 0.62, height: size.dot * 0.62)
                        }
                    }
                }
                .frame(width: 72, height: 40)
                .padding(.top, 4)
                Caption(text: controller.brushSize.label)
            }
        }
        .buttonStyle(.plain)
        .opacity(controller.tool.hasSize ? 1 : 0.35)
        .disabled(!controller.tool.hasSize)
        .animation(.spring(response: 0.25), value: controller.brushSize)
        .accessibilityIdentifier("brush-size")
    }

    private func toolButton(_ tool: Tool, compact: Bool = false) -> some View {
        let selected = controller.tool == tool
        return Button { controller.select(tool) } label: {
            VStack(spacing: 2) {
                // The chosen tool is pulled up (#26); no pocket strip under it. Same height as the old
                // round buttons, so the rail still fits the iPad 6th generation.
                ZStack(alignment: .bottom) {
                    ToolArt(tool: tool, colour: controller.colour, sticker: controller.sticker,
                            patternIndex: controller.patternIndex)
                        .frame(width: 32, height: 46)
                        .shadow(color: .black.opacity(selected ? 0.3 : 0.12), radius: selected ? 4 : 1.5, y: 2)
                        .offset(y: selected ? -9 : 0)
                }
                .frame(width: compact ? 56 : 66, height: 50, alignment: .bottom)
                .animation(.spring(response: 0.25), value: selected)
                .padding(.top, 4)
                Caption(text: tool.label)
            }
            .background(ToolSelectionFrame(selected: selected))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tool-\(tool.rawValue)")
    }

    // MARK: Right: back, colour, undo

    private var backButton: some View {
        RoundIconButton(symbol: "chevron.backward") { router.back() }
            .accessibilityIdentifier("back")
    }

    /// Speaker: music, sound effects and the voice, all on or all off with one tap. Remembered.
    private var speakerButton: some View {
        Button {
            muted.toggle()
            if muted { Speech.stop() }
            Music.settingsChanged()
            Sound.tap.play() // silent when muted
        } label: {
            Image(systemName: muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Color.white)
                .frame(width: 48, height: 48)
                .background(Circle().fill(muted ? Color(white: 0.62) : Color.blue))
                .opacity(muted ? 0.85 : 1)
                .shadow(color: .black.opacity(0.12), radius: 2, y: 2)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("drawing-voice")
    }

    private var clearButton: some View {
        VStack(spacing: 2) {
            RoundIconButton(symbol: "trash.fill", size: 60, fill: Color(red: 0.95, green: 0.45, blue: 0.45)) {
                controller.closePanels()
                controller.askClear = true
            }
            .accessibilityIdentifier("clear")
            Caption(text: "Mind törlése")
        }
    }

    private var doneButton: some View {
        VStack(spacing: 2) {
            RoundIconButton(symbol: "checkmark", size: 60, fill: Color(red: 0.25, green: 0.72, blue: 0.35)) {
                controller.finish()
            }
            .accessibilityIdentifier("done")
            Caption(text: "Kész")
        }
    }

    private var zoomResetButton: some View {
        VStack(spacing: 2) {
            RoundIconButton(symbol: "arrow.down.right.and.arrow.up.left", size: 64, fill: .purple) {
                controller.resetZoom()
            }
            .accessibilityIdentifier("zoom-reset")
            Caption(text: "Kicsinyítés")
        }
        .transition(.scale.combined(with: .opacity))
    }

    private func colourButton(size: CGFloat = 78) -> some View {
        VStack(spacing: 2) {
            if !controller.numbersActive {
                Button { controller.toggleColours() } label: {
                    Circle()
                        .fill(controller.colour)
                        .frame(width: size, height: size)
                        .overlay(Circle().stroke(Color.white, lineWidth: 6))
                        .shadow(color: .black.opacity(0.25), radius: 5, y: 3)
                }
                .buttonStyle(PressableStyle())
                .accessibilityIdentifier("colour-button")
                Caption(text: "Szín")
            }
        }
        .opacity(controller.dotsActive ? 0 : 1)
        .allowsHitTesting(!controller.dotsActive)
    }

    private var undoButton: some View {
        VStack(spacing: 2) {
            RoundIconButton(symbol: "arrow.uturn.backward", fill: .blue) { controller.undo() }
                .opacity(controller.canUndo ? 1 : 0.4)
                .disabled(!controller.canUndo)
                .accessibilityIdentifier("undo")
            Caption(text: "Visszavonás")
        }
        .opacity(controller.dotsActive ? 0 : 1)
        .allowsHitTesting(!controller.dotsActive)
    }

    private var rightRail: some View {
        VStack(spacing: 18) {
            backButton
            speakerButton
            if !controller.numbersActive {
                VStack(spacing: 2) {
                    clearButton
                    doneButton
                        .padding(.top, 10)
                    if !controller.mode.fillsByTap {
                        mirrorButton
                    }
                }
                .padding(.top, 6)
                .opacity(hideTools ? 0 : 1)
                .allowsHitTesting(!hideTools)
            }
            if controller.numbersActive {
                numberColumn(horizontal: false)
                    .transition(.scale.combined(with: .opacity))
            }
            Spacer(minLength: 0)
            if controller.zoomed { zoomResetButton }
            colourButton()
            undoButton
        }
        .frame(width: 84)
        .animation(.easeInOut(duration: 0.4), value: hideTools)
    }

    /// Colour by number: the numbers that still have an area, each in its colour. A used-up number leaves.
    private func numberColumn(horizontal: Bool) -> some View {
        let many = controller.numbersLeft.count > 5
        let size: CGFloat = many ? 56 : 70
        let layout = horizontal ? AnyLayout(HStackLayout(spacing: many ? 8 : 12))
                                : AnyLayout(VStackLayout(spacing: many ? 8 : 12))
        return layout {
            ForEach(controller.numbersLeft, id: \.self) { n in
                Button { controller.pickNumber(n) } label: {
                    Text("\(n)")
                        .font(.system(size: many ? 30 : 36, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.6), radius: 1.5)
                        .frame(width: size, height: size)
                        .background(Circle().fill(controller.numberColours.indices.contains(n - 1)
                                                  ? controller.numberColours[n - 1] : Color.gray))
                        .overlay(Circle().stroke(Color.black.opacity(0.3), lineWidth: 3)) // light colours keep their edge
                        .overlay(Circle().stroke(Color.orange, lineWidth: n == controller.numberPick ? 6 : 0).padding(-6))
                        .scaleEffect(n == controller.numberPick ? 1.08 : 1)
                }
                .buttonStyle(PressableStyle())
                .accessibilityIdentifier("number-\(n)")
                .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.25), value: controller.numberPick)
        .animation(.easeInOut(duration: 0.3), value: controller.numbersLeft)
    }

    // MARK: Panels

    private var colourPanel: some View {
        let grid = Array(repeating: GridItem(.fixed(70), spacing: 14), count: Palette.columns)
        return LazyVGrid(columns: grid, spacing: 14) {
            ForEach(0..<Palette.colors.count, id: \.self) { i in
                Button { controller.pickColour(i) } label: {
                    Circle()
                        .fill(Palette.colors[i])
                        .frame(width: 70, height: 70)
                        .overlay(Circle().stroke(Color.black.opacity(0.12), lineWidth: 2))
                        .overlay(Circle().stroke(Color.orange, lineWidth: i == controller.colourIndex ? 5 : 0))
                }
                .buttonStyle(PressableStyle())
                .accessibilityIdentifier("swatch-\(i)")
            }
        }
        .fixedSize()
        .padding(22)
        .background(RoundedRectangle(cornerRadius: 32, style: .continuous).fill(Color.white))
        .shadow(color: .black.opacity(0.2), radius: 12, y: 6)
        .transition(.scale(scale: 0.6, anchor: leftHanded ? .leading : .trailing).combined(with: .opacity))
    }

    private var stickerPanel: some View {
        let grid = Array(repeating: GridItem(.fixed(76), spacing: 10), count: 3)
        return LazyVGrid(columns: grid, spacing: 10) {
            ForEach(Array(Stickers.all.enumerated()), id: \.offset) { i, emoji in
                Button { controller.pickSticker(emoji) } label: {
                    Text(emoji)
                        .font(.system(size: 50))
                        .frame(width: 76, height: 76)
                        .background(Circle().fill(emoji == controller.sticker ? Color.orange.opacity(0.25) : Color.clear))
                }
                .buttonStyle(PressableStyle())
                .accessibilityIdentifier("sticker-\(i)")
            }
        }
        .fixedSize()
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 32, style: .continuous).fill(Color.white))
        .shadow(color: .black.opacity(0.2), radius: 12, y: 6)
        .transition(.scale(scale: 0.6, anchor: leftHanded ? .trailing : .leading).combined(with: .opacity))
    }
}

struct CanvasHost: UIViewRepresentable {
    let canvas: CanvasView
    func makeUIView(context: Context) -> CanvasView { canvas }
    func updateUIView(_ uiView: CanvasView, context: Context) {}
}

/// A small picture of the pattern tool's current pattern, for its button.
struct PatternSwatch: View {
    let index: Int
    let colour: Color

    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(colour.opacity(0.22)))
            let gap = size.width / 3
            switch index % 4 {
            case 0:
                var p = Path()
                var x = -size.height
                while x < size.width + gap {
                    p.move(to: CGPoint(x: x, y: size.height))
                    p.addLine(to: CGPoint(x: x + size.height, y: 0))
                    x += gap
                }
                ctx.stroke(p, with: .color(colour), lineWidth: gap * 0.38)
            case 1:
                for r in 0..<4 {
                    for c in 0..<4 {
                        let x = CGFloat(c) * gap + (r % 2 == 0 ? 0 : gap / 2), y = CGFloat(r) * gap
                        let d = gap * 0.45
                        ctx.fill(Path(ellipseIn: CGRect(x: x - d / 2, y: y - d / 2, width: d, height: d)), with: .color(colour))
                    }
                }
            case 2:
                for r in 0..<3 {
                    for c in 0..<3 where (r + c) % 2 == 0 {
                        ctx.fill(Path(CGRect(x: CGFloat(c) * gap, y: CGFloat(r) * gap, width: gap, height: gap)),
                                 with: .color(colour))
                    }
                }
            default:
                var p = Path()
                for r in 0..<3 {
                    let y = CGFloat(r) * gap + gap / 2
                    p.move(to: CGPoint(x: 0, y: y))
                    var x: CGFloat = 0
                    var up = true
                    while x < size.width {
                        x += gap / 2
                        p.addLine(to: CGPoint(x: x, y: y + (up ? -gap / 4 : gap / 4)))
                        up.toggle()
                    }
                }
                ctx.stroke(p, with: .color(colour), lineWidth: gap * 0.22)
            }
        }
    }
}
