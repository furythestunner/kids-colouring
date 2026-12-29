import SwiftUI
import UIKit

/// Kincskeresés, the second way to play Kaparós kép: five things lie under the cover of a scene. A thing that is rubbed free flies to its shadow on the
/// shelf; with all five there the whole scene shows and the party starts. Same tools as the scratch picture.
struct TreasureView: View {
    @EnvironmentObject private var router: Router
    @AppStorage(ScratchSettings.toolKey) private var toolName = ScratchTool.night.rawValue
    @AppStorage(ScratchSettings.sizeKey) private var size = 1
    @AppStorage(ScratchSettings.growthKey) private var growth = 0
    @State private var hunt: Hunt?
    @State private var round = 0
    @State private var levelsOpen = false
    @State private var onShelf: Set<Int> = []
    @State private var flights: [Flight] = []
    @State private var frames: [String: CGRect] = [:]
    @State private var finished = false
    @State private var party: Celebration?
    @State private var presence = Presence()

    /// Says if the screen still shows, for the steps that come later (a flight that lands).
    private final class Presence { var here = true }

    /// One round: a scene and the five things in it.
    struct Hunt {
        let scene: String
        let picture: CGImage
        let emojis: [String]
        let things: [BuriedThing]
    }

    /// A found thing on its way to the shelf.
    private struct Flight: Identifiable {
        let id: Int
        let emoji: String
        let size: CGFloat
        var at: CGPoint
    }

    private static let scenes = ["scene_room_land", "scene_sea_land", "scene_forest_land"]
    private static let pool: [(emoji: String, asset: String)] = [
        ("🧸", "obj_teddy"), ("⚽️", "obj_ball"), ("🦋", "obj_butterfly"), ("🍄", "obj_mushroom"), ("⭐️", "obj_star"),
        ("🐞", "obj_ladybug"), ("🚗", "obj_car"), ("🍓", "obj_strawberry"), ("🎈", "obj_balloon"), ("🚀", "obj_rocket"),
        ("❤️", "obj_heart"), ("🍪", "obj_cookie"), ("🚂", "obj_train"), ("🌸", "obj_flower"), ("🍌", "obj_banana"),
    ]
    private static let count = 5
    private static let space = "treasure"
    /// The side of a thing on the board, which is 1024 wide.
    private static let side: CGFloat = 130

    private var tool: ScratchTool { ScratchTool(rawValue: toolName) ?? .night }
    private var radius: CGFloat { ScratchSettings.radii[min(max(size, 0), ScratchSettings.radii.count - 1)] }

    var body: some View {
        GeometryReader { space in
            screen(wide: space.size.width > space.size.height)
                .frame(width: space.size.width, height: space.size.height)
        }
        .scratchLevels(open: $levelsOpen, growth: $growth)
        .toolbar(.hidden, for: .navigationBar)
        .animation(.spring(response: 0.35), value: finished)
        .onAppear {
            presence.here = true
            if hunt == nil { next() }
        }
        .onDisappear { presence.here = false }
    }

