import SwiftUI
import UIKit

/// A line the child drew, that became a track. The points are parts (0 to 1) of the free area of the screen.
struct RailLine: Identifiable, Equatable, Codable {
    var id = UUID()
    let paint: Int
    let points: [CGPoint]
    /// Only for joined tracks: whether `points` make a ring, and the other routes of the train.
    var ring: Bool?
    var more: [[CGPoint]]?
}

/// An animal, a tree, a flower or a house beside the tracks; `at` is a part (0 to 1) of the free area.
struct RailThing: Identifiable, Equatable, Codable {
    var id = UUID()
    let kind: String
    var at: CGPoint
    /// The track on whose train this animal rides. Without that track it stands at `at` again.
    var train: UUID?
}

final class RailwayModel: ObservableObject {
    static let paints: [(hex: UInt32, name: String)] = [
        (0xEF7C78, "Piros"), (0xF9AE62, "Narancs"), (0xFBD562, "Sárga"), (0x9AD493, "Zöld"),
        (0x79C9C0, "Türkiz"), (0x79B4EC, "Kék"), (0xB99AE6, "Lila"), (0xF9B9CB, "Rózsaszín"),
    ]
    /// These get on the train. The tree, the flower and the house stay where they are.
    static let animals: Set<String> = ["obj_bunny", "obj_cow", "obj_teddy", "obj_hen", "obj_dino"]
    static let kinds: [(picture: String, name: String)] = [
        ("obj_bunny", "Nyuszi"), ("obj_cow", "Tehén"), ("obj_teddy", "Maci"), ("obj_hen", "Tyúk"),
        ("obj_tree", "Fa"), ("obj_flower", "Virág"), ("obj_house", "Ház"), ("obj_dino", "Dínó"),
    ]
    /// More tracks than this would be a tangle: the oldest one goes.
    static let mostLines = 4
    static let mostThings = 24

    @Published var paint = 0
    @Published private(set) var lines: [RailLine] = []
    @Published private(set) var things: [RailThing] = []
    /// The size of the board on which the things stand like this. On a turned iPad the board moves them with their track.
    private(set) var screen = CGSize.zero
    /// How many times a train stopped at a thing (read by the screen test).
    @Published var stops = 0
    /// The tracks that are not shown yet: they grow along the drawn line.
    var fresh: Set<UUID> = []
    /// Where each train is, as a part of its track.
    var places: [UUID: CGFloat] = [:]
    private var history: [Kept] = []

    var empty: Bool { lines.isEmpty && things.isEmpty }
    var canUndo: Bool { !history.isEmpty }

    /// The tracks and the things stay on the iPad, for the next time.
    private struct Kept: Codable {
        var lines: [RailLine]
        var things: [RailThing]
        var screen: CGSize
    }
    private static var file: URL { URL.applicationSupportDirectory.appendingPathComponent("Railway.json") }

    init() {
        guard let data = try? Data(contentsOf: Self.file), let kept = try? JSONDecoder().decode(Kept.self, from: data) else { return }
        show(kept)
    }

    private func show(_ kept: Kept) {
        screen = kept.screen
        lines = kept.lines
        things = kept.things
        getOff()
    }

    /// The animals of a train that is gone stand beside the place of the track again.
    private func getOff() {
        for i in things.indices where !lines.contains(where: { $0.id == things[i].train }) { things[i].train = nil }
    }

    func riders(on line: UUID) -> [RailThing] { things.filter { $0.train == line } }

    /// The train took an animal along. No step of the child: undo goes back to what she did herself.
    func ride(_ id: UUID, on line: UUID) {
        guard let i = things.firstIndex(where: { $0.id == id }) else { return }
        // The last one that got on sits in the last wagon.
        var thing = things.remove(at: i)
        thing.train = line
        things.append(thing)
        save()
    }

    private func save() {
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        guard let data = try? JSONEncoder().encode(Kept(lines: lines, things: things, screen: screen)) else { return }
        try? data.write(to: Self.file, options: .atomic)
    }

    private func keep() {
        history.append(Kept(lines: lines, things: things, screen: screen))
        if history.count > 30 { history.removeFirst() }
    }

    /// Before a change on a turned iPad: the things stand where the board shows them now.
    func stand(_ now: [RailThing], on size: CGSize) {
        screen = size
        if things != now { things = now }
    }

    /// A new track; the `old` ones are parts of it now, and their animals ride on, as many as the train may pull (`most`).
    func add(_ line: RailLine, insteadOf old: [UUID], most: Int) {
        keep()
        lines = Array((lines.filter { !old.contains($0.id) } + [line]).suffix(Self.mostLines))
        var seats = most
        for i in things.indices {
            guard let train = things[i].train, old.contains(train) else { continue }
            things[i].train = seats > 0 ? line.id : nil
            seats -= 1
        }
        getOff()
        save()
    }

    /// A new thing, or (with `id`) a new place for one that is there.
    func put(_ kind: String, at: CGPoint, id: UUID?) -> UUID {
        keep()
        let thing = RailThing(id: id ?? UUID(), kind: kind, at: at)
        things = Array((things.filter { $0.id != thing.id } + [thing]).suffix(Self.mostThings))
        save()
        return thing.id
    }

