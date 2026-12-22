import UIKit

/// A sheet painted in its real colours, for the games that need a finished picture (puzzle, memory cards).
/// Uses the sheet's colour map, like the scratch picture. The paper gets a pale colour, so no part of the
/// picture is empty white.
enum ColouredSheet {
    private static let papers: [UInt32] = [0xFFF1B0, 0xCDE6FB, 0xC9EFD0, 0xFFD5DF, 0xE3D5FB]

    /// The same sheet always gets the same paper colour.
    static func paper(for sheetID: String) -> UInt32 {
        papers[sheetID.unicodeScalars.reduce(0) { $0 + Int($1.value) } % papers.count]
    }

    /// Longest side of the kept small pictures, in pixels.
    private static let smallSide: CGFloat = 640

    /// The small picture for tiles and memory cards. Painted once, then kept in the Caches folder (iPadOS may
    /// empty it; the picture is then painted again). One sheet at a time: painting needs much memory.
    /// nil: the file cannot be read, or the task was cancelled (the tile scrolled away).
    static func small(theme: Theme, sheet: SheetInfo) async -> UIImage? {
        await SmallPictures.shared.picture(theme: theme, sheet: sheet)
    }

    private actor SmallPictures {
        static let shared = SmallPictures()

        func picture(theme: Theme, sheet: SheetInfo) -> UIImage? {
            guard !Task.isCancelled else { return nil }
            let file = Self.file(theme: theme, sheet: sheet)
            if let kept = UIImage(contentsOfFile: file.path)?.preparingForDisplay() { return kept }
            // The temporary buffers go before the next sheet starts.
            return autoreleasepool {
                guard let image = ColouredSheet.paint(theme: theme, sheet: sheet, maxSide: smallSide) else { return nil }
                try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                try? image.jpegData(compressionQuality: 0.85)?.write(to: file, options: .atomic)
                return image
            }
        }

        /// The name changes with the sheet's picture, its barrier and its colours, so an updated theme gets new pictures.
        private static func file(theme: Theme, sheet: SheetInfo) -> URL {
            func size(_ name: String?) -> Int {
                guard let name else { return 0 }
                let values = try? theme.url(for: name).resourceValues(forKeys: [.fileSizeKey])
                return values?.fileSize ?? 0
            }
            var text = "\(theme.id)|\(sheet.id)|\(size(sheet.image))|\(size(sheet.barrier))"
            for c in sheet.colours ?? [] { text += "|\(c.hex)\(c.at)" }
            var hash: UInt64 = 0xcbf2_9ce4_8422_2325 // FNV-1a: the same in every run, unlike Hasher
            for byte in text.utf8 { hash = (hash ^ UInt64(byte)) &* 0x100_0000_01b3 }
            return URL.cachesDirectory.appendingPathComponent("ColouredSheets", isDirectory: true)
                .appendingPathComponent(String(hash, radix: 16) + ".jpg")
        }
    }

    /// Slow (it finds the sheet's areas): runs off the main thread. `maxSide`: longest side of the result in pixels.
    /// A sheet without a colour map comes back as its lines on the pale paper. nil: the file cannot be read.
    static func picture(theme: Theme, sheet: SheetInfo, maxSide: CGFloat) async -> UIImage? {
        await Task.detached(priority: .userInitiated) { paint(theme: theme, sheet: sheet, maxSide: maxSide) }.value
    }

    private static func paint(theme: Theme, sheet: SheetInfo, maxSide: CGFloat) -> UIImage? {
        guard let line = UIImage(contentsOfFile: theme.url(for: sheet.image).path)?.cgImage else { return nil }
        let colours = sheet.colours ?? []
        let paper = paper(for: sheet.id)
        var painted: CGImage?
        if !colours.isEmpty {
            let barrier = sheet.barrier.flatMap { UIImage(contentsOfFile: theme.url(for: $0).path)?.cgImage }
            painted = RegionMap.build(lineArt: line, barrier: barrier, sameColour: colours)?
                .colouredPicture(lineArt: line, colours: colours, paper: paper)
        }
        return shrink(painted ?? line, maxSide: maxSide, paper: paper)
    }

    private static func shrink(_ image: CGImage, maxSide: CGFloat, paper: UInt32) -> UIImage {
        let w = CGFloat(image.width), h = CGFloat(image.height)
        let scale = min(1, maxSide / max(w, h, 1))
        let size = CGSize(width: (w * scale).rounded(), height: (h * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            UIColor(hex: paper).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            UIImage(cgImage: image).draw(in: CGRect(origin: .zero, size: size))
        }
    }

    /// Every sheet with a colour map: characters first, then the simple pictures, theme by theme.
    static func allSheets(library: ThemeLibrary) -> [(theme: Theme, sheet: SheetInfo)] {
        [ThemeGroup.characters, .basic].flatMap { group in
            library.themes.filter { $0.group == group }.flatMap { theme in
                theme.sheets.filter { $0.colours?.isEmpty == false }.map { (theme: theme, sheet: $0) }
            }
        }
    }

    /// Sheets for a game, in random order: half of them characters (when there are any), half simple pictures.
    /// Only sheets with a colour map, unless no sheet has one.
    static func randomSheets(_ count: Int, library: ThemeLibrary) -> [(theme: Theme, sheet: SheetInfo)] {
        func sheets(_ group: ThemeGroup) -> [(theme: Theme, sheet: SheetInfo)] {
            library.themes.filter { $0.group == group }.flatMap { theme in
                theme.sheets.filter { $0.colours?.isEmpty == false }.map { (theme: theme, sheet: $0) }
            }.shuffled()
        }
        let characters = sheets(.characters), basic = sheets(.basic)
        if characters.isEmpty && basic.isEmpty {
            return Array(library.themes.flatMap { t in t.sheets.map { (theme: t, sheet: $0) } }.shuffled().prefix(count))
        }
        let fromCharacters = min(characters.count, max(count / 2, count - basic.count))
        return Array((characters.prefix(fromCharacters) + basic.prefix(count - fromCharacters)).shuffled())
    }
}
