import SwiftUI
import UniformTypeIdentifiers

/// The order of the cards on the home screen, as the family set it: hold a card, drag it to its new place.
/// Each group (drawing, tasks) keeps its own order, stored as a comma-separated list of card ids.
enum MenuOrder {
    static let drawingKey = "menu.order.drawing"
    static let tasksKey = "menu.order.tasks"

    /// Every card exactly once: the saved ones in their saved order, then the ones the save does not know
    /// (a new game comes last). An id that no longer exists is dropped, so no save can hide or double a game.
    static func ids(saved: String, all: [String]) -> [String] {
        var result: [String] = []
        for id in saved.split(separator: ",").map(String.init) + all where all.contains(id) && !result.contains(id) {
            result.append(id)
        }
        return result
    }

    /// `ids` with the card moved to the place of `target`.
    static func moving(_ card: String, to target: String, in ids: [String]) -> [String] {
        guard card != target, let from = ids.firstIndex(of: card), let to = ids.firstIndex(of: target) else { return ids }
        var result = ids
        result.remove(at: from)
        result.insert(card, at: to)
        return result
    }
}

/// The card under the finger. Each drag has its own token, so the late end of an older one cannot stop a new one.
struct CardDrag: Equatable {
    let id: String
    let token = UUID()
    var pale = true
}

final class DragLog: ObservableObject {
    static let shared = DragLog()
    @Published var text = "start"
    static func add(_ s: String) {
        let t = String(format: "%.2f", Date().timeIntervalSince1970.truncatingRemainder(dividingBy: 1000))
        DispatchQueue.main.async { shared.text += " | \(t) \(s)" }
    }
}

struct DragLogView: View {
    @ObservedObject var log = DragLog.shared
    var body: some View { Text(log.text).font(.system(size: 6)).lineLimit(1).accessibilityIdentifier("drag-log").accessibilityLabel(log.text) }
}

/// What travels with the finger. It only tells when the drag is over (dropped or cancelled), so a card never stays pale.
private final class CardProvider: NSItemProvider {
    var onEnd: (() -> Void)?

    deinit {
        guard let onEnd else { return }
        DispatchQueue.main.async(execute: onEnd)
    }
}

/// The cards make room as soon as the dragged card is over one of them, and the order is saved at once.
private struct CardDrop: DropDelegate {
    let target: String
    @Binding var drag: CardDrag?
    let move: (_ card: String, _ target: String) -> Void

    func dropEntered(info: DropInfo) {
        DragLog.add("enter \(target) drag=\(drag?.id ?? "nil")")
        guard let card = drag?.id, card != target else { return }
        move(card, target)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }

    func performDrop(info: DropInfo) -> Bool {
        DragLog.add("drop \(target)")
        drag = nil
        return true
    }
}

/// Hold and drag, as on the iPad home screen (the system's own drag, so scrolling and taps stay as they were).
/// There is no edit mode: a card that is only held and let go stays where it was.
struct MovableCard: ViewModifier {
    let id: String
    @Binding var drag: CardDrag?
    let move: (_ card: String, _ target: String) -> Void

    func body(content: Content) -> some View {
        content
            .contentShape(.dragPreview, RoundedRectangle(cornerRadius: 32, style: .continuous))
            .opacity(drag?.id == id && drag?.pale == true ? 0.35 : 1)
            .onDrag {
                let new = CardDrag(id: id)
                drag = new
                DragLog.add("lift \(id)")
                // In case the system never reports the end of the drag.
                DispatchQueue.main.asyncAfter(deadline: .now() + 15) { if drag?.token == new.token { drag?.pale = false } }
                let provider = CardProvider()
                provider.onEnd = { DragLog.add("end \(id)"); if drag?.token == new.token { drag = nil } }
                // Only for this app: nothing lands in another one beside it.
                provider.registerDataRepresentation(forTypeIdentifier: UTType.data.identifier, visibility: .ownProcess) { done in
                    done(Data(id.utf8), nil)
                    return nil
                }
                return provider
            }
            .onDrop(of: [UTType.data], delegate: CardDrop(target: id, drag: $drag, move: move))
    }
}
