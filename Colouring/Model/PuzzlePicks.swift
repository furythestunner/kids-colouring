import Foundation

/// The pictures of the puzzle list: 5 per theme (Balázs, 2026-12-22: the full list was too long to choose from).
enum PuzzlePicks {
    static let perTheme = 5

    /// Chosen by eye from the coloured sheets: one big clear subject, several colours, right colours.
    /// Sheet ids per theme id, best first.
    private static let best: [String: [String]] = [
        "hercegnok": ["hercegnok-46", "hercegnok-42", "hercegnok-44", "hercegnok-39", "hercegnok-41"],
        "jegvarazs": ["jegvarazs-08", "jegvarazs-09", "jegvarazs-13", "jegvarazs-11", "jegvarazs-03"],
        "bluey": ["bluey-03", "bluey-06", "bluey-05", "bluey-07", "bluey-09"],
        "mancsorjarat": ["mancsorjarat-15", "mancsorjarat-09", "mancsorjarat-03", "mancsorjarat-14", "mancsorjarat-08"],
        "bogyo": ["bogyo-01", "bogyo-02", "bogyo-04", "bogyo-23", "bogyo-27"],
        "babak": ["babak-01", "babak-12", "babak-09", "babak-10", "babak-05"],
        "mesehosok": ["mesehosok-11", "mesehosok-10", "mesehosok-08", "mesehosok-02", "mesehosok-12"],
        "mese": ["mesevilag-03", "mesevilag-05", "mesevilag-02", "mesevilag-09", "mesevilag-06"],
        "dino": ["dino-02", "dino-11", "dino-07", "dino-03", "dino-08"],
        "ur": ["ur-08", "ur-02", "ur-05", "ur-01", "ur-10"],
        "edesseg": ["edesseg-01", "edesseg-04", "edesseg-03", "edesseg-12", "edesseg-06"],
        "karacsony": ["karacsony-02", "karacsony-11", "karacsony-03", "karacsony-12", "karacsony-04"],
        "hazi": ["hazi-01-kutya", "hazi-02-cica", "hazi-04-malac", "hazi-10-tyuk", "hazi-17-csibe"],
        "vad": ["vad-02b-oroszlan", "vad-07-vizilo", "vad-17b-beka", "vad-05-medve", "vad-09-tigris"],
        "viz": ["viz-02b-teknos", "viz-05b-polip", "viz-03-rak", "viz-01-hal", "viz-04b-tengericsillag"],
        "jarmu": ["jarmu-20b-gozmozdony", "jarmu-22-iskolabusz", "jarmu-15-tengeralattjaro", "jarmu-10b-raketa", "jarmu-19-billenos"],
        "gyumi": ["gyumi-08b-dinnye", "gyumi-05-szolo", "gyumi-06b-cseresznye", "gyumi-04-eper", "gyumi-10-tok"],
        "kert": ["kert-06-pillango", "kert-04-meh", "kert-10-szitakoto", "kert-21-torpe", "kert-05-csiga"],
        "otthon": ["otthon-20-robot", "otthon-16b-torta", "otthon-17-vonat", "otthon-02b-maci", "otthon-18b-hintalo"],
    ]

    /// The chosen sheets of a theme. A theme that is not in the table (a new one), or a sheet that is gone after an
    /// update: the sheets with the most different colours fill the places. Sheets without a colour map never show.
    static func sheets(of theme: Theme) -> [SheetInfo] {
        let usable = theme.sheets.filter { $0.colours?.isEmpty == false }
        let chosen = (best[theme.id] ?? []).compactMap { id in usable.first { $0.id == id } }
        func colourCount(_ sheet: SheetInfo) -> Int { Set((sheet.colours ?? []).map { $0.hex.uppercased() }).count }
        let others = usable.filter { !chosen.contains($0) }.map { (sheet: $0, count: colourCount($0)) }
            .sorted { $0.count > $1.count }.map { $0.sheet }
        return Array((chosen + others).prefix(perTheme))
    }

    /// How hard a picture is as a puzzle: easy, medium, hard (Balázs, 2026-12-22).
    enum Level: Int, CaseIterable {
        case easy, medium, hard

        /// By the number of points in the colour map, about one per area to colour: few big areas are easy, many small
        /// parts are hard. The limits cut the 95 chosen sheets into three groups of about the same size.
        init(_ sheet: SheetInfo) {
            switch (sheet.colours ?? []).filter({ $0.eye != true && $0.iris == nil }).count {
            case ..<30: self = .easy
            case ..<60: self = .medium
            default: self = .hard
            }
        }
    }

    /// The chosen sheets of a level: the characters first, then the simple pictures, theme by theme.
    static func sheets(_ level: Level, library: ThemeLibrary) -> [(theme: Theme, sheet: SheetInfo)] {
        [ThemeGroup.characters, .mascots, .basic].flatMap { group in
            library.themes.filter { $0.group == group }.flatMap { theme in
                sheets(of: theme).filter { Level($0) == level }.map { (theme: theme, sheet: $0) }
            }
        }
    }
}
