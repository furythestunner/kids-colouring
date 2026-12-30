import SwiftUI

/// One picture of the dressed girl of Öltöztető, in the order they lie on each other. The screen and the saved drawing
/// use the same list, so they always look the same.
struct DressPiece: Identifiable {
    let name: String
    /// Where it lies on the 1024 x 1024 girl.
    let box: CGRect
    /// Only these rows of the girl show; nil shows the whole picture.
    var rows: ClosedRange<CGFloat>?
    /// Grey hair is multiplied with this colour.
    var tint: UInt32?

    var id: String { name }

    /// Above this line a coat covers what she wears under it (HEM in tools/dress_up.py).
    private static let hem: CGFloat = 800
    /// And above this one a top (WAIST in the tool).
    private static let waist: CGFloat = 690

    /// The girls: the hair each one comes with. Number 3 has darker skin, and pictures of her own (`_3`).
    private static let own = [("hairbraids", "tintred"), ("hairbob", "tintbrown"), ("hairpigtails", "tintblonde"), ("haircurly", "tintblack")]
    static var looks: Int { own.count }

    /// Her hairstyle and its colour: what was chosen in the tray, or else her own.
    static func hair(_ clothes: [DressGarment], look: Int) -> (style: String, tint: String) {
        (clothes.first { $0.slot == .hair }?.id ?? own[look].0, clothes.first { $0.slot == .tint }?.id ?? own[look].1)
    }

    /// Shoes that show her foot have a picture of their own for the girl with another skin.
    static let feet: Set<String> = ["ballet", "sandals"]

    static func all(_ clothes: [DressGarment], look: Int) -> [DressPiece] {
        let other = look == 3 ? "_3" : ""
        func worn(_ slot: DressGarment.Slot) -> DressGarment? { clothes.first { $0.slot == slot } }
        var pieces: [DressPiece] = []
        func add(_ g: DressGarment?, back: Bool = false) {
            guard let g, let box = back ? g.back : g.top else { return }
            let skin = look == 3 && feet.contains(g.id) ? other : ""
            pieces.append(DressPiece(name: "dress_\(g.id)_\(back ? "back" : "top")\(skin)", box: box))
        }
        func girl(_ g: DressGarment?, rows: ClosedRange<CGFloat>? = nil) {
            if let g, let box = g.girl {
                pieces.append(DressPiece(name: "dress_girl_\(g.id)\(other)", box: box, rows: rows))
            } else {
                pieces.append(DressPiece(name: "dress_girl\(other)", box: DressClothes.girl, rows: rows))
            }
        }
        let dress = worn(.body), coat = worn(.coat), legs = worn(.legs), shirt = worn(.shirt)
        let skirt = legs?.skirt == true ? legs : nil, trousers = skirt == nil ? legs : nil
        add(worn(.back), back: true)
        let hair = Self.hair(clothes, look: look)
        let style = DressClothes.named(hair.style).first, tint = DressClothes.tints[hair.tint]
        func ribbons() {
            if let box = DressClothes.ties[hair.style] { pieces.append(DressPiece(name: "dress_\(hair.style)_tie", box: box)) }
        }
        if let box = style?.back {
            pieces.append(DressPiece(name: "dress_\(hair.style)_back", box: box, tint: tint))
            ribbons()
        }
        // What shows on her legs under a coat or a dress.
        let under = trousers ?? (dress?.top == nil ? dress : nil)
        if let over = coat ?? (trousers == nil ? nil : dress), under != nil || dress != nil || skirt != nil {
            girl(under, rows: hem...1024)
            girl(over, rows: 0...hem + 6) // a little under the hem piece, or a thin gap shows
        } else if let shirt, let legs, coat == nil {
            girl(legs, rows: waist...1024)
            girl(shirt, rows: 0...waist + 6)
            add(shirt)
        } else {
            girl(coat ?? dress ?? shirt ?? legs)
        }
        if let box = style?.top {
            pieces.append(DressPiece(name: "dress_\(hair.style)_front", box: box, tint: tint))
            if style?.back == nil { ribbons() }
        }
        if let socks = worn(.socks), let box = socks.top {
            pieces.append(DressPiece(name: "dress_\(socks.id)_top", box: box))
            // Trousers hide the upper part of them.
            if let long = legs ?? dress, let end = DressClothes.hems[long.id] {
                pieces.append(DressPiece(name: "dress_\(long.id)_hem", box: end))
            }
        }
        add(worn(.feet))
        let wide = dress ?? skirt
        if let wide, let coat, let hem = wide.top, let edge = coat.top {
            // A skirt is wider than the coat: it goes under it and shows a little below it.
            let bottom = max(hem.maxY, edge.maxY + 26)
            pieces.append(DressPiece(name: "dress_\(wide.id)_top", box: CGRect(
                x: edge.minX + edge.width * 0.05, y: bottom - hem.height, width: edge.width * 0.9, height: hem.height)))
        } else {
            add(wide)
        }
        add(coat)
        for slot in [DressGarment.Slot.back, .bag, .wrist, .jewel, .neck, .face, .band, .hat, .held] { add(worn(slot)) }
        return pieces
    }
}

