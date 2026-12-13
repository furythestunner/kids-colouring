import SwiftUI

/// The list of pixel pictures. A finished one shows in full colour with a green check.
struct PixelListView: View {
    @EnvironmentObject private var router: Router
    @State private var progress: [String: [Bool]] = [:]

    private let columns = [GridItem(.adaptive(minimum: 190), spacing: 24)]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                RoundIconButton(symbol: "chevron.backward") { router.back() }
                    .accessibilityIdentifier("back")
                Spacer()
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)

            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    group(symbol: "square.grid.2x2.fill", label: "Egyszerű",
                          pictures: PixelLibrary.all.filter { !$0.isShaded })
                    group(symbol: "paintpalette.fill", label: "Árnyalt",
                          pictures: PixelLibrary.all.filter { $0.isShaded })
                }
                .padding(28)
            }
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
    private func group(symbol: String, label: String, pictures: [PixelPicture]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 54, height: 54)
                .background(Circle().fill(Color(red: 0.25, green: 0.70, blue: 0.45)))
                .accessibilityLabel(label)
            LazyVGrid(columns: columns, spacing: 24) {
                ForEach(pictures) { picture in
                        let index = PixelLibrary.all.firstIndex { $0.id == picture.id } ?? 0
                        let filled = progress[picture.id] ?? []
                        Button { Sound.tap.play(); router.go(.pixel(picture.id)) } label: {
                            PixelThumb(picture: picture, filled: filled)
                                .padding(18)
                                .aspectRatio(1, contentMode: .fit)
                                .background(Color.white)
                                .card()
                                .overlay(alignment: .topTrailing) {
                                    if isDone(picture, filled) {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 40, weight: .bold))
                                            .foregroundStyle(Color.white, Color(red: 0.25, green: 0.72, blue: 0.35))
                                            .offset(x: 8, y: -8)
                                    }
                                }
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityIdentifier("pixel-\(index)")
                    }
            }
        }
    }

    private func isDone(_ picture: PixelPicture, _ filled: [Bool]) -> Bool {
        filled.count == picture.cells.count && zip(picture.cells, filled).allSatisfy { $0 == nil || $1 }
    }
}

/// Small picture for the list: coloured squares are in colour, the rest pale grey.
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
                ctx.fill(Path(rect), with: .color(done ? picture.colour(slot) : Color(white: 0.88)))
            }
        }
    }
}

/// One pixel picture: pick a colour on the right, tap or swipe over the squares with its shape.
struct PixelGameView: View {
    let pictureID: String

