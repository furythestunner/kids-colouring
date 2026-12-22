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

/// The card that was lifted last. The system also asks for the drag item once more after the drop, and lets go of the item
/// it got long before the finger does, so neither tells when a drag is over: a lift only notes the card, and the card
/// turns pale only while it really travels over the menu.
struct CardDrag: Equatable {
    var card: String?
    /// Changes with every card the finger reaches; nil = nothing is on its way.
    var step: UUID?
}

/// The cards make room as soon as the dragged card is over one of them, and the order is saved at once.
private struct CardDrop: DropDelegate {
    let target: String
    @Binding var drag: CardDrag
    let move: (_ card: String, _ target: String) -> Void

    func dropEntered(info: DropInfo) {
        guard let card = drag.card else { return }
        let step = UUID()
        drag.step = step
        // A drag that ends outside the menu reports nothing, so the card gets its colour back by itself.
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { if drag.step == step { drag.step = nil } }
        if card != target { move(card, target) }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }

    func performDrop(info: DropInfo) -> Bool {
        drag.step = nil
        return true
    }
}

/// Hold and drag, as on the iPad home screen (the system's own drag, so scrolling and taps stay as they were).
/// There is no edit mode: a card that is only held and let go stays where it was.
struct MovableCard: ViewModifier {
    let id: String
    @Binding var drag: CardDrag
    let move: (_ card: String, _ target: String) -> Void

    @ViewBuilder func body(content: Content) -> some View {
        if UserDefaults.standard.bool(forKey: "test.noDrag") { content } else { movable(content) }
    }

    private func movable(_ content: Content) -> some View {
        content
            .contentShape(.dragPreview, RoundedRectangle(cornerRadius: 32, style: .continuous))
            .opacity(drag.step != nil && drag.card == id ? 0.35 : 1)
            .onDrag {
                drag.card = id
                let provider = NSItemProvider()
                // Only for this app: nothing lands in another one.
                provider.registerDataRepresentation(forTypeIdentifier: UTType.data.identifier, visibility: .ownProcess) { done in
                    done(Data(id.utf8), nil)
                    return nil
                }
                return provider
            }
            .onDrop(of: [UTType.data], delegate: CardDrop(target: id, drag: $drag, move: move))
    }
}

/// A card let go between two others: it stays at the place it already has.
struct GapDrop: DropDelegate {
    @Binding var drag: CardDrag

    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }

    func performDrop(info: DropInfo) -> Bool {
        drag.step = nil
        return true
    }
}
