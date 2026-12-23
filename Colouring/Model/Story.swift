import SwiftUI

/// The picture story (Mese), read from Colouring/Stories/star.json. tools/draw_story.py writes that file and explains it.
struct Story: Decodable {
    let pages: [Page]

    /// A page is drawn on 1024 x 768. The scenery goes on past both sides, for wider iPads.
    static let size = CGSize(width: 1024, height: 768)

    static let star: Story = {
        guard let url = Bundle.main.url(forResource: "star", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let story = try? JSONDecoder().decode(Story.self, from: data), !story.pages.isEmpty else {
            assertionFailure("star.json is missing or broken")
            return Story(pages: [])
        }
        return story
    }()

    struct Page: Decodable {
        /// What the voice reads.
        let say: String
        let sky: Hex
        /// The parts the child colours here. Nil on a page that only tells the story.
        let areas: [String]?
        let layers: [Layer]
    }

    struct Layer: Decodable {
        enum Move: String, Decodable { case bob, slow }
        let items: [Item]
        let move: Move?
        let tap: Bool?

        func contains(_ p: CGPoint) -> Bool { items.contains { $0.bounds.contains(p) } }
    }

    struct Item: Decodable {
        enum Face: String, Decodable { case sad, happy }

        let d: Outline?
        let fill: Hex?
        let area: String?
        let line: CGFloat?
        let ink: Hex?
        let alpha: Double?
        let dash: [CGFloat]?
        let when: Face?
        let image: String?
        let rect: [CGFloat]?
        let flip: Bool?
        let clip: [CGFloat]?
        /// x, y, radius
        let glow: [CGFloat]?

        var bounds: CGRect { d?.path.boundingRect ?? rect.flatMap(CGRect.init(numbers:)) ?? .null }
    }

    /// "4A2F3A"
    struct Hex: Decodable {
        let value: UInt32
        var color: Color { Color(rgb: value) }

        init(from decoder: Decoder) throws {
            let box = try decoder.singleValueContainer()
            guard let v = UInt32(try box.decode(String.self), radix: 16) else {
                throw DecodingError.dataCorruptedError(in: box, debugDescription: "not a colour")
            }
            value = v
        }
    }

    /// A path with only the steps M, L, C and Z, all numbers absolute.
    struct Outline: Decodable {
        let path: Path

        init(from decoder: Decoder) throws {
            let box = try decoder.singleValueContainer()
            let text = try box.decode(String.self)
            var path = Path()
            var step: Character = " "
            var numbers: [CGFloat] = []
            var word = ""
            func endWord() throws {
                guard !word.isEmpty else { return }
                guard let v = Double(word) else {
                    throw DecodingError.dataCorruptedError(in: box, debugDescription: "not a number: \(word)")
                }
                numbers.append(CGFloat(v))
                word = ""
            }
            func endStep() throws {
                try endWord()
                let p = stride(from: 0, to: numbers.count - 1, by: 2).map { CGPoint(x: numbers[$0], y: numbers[$0 + 1]) }
                numbers = []
                switch (step, p.count) {
                case (" ", 0): break
                case ("M", 1): path.move(to: p[0])
                case ("L", 1): path.addLine(to: p[0])
                case ("C", 3): path.addCurve(to: p[2], control1: p[0], control2: p[1])
                case ("Z", 0): path.closeSubpath()
                default: throw DecodingError.dataCorruptedError(in: box, debugDescription: "bad step \(step)")
                }
            }
            for c in text {
                if c == " " {
                    try endWord()
                } else if c.isLetter {
                    try endStep()
                    step = c
                } else {
                    word.append(c)
                }
            }
            try endStep()
            self.path = path
        }
    }
}

extension CGRect {
    /// From x, y, width, height.
    init?(numbers n: [CGFloat]) {
        guard n.count == 4 else { return nil }
        self.init(x: n[0], y: n[1], width: n[2], height: n[3])
    }
}

/// Where the child is in the story and what is coloured. Kept on the iPad, so a story left half way goes on.
struct StoryProgress: Codable {
    var page = 0
    var colours: [String: UInt32] = [:]

    private static let key = "story.star"

    /// The saved place; a story that was read to the end starts again.
    static func load() -> StoryProgress {
        guard let data = UserDefaults.standard.data(forKey: key),
              let saved = try? JSONDecoder().decode(StoryProgress.self, from: data),
              Story.star.pages.indices.contains(saved.page), saved.page < Story.star.pages.count - 1 else { return StoryProgress() }
        return saved
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) { UserDefaults.standard.set(data, forKey: Self.key) }
    }
}
