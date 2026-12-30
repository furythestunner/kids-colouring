import SwiftUI

/// "Öltöztető": the princess stands in her room and the child dresses her from the tray. A tap (or a drag onto her) puts a
/// garment on, another one of the same kind takes its place, a tap on what she wears takes it off. Trousers, a top, a coat
/// and jewellery go together. The buttons above the tray choose what lies in it. Hairstyles and hair colours work the same way; without one
/// she has her own hair. She starts in her room; three buttons change the whole background to sun, rain or snow outside, a second tap
/// on the same one brings the room back. The green tick sends her out as she is (any outfit is right), keeps the picture in
/// Kész rajzok; then she stands in the background, and the next girl, who looks different, waits to be dressed. The round
/// arrow undresses the girl without a picture; when she wears nothing it sends the girls in the background away.
/// An unfinished outfit, the girls and the weather stay for the next time. No score, no timer; the voice speaks only when she goes out.
struct DressUpView: View {
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var store: ArtworkStore
    /// The ids of what she wears, with commas.
    @AppStorage("dress.outfit") private var outfit = ""
    /// Which girl gets dressed now, and the finished ones (DressFriend).
    @AppStorage("dress.look") private var look = 0
    @AppStorage("dress.friends") private var friendsText = ""
    /// Empty: she is in her room.
    @AppStorage("dress.weather") private var weatherName = ""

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

    @State private var shelf = DressGarment.Shelf.clothes
    @GestureState private var drag: Drag?
    @State private var outside = false
    @State private var sway = false
    @State private var hop = false
    @State private var trip: Task<Void, Never>?

    private var weather: Weather? { Weather(rawValue: weatherName) }
    /// Out of the room she always has weather.
    private var sky: Weather { weather ?? .sun }
    private var sceneryName: String { weather == nil && !outside ? "dress_room_sun" : "dress_out_\(sky.rawValue)" }
    private var worn: [DressGarment] { DressClothes.named(outfit) }
    private var friends: [DressFriend] { DressFriend.read(friendsText) }

    /// Where things are on a lying (1080 x 810) and on a standing iPad (810 x 1080).
    private struct Layout {
        let size: CGSize
        let girl: CGPoint, girlSize: CGFloat
        let tray: CGRect, rows: Int
        let done: CGPoint
        /// Where the finished girls stand, the oldest first.
        let friends: [CGPoint]

        static let friendSize: CGFloat = 340

