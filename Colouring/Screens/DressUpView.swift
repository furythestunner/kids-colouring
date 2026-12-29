import SwiftUI

/// "Öltöztető": the princess stands in her room and the child dresses her from the tray. A tap (or a drag onto her) puts a
/// garment on, another one of the same kind takes its place, a tap on what she wears takes it off. Three buttons choose
/// the weather in the window. The green tick sends her out into that weather as she is: any outfit is right.
/// The outfit and the weather stay for the next time. No score, no timer; the voice speaks only when she goes out.
struct DressUpView: View {
    @EnvironmentObject private var router: Router
    /// The ids of what she wears, with commas.
    @AppStorage("dress.outfit") private var outfit = ""
    @AppStorage("dress.weather") private var weatherName = Weather.sun.rawValue

    enum Weather: String, CaseIterable {
        case sun, rain, snow

        var icon: String { self == .sun ? "obj_sun" : "dress_icon_\(rawValue)" }
        var label: String {
            switch self {
            case .sun: return "Süt a nap"
            case .rain: return "Esik az eső"
            case .snow: return "Esik a hó"
            }
        }
    }

    /// A garment on its way from the tray, in design points.
    private struct Drag: Equatable {
        let id: String
        var at: CGPoint
        /// Moved far enough to be a drag; before that it is a tap.
        var moved: Bool
    }

    @GestureState private var drag: Drag?
    @State private var outside = false
    @State private var sway = false
    @State private var hop = false
    @State private var trip: Task<Void, Never>?

    private var weather: Weather { Weather(rawValue: weatherName) ?? .sun }
    private var worn: [DressGarment] {
        let ids = outfit.split(separator: ",").map(String.init)
        return DressClothes.all.filter { ids.contains($0.id) }
    }

    /// Where things are on a lying (1080 x 810) and on a standing iPad (810 x 1080).
    private struct Layout {
        let size: CGSize
        let girl: CGPoint, girlSize: CGFloat
        let tray: CGRect, rows: Int
        let done: CGPoint

        static let lying = Layout(size: CGSize(width: 1080, height: 810), girl: CGPoint(x: 540, y: 300), girlSize: 620,
                                  tray: CGRect(x: 24, y: 600, width: 936, height: 192), rows: 2, done: CGPoint(x: 1018, y: 696))
        static let standing = Layout(size: CGSize(width: 810, height: 1080), girl: CGPoint(x: 405, y: 400), girlSize: 760,
                                     tray: CGRect(x: 24, y: 772, width: 660, height: 290), rows: 3, done: CGPoint(x: 746, y: 917))

        /// The part of the screen where a dropped garment lands on her.
        var dropZone: CGRect {
            CGRect(x: girl.x - girlSize * 0.36, y: 0, width: girlSize * 0.72, height: tray.minY)
        }
    }

