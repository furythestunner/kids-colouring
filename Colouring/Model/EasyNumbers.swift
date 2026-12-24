import CoreGraphics

/// The easy colour by number pictures: at most 4 colours, and only big areas have a number (Balázs, 2026-12-23).
enum EasyNumbers {
    static let maxColours = 4
    /// The free room around a digit, as a share of the sheet's width. An area with less room gets no number and
    /// fills by itself at the end.
    static let minRoom: CGFloat = 0.02

    /// Found by `tools/easy_numbers.py` (at most 5 per theme, best first), then looked at: the main parts of the
    /// figure keep their number. Sheet ids per theme id. A new theme shows here after a new run.
    private static let best: [String: [String]] = [
        "babak": ["babak-10", "babak-06", "babak-02", "babak-03", "babak-09"],
        "bluey": ["bluey-02"],
        "bogyo": ["bogyo-01", "bogyo-25"],
        "dino": ["dino-07", "dino-06", "dino-10", "dino-08", "dino-02"],
        "edesseg": ["edesseg-04"],
        "hercegnok": ["hercegnok-39", "hercegnok-29", "hercegnok-44", "hercegnok-42"],
        "karacsony": ["karacsony-10", "karacsony-06", "karacsony-05"],
        "mancsorjarat": ["mancsorjarat-14", "mancsorjarat-09", "mancsorjarat-11", "mancsorjarat-12"],
        "mesehosok": ["mesehosok-02", "mesehosok-12"],
        "gyumi": ["gyumi-06b-cseresznye", "gyumi-04-eper", "gyumi-12-paprika", "gyumi-19-brokkoli"],
        "hazi": ["hazi-11-kakas", "hazi-01-kutya", "hazi-17-csibe", "hazi-03-nyuszi", "hazi-04-malac"],
        "jarmu": ["jarmu-15-tengeralattjaro", "jarmu-14b-ballon", "jarmu-17-villamos"],
        "kert": ["kert-01-virag", "kert-11b-hangya", "kert-02b-fa", "kert-04-meh", "kert-05-csiga"],
        "otthon": ["otthon-03b-baba", "otthon-04b-lufi", "otthon-01-haz", "otthon-21-kacsa", "otthon-02b-maci"],
        "vad": ["vad-12b-koala", "vad-05-medve", "vad-02b-oroszlan", "vad-07-vizilo", "vad-14-bagoly"],
        "viz": ["viz-01-hal", "viz-10-gombahal", "viz-08-kagylo", "viz-07-medusza", "viz-14b-hattyu"],
    ]

    /// The characters first, then the simple pictures, theme by theme. A theme or sheet that is not on the iPad is left out.
    static func sheets(library: ThemeLibrary) -> [(theme: Theme, sheet: SheetInfo)] {
        [ThemeGroup.characters, .mascots, .basic].flatMap { group in
            library.themes.filter { $0.group == group }.flatMap { theme in
                (best[theme.id] ?? []).compactMap { id in
                    theme.sheets.first { $0.id == id && $0.colours?.isEmpty == false }.map { (theme: theme, sheet: $0) }
                }
            }
        }
    }
}
