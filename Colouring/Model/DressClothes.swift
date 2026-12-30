import Foundation

// Written by tools/dress_up.py: do not edit by hand.

/// One garment of the dress-up game (Öltöztető). The boxes say where its pictures lie on the 1024 x 1024 girl.
struct DressGarment: Identifiable {
    enum Slot: String, CaseIterable { case body, coat, legs, shirt, hat, band, face, neck, jewel, wrist, back, feet }

    let id: String
    let slot: Slot
    let title: String
    /// `dress_<id>_top` over the girl and her shoes (of a skirt or a coat only the hem, of trousers nothing), `_back`
    /// behind her. The tray shows `_top`; for a garment for the body, a coat or the back it shows `_tray`.
    let top: CGRect?
    let back: CGRect?
    /// `dress_girl_<id>` in place of the girl: she already wears it. Then the shoes, then `top`.
    let girl: CGRect?
}

enum DressClothes {
    static let girl = CGRect(x: 269, y: 131, width: 453, height: 858)
    static let all: [DressGarment] = [
        DressGarment(id: "dresswinter", slot: .body, title: "Zöld ruha", top: CGRect(x: 294, y: 800, width: 404, height: 84), back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "dresssummer", slot: .body, title: "Sárga ruha", top: CGRect(x: 334, y: 800, width: 324, height: 74), back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "gown", slot: .body, title: "Báli ruha", top: CGRect(x: 285, y: 800, width: 422, height: 127), back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "tutu", slot: .body, title: "Tütü", top: CGRect(x: 316, y: 800, width: 360, height: 50), back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "dungarees", slot: .body, title: "Kertésznadrág", top: nil, back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "pyjamas", slot: .body, title: "Pizsama", top: nil, back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "jeans", slot: .legs, title: "Farmernadrág", top: nil, back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "leggings", slot: .legs, title: "Leggings", top: nil, back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "sweater", slot: .shirt, title: "Pulóver", top: CGRect(x: 304, y: 690, width: 383, height: 66), back: nil, girl: CGRect(x: 269, y: 131, width: 454, height: 858)),
        DressGarment(id: "tshirt", slot: .shirt, title: "Csíkos póló", top: CGRect(x: 382, y: 690, width: 228, height: 62), back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "rain", slot: .coat, title: "Esőkabát", top: CGRect(x: 356, y: 800, width: 280, height: 68), back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "coat", slot: .coat, title: "Télikabát", top: CGRect(x: 343, y: 800, width: 306, height: 77), back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "hatknit", slot: .hat, title: "Bojtos sapka", top: CGRect(x: 288, y: 34, width: 417, height: 317), back: nil, girl: nil),
        DressGarment(id: "hatstraw", slot: .hat, title: "Szalmakalap", top: CGRect(x: 185, y: 79, width: 622, height: 325), back: nil, girl: nil),
        DressGarment(id: "wreath", slot: .hat, title: "Virágkoszorú", top: CGRect(x: 274, y: 165, width: 439, height: 138), back: nil, girl: nil),
        DressGarment(id: "rainhat", slot: .hat, title: "Esőkalap", top: CGRect(x: 228, y: 91, width: 535, height: 354), back: nil, girl: nil),
        DressGarment(id: "bunny", slot: .hat, title: "Nyuszifül", top: CGRect(x: 334, y: 35, width: 324, height: 249), back: nil, girl: nil),
        DressGarment(id: "hairband", slot: .band, title: "Hajpánt", top: CGRect(x: 329, y: 165, width: 335, height: 137), back: nil, girl: nil),
        DressGarment(id: "sunglasses", slot: .face, title: "Napszemüveg", top: CGRect(x: 328, y: 315, width: 336, height: 128), back: nil, girl: nil),
        DressGarment(id: "scarf", slot: .neck, title: "Sál", top: CGRect(x: 388, y: 489, width: 219, height: 177), back: nil, girl: nil),
        DressGarment(id: "beads", slot: .jewel, title: "Gyöngysor", top: CGRect(x: 422, y: 511, width: 148, height: 106), back: nil, girl: nil),
        DressGarment(id: "pendant", slot: .jewel, title: "Szíves nyaklánc", top: CGRect(x: 443, y: 516, width: 106, height: 157), back: nil, girl: nil),
        DressGarment(id: "bracelet", slot: .wrist, title: "Karkötő", top: CGRect(x: 302, y: 679, width: 387, height: 49), back: nil, girl: nil),
        DressGarment(id: "cape", slot: .back, title: "Köpeny", top: CGRect(x: 387, y: 519, width: 219, height: 94), back: CGRect(x: 175, y: 498, width: 643, height: 386), girl: nil),
        DressGarment(id: "wings", slot: .back, title: "Pillangószárny", top: nil, back: CGRect(x: 75, y: 322, width: 842, height: 533), girl: nil),
        DressGarment(id: "boots", slot: .feet, title: "Bundás csizma", top: CGRect(x: 356, y: 885, width: 280, height: 105), back: nil, girl: nil),
        DressGarment(id: "wellies", slot: .feet, title: "Gumicsizma", top: CGRect(x: 352, y: 854, width: 288, height: 139), back: nil, girl: nil),
        DressGarment(id: "sneakers", slot: .feet, title: "Tornacipő", top: CGRect(x: 356, y: 909, width: 280, height: 84), back: nil, girl: nil),
        DressGarment(id: "ballet", slot: .feet, title: "Balettcipő", top: CGRect(x: 360, y: 902, width: 272, height: 86), back: nil, girl: nil),
        DressGarment(id: "sandals", slot: .feet, title: "Szandál", top: CGRect(x: 352, y: 900, width: 287, height: 98), back: nil, girl: nil),
    ]
}
