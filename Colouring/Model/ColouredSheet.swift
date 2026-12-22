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

    /// Slow (it finds the sheet's areas): runs off the main thread. `maxSide`: longest side of the result in pixels.
    /// A sheet without a colour map comes back as its lines on the pale paper. nil: the file cannot be read.
    static func picture(theme: Theme, sheet: SheetInfo, maxSide: CGFloat) async -> UIImage? {
        let url = theme.url(for: sheet.image)
        let barrierURL = sheet.barrier.map { theme.url(for: $0) }
        let colours = sheet.colours ?? []
        let paper = paper(for: sheet.id)
        return await Task.detached(priority: .userInitiated) { () -> UIImage? in
            guard let line = UIImage(contentsOfFile: url.path)?.cgImage else { return nil }
            var painted: CGImage?
            if !colours.isEmpty {
                let barrier = barrierURL.flatMap { UIImage(contentsOfFile: $0.path)?.cgImage }
                painted = RegionMap.build(lineArt: line, barrier: barrier, sameColour: colours)?
                    .colouredPicture(lineArt: line, colours: colours, paper: paper)
            }
            return shrink(painted ?? line, maxSide: maxSide, paper: paper)
        }.value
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