        static let lying = Layout(size: CGSize(width: 1080, height: 810), girl: CGPoint(x: 540, y: 270), girlSize: 560,
                                  tray: CGRect(x: 24, y: 600, width: 936, height: 192), rows: 2, done: CGPoint(x: 1018, y: 696),
                                  friends: [CGPoint(x: 290, y: 345), CGPoint(x: 790, y: 345), CGPoint(x: 128, y: 365), CGPoint(x: 952, y: 365)])
        static let standing = Layout(size: CGSize(width: 810, height: 1080), girl: CGPoint(x: 405, y: 366), girlSize: 690,
                                     tray: CGRect(x: 24, y: 772, width: 660, height: 290), rows: 3, done: CGPoint(x: 746, y: 917),
                                     friends: [CGPoint(x: 196, y: 470), CGPoint(x: 614, y: 470), CGPoint(x: 86, y: 515), CGPoint(x: 724, y: 515)])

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
                background(layout)
                // While she gets dressed it falls behind her, and there is no confetti yet.
                if !outside, let weather, weather != .sun { falling(weather, layout) }
                girl(layout)
                if outside {
                    falling(sky, layout)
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
                    thing(drag.id)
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
                if !outside, !worn.isEmpty || !friends.isEmpty {
                    RoundIconButton(symbol: "arrow.counterclockwise", fill: .white, label: "Újrakezdés") { again() }
                        .accessibilityIdentifier("dress-again")
                }
                RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.tapBack() }
                    .accessibilityIdentifier("back")
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
        }
        .toolbar(.hidden, for: .navigationBar)
        .onDisappear {
            trip?.cancel()
            if outside { next() }
            Speech.stop()
        }
    }

    // MARK: Buttons

    private func weatherButton(_ w: Weather) -> some View {
        let on = weather == w
        return Button {
            Sound.tap.play()
            withAnimation(.easeInOut(duration: 0.4)) { weatherName = on ? "" : w.rawValue }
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
        Image(sceneryName)
            .resizable()
            .frame(width: Self.scenerySize, height: Self.scenerySize)
            .id(sceneryName)
            .transition(.opacity)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func falling(_ weather: Weather, _ layout: Layout) -> some View {
        DressWeather(weather: weather)
            .frame(width: Self.scenerySize, height: Self.scenerySize)
            .frame(width: layout.size.width, height: layout.size.height)
            .allowsHitTesting(false)
    }

    // MARK: The girls

    /// The finished ones, smaller and further away.
    private func background(_ layout: Layout) -> some View {
        ZStack {
            ForEach(Array(zip(friends, layout.friends).enumerated()), id: \.offset) { _, one in
                DressedGirl(clothes: one.0.clothes, look: one.0.look, size: Layout.friendSize)
                    .position(one.1)
                    // A balloon floats behind the others, not in front of a face.
                    .zIndex(one.0.clothes.contains { $0.id == "balloon" } ? -1 : 0)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .frame(width: layout.size.width, height: layout.size.height)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kész kislányok")
        .accessibilityValue(friendsText)
        .accessibilityIdentifier("dress-friends")
    }

    /// What a finger on her takes off first. The box of a hat with a brim holds the glasses too, so they come before it.
    private static let touch: [DressGarment.Slot] = [.wrist, .held, .bag, .face, .hat, .band, .neck, .jewel, .feet, .back, .coat, .body, .shirt, .legs]

    private func girl(_ layout: Layout) -> some View {
        let k = layout.girlSize / 1024
        return DressedGirl(clothes: worn, look: look, size: layout.girlSize)
        .contentShape(Rectangle())
        .gesture(
            // A tap or a pull on a garment takes it off; where the finger came down decides.
            DragGesture(minimumDistance: 0).onEnded { v in
                touched(CGPoint(x: v.startLocation.x / k, y: v.startLocation.y / k))
            },
            including: outside ? .none : .all)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kislány")
        .accessibilityValue(worn.map(\.id).joined(separator: ","))
        .accessibilityIdentifier("dress-girl")
        .scaleEffect(x: 1, y: hop ? 1.03 : 1, anchor: .bottom)
        .rotationEffect(.degrees(sway ? 3 : (outside ? -3 : 0)), anchor: UnitPoint(x: 0.5, y: 0.96))
        .position(layout.girl)
    }

    /// Where a tap takes off a dress, a coat or trousers.
    private static let torso = CGRect(x: 280, y: 520, width: 430, height: 340)
    /// What shows of them below a coat.
    private static let legs = CGRect(x: 340, y: 860, width: 312, height: 50)
    /// With the torso, where a tap is on her and not on the cape or the wings behind her.
    private static let head = CGRect(x: 300, y: 130, width: 390, height: 390)

    private func touched(_ p: CGPoint) {
        let clothes = worn
        for slot in Self.touch {
            guard let g = clothes.first(where: { $0.slot == slot }) else { continue }
            let front: CGRect?
            switch g.slot {
            case .coat: front = Self.torso
            case .body where clothes.contains { $0.slot == .coat }:
                // With trousers under it too, only the strip of the skirt; what shows below it is the trousers.
                front = clothes.contains { $0.slot == .legs } ? Self.legs.divided(atDistance: 28, from: .minYEdge).slice : Self.legs
            case .body: front = Self.torso
            case .shirt: front = clothes.contains { $0.slot == .coat } ? nil : Self.torso.divided(atDistance: 230, from: .minYEdge).slice
            case .legs: front = clothes.contains { $0.slot == .coat || $0.slot == .body } ? Self.legs : Self.torso.union(Self.legs)
            // One on each hand: the body between them does not count.
            case .wrist: front = g.top.flatMap { abs(p.x - $0.midX) > $0.width / 2 - 60 ? $0 : nil }
            // Their boxes are large and mostly empty: only what is drawn counts.
            case .held, .bag, .back: front = g.top.flatMap { DressPicture.shows("dress_\(g.id)_top", in: $0, at: p) ? $0 : nil }
            default: front = g.top
            }
            if front?.contains(p) == true { return takeOff(g) }
        }
        // Last what shows of a cape or wings behind her.
        if let g = clothes.first(where: { $0.slot == .back }), g.back?.contains(p) == true, !Self.torso.contains(p), !Self.head.contains(p) {
            return takeOff(g)
        }
        if DressClothes.girl.contains(p) {
            Sound.giggle.play()
            bounce()
        }
    }

    // MARK: Tray

    /// The buttons of the parts stand on the upper edge of the tray, like the tabs of a folder.
    private static let shelfHeight: CGFloat = 62

    private func tray(_ layout: Layout) -> some View {
        let things = DressClothes.all.filter { $0.shelf == shelf }
        let columns = max((things.count + layout.rows - 1) / layout.rows, 4)
        let left = layout.tray.minX + 6
        let cell = CGSize(width: (layout.tray.width - 12) / CGFloat(columns), height: (layout.tray.height - 12) / CGFloat(layout.rows))
        let hair = DressPiece.hair(worn, look: look)
        let ids = Set(worn.map(\.id) + [hair.style, hair.tint])
        return ZStack {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color(rgb: 0xFFFDF8))
                .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Cartoon.ink, lineWidth: 4))
                .frame(width: layout.tray.width, height: layout.tray.height)
                .position(x: layout.tray.midX, y: layout.tray.midY)
            HStack(spacing: 6) {
                ForEach(DressGarment.Shelf.allCases, id: \.self) { shelfButton($0) }
            }
            .frame(width: layout.tray.width - 24, height: Self.shelfHeight)
            .position(x: layout.tray.midX, y: layout.tray.minY - Self.shelfHeight / 2 - 2)
            ForEach(Array(things.enumerated()), id: \.element.id) { i, g in
                trayCell(g, on: ids.contains(g.id), size: cell, layout: layout)
                    .position(x: left + (CGFloat(i % columns) + 0.5) * cell.width,
                              y: layout.tray.minY + 6 + (CGFloat(i / columns) + 0.5) * cell.height)
            }
        }
    }

    private func shelfButton(_ s: DressGarment.Shelf) -> some View {
        let on = shelf == s
        let look: (picture: String, label: String)
        switch s {
        case .clothes: look = ("dress_dresssummer_tray", "Ruhák")
        case .shoes: look = ("dress_wellies_top", "Cipők")
        case .hair: look = ("", "Frizurák és hajszínek")
        case .hats: look = ("dress_hatstraw_top", "Kalapok")
        case .glasses: look = ("dress_sunglasses_top", "Szemüvegek")
        case .jewels: look = ("dress_beads_top", "Ékszerek és sál")
        case .back: look = ("dress_wings_tray", "Szárnyak és köpenyek")
        case .bags: look = ("dress_handbag_tray", "Táskák")
        case .held: look = ("dress_wand_tray", "A kezébe")
        }
        return Button {
            Sound.tap.play()
            shelf = s
        } label: {
            Group {
                if s == .hair { thing("hairpigtails") } else { Image(look.picture).resizable().scaledToFit() }
            }
                .padding(6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(CartoonButtonStyle(fill: on ? Cartoon.selected : Color(rgb: 0xE3F1FC), radius: 18, selected: on))
        .accessibilityLabel(look.label)
        .accessibilityIdentifier("dress-shelf-\(s.rawValue)")
    }

    /// Her head with a hairstyle, in the colour her hair has now.
    private func head(_ style: String) -> some View {
        let part = CGRect(x: 170, y: 100, width: 652, height: 590)
        let clothes = DressClothes.named("\(style),\(DressPiece.hair(worn, look: look).tint)")
        return GeometryReader { geo in
            let k = min(geo.size.width / part.width, geo.size.height / part.height)
            DressedGirl(clothes: clothes, look: look, size: 1024 * k)
                .offset(x: -part.minX * k, y: -part.minY * k)
                .frame(width: part.width * k, height: part.height * k, alignment: .topLeading)
                .clipShape(RoundedRectangle(cornerRadius: 60 * k, style: .continuous))
                .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    /// A garment as it lies in the tray: a hairstyle on her head, a hair colour as a blob of paint.
    @ViewBuilder private func thing(_ id: String) -> some View {
        if let g = DressClothes.named(id).first {
            switch g.slot {
            case .tint:
                Circle()
                    .fill(Color(rgb: DressClothes.tints[id] ?? 0xFFFFFF))
                    .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 4))
                    .padding(6)
            case .hair:
                head(id)
            default:
                Image(g.tray).resizable().scaledToFit()
            }
        }
    }

    private func trayCell(_ g: DressGarment, on: Bool, size: CGSize, layout: Layout) -> some View {
        let held = drag?.id == g.id
        return thing(g.id)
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
        let own = DressPiece.hair([], look: look)  // back to her own hair: nothing she wears, so the outfit stays empty
        let added = g.id == own.style || g.id == own.tint ? [] : [g]
        outfit = (worn.filter { !g.takesPlace(of: $0) } + added).map(\.id).joined(separator: ",")
        bounce()
    }

    private func takeOff(_ g: DressGarment) {
        guard !outside else { return }
        Sound.tap.play()
        outfit = worn.filter { $0.id != g.id }.map(\.id).joined(separator: ",")
    }

    private func again() {
        guard !outside else { return }
        Sound.clear.play()
        withAnimation(.easeInOut(duration: 0.3)) {
            if worn.isEmpty { friendsText = "" } else { outfit = "" }
        }
    }

    /// The finished girl goes to the background and the next one comes. One who wears nothing yet stays.
    private func next() {
        guard !worn.isEmpty else { return }
        friendsText = DressFriend.write(friends + [DressFriend(look: look, clothes: worn)])
        look = (look + 1) % DressPiece.looks
        outfit = ""
    }

    private func bounce() {
        withAnimation(.easeOut(duration: 0.12)) { hop = true }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.45).delay(0.12)) { hop = false }
    }

    private func goOut() {
        guard !outside else { return }
        Sound.fanfare.play()
        DressPicture.keep(worn, look: look, scenery: "dress_out_\(sky.rawValue)", in: store)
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
            next()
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
