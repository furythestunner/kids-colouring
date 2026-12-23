import Foundation

/// What the parent sets for the number and letter games (parents' menu, "Tanulás").
enum LearnSettings {
    // MARK: Numbers

    /// Off: Számok goes to 10 and Párosító to 5. On: to 100 and to 10.
    static let bigNumbersKey = "learn.bigNumbers"
    private static var bigNumbers: Bool { UserDefaults.standard.bool(forKey: bigNumbersKey) }
    static var highestTraced: Int { bigNumbers ? 100 : 10 }
    static var highestPaired: Int { bigNumbers ? 10 : 5 }

    // MARK: Letters

    /// The chosen letters with a space between them ("A N ZS"). Empty: every letter.
    static let lettersKey = "learn.letters"

    static func chosen(in stored: String) -> Set<String> {
        Set(stored.split(separator: " ").map(String.init)).intersection(Alphabet.all.map(\.text))
    }

    /// How a choice is stored, in ABC order.
    static func stored(_ letters: Set<String>) -> String {
        Alphabet.all.map(\.text).filter { letters.contains($0) }.joined(separator: " ")
    }

    /// The letters of a typed name or word: "Zsófi" is ZS, Ó, F, I.
    static func lettersInName(_ name: String) -> Set<String> {
        Set(Alphabet.split(name)).intersection(Alphabet.all.map(\.text))
    }

    /// The parent's letters in ABC order, or all 44 when nothing is chosen.
    static var letters: [String] {
        let picked = chosen(in: UserDefaults.standard.string(forKey: lettersKey) ?? "")
        let all = Alphabet.all.map(\.text)
        return picked.isEmpty ? all : all.filter { picked.contains($0) }
    }

    /// Signs that a small child mixes up count as one: "O" with "Ö" or "Q", 6 with 9.
    static func look(_ sign: String) -> String {
        let plain = sign.folding(options: .diacriticInsensitive, locale: nil)
        return ["Q": "O", "9": "6"][plain] ?? plain
    }

    /// `count` letters that look different, in random order: from `chosen` while they last, then from `spare`.
    static func pick(_ count: Int, from chosen: [String], spare: [String]) -> [String] {
        var seen: Set<String> = []
        return Array((chosen.shuffled() + spare.shuffled()).filter { seen.insert(look($0)).inserted }.prefix(count))
    }
}
