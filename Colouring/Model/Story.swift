import SwiftUI

/// A picture story (Mese), read from Colouring/Stories/story-<id>.json. tools/draw_story.py writes these files and explains them.
struct Story: Decodable, Identifiable {
    let id: String
    /// Only read aloud and for VoiceOver: the child's screen shows no text.
    let title: String
    /// The page that is the cover of the book, in `colours`.
    let cover: Int
    let colours: [String: Hex]
    let pages: [Page]
    /// Pages that differ by the colour the child gave to one part.
    let doors: Doors?

    /// A page is drawn on 1024 x 768. The scenery goes on past both sides, for wider iPads.
    static let size = CGSize(width: 1024, height: 768)

    /// The books in the order of the shelf.
    private static let ids = ["star", "snow", "rain", "dragon", "train", "butterfly", "egg", "chameleon", "door"]

    static let all: [Story] = ids.compactMap { id in
        guard let url = Bundle.main.url(forResource: "story-\(id)", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let story = try? JSONDecoder().decode(Story.self, from: data), story.pages.indices.contains(story.cover) else {
            assertionFailure("story-\(id).json is missing or broken")
            return nil
        }
        return story
    }

    /// Page `n` for these colours: behind a coloured door there may be another world.
    func page(_ n: Int, colours: [String: UInt32]) -> Page {
        guard let doors, let colour = colours[doors.area], let world = doors.rule[String(format: "%06X", colour)],
              let other = doors.pages[world]?[String(n)] else { return pages[n] }
        return other
    }

    /// "b1" for the zones "b1", "b1b" and "b1c" of a balloon.
    static func kind(_ area: String) -> String { area.last?.isLetter == true ? String(area.dropLast()) : area }

    struct Doors: Decodable {
        /// The part whose colour decides.
        let area: String
        /// A colour ("79B4EC") and the name of its world.
        let rule: [String: String]
        /// The pages of each world, by the number of the page (0 is the first) as text.
        let pages: [String: [String: Page]]
    }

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
        /// Only what is inside this second path shows and takes a tap: a stripe on a balloon.
        let within: Outline?
        let fill: Hex?
        let area: String?
        /// Only wears the colour of the area (the chameleon on the flower): when that is white, another zone of the same kind gives it.
        let kin: Bool?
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

        var bounds: CGRect {
            guard let d else { return rect.flatMap(CGRect.init(numbers:)) ?? .null }
            return within.map { $0.path.boundingRect.intersection(d.path.boundingRect) } ?? d.path.boundingRect
        }

        /// The child's colour of this part, white until there is one.
        func paint(_ colours: [String: UInt32]) -> UInt32 {
            guard let area else { return 0xFFFFFF }
            if let own = colours[area] { return own }
            guard kin == true else { return 0xFFFFFF }
            let kind = Story.kind(area)
            return colours.keys.filter { Story.kind($0) == kind }.min().flatMap { colours[$0] } ?? 0xFFFFFF
        }

        /// The point is on the shape itself.
        func covers(_ p: CGPoint) -> Bool { (d?.path.contains(p) ?? false) && (within?.path.contains(p) ?? true) }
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

/// Where the child is in a story and what is coloured. Kept on the iPad, so a story left half way goes on.
struct StoryProgress: Codable {
    var page = 0
    var colours: [String: UInt32] = [:]

    private static func key(_ story: Story) -> String { "story2.\(story.id)" }
    private static func coverKey(_ story: Story) -> String { "story2-cover.\(story.id)" }
    /// Saved before 2026-12-24, when one tap coloured all zones of a kind.
    private static func oldKey(_ story: Story) -> String { "story.\(story.id)" }
    private static func oldCoverKey(_ story: Story) -> String { "story-cover.\(story.id)" }

    /// The old colours on all zones of their kind.
    private static func spread(_ old: [String: UInt32], over story: Story) -> [String: UInt32] {
        Dictionary(uniqueKeysWithValues: story.colours.keys.compactMap { zone in old[Story.kind(zone)].map { (zone, $0) } })
    }

    private static func place(_ story: Story) -> StoryProgress? {
        if let saved = read(StoryProgress.self, key(story)) { return saved }
        return read(StoryProgress.self, oldKey(story)).map { StoryProgress(page: $0.page, colours: spread($0.colours, over: story)) }
    }

    private static func read<T: Decodable>(_ type: T.Type, _ key: String) -> T? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }

    /// The saved place; a story that was read to the end starts again.
    static func load(_ story: Story) -> StoryProgress {
        guard let saved = place(story),
              saved.page >= 0, saved.page < story.pages.count - 1 else { return StoryProgress() }
        return saved
    }

    /// The child's latest colour of every part, for the cover on the shelf. It stays when the book starts again, white.
    static func latest(_ story: Story) -> [String: UInt32] {
        // A book coloured before the shelf showed this has only its saved place, also when it was read to the end.
        let cover = read([String: UInt32].self, coverKey(story))
            ?? read([String: UInt32].self, oldCoverKey(story)).map { spread($0, over: story) } ?? [:]
        return (place(story)?.colours ?? [:]).merging(cover) { $1 }
    }

    func save(_ story: Story) {
        // Before the place is written: starting again empties its colours.
        if let data = try? JSONEncoder().encode(Self.latest(story).merging(colours) { $1 }) {
            UserDefaults.standard.set(data, forKey: Self.coverKey(story))
        }
        if let data = try? JSONEncoder().encode(self) { UserDefaults.standard.set(data, forKey: Self.key(story)) }
    }
}