    var body: some View {
        ZStack {
            AppBackground()
            if let picture = PixelLibrary.picture(id: pictureID) {
                PixelBoard(picture: picture)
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

    private let cells: [Int?]
    private let gap: CGFloat = 3
    private let lineColour = Color(red: 0.78, green: 0.84, blue: 0.93)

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
        ZStack {
            HStack(spacing: 20) {
                VStack {
                    RoundIconButton(symbol: "chevron.backward") { router.back() }
                        .accessibilityIdentifier("back")
                    Spacer()
                    RoundIconButton(symbol: "trash.fill", size: 64, fill: Color(red: 0.95, green: 0.45, blue: 0.45)) {
                        askClear = true
                    }
                    .accessibilityIdentifier("pixel-clear")
                }
                .frame(width: 84)

                GeometryReader { geo in
                    grid(in: geo.size)
                        .frame(width: geo.size.width, height: geo.size.height)
                }

                slotRail
                    .frame(width: picture.colours.count > 6 ? 176 : 120)
            }
            .padding(20)

            if askClear { clearCheck }
            if let party {
                CelebrationOverlay(party: party) { if self.party?.id == party.id { self.party = nil } }
                    .id(party.id)
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: askClear)
    }

    // MARK: Grid

    private func grid(in size: CGSize) -> some View {
        let cols = picture.width, rows = picture.height
        let g = finished || picture.shaped ? 0 : gap
        let side = floor(min((size.width - g * CGFloat(cols - 1) - 24) / CGFloat(cols),
                             (size.height - g * CGFloat(rows - 1) - 24) / CGFloat(rows)))
        let pitch = side + g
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
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    let c = Int(value.location.x / pitch), r = Int(value.location.y / pitch)
                    guard value.location.x >= 0, value.location.y >= 0, c < cols, r < rows else { return }
                    touch(r * cols + c)
                }
                .onEnded { _ in lastCell = nil }
        )
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Color.white))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(lineColour, lineWidth: finished ? 0 : 6))
        .scaleEffect(finished ? 1.03 : 1)
        .animation(.spring(response: 0.5, dampingFraction: 0.55), value: finished)
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("pixel-grid")
    }

    @ViewBuilder
    private func cellView(_ i: Int, side: CGFloat) -> some View {
        ZStack {
            if let slot = cells[i] {
                if filled[i] {
                    Rectangle().fill(picture.colour(slot))
                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                } else {
                    Rectangle().fill(slot == selected ? picture.colour(slot).opacity(0.18) : Color.white)
                    Image(systemName: PixelShape.symbol(slot, filled: slot == selected))
                        .font(.system(size: side * 0.42, weight: .bold))
                        .foregroundStyle(picture.colour(slot))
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
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                withAnimation(.spring(response: 0.3)) { selected = next }
                Speech.say(PixelShape.spoken(next))
            }
        } else {
            lastCell = nil
            withAnimation { finished = true }
            StickerBook.add("pixel:\(picture.id)")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                party = Celebration.random()
                Sound.fanfare.play()
            }
        }
    }

    // MARK: Colours

    /// Up to 6 colours in one column; more in two columns of smaller buttons.
    private var slotRail: some View {
        let count = picture.colours.count
        let size: CGFloat = count <= 4 ? 96 : count <= 6 ? 80 : 70
        let columns = Array(repeating: GridItem(.fixed(size), spacing: 16), count: count > 6 ? 2 : 1)
        return VStack {
            Spacer(minLength: 0)
            LazyVGrid(columns: columns, spacing: count > 6 ? 14 : 18) {
                ForEach(0..<count, id: \.self) { slot in
                    slotButton(slot, size: size)
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func slotButton(_ slot: Int, size: CGFloat) -> some View {
        let done = !cells.indices.contains { cells[$0] == slot && !filled[$0] }
        return Button {
                    Sound.colour.play()
                    Speech.say(PixelShape.spoken(slot))
                    withAnimation(.spring(response: 0.3)) { selected = slot }
                } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(picture.colour(slot))
                            .shadow(color: .black.opacity(0.2), radius: 4, y: 3)
                        Image(systemName: done ? "checkmark" : PixelShape.symbol(slot, filled: true))
                            .font(.system(size: size * 0.45, weight: .heavy))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.25), radius: 1)
                    }
                    .frame(width: size, height: size)
                    .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous)
                        .stroke(Color.orange, lineWidth: slot == selected && !finished ? 6 : 0)
                        .padding(-7))
                    .scaleEffect(slot == selected && !finished ? 1.08 : 1)
                    .opacity(done && slot != selected ? 0.55 : 1)
                }
                .buttonStyle(PressableStyle())
                .accessibilityIdentifier("pixel-colour-\(slot)")
    }

    // MARK: Start again

    private var clearCheck: some View {
        ZStack {
            Color.black.opacity(0.3)
                .ignoresSafeArea()
                .onTapGesture { askClear = false }
            HStack(spacing: 40) {
                RoundIconButton(symbol: "xmark", size: 120, fill: .gray) { askClear = false }
                RoundIconButton(symbol: "trash.fill", size: 120, fill: .red) { clear() }
                    .accessibilityIdentifier("pixel-clear-yes")
            }
            .padding(36)
            .background(RoundedRectangle(cornerRadius: 40).fill(Color.white))
            .transition(.scale(scale: 0.7).combined(with: .opacity))
        }
    }

    private func clear() {
        Sound.clear.play()
        askClear = false
        withAnimation {
            filled = Array(repeating: false, count: cells.count)
            finished = false
            selected = 0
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
