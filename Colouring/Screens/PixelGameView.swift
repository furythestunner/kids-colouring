import SwiftUI

/// The list of pixel pictures. A finished one shows in full colour with a green check.
struct PixelListView: View {
    @EnvironmentObject private var router: Router
    @State private var progress: [String: [Bool]] = [:]

    private let columns = [GridItem(.adaptive(minimum: 190), spacing: 24)]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.back() }
                    .accessibilityIdentifier("back")
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
            .padding(.bottom, 14) // the list starts below the buttons, not under them
            .zIndex(1) // tiles scroll under the buttons, no hard clip edge

            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    group(symbol: "square.grid.2x2.fill", label: "Egyszerű",
                          pictures: PixelLibrary.all.filter { !$0.isShaded && !$0.detailed })
                    group(symbol: "paintpalette.fill", label: "Árnyalt",
                          pictures: PixelLibrary.all.filter { $0.isShaded })
                    group(symbol: "sparkles", label: "Részletes",
                          pictures: PixelLibrary.all.filter { $0.detailed },
                          badgeColour: Color(red: 0.56, green: 0.27, blue: 0.78))
                }
                .padding(28)
            }
            .scrollClipDisabled()
        }
        .background(AppBackground())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            var all: [String: [Bool]] = [:]
            for picture in PixelLibrary.all { all[picture.id] = PixelProgress.load(picture) }
            progress = all
        }
    }

    /// One group of pictures under an icon (no text: the child cannot read).
    /// Identifiers count across the whole list, so "pixel-0" is always the heart.
    private func group(symbol: String, label: String, pictures: [PixelPicture],
                       badgeColour: Color = Color(red: 0.25, green: 0.70, blue: 0.45)) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 54, height: 54)
                .background(Circle().fill(badgeColour))
                .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 3))
                .accessibilityLabel(label)
            LazyVGrid(columns: columns, spacing: 24) {
                ForEach(pictures) { picture in
                        let index = PixelLibrary.all.firstIndex { $0.id == picture.id } ?? 0
                        let filled = progress[picture.id] ?? []
                        Button { Sound.tap.play(); router.go(.pixel(picture.id)) } label: {
                            PixelThumb(picture: picture, filled: filled)
                                .padding(18)
                                .aspectRatio(1, contentMode: .fit)
                                .overlay(alignment: .topTrailing) {
                                    if isDone(picture, filled) {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 40, weight: .bold))
                                            .foregroundStyle(Color.white, Color(red: 0.25, green: 0.72, blue: 0.35))
                                            .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 3))
                                            .offset(x: 8, y: -8)
                                    }
                                }
                        }
                        .buttonStyle(.tile)
                        .accessibilityIdentifier("pixel-\(index)")
                    }
            }
        }
    }

    private func isDone(_ picture: PixelPicture, _ filled: [Bool]) -> Bool {
        filled.count == picture.cells.count && zip(picture.cells, filled).allSatisfy { $0 == nil || $1 }
    }
}

/// Small picture for the list: coloured squares in full colour, the rest faded, so the child sees what it becomes.
struct PixelThumb: View {
    let picture: PixelPicture
    let filled: [Bool]

    var body: some View {
        Canvas { ctx, size in
            let w = picture.width, h = picture.height
            let side = min(size.width / CGFloat(w), size.height / CGFloat(h))
            let x0 = (size.width - side * CGFloat(w)) / 2
            let y0 = (size.height - side * CGFloat(h)) / 2
            for (i, cell) in picture.cells.enumerated() {
                guard let slot = cell else { continue }
                let rect = CGRect(x: x0 + CGFloat(i % w) * side, y: y0 + CGFloat(i / w) * side,
                                  width: side, height: side).insetBy(dx: 0.5, dy: 0.5)
                let done = i < filled.count && filled[i]
                ctx.fill(Path(rect), with: .color(done ? picture.colour(slot) : picture.colour(slot).opacity(0.3)))
            }
        }
    }
}

/// One pixel picture: pick a colour on the right, tap or swipe over the squares with its shape.
struct PixelGameView: View {
    let pictureID: String
    @EnvironmentObject private var router: Router