    var body: some View {
        GeometryReader { geo in
            let layout: Layout = geo.size.width > geo.size.height ? .lying : .standing
            let k = min(geo.size.width / layout.size.width, geo.size.height / layout.size.height)
            // The scenery is larger than the design. It gets the design's frame too, or it moves everything beside it.
            ZStack {
                scenery
                    .frame(width: layout.size.width, height: layout.size.height)
                girl(layout)
                if outside {
                    DressWeather(weather: weather)
                        .frame(width: Self.scenerySize, height: Self.scenerySize)
                        .frame(width: layout.size.width, height: layout.size.height)
                        .allowsHitTesting(false)
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { goHome() }
                        .accessibilityElement()
                        .accessibilityIdentifier("dress-outside")
                        .accessibilityLabel("Vissza a szobába")
                        .accessibilityAddTraits(.isButton)
                } else {
                    tray(layout)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    doneButton
                        .position(layout.done)
                        .transition(.scale.combined(with: .opacity))
                }
                if let drag, drag.moved {
                    Image(Self.trayPicture(drag.id))
                        .resizable()
                        .scaledToFit()
                        .frame(width: 150, height: 150)
                        .position(x: drag.at.x, y: drag.at.y - 30)
                        .allowsHitTesting(false)
                }
            }
            .frame(width: layout.size.width, height: layout.size.height)
            .coordinateSpace(name: "dress")
            .scaleEffect(k)
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .overlay(alignment: .top) {
            HStack(alignment: .top, spacing: 12) {
                if !outside {
                    ForEach(Weather.allCases, id: \.self) { weatherButton($0) }
                }
                Spacer()
                RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.tapBack() }
                    .accessibilityIdentifier("back")
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
        }
        .toolbar(.hidden, for: .navigationBar)
        .onDisappear {
            trip?.cancel()
            Speech.stop()
        }
    }

    // MARK: Buttons

    private func weatherButton(_ w: Weather) -> some View {
        let on = weather == w
        return Button {
            Sound.tap.play()
            withAnimation(.easeInOut(duration: 0.4)) { weatherName = w.rawValue }
        } label: {
            Image(w.icon)
                .resizable()
                .scaledToFit()
                .padding(9)
                .frame(width: 72, height: 72)
        }
        .buttonStyle(CartoonButtonStyle(fill: on ? Cartoon.selected : .white, radius: 24, selected: on))
        .accessibilityLabel(w.label)
        .accessibilityIdentifier("dress-weather-\(w.rawValue)")
    }

    private var doneButton: some View {
        Button { goOut() } label: {
            IconGlyph(symbol: "checkmark.circle", size: 70)
                .frame(width: 92, height: 92)
        }
        .buttonStyle(CartoonButtonStyle(fill: Cartoon.done, radius: 30))
        .accessibilityLabel("Kész")
        .accessibilityIdentifier("dress-done")
    }

    // MARK: Scenery

    /// The pictures are square and lie on the middle of the screen; a lying iPad cuts the top and the bottom, a standing
    /// one the sides.
    private static let scenerySize: CGFloat = 1240

    private var scenery: some View {
        Image("dress_\(outside ? "out" : "room")_\(weather.rawValue)")
            .resizable()
            .frame(width: Self.scenerySize, height: Self.scenerySize)
            .id("\(outside)-\(weather.rawValue)")
            .transition(.opacity)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // MARK: The girl

    /// What lies over her and her shoes, from the bottom to the top.
    private static let over: [DressGarment.Slot] = [.feet, .body, .back, .neck, .face, .hat]
    /// What a finger on her takes off first. The box of a hat with a brim holds the glasses too, so they come before it.
    private static let touch: [DressGarment.Slot] = [.face, .hat, .neck, .feet, .body, .back]

    private func girl(_ layout: Layout) -> some View {
        let k = layout.girlSize / 1024
        let clothes = worn
        return ZStack(alignment: .topLeading) {
            ForEach(clothes) { g in
                if let box = g.back { part("dress_\(g.id)_back", box, k) }
            }
            let dress = clothes.first { $0.slot == .body }
            if let dress, let box = dress.girl {
                part("dress_girl_\(dress.id)", box, k)
            } else {
                part("dress_girl", DressClothes.girl, k)
            }
            ForEach(Self.over, id: \.self) { tops(clothes, $0, k) }
        }
        .frame(width: layout.girlSize, height: layout.girlSize, alignment: .topLeading)
        .contentShape(Rectangle())
        .gesture(
            // A tap or a pull on a garment takes it off; where the finger came down decides.
            DragGesture(minimumDistance: 0).onEnded { v in
                touched(CGPoint(x: v.startLocation.x / k, y: v.startLocation.y / k))
            },
            including: outside ? .none : .all)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kislány")
        .accessibilityValue(clothes.map(\.id).joined(separator: ","))
        .accessibilityIdentifier("dress-girl")
        .scaleEffect(x: 1, y: hop ? 1.03 : 1, anchor: .bottom)
        .rotationEffect(.degrees(sway ? 3 : (outside ? -3 : 0)), anchor: UnitPoint(x: 0.5, y: 0.96))
        .position(layout.girl)
    }

    private func tops(_ clothes: [DressGarment], _ slot: DressGarment.Slot, _ k: CGFloat) -> some View {
        ForEach(clothes.filter { $0.slot == slot }) { g in
            if let box = g.top { part("dress_\(g.id)_top", box, k) }
        }
    }

    private func part(_ name: String, _ box: CGRect, _ k: CGFloat) -> some View {
        Image(name)
            .resizable()
            .frame(width: box.width * k, height: box.height * k)
            .offset(x: box.minX * k, y: box.minY * k)
    }

    /// Where a tap takes off a dress, a coat or trousers.
    private static let torso = CGRect(x: 280, y: 520, width: 430, height: 340)
    /// With the torso, where a tap is on her and not on the cape or the wings behind her.
    private static let head = CGRect(x: 300, y: 130, width: 390, height: 390)

    private func touched(_ p: CGPoint) {
        let clothes = worn
        for slot in Self.touch {
            guard let g = clothes.first(where: { $0.slot == slot }) else { continue }
            let front = g.slot == .body ? Self.torso : g.top
            let behind = g.back?.contains(p) == true && !Self.torso.contains(p) && !Self.head.contains(p)
            if front?.contains(p) == true || behind { return takeOff(g) }
        }
        if DressClothes.girl.contains(p) {
            Sound.giggle.play()
            bounce()
        }
    }

    // MARK: Tray

    private static func trayPicture(_ id: String) -> String {
        let slot = DressClothes.all.first { $0.id == id }?.slot
        return "dress_\(id)_\(slot == .body || slot == .back ? "tray" : "top")"
    }

    private func tray(_ layout: Layout) -> some View {
        let columns = (DressClothes.all.count + layout.rows - 1) / layout.rows
        let cell = CGSize(width: (layout.tray.width - 12) / CGFloat(columns), height: (layout.tray.height - 12) / CGFloat(layout.rows))
        let ids = Set(worn.map(\.id))
        return ZStack {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color(rgb: 0xFFFDF8))
                .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Cartoon.ink, lineWidth: 4))
                .frame(width: layout.tray.width, height: layout.tray.height)
                .position(x: layout.tray.midX, y: layout.tray.midY)
            ForEach(Array(DressClothes.all.enumerated()), id: \.element.id) { i, g in
                trayCell(g, on: ids.contains(g.id), size: cell, layout: layout)
                    .position(x: layout.tray.minX + 6 + (CGFloat(i % columns) + 0.5) * cell.width,
                              y: layout.tray.minY + 6 + (CGFloat(i / columns) + 0.5) * cell.height)
            }
        }
    }

    private func trayCell(_ g: DressGarment, on: Bool, size: CGSize, layout: Layout) -> some View {
        let held = drag?.id == g.id
        return Image(Self.trayPicture(g.id))
            .resizable()
            .scaledToFit()
            .padding(7)
            .frame(width: size.width - 6, height: size.height - 6)
            .opacity(held && drag?.moved == true ? 0.3 : 1)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(on ? Cartoon.selected : .clear))
            .scaleEffect(held ? 0.93 : 1)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named("dress"))
                    .updating($drag) { v, state, _ in
                        guard state == nil || state?.id == g.id else { return } // a second finger waits
                        let far = hypot(v.translation.width, v.translation.height) > 14
                        state = Drag(id: g.id, at: v.location, moved: far || state?.moved == true)
                    }
                    .onEnded { v in
                        let far = hypot(v.translation.width, v.translation.height) > 14
                        if !far {
                            if on { takeOff(g) } else { putOn(g) }
                        } else if layout.dropZone.contains(v.location) {
                            putOn(g)
                        }
                    })
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(g.title)
            .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { if on { takeOff(g) } else { putOn(g) } }
            .accessibilityIdentifier("dress-\(g.id)")
    }

    // MARK: Moves

    private func putOn(_ g: DressGarment) {
        guard !outside else { return }
        Sound.pop.play()
        outfit = (worn.filter { $0.slot != g.slot } + [g]).map(\.id).joined(separator: ",")
        bounce()
    }

    private func takeOff(_ g: DressGarment) {
        guard !outside else { return }
        Sound.tap.play()
        outfit = worn.filter { $0.id != g.id }.map(\.id).joined(separator: ",")
    }

    private func bounce() {
        withAnimation(.easeOut(duration: 0.12)) { hop = true }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.45).delay(0.12)) { hop = false }
    }

    private func goOut() {
        guard !outside else { return }
        Sound.fanfare.play()
        withAnimation(.easeInOut(duration: 0.6)) { outside = true }
        withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) { sway = true }
        trip?.cancel()
        trip = Task { @MainActor in
            do { try await Task.sleep(nanoseconds: 900_000_000) } catch { return }
            Speech.praise()
            do { try await Task.sleep(nanoseconds: 6_000_000_000) } catch { return }
            goHome()
        }
    }

    private func goHome() {
        guard outside else { return }
        trip?.cancel()
        withAnimation(.easeInOut(duration: 0.5)) {
            outside = false
            sway = false
        }
    }
}