    /// She has moved a thing herself, once. Until then the bunny shows how (see `RailwayBoardView.showHow`).
    var knowsThings: Bool {
        get { UserDefaults.standard.bool(forKey: "railway.knowsThings") }
        set { UserDefaults.standard.set(newValue, forKey: "railway.knowsThings") }
    }

    /// A thing that came by itself. It is no step of the child: undo takes it away together with the track.
    func bring(_ kind: String, at: CGPoint) -> UUID {
        let thing = RailThing(kind: kind, at: at)
        things.append(thing)
        save()
        return thing.id
    }

    func remove(_ id: UUID) {
        keep()
        things.removeAll { $0.id == id }
        save()
    }

    func undo() {
        guard let last = history.popLast() else { return }
        show(last)
        save()
    }

    func clear() {
        guard !empty else { return }
        keep()
        lines = []
        things = []
        save()
    }

    /// The paint itself, or mixed with white or with the brown of the outlines.
    static func colour(_ paint: Int, white: CGFloat = 0, ink: CGFloat = 0) -> UIColor {
        let hex = paints[min(max(paint, 0), paints.count - 1)].hex
        func part(_ shift: UInt32) -> CGFloat {
            let own = CGFloat((hex >> shift) & 0xFF), dark = CGFloat((Cartoon.inkHex >> shift) & 0xFF)
            return (own + (255 - own) * white + (dark - own) * ink) / 255
        }
        return UIColor(red: part(16), green: part(8), blue: part(0), alpha: 1)
    }
}

/// "Rajzvasút": the child draws a line, it becomes a railway track, and a little train goes along it. Things pulled out
/// of the tray stand beside the track; the train stops at them and toots, and an animal gets on, in a wagon of its own. A line
/// from the end of a track makes it longer, and a line that touches a track of its colour is joined to it.
/// No goal, no score, no voice. Everything is still there the next time; the bin gives an empty field.
struct RailwayView: View {
    @EnvironmentObject private var router: Router
    @StateObject private var model = RailwayModel()

    var body: some View {
        GeometryReader { geo in
            let layout = RailwayLayout(geo.size), k = layout.scale
            ZStack(alignment: .topLeading) {
                RailwayBoard(model: model, lines: model.lines, things: model.things)
                // For the screen test and VoiceOver. Under the buttons: above them it would cover them there.
                Color.clear
                    .allowsHitTesting(false)
                    .accessibilityElement()
                    .accessibilityIdentifier("rail-board")
                    .accessibilityValue("\(model.lines.count)/\(model.things.count)/\(model.stops)/\(model.things.filter { $0.train != nil }.count)")
                panel(layout.paints, radius: 40, k)
                panel(layout.tray, radius: 28, k)
                ForEach(RailwayModel.kinds.indices, id: \.self) { i in
                    // The board takes the touch: a thing must follow the finger out of the tray.
                    Image(RailwayModel.kinds[i].picture)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 80 * k, height: 80 * k)
                        .allowsHitTesting(false)
                        .accessibilityElement()
                        .accessibilityLabel(RailwayModel.kinds[i].name)
                        .accessibilityIdentifier("rail-kind-\(i)")
                        .position(layout.slot(i).scaled(k))
                }
                ForEach(RailwayModel.paints.indices, id: \.self) { i in
                    paintButton(i, k).position(layout.paint(i).scaled(k))
                }
                VStack(spacing: 20) {
                    RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.tapBack() }
                        .accessibilityIdentifier("back")
                    whiteButton("fn_undo", "Visszavonás", "rail-undo", on: model.canUndo, sound: .undo) { model.undo() }
                    whiteButton("fn_trash", "Törlés", "rail-clear", on: !model.empty, sound: .clear) { model.clear() }
                }
                .padding(.trailing, 28)
                .padding(.top, 20)
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .ignoresSafeArea()
        .toolbar(.hidden, for: .navigationBar)
    }

    private func panel(_ box: CGRect, radius: CGFloat, _ k: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius * k, style: .continuous)
        return shape.fill(Color(rgb: 0xFFFDF8))
            .overlay(shape.strokeBorder(Cartoon.ink, lineWidth: 3.5 * k))
            .frame(width: box.width * k, height: box.height * k)
            .position(x: box.midX * k, y: box.midY * k)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func paintButton(_ i: Int, _ k: CGFloat) -> some View {
        let on = model.paint == i
        return Button { Sound.colour.play(); model.paint = i } label: {
            Circle()
                .fill(Color(rgb: RailwayModel.paints[i].hex))
                .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 3.5 * k))
                .frame(width: (on ? 50 : 44) * k, height: (on ? 50 : 44) * k)
                .background(Circle().fill(.white).padding(-7 * k).opacity(on ? 1 : 0))
                .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 4 * k).padding(-9 * k).opacity(on ? 1 : 0))
                .frame(width: 80 * k, height: 72 * k)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(RailwayModel.paints[i].name)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("rail-paint-\(i)")
    }

    private func whiteButton(_ picture: String, _ label: String, _ id: String, on: Bool, sound: Sound,
                             action: @escaping () -> Void) -> some View {
        Button { sound.play(); action() } label: {
            Image(picture).resizable().frame(width: 50, height: 50).frame(width: 72, height: 72)
        }
        .buttonStyle(CartoonButtonStyle(fill: .white, radius: 24))
        .disabled(!on)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }
}

private extension CGPoint {
    func scaled(_ k: CGFloat) -> CGPoint { CGPoint(x: x * k, y: y * k) }
}
