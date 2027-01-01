import SwiftUI

/// What stays for the next time. The view owns it: with `@AppStorage` the background changed on the child's iPad only when
/// something else moved.
@MainActor private final class DressRoom: ObservableObject {
    /// The ids of what she wears, with commas.
    @Published var outfit = DressRoom.text("outfit") { didSet { DressRoom.keep(outfit, "outfit") } }
    /// Which girl gets dressed now, and the finished ones (DressFriend).
    @Published var look = min(max(UserDefaults.standard.integer(forKey: "dress.look"), 0), DressPiece.looks - 1) { didSet { DressRoom.keep(look, "look") } }
    @Published var friendsText = DressRoom.text("friends") { didSet { DressRoom.keep(friendsText, "friends") } }
    /// Empty: she is in her room.
    @Published var weatherName = DressRoom.text("weather") { didSet { DressRoom.keep(weatherName, "weather") } }

    private static func text(_ key: String) -> String { UserDefaults.standard.string(forKey: "dress.\(key)") ?? "" }
    private static func keep(_ value: Any, _ key: String) { UserDefaults.standard.set(value, forKey: "dress.\(key)") }
}

/// "Öltöztető": the princess stands in her room and the child dresses her from the tray. Only a drag onto her puts a
/// garment on, another one of the same kind takes its place, a tap or dragging a garment off her takes it off. Trousers, a top, a coat
/// and jewellery go together. The buttons above the tray choose what lies in it. Hairstyles and hair colours work the same way; without one
/// she has her own hair. She starts in her room; three buttons change the whole background to sun, rain or snow outside, a second tap
/// on the same one brings the room back. The green tick sends her out as she is (any outfit is right), keeps the picture in
/// Kész rajzok; then she stands in the background, where a finger can move her or drop her into the bin, and the next girl, who looks different, waits to be dressed. The round
/// arrow undresses the girl without a picture; when she wears nothing it sends the girls in the background away.
/// An unfinished outfit, the girls and the weather stay for the next time. No score, no timer; the voice speaks only when she goes out.
struct DressUpView: View {
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var store: ArtworkStore
    @Environment(\.scenePhase) private var phase
    @StateObject private var room = DressRoom()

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
    /// A finger on the girls, not on the tray.
    private struct Hold: Equatable {
        /// The finished girl it carries; nil: it is on the girl who gets dressed, or beside them.
        let friend: Int?
        /// The worn garment lifted from the girl who gets dressed, if any.
        let garment: String?
        let from: CGPoint
        var at: CGPoint
        /// Moved far enough to be a drag; before that it is a tap.
        var moved: Bool
    }
    @GestureState private var hold: Hold?
    /// The garment that hops in the tray after a tap: it wants to be pulled.
    @State private var nudged: String?
    @State private var outside = false
    @State private var sway = false
    @State private var hop = false
    @State private var trip: Task<Void, Never>?

    private var outfit: String { get { room.outfit } nonmutating set { room.outfit = newValue } }
    private var look: Int { get { room.look } nonmutating set { room.look = newValue } }
    private var friendsText: String { get { room.friendsText } nonmutating set { room.friendsText = newValue } }
    private var weatherName: String { get { room.weatherName } nonmutating set { room.weatherName = newValue } }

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
        /// Allowed vertical center range so dragged finished girls stay on the floor/ground.
        let floorY: ClosedRange<CGFloat>
        let bin: CGPoint

        static let friendSize: CGFloat = 340

        static let lying = Layout(size: CGSize(width: 1080, height: 810), girl: CGPoint(x: 540, y: 270), girlSize: 560,
                                  tray: CGRect(x: 24, y: 600, width: 936, height: 192), rows: 2, done: CGPoint(x: 1018, y: 696),
                                  friends: [CGPoint(x: 290, y: 345), CGPoint(x: 790, y: 345), CGPoint(x: 128, y: 365), CGPoint(x: 952, y: 365)],
                                  floorY: 325...375,
                                  bin: CGPoint(x: 1018, y: 580))
        static let standing = Layout(size: CGSize(width: 810, height: 1080), girl: CGPoint(x: 405, y: 366), girlSize: 690,
                                     tray: CGRect(x: 24, y: 772, width: 660, height: 290), rows: 3, done: CGPoint(x: 746, y: 917),
                                     friends: [CGPoint(x: 196, y: 485), CGPoint(x: 614, y: 485), CGPoint(x: 86, y: 515), CGPoint(x: 724, y: 515)],
                                     floorY: 460...545,
                                     bin: CGPoint(x: 746, y: 790))

        /// The part of the screen where a dropped garment lands on her.
        var dropZone: CGRect {
            CGRect(x: girl.x - girlSize * 0.36, y: 0, width: girlSize * 0.72, height: tray.minY)
        }

        /// Where the finished girls stand: where the child put them, or else on their own spot.
        func places(_ all: [DressFriend]) -> [CGPoint] {
            all.map { $0.place.map { spot(CGPoint(x: $0.x * size.width, y: $0.y * size.height)) } ?? friends[$0.stand] }
        }