/// A finished outfit as a drawing for Kész rajzok.
enum DressPicture {
    /// It is a drawing on blank paper with this sheet id. It is no figure for the sticker scene.
    static let sheetID = "dress-up"

    /// Something of this picture is drawn at the point, or a finger's width beside it. `box` says where it lies on the girl.
    static func shows(_ name: String, in box: CGRect, at p: CGPoint) -> Bool {
        let reach: CGFloat = 16, side = 5
        let near = CGRect(x: p.x - reach, y: p.y - reach, width: reach * 2, height: reach * 2)
        guard near.intersects(box), let image = UIImage(named: name),
              let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let cg = image.cgImage
        else { return false }
        let k = CGFloat(side) / near.width
        ctx.interpolationQuality = .medium
        // The context counts from the bottom.
        ctx.draw(cg, in: CGRect(x: (box.minX - near.minX) * k, y: (near.maxY - box.maxY) * k, width: box.width * k, height: box.height * k))
        guard let bytes = ctx.data?.assumingMemoryBound(to: UInt8.self) else { return false }
        return (0..<side * side).contains { bytes[$0 * 4 + 3] > 40 }
    }

    @MainActor static func keep(_ clothes: [DressGarment], look: Int, scenery: String, in store: ArtworkStore) {
        guard !clothes.isEmpty, let paint = render(clothes, look: look, scenery: scenery) else { return }
        let now = Date()
        let meta = ArtworkMeta(id: UUID(), themeID: BlankPaper.themeID, sheetID: sheetID, mode: .free, created: now, updated: now,
                               stickers: [], glitter: [], paper: 0xFFFFFF, finished: true)
        store.save(meta: meta, paint: paint, lineArt: BlankPaper.lineArt)
        StickerBook.add(ArtworkMeta.doneSticker(meta.id)) // it stays in Kész rajzok when she paints on it later
    }

    /// The picture of a piece, hair in its colour.
    private static func picture(_ piece: DressPiece) -> UIImage? {
        guard let image = UIImage(named: piece.name), let tint = piece.tint else { return UIImage(named: piece.name) }
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        return UIGraphicsImageRenderer(size: image.size, format: format).image { ctx in
            let all = CGRect(origin: .zero, size: image.size)
            image.draw(in: all)
            UIColor(Color(rgb: tint)).setFill()
            ctx.fill(all, blendMode: .multiply)
            image.draw(in: all, blendMode: .destinationIn, alpha: 1)
        }
    }

    /// The size of a sheet, always lying, with the whole girl in the middle.
    private static func render(_ clothes: [DressGarment], look: Int, scenery: String) -> CGImage? {
        let paper = BlankPaper.lineArt, size = CGSize(width: 1024, height: 768), side: CGFloat = 1176, tall: CGFloat = 740
        let format = UIGraphicsImageRendererFormat()
        format.scale = CGFloat(paper.width) / size.width
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            UIImage(named: scenery)?.draw(in: CGRect(x: (size.width - side) / 2, y: (size.height - side) / 2, width: side, height: side))
            let k = tall / 1024
            ctx.cgContext.translateBy(x: (size.width - tall) / 2, y: 18)
            ctx.cgContext.scaleBy(x: k, y: k)
            for piece in DressPiece.all(clothes, look: look) {
                ctx.cgContext.saveGState()
                if let rows = piece.rows {
                    ctx.cgContext.clip(to: CGRect(x: 0, y: rows.lowerBound, width: 1024, height: rows.upperBound - rows.lowerBound))
                }
                picture(piece)?.draw(in: piece.box)
                ctx.cgContext.restoreGState()
            }
        }.cgImage
    }
}