    private func screen(wide: Bool) -> some View {
        let around = wide ? AnyLayout(HStackLayout(spacing: 20)) : AnyLayout(VStackLayout(spacing: 16))
        return ZStack {
            AppBackground()
            VStack(spacing: wide ? 14 : 24) {
                HStack(spacing: 14) {
                    ScratchChoices(levelsOpen: $levelsOpen)
                    Spacer(minLength: 0)
                    if finished {
                        RoundIconButton(symbol: "arrow.right", size: 90, fill: Cartoon.done, label: "Következő") { next() }
                            .accessibilityIdentifier("treasure-next")
                            .transition(.scale.combined(with: .opacity))
                    }
                    RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.tapBack() }
                        .accessibilityIdentifier("back")
                }
                .frame(height: 90)
                around {
                    ScratchTools(wide: wide)
                    VStack(spacing: 22) {
                        board
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        shelf
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
            .padding(.bottom, 24)

            if let party {
                CelebrationOverlay(party: party) { if self.party?.id == party.id { self.party = nil } }
                    .id(party.id)
            }
        }
        .overlay(alignment: .topLeading) {
            ForEach(flights) { flight in
                ObjectPicture(emoji: flight.emoji, size: flight.size)
                    .position(flight.at)
            }
            .allowsHitTesting(false)
        }
        .coordinateSpace(name: Self.space)
        .onPreferenceChange(TreasureFrames.self) { frames = $0 }
    }

    @ViewBuilder private var board: some View {
        if let hunt {
            ScratchHost(lineArt: hunt.picture, picture: hunt.picture, tool: tool, radius: radius,
                        doneShare: ScratchSettings.defaultShare, growth: growth, things: hunt.things,
                        onFound: found) {}
                .id(round)
                .aspectRatio(ScratchSurface.aspect(of: hunt.picture), contentMode: .fit)
                .transition(.identity)
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .accessibilityIdentifier("treasure-board")
                .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Cartoon.ink, lineWidth: 3).allowsHitTesting(false))
                .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Cartoon.ink).offset(x: 8, y: 8).allowsHitTesting(false))
                .background(track("board"))
        } else {
            Color.clear
        }
    }

    /// The shadows of the five things; a found one gets its colours.
    private var shelf: some View {
        HStack(spacing: 18) {
            ForEach(Array((hunt?.emojis ?? []).enumerated()), id: \.offset) { i, emoji in
                let here = onShelf.contains(i)
                ObjectPicture(emoji: emoji, size: 72)
                    .brightness(here ? 0 : -1)
                    .opacity(here ? 1 : 0.2)
                    .background(track("slot\(i)"))
            }
        }
        .padding(.horizontal, 22)
        .frame(height: 92)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Cartoon.ink).offset(y: 6)
                RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Color(rgb: 0xF2CFA0))
                RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(Cartoon.ink, lineWidth: 3)
            }
        )
        .accessibilityElement()
        .accessibilityIdentifier("treasure-shelf")
        .accessibilityValue("\(onShelf.count)")
    }

    private func track(_ name: String) -> some View {
        GeometryReader { g in
            Color.clear.preference(key: TreasureFrames.self, value: [name: g.frame(in: .named(Self.space))])
        }
    }

    /// Called from the board, once for each thing.
    private func found(_ i: Int) {
        guard let hunt, hunt.emojis.indices.contains(i) else { return }
        PackSound.pair.play(else: .twinkle)
        let now = round, presence = self.presence
        if let board = frames["board"], let slot = frames["slot\(i)"] {
            let scale = board.width / 1024, rect = hunt.things[i].rect
            flights.append(Flight(id: i, emoji: hunt.emojis[i], size: max(72, rect.width * scale),
                                  at: CGPoint(x: board.minX + rect.midX * scale, y: board.minY + rect.midY * scale)))
            // The next pass of the loop, so the flight starts from the place in the picture.
            DispatchQueue.main.async {
                withAnimation(.easeInOut(duration: 0.8)) {
                    if let n = flights.firstIndex(where: { $0.id == i }) { flights[n].at = CGPoint(x: slot.midX, y: slot.midY) }
                }
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            guard presence.here, now == round else { return }
            flights.removeAll { $0.id == i }
            onShelf.insert(i)
            Sound.pop.play()
            if onShelf.count == hunt.emojis.count { win() }
        }
    }

    private func win() {
        guard !finished else { return }
        finished = true
        Sound.fanfare.play()
        party = Celebration.random()
        Speech.praise(.task, interrupt: false)
    }

    /// Another scene, five other things, each in its own part of the picture.
    private func next() {
        let names = Self.scenes.filter { $0 != hunt?.scene }.shuffled()
        guard let scene = names.first, let picture = UIImage(named: scene)?.cgImage else { return }
        let picks = Self.pool.shuffled().prefix(Self.count)
        // Four by three parts of 256 x 256.
        let parts = Array(0..<12).shuffled().prefix(Self.count)
        let margin: CGFloat = 20, room = 256 - Self.side - margin
        let things = zip(picks, parts).map { pick, part in
            BuriedThing(image: UIImage(named: pick.asset)?.cgImage,
                        rect: CGRect(x: CGFloat(part % 4) * 256 + .random(in: margin...room),
                                     y: CGFloat(part / 4) * 256 + .random(in: margin...room), width: Self.side, height: Self.side))
        }
        var t = Transaction(animation: nil)
        t.disablesAnimations = true
        withTransaction(t) {
            hunt = Hunt(scene: scene, picture: picture, emojis: picks.map { $0.emoji }, things: things)
            onShelf = []
            flights = []
            finished = false
            round += 1
        }
    }
}

/// Where the board and the places of the shelf are, for the flight.
private struct TreasureFrames: PreferenceKey {
    static let defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue()) { $1 }
    }
}