        /// The nearest point where a finished girl stands on the floor/ground, beside the girl who gets dressed.
        func spot(_ p: CGPoint) -> CGPoint {
            let side = girlSize * 0.3
            let x = abs(p.x - girl.x) < side ? girl.x + (p.x < girl.x ? -side : side) : p.x
            return CGPoint(x: min(max(x, 70), size.width - 70), y: min(max(p.y, floorY.lowerBound), floorY.upperBound))
        }

        func overBin(_ p: CGPoint) -> Bool { hypot(p.x - bin.x, p.y - bin.y) < 80 }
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
                if !outside {
                    stage(layout)
                    if !friends.isEmpty { bin(layout) }
                }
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
                let lifted: (id: String, at: CGPoint)? =
                    (drag?.moved == true ? drag.map { ($0.id, $0.at) } : nil)
                    ?? (hold?.moved == true ? hold.flatMap { h in h.garment.map { ($0, h.at) } } : nil)
                if let lifted {
                    thing(lifted.id)
                        .frame(width: 150, height: 150)
                        .position(x: lifted.at.x, y: lifted.at.y - 30)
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
        .onChange(of: phase) { _, now in
            if now == .background { goHome() } // iPadOS may close the app before she comes back
        }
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
            .offset(y: -75)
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
            ForEach(Array(zip(friends, layout.places(friends)).enumerated()), id: \.element.0.stand) { i, one in
                let held = hold?.friend == i ? hold : nil
                DressedGirl(clothes: one.0.clothes, look: one.0.look, size: Layout.friendSize)
                    .scaleEffect(held.map { layout.overBin($0.at) } == true ? 0.6 : 1)
                    .position(held.map { CGPoint(x: one.1.x + $0.at.x - $0.from.x, y: one.1.y + $0.at.y - $0.from.y) } ?? one.1)
                    // A balloon floats behind the others, not in front of a face; one in the hand is in front of all.
                    .zIndex(held != nil ? 1 : (one.0.clothes.contains { $0.id == "balloon" } ? -1 : 0))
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
    private static let touch: [DressGarment.Slot] = [.wrist, .held, .bag, .face, .hat, .band, .neck, .jewel, .feet, .socks, .back, .coat, .body, .shirt, .legs, .skirt]

    private func girl(_ layout: Layout) -> some View {
        let shown = (hold?.moved == true ? hold?.garment : nil).map { lifted in
            worn.filter { $0.id != lifted }
        } ?? worn
        return DressedGirl(clothes: shown, look: look, size: layout.girlSize)
        .allowsHitTesting(false) // the stage over her takes the finger
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kislány")
        .accessibilityValue(worn.map(\.id).joined(separator: ","))
        .accessibilityIdentifier("dress-girl")
        .scaleEffect(x: 1, y: hop ? 1.03 : 1, anchor: .bottom)
        .rotationEffect(.degrees(sway ? 3 : (outside ? -3 : 0)), anchor: UnitPoint(x: 0.5, y: 0.96))
        .position(layout.girl)
    }

    /// Takes the finger for all the girls: what is drawn of the one in front comes first, then the finished ones behind her.
    private func stage(_ layout: Layout) -> some View {
        Color.clear
            .frame(width: layout.size.width, height: layout.tray.minY - Self.shelfHeight)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named("dress"))
                    .updating($hold) { v, state, _ in
                        let far = hypot(v.translation.width, v.translation.height) > 14
                        if state == nil || state?.from != v.startLocation {
                            let who = friend(at: v.startLocation, layout)
                            let item = who == nil ? garment(at: inGirl(v.startLocation, layout))?.id : nil
                            state = Hold(friend: who, garment: item, from: v.startLocation, at: v.location, moved: far)
                        } else {
                            state?.at = v.location
                            if far { state?.moved = true }
                        }
                    }
                    .onEnded { v in
                        if let i = friend(at: v.startLocation, layout) {
                            put(i, from: v.startLocation, to: v.location, layout)
                        } else {
                            let start = inGirl(v.startLocation, layout)
                            let far = hypot(v.translation.width, v.translation.height) > 14
                            if let g = garment(at: start) {
                                let droppedOff = !layout.dropZone.contains(v.location) || v.location.y >= layout.tray.minY - Self.shelfHeight
                                if !far || droppedOff {
                                    takeOff(g)
                                } else {
                                    Sound.pop.play()
                                    bounce()
                                }
                            } else if !far, DressClothes.girl.contains(start) {
                                Sound.giggle.play()
                                bounce()
                            }
                        }
                    })
            .position(x: layout.size.width / 2, y: (layout.tray.minY - Self.shelfHeight) / 2)
            .accessibilityHidden(true)
    }

    /// A point of the screen on the 1024 x 1024 girl.
    private func inGirl(_ p: CGPoint, _ layout: Layout) -> CGPoint {
        let k = layout.girlSize / 1024
        return CGPoint(x: (p.x - layout.girl.x) / k + 512, y: (p.y - layout.girl.y) / k + 512)
    }

