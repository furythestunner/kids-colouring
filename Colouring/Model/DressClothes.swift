import Foundation

// Written by tools/dress_up.py: do not edit by hand.

/// One garment of the dress-up game (Öltöztető). The boxes say where its pictures lie on the 1024 x 1024 girl.
struct DressGarment: Identifiable {
    enum Slot: String, CaseIterable { case body, hat, face, neck, back, feet }

    let id: String
    let slot: Slot
    let title: String
    /// `dress_<id>_top` over the girl, `_back` behind her. The tray shows `_top`, for a garment with a back
    /// `dress_<id>_tray`.
    let top: CGRect?
    let back: CGRect?
    /// `dress_girl_<id>` in place of the girl: she already wears it. Then the shoes; the hem of a skirt or a coat goes over
    /// their shafts, trousers go into them.
    let girl: CGRect?
    let trousers: Bool
}

enum DressClothes {
    static let girl = CGRect(x: 269, y: 131, width: 453, height: 858)
    static let all: [DressGarment] = [
        DressGarment(id: "dresswinter", slot: .body, title: "Zöld ruha", top: CGRect(x: 294, y: 514, width: 404, height: 370), back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858), trousers: false),
        DressGarment(id: "dresssummer", slot: .body, title: "Sárga ruha", top: CGRect(x: 334, y: 521, width: 324, height: 353), back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858), trousers: false),
        DressGarment(id: "gown", slot: .body, title: "Báli ruha", top: CGRect(x: 285, y: 521, width: 423, height: 406), back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858), trousers: false),
        DressGarment(id: "tutu", slot: .body, title: "Tütü", top: CGRect(x: 296, y: 565, width: 400, height: 285), back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858), trousers: false),
        DressGarment(id: "dungarees", slot: .body, title: "Kertésznadrág", top: CGRect(x: 350, y: 518, width: 292, height: 425), back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858), trousers: true),
        DressGarment(id: "pyjamas", slot: .body, title: "Pizsama", top: CGRect(x: 306, y: 523, width: 380, height: 416), back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858), trousers: true),
        DressGarment(id: "rain", slot: .body, title: "Esőkabát", top: CGRect(x: 299, y: 495, width: 394, height: 374), back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858), trousers: false),
        DressGarment(id: "coat", slot: .body, title: "Télikabát", top: CGRect(x: 293, y: 498, width: 406, height: 379), back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858), trousers: false),
        DressGarment(id: "hatknit", slot: .hat, title: "Bojtos sapka", top: CGRect(x: 288, y: 34, width: 417, height: 317), back: nil, girl: nil, trousers: false),
        DressGarment(id: "hatstraw", slot: .hat, title: "Szalmakalap", top: CGRect(x: 185, y: 79, width: 622, height: 325), back: nil, girl: nil, trousers: false),
        DressGarment(id: "wreath", slot: .hat, title: "Virágkoszorú", top: CGRect(x: 274, y: 165, width: 439, height: 138), back: nil, girl: nil, trousers: false),
        DressGarment(id: "rainhat", slot: .hat, title: "Esőkalap", top: CGRect(x: 228, y: 91, width: 535, height: 354), back: nil, girl: nil, trousers: false),
        DressGarment(id: "bunny", slot: .hat, title: "Nyuszifül", top: CGRect(x: 334, y: 35, width: 324, height: 249), back: nil, girl: nil, trousers: false),
        DressGarment(id: "sunglasses", slot: .face, title: "Napszemüveg", top: CGRect(x: 328, y: 315, width: 336, height: 128), back: nil, girl: nil, trousers: false),
        DressGarment(id: "scarf", slot: .neck, title: "Sál", top: CGRect(x: 388, y: 489, width: 219, height: 177), back: nil, girl: nil, trousers: false),
        DressGarment(id: "cape", slot: .back, title: "Köpeny", top: CGRect(x: 387, y: 519, width: 219, height: 94), back: CGRect(x: 175, y: 498, width: 643, height: 386), girl: nil, trousers: false),
        DressGarment(id: "wings", slot: .back, title: "Pillangószárny", top: nil, back: CGRect(x: 75, y: 322, width: 842, height: 533), girl: nil, trousers: false),
        DressGarment(id: "boots", slot: .feet, title: "Bundás csizma", top: CGRect(x: 356, y: 885, width: 280, height: 105), back: nil, girl: nil, trousers: false),
        DressGarment(id: "wellies", slot: .feet, title: "Gumicsizma", top: CGRect(x: 352, y: 854, width: 288, height: 139), back: nil, girl: nil, trousers: false),
        DressGarment(id: "ballet", slot: .feet, title: "Balettcipő", top: CGRect(x: 360, y: 902, width: 272, height: 86), back: nil, girl: nil, trousers: false),
    ]
}
