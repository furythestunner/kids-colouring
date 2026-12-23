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
    /// Left-handed: the tools go to the right side, the function buttons to the left.
    @AppStorage("hand.left") private var leftHanded = false
    /// Kept in UserDefaults (read by Sound, Music and Speech); @State copies redraw the button and the panel.
    @State private var musicMuted = Sound.musicMuted
    @State private var effectsMuted = Sound.effectsMuted
    @State private var showSound = false

    /// Where the tool panel opens: next to the tool column.
    private var toolSide: Alignment { leftHanded ? .trailing : .leading }

    /// Rajzfilm A, landscape (spec 1280 x 900): 28 px margin, tool column 196 wide, function column 104 wide.
    private let margin: CGFloat = 14
    private let toolColumnWidth: CGFloat = 184
    private let fnColumnWidth: CGFloat = 104

    var body: some View {
        GeometryReader { geo in
            board(portrait: geo.size.height > geo.size.width)
                .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    /// Portrait iPad: function buttons on top, the sheet, then the tools in a 6 x 2 grid and, at the bottom,
    /// colour, line size and undo.
    private func portraitLayout() -> some View {
        VStack(spacing: 10) {
            topBar
            CanvasHost(canvas: controller.canvas)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if !controller.dotsActive {
                toolStrip
                HStack(alignment: .top, spacing: 24) {
                    if leftHanded { undoButton } else { colourButton() }
                    Spacer(minLength: 0)
                    if !controller.mode.fillsByTap && !hideTools { sizeButton }
                    Spacer(minLength: 0)
                    if leftHanded { colourButton() } else { undoButton }
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }

    private func board(portrait: Bool) -> some View {
        ZStack {
            if portrait {
                portraitLayout()
            } else {
                HStack(alignment: .top, spacing: 10) {
                    // While the tools are hidden (numbers, dot games) their column takes no room: the sheet grows.
                    if leftHanded { rightRail } else if !hideTools { toolRail }
                    CanvasHost(canvas: controller.canvas)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    if leftHanded { if !hideTools { toolRail } } else { rightRail }
                }
                .padding(margin)
            }

            if controller.showColours || controller.showStickers {
                Cartoon.ink.opacity(0.42)
                    .ignoresSafeArea()
                    .onTapGesture { controller.closePanels() }
            }
            if controller.showColours {
                if portrait {
                    colourPanel
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: leftHanded ? .bottomTrailing : .bottomLeading)
                        .padding(.bottom, 135)
                        .padding(.horizontal, 20)
                } else {
                    colourPanel
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: leftHanded ? .bottomTrailing : .bottomLeading)
                        .padding(leftHanded ? .trailing : .leading, margin + toolColumnWidth + 18)
                        .padding(.bottom, margin)
                }
            }
            if controller.askClear {
                clearCheck
            }
            if showSound {
                SoundPanel(musicMuted: $musicMuted, effectsMuted: $effectsMuted) { showSound = false }
            }
            if controller.showStickers {
                if portrait {
                    stickerPanel(portrait: true)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, 340)
                } else {
                    stickerPanel(portrait: false)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: toolSide)
                        .padding(leftHanded ? .trailing : .leading, margin + toolColumnWidth + 18)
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
        .onChange(of: controller.closes) { if controller.closes { router.tapBack() } }
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: controller.showColours)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: controller.showStickers)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: controller.askClear)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: showSound)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: controller.zoomed)
    }

    /// Clear all asks first, with icons only: red bin = yes, grey cross = no.
    @State private var clearPreview: UIImage?

    private var clearCheck: some View {
        ZStack {
            Cartoon.ink.opacity(0.42)
                .ignoresSafeArea()
                .onTapGesture { controller.askClear = false }
            VStack(spacing: 28) {
                if let img = clearPreview {
                    Image(uiImage: img)
                        .resizable().scaledToFit()
                        .frame(maxWidth: 360, maxHeight: 240)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Cartoon.ink, lineWidth: 3))
                }
            HStack(spacing: 40) {
                clearButton(glyph: "fn_cancel", fill: .white, id: "clear-no", label: "Mégse", tapSound: true) { controller.askClear = false }
                clearButton(glyph: "fn_trash", fill: Cartoon.delete, id: "clear-yes", label: "Törlés", tapSound: false) { controller.clearAll() }
            }
            }
            .padding(36)
            .cartoonPanel(radius: 28)
            .transition(.scale(scale: 0.7).combined(with: .opacity))
        }
    }

    private func clearButton(glyph: String, fill: Color, id: String, label: String, tapSound: Bool,
                             action: @escaping () -> Void) -> some View {
        Button { if tapSound { Sound.tap.play() }; action() } label: {
            Image(glyph).resizable().frame(width: 64, height: 64).frame(width: 96, height: 96)
        }
        .buttonStyle(CartoonButtonStyle(fill: fill, radius: 26, edge: 8))
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    // MARK: Tools

    private var toolList: [Tool] { Tool.tools(for: controller.mode) }

    /// Tools in two columns of 90 (landscape).
    private var toolGrid: some View {
        LazyVGrid(columns: [GridItem(.fixed(90), spacing: 4), GridItem(.fixed(90), spacing: 4)], spacing: 10) {
            ForEach(toolList) { tool in toolButton(tool) }
        }
    }

    /// The landscape tool column: the tools, then colour and line size. A little too tall for a small iPad:
    /// then the whole column shrinks to fit.
    private var toolRail: some View {
        GeometryReader { geo in
            // The tools sit at the top; colour (and line size) are pinned to the bottom-left corner.
            let scale = min(1, max(0.8, (geo.size.height - 130) / 600))
            VStack(spacing: 0) {
                toolGrid
                    .frame(width: toolColumnWidth, alignment: .topLeading)
                    .scaleEffect(scale, anchor: .topLeading)
                Spacer(minLength: 0)
                HStack(alignment: .top, spacing: 20) {
                    colourButton()
                    if !controller.mode.fillsByTap { sizeButton }
                }
                .frame(width: toolColumnWidth, alignment: .leading)
            }
            .frame(width: toolColumnWidth, height: geo.size.height, alignment: .topLeading)
        }
        .frame(width: toolColumnWidth)
        .opacity(hideTools ? 0 : 1)
        .allowsHitTesting(!hideTools)
        .animation(.easeInOut(duration: 0.4), value: hideTools)
    }

    /// The portrait tool strip: 6 x 2. Colour by number and the dot games hide the tools; the
    /// numbers take their place.
    private var toolStrip: some View {
        ZStack {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(90), spacing: 10), count: 6), spacing: 10) {
                ForEach(toolList) { tool in toolButton(tool) }
            }
            .opacity(hideTools ? 0 : 1)
            .allowsHitTesting(!hideTools)
            if controller.numbersActive {
                numberColumn(horizontal: true)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 205)
        .animation(.easeInOut(duration: 0.4), value: hideTools)
    }

    /// The portrait top row: Back and Home stay on the top right (left in left-handed mode), matching every other screen.
    private var topBar: some View {
        HStack(alignment: .top, spacing: 14) {
            if leftHanded {
                backButton
                homeButton
                speakerButton
                Spacer(minLength: 0)
                if controller.zoomed { zoomResetButton }
                if !controller.numbersActive {
                    HStack(alignment: .top, spacing: 14) {
                        if !controller.mode.fillsByTap { mirrorButton }
                        clearButton
                        doneButton
                    }
                    .opacity(hideTools ? 0 : 1)
                    .allowsHitTesting(!hideTools)
                }
            } else {
                if !controller.numbersActive {
                    HStack(alignment: .top, spacing: 14) {
                        doneButton
                        clearButton
                        if !controller.mode.fillsByTap { mirrorButton }
                    }
                    .opacity(hideTools ? 0 : 1)
                    .allowsHitTesting(!hideTools)
                }
                if controller.zoomed { zoomResetButton }
                Spacer(minLength: 0)
                speakerButton
                homeButton
                backButton
            }
        }
        .animation(.easeInOut(duration: 0.4), value: hideTools)
    }

    /// The dot games and colour by number hide the tools until they are done.
    private var hideTools: Bool { controller.dotsActive || controller.numbersActive }

    /// Mirror drawing: each tap goes to the next fold. A sheet: off, X2. Blank paper: off, X2, X4, X6.
    private var mirrorButton: some View {
        let fold = controller.mirrorFold
        return FnButton(glyph: "fn_mirror", fill: Cartoon.mirror, label: fold > 2 ? "Tükör ×\(fold)" : "Tükör",
                        id: "mirror", on: fold > 1, tapSound: false) { controller.toggleMirror() }
    }

    /// One button: each tap makes the line thinner or thicker (thin, medium, thick, then thin again).
    /// Three dots; the active one has the current colour.
    private var sizeButton: some View {
        VStack(spacing: 7) {
            Button { controller.nextBrushSize() } label: {
                HStack(spacing: 4) {
                    ForEach(BrushSize.allCases, id: \.rawValue) { size in
                        let active = size == controller.brushSize
                        Circle()
                            .fill(active ? controller.colour : Cartoon.dotOff)
                            .frame(width: size.dot, height: size.dot)
                            .overlay(Circle().strokeBorder(Cartoon.ink.opacity(active ? 1 : 0), lineWidth: 1.5))
                    }
                }
                .frame(width: 66, height: 66)
            }
            .buttonStyle(CartoonButtonStyle(fill: .white, radius: 22))
            .disabled(!controller.tool.hasSize)
            .animation(.spring(response: 0.25), value: controller.brushSize)
            .accessibilityLabel(controller.brushSize.label)
            .accessibilityIdentifier("brush-size")
            Caption(text: controller.brushSize.label)
        }
    }

    private func toolButton(_ tool: Tool, label: Bool = true) -> some View {
        let selected = controller.tool == tool
        return VStack(spacing: 7) {
            Button { controller.select(tool) } label: {
                Image(tool.iconName)
                    .resizable()
                    .frame(width: 46, height: 46)
                    .frame(width: 66, height: 66)
            }
            .buttonStyle(CartoonButtonStyle(fill: selected ? Cartoon.selected : tool.tint, radius: 22, selected: selected))
            .accessibilityLabel(tool.label)
            .accessibilityIdentifier("tool-\(tool.rawValue)")
            if label { Caption(text: tool.label) }
        }
        .frame(width: label ? 90 : 66)
    }

    // MARK: Function buttons

    /// Straight to the main menu, without stepping back through the folders.
    private var homeButton: some View {
        FnSymbolButton(symbol: "house.fill", fill: .white, label: "Főoldal", id: "home") {
            controller.saveNow()
            router.home()
        }
    }

    private var backButton: some View {
        FnButton(glyph: "fn_back", fill: Cartoon.back, label: "Vissza", id: "back") { router.tapBack() }
    }

    /// Hang: opens the sound panel (music and effects each have a switch). The icon shows "off" when both are effectively off.
    private var speakerButton: some View {
        let parentMusicOff = !(UserDefaults.standard.object(forKey: "music.on") as? Bool ?? true)
        let parentSoundOff = !(UserDefaults.standard.object(forKey: "sound.on") as? Bool ?? true)
        let allOff = (musicMuted || parentMusicOff) && (effectsMuted || parentSoundOff)
        return FnButton(glyph: allOff ? "fn_sound_off" : "fn_sound", fill: allOff ? Cartoon.muted : Cartoon.sound,
                        label: "Hang", id: "drawing-voice") {
            controller.closePanels()
            showSound = true
        }
    }

    private var clearButton: some View {
        FnButton(glyph: "fn_trash", fill: Cartoon.delete, label: "Mind törlése", id: "clear",
                 enabled: !controller.numbersActive) {
            controller.closePanels()
            let v = controller.canvas
            if v.bounds.width > 0 {
                let format = UIGraphicsImageRendererFormat()
                format.scale = 1 // it shows small, and stays in memory
                clearPreview = UIGraphicsImageRenderer(bounds: v.bounds, format: format).image { _ in
                    v.drawHierarchy(in: v.bounds, afterScreenUpdates: false)
                }
            } else {
                clearPreview = nil
            }
            controller.askClear = true
        }
    }

    private var doneButton: some View {
        FnButton(glyph: "fn_done", fill: Cartoon.done, label: "Kész", id: "done") { controller.finish() }
    }

    private var zoomResetButton: some View {
        FnSymbolButton(symbol: "arrow.down.right.and.arrow.up.left", fill: Cartoon.mirror, label: "Kicsinyítés",
                       id: "zoom-reset") { controller.resetZoom() }
            .transition(.scale.combined(with: .opacity))
    }

    private func colourButton() -> some View {
        VStack(spacing: 7) {
            if !controller.numbersActive {
                Button { controller.toggleColours() } label: {
                    Color.clear.frame(width: 82, height: 82)
                }
                .buttonStyle(CartoonButtonStyle(fill: controller.colour, radius: 28, edge: 6, ring: true))
                .accessibilityLabel("Szín")
                .accessibilityIdentifier("colour-button")
                Caption(text: "Szín")
            }
        }
        .opacity(controller.dotsActive ? 0 : 1)
        .allowsHitTesting(!controller.dotsActive)
    }

    private var undoButton: some View {
        FnButton(glyph: "fn_undo", fill: .white, label: "Visszavonás", id: "undo",
                 enabled: controller.canUndo && !controller.numbersActive, tapSound: false) { controller.undo() }
            .opacity(hideTools ? 0 : 1)
            .allowsHitTesting(!hideTools)
    }

    /// Landscape function column. With the zoom button it is a little too tall for a small iPad (768 points): then the
    /// whole column shrinks to fit, or undo would hang over the edge.
    private var rightRail: some View {
        GeometryReader { geo in
            // Eight buttons of 86 and their gaps.
            let scale = controller.zoomed && !controller.numbersActive ? min(1, max(0.8, geo.size.height / 775)) : 1
            functionColumn
                .frame(width: fnColumnWidth, height: geo.size.height / scale)
                .scaleEffect(scale, anchor: .top)
                .frame(width: fnColumnWidth, height: geo.size.height, alignment: .top)
        }
        .frame(width: fnColumnWidth)
    }

    /// Back, home, voice, clear, done, mirror on top, undo at the bottom.
    private var functionColumn: some View {
        VStack(spacing: controller.zoomed ? 10 : 14) {
            backButton
            homeButton
            speakerButton
            if !controller.numbersActive {
                VStack(spacing: controller.zoomed ? 10 : 14) {
                    clearButton
                    doneButton
                    if !controller.mode.fillsByTap {
                        mirrorButton
                    }
                }
                .opacity(hideTools ? 0 : 1)
                .allowsHitTesting(!hideTools)
            }
            if controller.numbersActive {
                ScrollView(.vertical, showsIndicators: false) {
                    numberColumn(horizontal: false)
                        .frame(maxWidth: .infinity) // full column width, so the ring of the picked number is not cut
                        .padding(.vertical, 22) // the picked number is larger and higher than the others
                }
                .padding(.top, 4)
                .transition(.scale.combined(with: .opacity))
            }
            Spacer(minLength: 0)
            if controller.zoomed { zoomResetButton }
            if !controller.numbersActive { undoButton }
        }
        .animation(.easeInOut(duration: 0.4), value: hideTools)
    }

    private func isLightFill(_ color: Color) -> Bool {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a) else { return false }
        return 0.2126 * r + 0.7152 * g + 0.0722 * b > 0.78
    }

    /// Colour by number: the numbers that still have an area, each in its colour. A used-up number leaves.
    private func numberColumn(horizontal: Bool) -> some View {
        let many = controller.numbersLeft.count > 5
        let size: CGFloat = many ? 56 : 64
        let layout = horizontal ? AnyLayout(HStackLayout(spacing: many ? 17 : 20))
                                : AnyLayout(VStackLayout(spacing: many ? 10 : 14))
        return layout {
            ForEach(controller.numbersLeft, id: \.self) { n in
                let fill = controller.numberColours.indices.contains(n - 1) ? controller.numberColours[n - 1] : Color.gray
                let picked = n == controller.numberPick
                let light = isLightFill(fill)
                Button { controller.pickNumber(n) } label: {
                    Text("\(n)")
                        .font(.fredoka(many ? 28 : 34, .bold))
                        .foregroundStyle(light ? Cartoon.ink : .white)
                        .shadow(color: light ? .clear : Cartoon.ink, radius: 0, x: 0, y: 1.5)
                        .shadow(color: light ? .clear : Cartoon.ink, radius: 0, x: 0, y: -1)
                        .frame(width: size, height: size)
                        .overlay(
                            ZStack {
                                if picked {
                                    Circle().stroke(Cartoon.ink, lineWidth: 9).padding(-8)
                                    Circle().stroke(Cartoon.selected, lineWidth: 5).padding(-8)
                                }
                            }
                        )
                }
                .buttonStyle(CartoonButtonStyle(fill: fill, radius: size / 2, selected: picked))
                .accessibilityIdentifier("number-\(n)")
                .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.25), value: controller.numberPick)
        .animation(.easeInOut(duration: 0.3), value: controller.numbersLeft)
    }

    // MARK: Panels

    /// 24 colours, 6 x 4, plus a gradient square below.
    private var colourPanel: some View {
        let cell: CGFloat = 76
        let grid = Array(repeating: GridItem(.fixed(cell), spacing: 0), count: Palette.columns)
        let width = cell * CGFloat(Palette.columns)
        return VStack(spacing: 14) {
            LazyVGrid(columns: grid, spacing: 0) {
                ForEach(0..<Palette.colors.count, id: \.self) { i in
                    let picked = i == controller.colourIndex && controller.customColour == nil
                    Button { controller.pickColour(i) } label: {
                        Circle()
                            .fill(Palette.colors[i])
                            .frame(width: 58, height: 58)
                            .overlay(Circle().strokeBorder(Color.white, lineWidth: 3))
                            .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: picked ? 3 : 2.5).padding(-2.5))
                            .background(Circle().fill(Cartoon.selected).padding(picked ? -8 : 0).opacity(picked ? 1 : 0))
                            .frame(width: cell, height: cell)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityIdentifier("swatch-\(i)")
                }
            }
            gradientPicker(width: width - 12)
        }
        .fixedSize()
        .padding(EdgeInsets(top: 14, leading: 16, bottom: 18, trailing: 16))
        .cartoonPanel(radius: 28)
        .transition(.scale(scale: 0.6, anchor: leftHanded ? .bottomTrailing : .bottomLeading).combined(with: .opacity))
    }

    /// Any colour: the hue runs left to right, white at the top, black at the bottom. Touch and slide; lift to pick.
    private func gradientPicker(width: CGFloat) -> some View {
        let height: CGFloat = 130
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        return ZStack {
            LinearGradient(colors: stride(from: 0.0, through: 1.0, by: 1.0 / 12).map { Color(hue: $0, saturation: 1, brightness: 1) },
                           startPoint: .leading, endPoint: .trailing)
            LinearGradient(stops: [.init(color: .white, location: 0), .init(color: .white.opacity(0), location: 0.5)],
                           startPoint: .top, endPoint: .bottom)
            LinearGradient(stops: [.init(color: .black.opacity(0), location: 0.5), .init(color: .black, location: 1)],
                           startPoint: .top, endPoint: .bottom)
            if let p = controller.customPoint, let c = controller.customColour {
                Circle()
                    .fill(Color(uiColor: c))
                    .frame(width: 34, height: 34)
                    .overlay(Circle().strokeBorder(Color.white, lineWidth: 3))
                    .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 2.5).padding(-2.5))
                    .position(x: p.x * width, y: p.y * height)
            }
        }
        .frame(width: width, height: height)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Cartoon.ink, lineWidth: 3))
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { v in controller.pickGradient(x: v.location.x / width, y: v.location.y / height, final: false) }
                .onEnded { v in controller.pickGradient(x: v.location.x / width, y: v.location.y / height, final: true) }
        )
        .accessibilityElement()
        .accessibilityIdentifier("colour-gradient")
    }

    private func stickerPanel(portrait: Bool) -> some View {
        let cols = portrait ? 6 : 3
        let grid = Array(repeating: GridItem(.fixed(76), spacing: 6), count: cols)
        return LazyVGrid(columns: grid, spacing: 6) {
            ForEach(Array(Stickers.all.enumerated()), id: \.offset) { i, emoji in
                Button { controller.pickSticker(emoji) } label: {
                    Text(emoji)
                        .font(.system(size: 50))
                        .frame(width: 76, height: 76)
                        .background(Circle().fill(emoji == controller.sticker ? Cartoon.selected : Color.clear))
                }
                .buttonStyle(PressableStyle())
                .accessibilityIdentifier("sticker-\(i)")
            }
        }
        .fixedSize()
        .padding(16)
        .cartoonPanel(radius: 24)
        .transition(.scale(scale: 0.6, anchor: leftHanded ? .trailing : .leading).combined(with: .opacity))
    }
}

struct CanvasHost: UIViewRepresentable {
    let canvas: CanvasView
    func makeUIView(context: Context) -> CanvasView { canvas }
    func updateUIView(_ uiView: CanvasView, context: Context) {}
}