    /// The finished girl under the finger, the front one first.
    private func friend(at p: CGPoint, _ layout: Layout) -> Int? {
        let mine = inGirl(p, layout)
        if DressPiece.all(worn, look: look).contains(where: { DressPicture.shows($0.name, in: $0.box, at: mine) }) { return nil }
        let k = Layout.friendSize / 1024, places = layout.places(friends)
        return friends.indices.last {
            // Roughly her body; a child's finger need not hit a line.
            DressClothes.girl.insetBy(dx: -40, dy: -20).contains(CGPoint(x: (p.x - places[$0].x) / k + 512, y: (p.y - places[$0].y) / k + 512))
        }
    }

    /// She stays where the finger lets her go; over the bin she goes. The others keep their places.
    private func put(_ i: Int, from: CGPoint, to: CGPoint, _ layout: Layout) {
        guard hypot(to.x - from.x, to.y - from.y) > 14 else { return Sound.giggle.play() }
        var spots = layout.places(friends)
        spots[i] = layout.spot(CGPoint(x: spots[i].x + to.x - from.x, y: spots[i].y + to.y - from.y))
        var all = zip(friends, spots).map {
            DressFriend(look: $0.look, clothes: $0.clothes, stand: $0.stand, place: CGPoint(x: $1.x / layout.size.width, y: $1.y / layout.size.height))
        }
        if layout.overBin(to) {
            Sound.clear.play()
            all.remove(at: i)
        } else {
            Sound.pop.play()
        }
        friendsText = DressFriend.write(all)
    }

    /// A finished girl dropped here goes; her picture stays in Kész rajzok.
    private func bin(_ layout: Layout) -> some View {
        let over = hold.map { $0.friend != nil && layout.overBin($0.at) } ?? false
        return Image("fn_trash")
            .resizable()
            .scaledToFit()
            .padding(12)
            .frame(width: 84, height: 84)
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Cartoon.delete))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Cartoon.ink, lineWidth: 4))
            .scaleEffect(over ? 1.25 : 1)
            .animation(.easeOut(duration: 0.15), value: over)
            .position(layout.bin)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel("Törlés")
            .accessibilityIdentifier("dress-bin")
    }

    /// Where a tap takes off a dress, a coat or trousers.
    private static let torso = CGRect(x: 280, y: 520, width: 430, height: 340)
    /// What shows of them below a coat.
    private static let legs = CGRect(x: 340, y: 860, width: 312, height: 50)
    /// With the torso, where a tap is on her and not on the cape or the wings behind her.
    private static let head = CGRect(x: 300, y: 130, width: 390, height: 390)

    private func garment(at p: CGPoint) -> DressGarment? {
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
            case .legs, .skirt: front = clothes.contains { $0.slot == .coat || $0.slot == .body } ? Self.legs : Self.torso.union(Self.legs)
            // One on each hand: the body between them does not count.
            case .wrist: front = g.top.flatMap { abs(p.x - $0.midX) > $0.width / 2 - 60 ? $0 : nil }
            // Their boxes are large and mostly empty: only what is drawn counts.
            case .held, .bag, .back: front = g.top.flatMap { DressPicture.shows("dress_\(g.id)_top", in: $0, at: p) ? $0 : nil }
            default: front = g.top
            }
            if front?.contains(p) == true { return g }
        }
        // Last what shows of a cape or wings behind her.
        if let g = clothes.first(where: { $0.slot == .back }), g.back?.contains(p) == true, !Self.torso.contains(p), !Self.head.contains(p) {
            return g
        }
        return nil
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
        case .tops: look = ("dress_sweater_tray", "Pulcsik és nadrágok")
        case .skirts: look = ("dress_pinkskirt_tray", "Szoknyák")
        case .shoes: look = ("dress_wellies_top", "Zoknik és cipők")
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
            .offset(y: nudged == g.id ? -14 : 0)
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
                            if on { takeOff(g) } else { nudge(g) }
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

    /// A tap does not put it on (Balázs, 2026-12-30): it hops towards her, so the child sees that it wants to be pulled.
    private func nudge(_ g: DressGarment) {
        Sound.tap.play()
        withAnimation(.easeOut(duration: 0.12)) { nudged = g.id }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.45).delay(0.12)) { nudged = nil }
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
        let others = Array(friends.suffix(DressFriend.most - 1))
        // The first spot where nobody stands, or else the one with the most room.
        let layout = Layout.lying, places = layout.places(others)
        let space = layout.friends.map { spot in places.map { hypot($0.x - spot.x, $0.y - spot.y) }.min() ?? 1000 }
        let best = space.firstIndex { $0 > 90 } ?? space.indices.max { space[$0] < space[$1] } ?? 0
        let numbers = (0..<DressFriend.most).filter { n in !others.contains { $0.stand == n } }
        let stand = numbers.contains(best) ? best : numbers[0], at = layout.friends[best]
        let place = stand == best ? nil : CGPoint(x: at.x / layout.size.width, y: at.y / layout.size.height)
        friendsText = DressFriend.write(others + [DressFriend(look: look, clothes: worn, stand: stand, place: place)])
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