    var body: some View {
        ZStack {
            AppBackground()
            if let picture = PixelLibrary.picture(id: pictureID) {
                PixelBoard(picture: picture)
            } else {
                VStack {
                    HStack {
                        Spacer()
                        RoundIconButton(symbol: "house.fill", fill: .white, label: "Főoldal") { router.home() }
                            .accessibilityIdentifier("home")
                        RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.back() }
                            .accessibilityIdentifier("back")
                    }
                    .padding(.horizontal, 28)
                    .padding(.top, 20)
                    Spacer()
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct PixelBoard: View {
    let picture: PixelPicture
    @EnvironmentObject private var router: Router

    @State private var filled: [Bool]
    @State private var selected: Int
    @State private var finished: Bool
    @State private var party: Celebration?
    @State private var askClear = false
    @State private var shakes: [Int: Int] = [:]
    @State private var lastCell: Int?
    /// Pinch zoom of the grid (1 to 4) and its shift. Two fingers zoom and move; one finger colours.
    @State private var zoom: CGFloat = 1
    @State private var baseZoom: CGFloat = 1
    @State private var shift: CGSize = .zero
    @State private var baseShift: CGSize = .zero
    /// True from the moment a pinch starts until every finger is lifted: no colouring then.
    @State private var moving = false
    @State private var moveStart: CGPoint?
    /// Start point of the finger that is down, and of the finger that took part in a pinch. After the pinch that
    /// finger may stay on the grid for a moment: it must not colour until it is lifted.
    @State private var dragStart: CGPoint?
    @State private var pinchedDrag: CGPoint?
    /// The shift and the finger point when the pinch began: the zoom grows from between the fingers.
    @State private var pinchShift: CGSize?
    @State private var pinchPoint: CGPoint?
    /// How far two fingers moved since they came down.
    @State private var dragDelta: CGSize = .zero

    private let cells: [Int?]
    private let gap: CGFloat = 3
    private let lineColour = Color(red: 0.78, green: 0.84, blue: 0.93)
    @State private var pendingTask: Task<Void, Never>?

    init(picture: PixelPicture) {
        self.picture = picture
        let cells = picture.cells
        self.cells = cells
        let loaded = PixelProgress.load(picture)
        _filled = State(initialValue: loaded)
        let done = zip(cells, loaded).allSatisfy { $0 == nil || $1 }
        _finished = State(initialValue: done)
        let firstOpen = (0..<picture.colours.count).first { slot in
            cells.indices.contains { cells[$0] == slot && !loaded[$0] }
        }
        _selected = State(initialValue: firstOpen ?? 0)
    }

    var body: some View {
        GeometryReader { outer in
            let portrait = outer.size.height > outer.size.width
            ZStack {
                VStack(spacing: 16) {
                    // Header row above the board: keeps Home and Back aligned and out of modals.
                    HStack(spacing: 16) {
                        if portrait {
                            RoundIconButton(symbol: "trash.fill", size: 64, fill: Cartoon.delete, label: "Mind törlése") {
                                askClear = true
                            }
                            .accessibilityIdentifier("pixel-clear")
                            if zoom > 1.01 {
                                RoundIconButton(symbol: "arrow.down.right.and.arrow.up.left", size: 64,
                                                fill: Cartoon.back, label: "Kicsinyítés") { resetZoom() }
                                    .accessibilityIdentifier("pixel-zoom-reset")
                                    .transition(.scale.combined(with: .opacity))
                            }
                        }
                        Spacer()
                        RoundIconButton(symbol: "house.fill", fill: .white, label: "Főoldal") { router.home() }
                            .accessibilityIdentifier("home")
                        RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.back() }
                            .accessibilityIdentifier("back")
                    }
                    .frame(height: 80)

                    if portrait {
                        GeometryReader { geo in
                            grid(in: geo.size)
                                .frame(width: geo.size.width, height: geo.size.height)
                        }
                        slotRail(horizontal: true)
                    } else {
                        HStack(spacing: 20) {
                            VStack {
                                if zoom > 1.01 {
                                    RoundIconButton(symbol: "arrow.down.right.and.arrow.up.left", size: 64,
                                                    fill: Cartoon.back, label: "Kicsinyítés") { resetZoom() }
                                        .accessibilityIdentifier("pixel-zoom-reset")
                                        .padding(.top, 16)
                                        .transition(.scale.combined(with: .opacity))
                                }
                                Spacer()
                                RoundIconButton(symbol: "trash.fill", size: 64, fill: Cartoon.delete, label: "Mind törlése") {
                                    askClear = true
                                }
                                .accessibilityIdentifier("pixel-clear")
                            }
                            .frame(width: 84)

                            GeometryReader { geo in
                                grid(in: geo.size)
                                    .frame(width: geo.size.width, height: geo.size.height)
                            }

                            slotRail(horizontal: false)
                                .frame(width: picture.colours.count > 6 ? 196 : 136)
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)

                if askClear { clearCheck }
                if let party {
                    CelebrationOverlay(party: party) { if self.party?.id == party.id { self.party = nil } }
                        .id(party.id)
                }
            }
            .frame(width: outer.size.width, height: outer.size.height)
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: askClear)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: selected)
        .onDisappear { pendingTask?.cancel() }
    }

    // MARK: Grid

    private func grid(in size: CGSize) -> some View {
        let cols = picture.width, rows = picture.height
        let g = finished || picture.shaped ? 0 : gap
        let side = max(1, floor(min((size.width - g * CGFloat(cols - 1) - 24) / CGFloat(cols),
                                    (size.height - g * CGFloat(rows - 1) - 24) / CGFloat(rows))))
        let pitch = max(1, side + g)
        let gridW = pitch * CGFloat(cols) - g, gridH = pitch * CGFloat(rows) - g
        // Zoomed in, the window grows to the whole space between the rails; the grid stays centred in it.
        let zoomed = zoom > 1.01
        // The touch area is always the whole space (so finger points never jump); only the visible window grows.
        let frameW = max(gridW, size.width - 24), frameH = max(gridH, size.height - 24)
        let viewW = zoomed ? frameW : gridW, viewH = zoomed ? frameH : gridH
        let gridSize = CGSize(width: gridW, height: gridH), window = CGSize(width: viewW, height: viewH)
        let centre = CGSize(width: frameW, height: frameH)
        return VStack(spacing: g) {
            ForEach(0..<rows, id: \.self) { r in
                HStack(spacing: g) {
                    ForEach(0..<cols, id: \.self) { c in
                        cellView(r * cols + c, side: side)
                    }
                }
            }
        }
        .background(finished || picture.shaped ? Color.white : lineColour)
        .scaleEffect(zoom)
        .offset(shift)
        .frame(width: frameW, height: frameH)
        .mask(RoundedRectangle(cornerRadius: 28, style: .continuous).frame(width: viewW, height: viewH))
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Cartoon.ink).offset(x: 8, y: 8)
                RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Color.white)
                RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Cartoon.ink, lineWidth: 3)
            }
            .frame(width: viewW + 24, height: viewH + 24))
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    if dragStart != value.startLocation { dragStart = value.startLocation }
                    if moving {
                        pinchedDrag = value.startLocation
                        // Two fingers down: the grid follows them.
                        if moveStart == nil { moveStart = value.location; baseShift = shift }
                        if let start = moveStart {
                            dragDelta = CGSize(width: value.location.x - start.x, height: value.location.y - start.y)
                            updateShift(grid: gridSize, window: window, centre: centre)
                        }
                        return
                    }
                    guard pinchedDrag != value.startLocation else { return }
                    // Screen point to grid point: undo the shift and the zoom around the centre.
                    let x = (value.location.x - frameW / 2 - shift.width) / zoom + gridW / 2
                    let y = (value.location.y - frameH / 2 - shift.height) / zoom + gridH / 2
                    let c = Int(x / pitch), r = Int(y / pitch)
                    guard x >= 0, y >= 0, c < cols, r < rows else { return }
                    touch(r * cols + c)
                }
                .onEnded { _ in
                    lastCell = nil
                    dragStart = nil
                    pinchedDrag = nil
                    moving = false
                    moveStart = nil
                    dragDelta = .zero
                    baseShift = shift
                }
                .simultaneously(with: MagnifyGesture()
                    .onChanged { value in
                        guard !finished else { return }
                        moving = true
                        pinchedDrag = dragStart
                        lastCell = nil
                        if pinchShift == nil { pinchShift = shift; pinchPoint = value.startLocation }
                        zoom = min(4, max(1, baseZoom * value.magnification))
                        updateShift(grid: gridSize, window: window, centre: centre)
                    }
                    .onEnded { _ in
                        moving = false
                        pinchShift = nil
                        pinchPoint = nil
                        moveStart = nil
                        dragDelta = .zero
                        baseShift = shift
                        baseZoom = zoom
                        if zoom < 1.05 { resetZoom() }
                    })
        )
        .padding(12)
        .scaleEffect(finished ? 1.03 : 1)
        .animation(.spring(response: 0.5, dampingFraction: 0.55), value: finished)
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: zoomed)
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("pixel-grid")
        .accessibilityValue(zoom > 1.01 ? "zoomed" : "")
    }

    /// One place sets the shift: the zoom around the pinch point, plus how far the fingers moved.
    private func updateShift(grid: CGSize, window: CGSize, centre: CGSize) {
        var s = pinchShift ?? baseShift
        if let p = pinchPoint {
            let px = p.x - centre.width / 2, py = p.y - centre.height / 2
            let k = zoom / baseZoom
            s = CGSize(width: px - (px - s.width) * k, height: py - (py - s.height) * k)
        }
        shift = clampShift(CGSize(width: s.width + dragDelta.width, height: s.height + dragDelta.height),
                           zoom: zoom, grid: grid, window: window)
    }

    /// The zoomed grid may move only until its edge reaches the window's edge.
    private func clampShift(_ s: CGSize, zoom: CGFloat, grid: CGSize, window: CGSize) -> CGSize {
        let maxX = max(0, (zoom * grid.width - window.width) / 2), maxY = max(0, (zoom * grid.height - window.height) / 2)
        return CGSize(width: min(maxX, max(-maxX, s.width)), height: min(maxY, max(-maxY, s.height)))
    }

    private func resetZoom() {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
            zoom = 1
            shift = .zero
        }
        baseZoom = 1
        baseShift = .zero
    }

    private func isLightColour(_ slot: Int) -> Bool {
        guard picture.colours.indices.contains(slot) else { return false }
        let hex = picture.colours[slot]
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        return 0.2126 * r + 0.7152 * g + 0.0722 * b > 0.80
    }

    @ViewBuilder
    private func cellView(_ i: Int, side: CGFloat) -> some View {
        ZStack {
            if let slot = cells[i] {
                if filled[i] {
                    Rectangle().fill(picture.colour(slot))
                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                } else {
                    let light = isLightColour(slot)
                    Rectangle().fill(slot == selected ? picture.colour(slot).opacity(light ? 0.45 : 0.18) : Color.white)
                    Image(systemName: PixelShape.symbol(slot, filled: slot == selected))
                        .font(.system(size: side * 0.42, weight: .bold))
                        .foregroundStyle(light ? Cartoon.ink.opacity(0.65) : picture.colour(slot))
                }
            } else {
                Rectangle().fill(Color.white)
            }
        }
        .frame(width: side, height: side)
        .background(Color.white)
        .overlay {
            // A shaped grid draws its lines only around the picture's own squares.
            if picture.shaped && !finished && cells[i] != nil {
                Rectangle().strokeBorder(lineColour, lineWidth: 1.5)
            }
        }
        .modifier(Shake(shakes: CGFloat(shakes[i] ?? 0)))
    }

    /// A square under the finger: the right shape takes the colour, a wrong one wiggles.
    private func touch(_ i: Int) {
        guard !finished, i != lastCell, i < cells.count, let slot = cells[i] else { return }
        lastCell = i
        guard !filled[i] else { return }
        guard slot == selected else {
            withAnimation(.linear(duration: 0.35)) { shakes[i, default: 0] += 1 }
            return
        }
        withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) { filled[i] = true }
        Sound.pop.play()
        PixelProgress.save(picture, filled: filled)

        if !cells.indices.contains(where: { cells[$0] == slot && !filled[$0] }) {
            colourDone()
        }
    }

    /// One colour is finished: go to the next one, or celebrate the whole picture.
    private func colourDone() {
        let next = (0..<picture.colours.count).first { s in
            cells.indices.contains { cells[$0] == s && !filled[$0] }
        }
        if let next {
            Sound.twinkle.play()
            pendingTask?.cancel()
            pendingTask = Task {
                do { try await Task.sleep(nanoseconds: 400_000_000) } catch { return }
                guard !Task.isCancelled else { return }
                withAnimation(.spring(response: 0.3)) { selected = next }
                Speech.say(PixelShape.spoken(next))
            }
        } else {
            lastCell = nil
            resetZoom()
            withAnimation { finished = true }
            StickerBook.add("pixel:\(picture.id)")
            pendingTask?.cancel()
            pendingTask = Task {
                do { try await Task.sleep(nanoseconds: 600_000_000) } catch { return }
                guard !Task.isCancelled else { return }
                party = Celebration.random()
                Sound.fanfare.play()
                Speech.praise(interrupt: false)
            }
        }
    }

    // MARK: Colours

    /// Up to 6 colours in one column (landscape) or row (portrait); more wrap to two columns/rows.
    private func slotRail(horizontal: Bool) -> some View {
        let count = picture.colours.count
        let openSlots = (0..<count).filter { !finished && (!slotDone($0) || $0 == selected) }
        let size: CGFloat = horizontal ? (count <= 6 ? 78 : 68) : (count <= 4 ? 96 : count <= 6 ? 80 : 70)
        if horizontal {
            let cols = min(max(openSlots.count, 1), 6)
            let gridCols = Array(repeating: GridItem(.fixed(size), spacing: 14), count: cols)
            return AnyView(
                LazyVGrid(columns: gridCols, spacing: 14) {
                    ForEach(openSlots, id: \.self) { slot in
                        slotButton(slot, size: size)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .padding(12)
            )
        }
        let columns = Array(repeating: GridItem(.fixed(size), spacing: 16), count: count > 6 ? 2 : 1)
        return AnyView(
            ScrollView(.vertical, showsIndicators: false) {
                VStack {
                    Spacer(minLength: 0)
                    LazyVGrid(columns: columns, spacing: count > 6 ? 14 : 18) {
                        ForEach(openSlots, id: \.self) { slot in
                            slotButton(slot, size: size)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                    .padding(12)
                    Spacer(minLength: 0)
                }
            }
        )
    }

    private func slotDone(_ slot: Int) -> Bool {
        !cells.indices.contains { cells[$0] == slot && !filled[$0] }
    }

    private func slotButton(_ slot: Int, size: CGFloat) -> some View {
        let done = slotDone(slot)
        let light = isLightColour(slot)
        return Button {
                    pendingTask?.cancel()
                    Sound.colour.play()
                    Speech.say(PixelShape.spoken(slot))
                    withAnimation(.spring(response: 0.3)) { selected = slot }
                } label: {
                    Image(systemName: done ? "checkmark" : PixelShape.symbol(slot, filled: true))
                        .font(.system(size: size * 0.42, weight: .heavy))
                        .foregroundStyle(light ? Cartoon.ink : .white)
                        .shadow(color: light ? .clear : Cartoon.ink.opacity(0.6), radius: 0, x: 1.5, y: 1.5)
                        .frame(width: size, height: size)
                        .opacity(done && slot != selected ? 0.6 : 1)
                }
                .buttonStyle(CartoonButtonStyle(fill: picture.colour(slot), radius: 26, selected: slot == selected && !finished))
                .accessibilityIdentifier("pixel-colour-\(slot)")
    }

    // MARK: Start again

    private var clearCheck: some View {
        ZStack {
            Cartoon.ink.opacity(0.42)
                .ignoresSafeArea()
                .onTapGesture { askClear = false }
            HStack(spacing: 40) {
                Button { Sound.tap.play(); askClear = false } label: {
                    Image("fn_cancel").resizable().frame(width: 40, height: 40).frame(width: 96, height: 96)
                }
                .buttonStyle(CartoonButtonStyle(fill: .white, radius: 26, edge: 8))
                .accessibilityLabel("Mégse")
                .accessibilityIdentifier("pixel-clear-no")
                Button { clear() } label: {
                    Image("fn_trash").resizable().frame(width: 40, height: 40).frame(width: 96, height: 96)
                }
                .buttonStyle(CartoonButtonStyle(fill: Cartoon.delete, radius: 26, edge: 8))
                .accessibilityLabel("Törlés")
                .accessibilityIdentifier("pixel-clear-yes")
            }
            .padding(36)
            .cartoonPanel(radius: 28)
            .transition(.scale(scale: 0.7).combined(with: .opacity))
        }
    }

    private func clear() {
        Sound.clear.play()
        pendingTask?.cancel()
        askClear = false
        resetZoom()
        let firstOpen = (0..<picture.colours.count).first { slot in
            cells.indices.contains { cells[$0] == slot }
        } ?? 0
        withAnimation {
            filled = Array(repeating: false, count: cells.count)
            finished = false
            selected = firstOpen
        }
        PixelProgress.save(picture, filled: filled)
    }
}

/// A short side-to-side wiggle; each +1 on `shakes` plays it once.
private struct Shake: GeometryEffect {
    var shakes: CGFloat
    var animatableData: CGFloat {
        get { shakes }
        set { shakes = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 7 * sin(shakes * .pi * 4), y: 0))
    }
}