/// A girl of Öltöztető with what she wears, `size` points high.
struct DressedGirl: View {
    let clothes: [DressGarment]
    let look: Int
    let size: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(DressPiece.all(clothes, look: look)) { part($0) }
        }
        .frame(width: size, height: size, alignment: .topLeading)
    }

    private func part(_ piece: DressPiece) -> some View {
        let k = size / 1024, box = piece.box, rows = piece.rows ?? box.minY...box.maxY
        return Image(piece.name)
            .resizable()
            .colorMultiply(piece.tint.map { Color(rgb: $0) } ?? .white)
            .frame(width: box.width * k, height: box.height * k)
            .mask(alignment: .top) {
                Rectangle()
                    .frame(height: (rows.upperBound - rows.lowerBound) * k)
                    .offset(y: (rows.lowerBound - box.minY) * k)
            }
            .offset(x: box.minX * k, y: box.minY * k)
    }
}

/// A finished girl. She stays in the background while the next one gets dressed.
struct DressFriend {
    let look: Int
    let clothes: [DressGarment]

    /// The background holds this many; the next one takes the place of the oldest (her picture stays in Kész rajzok).
    static let most = 4

    /// Her own number, 0 to 3, and the spot where she stands until the child moves her.
    let stand: Int
    /// Where the child put her, as a part of the screen's width and height.
    let place: CGPoint?

    /// Kept as text: "look:id,id:stand" or "look:id,id:stand:x,y", with | between the girls.
    static func read(_ text: String) -> [DressFriend] {
        var taken = Set<Int>()
        return text.split(separator: "|").suffix(most).compactMap { one in
            let parts = one.split(separator: ":")
            guard parts.count >= 2, let look = Int(parts[0]), (0..<DressPiece.looks).contains(look) else { return nil }
            // Older versions kept no number: then the first free one.
            let kept = parts.count > 2 ? Int(parts[2]).flatMap { (0..<most).contains($0) && !taken.contains($0) ? $0 : nil } : nil
            guard let stand = kept ?? (0..<most).first(where: { !taken.contains($0) }) else { return nil }
            taken.insert(stand)
            let at = parts.count > 3 ? parts[3].split(separator: ",").compactMap { Double($0) } : []
            return DressFriend(look: look, clothes: DressClothes.named(String(parts[1])), stand: stand,
                               place: at.count == 2 ? CGPoint(x: at[0], y: at[1]) : nil)
        }
    }

    static func write(_ friends: [DressFriend]) -> String {
        friends.suffix(most).map { one in
            let at = one.place.map { String(format: ":%.3f,%.3f", locale: Locale(identifier: "en_US_POSIX"), $0.x, $0.y) } ?? ""
            return "\(one.look):\(one.clothes.map(\.id).joined(separator: ",")):\(one.stand)\(at)"
        }.joined(separator: "|")
    }
}

extension DressClothes {
    /// The garments of a text with their ids and commas.
    static func named(_ ids: String) -> [DressGarment] {
        let ids = ids.split(separator: ",").map(String.init)
        return all.filter { ids.contains($0.id) }
    }
}

extension DressGarment {
    /// A skirt lies with the trousers and takes their place; its hem goes over her shoes.
    var skirt: Bool { slot == .legs && top != nil }

    /// She cannot wear both: two of the same kind, a top or a skirt and a dress, or trousers and one with trousers of its own.
    func takesPlace(of other: DressGarment) -> Bool {
        func one(_ a: Slot, _ b: Slot) -> Bool { (slot, other.slot) == (a, b) || (slot, other.slot) == (b, a) }
        if slot == other.slot || one(.body, .shirt) { return true }
        if one(.socks, .feet), DressPiece.feet.contains(slot == .feet ? id : other.id) { return true } // her toes show in them
        return one(.body, .legs) && (skirt || other.skirt || (slot == .body ? top : other.top) == nil)
    }

    /// Its picture in the tray. Hair has none: the tray shows her head with it, and a blob of paint for a colour.
    var tray: String {
        switch slot {
        case .body, .coat, .legs, .shirt, .back, .wrist, .held, .bag: return "dress_\(id)_tray"
        case .hat, .band, .face, .neck, .jewel, .feet, .socks: return "dress_\(id)_top"
        case .hair, .tint: return ""
        }
    }

    /// The part of the tray it lies in.
    var shelf: Shelf {
        switch slot {
        case .body, .coat: return .clothes
        case .shirt, .legs: return .tops
        case .hat, .band: return .hats
        case .hair, .tint: return .hair
        case .face: return .glasses
        case .neck, .jewel, .wrist: return .jewels
        case .feet, .socks: return .shoes
        case .back: return .back
        case .held: return .held
        case .bag: return .bags
        }
    }

    /// In the order of the buttons above the tray.
    enum Shelf: String, CaseIterable {
        case clothes, tops, shoes, hair, hats, glasses, jewels, back, bags, held
    }
}