/// What falls outside: confetti in the sun, rain or snow. Every piece goes its own way again and again.
private struct DressWeather: View {
    let weather: DressUpView.Weather

    private static let paper: [Color] = ([0xF98B86, 0xFBC07F, 0xFFE79A, 0x8FCB93, 0x93C3E8, 0xD5BFF0] as [UInt32]).map { Color(rgb: $0) }

    var body: some View {
        TimelineView(.animation) { time in
            Canvas { context, size in
                let t = time.date.timeIntervalSinceReferenceDate
                let count = weather == .rain ? 70 : 55
                let speed: Double = weather == .rain ? 0.95 : (weather == .snow ? 0.14 : 0.2)
                for i in 0..<count {
                    // Fixed numbers between 0 and 1 for each piece: place, start and pace.
                    let a = (Double(i) * 0.618).truncatingRemainder(dividingBy: 1)
                    let b = (Double(i) * 0.377).truncatingRemainder(dividingBy: 1)
                    let fall = (t * speed * (0.8 + 0.4 * b) + b * 7).truncatingRemainder(dividingBy: 1)
                    let drift = weather == .rain ? -30 * fall : 18 * sin(t * 1.3 + Double(i))
                    let p = CGPoint(x: a * size.width + drift, y: fall * (size.height + 60) - 30)
                    switch weather {
                    case .rain:
                        var line = Path()
                        line.move(to: p)
                        line.addLine(to: CGPoint(x: p.x - 7, y: p.y + 24))
                        context.stroke(line, with: .color(Color(rgb: 0x5F9BD6)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    case .snow:
                        let r = 6 + 5 * b
                        let dot = Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
                        context.fill(dot, with: .color(.white))
                        context.stroke(dot, with: .color(Color(rgb: 0x93C3E8)), lineWidth: 2)
                    case .sun:
                        var piece = context
                        piece.translateBy(x: p.x, y: p.y)
                        piece.rotate(by: .radians(t * 2 + Double(i)))
                        let box = Path(roundedRect: CGRect(x: -8, y: -5, width: 16, height: 10), cornerRadius: 3)
                        piece.fill(box, with: .color(Self.paper[i % Self.paper.count]))
                    }
                }
            }
        }
    }
}
