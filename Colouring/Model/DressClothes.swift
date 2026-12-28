import Foundation

// Written by tools/dress_up.py: do not edit by hand.

/// One garment of the dress-up game (Öltöztető). The boxes say where its pictures lie on the 1024 x 1024 girl.
struct DressGarment: Identifiable {
    enum Slot: String, CaseIterable { case body, hat, face, neck, back, feet }

    let id: String
    let slot: Slot
    let title: String
    /// `dress_<id>_top` over the girl, `_under` the bare legs under the shoes, `_back` behind the girl.
    let top: CGRect?
    let under: CGRect?
    let back: CGRect?
}

enum DressClothes {
    static let girl = CGRect(x: 269, y: 131, width: 453, height: 858)
    static let all: [DressGarment] = [
        DressGarment(id: "dresswinter", slot: .body, title: "Zöld ruha", top: CGRect(x: 293, y: 514, width: 406, height: 370), under: CGRect(x: 389, y: 852, width: 213, height: 39), back: nil),
        DressGarment(id: "dresssummer", slot: .body, title: "Sárga ruha", top: CGRect(x: 333, y: 520, width: 326, height: 354), under: CGRect(x: 390, y: 852, width: 212, height: 28), back: nil),
        DressGarment(id: "gown", slot: .body, title: "Báli ruha", top: CGRect(x: 284, y: 519, width: 424, height: 408), under: CGRect(x: 391, y: 901, width: 215, height: 37), back: nil),
        DressGarment(id: "tutu", slot: .body, title: "Tütü", top: CGRect(x: 295, y: 519, width: 402, height: 331), under: CGRect(x: 381, y: 822, width: 228, height: 53), back: nil),
        DressGarment(id: "dungarees", slot: .body, title: "Kertésznadrág", top: CGRect(x: 349, y: 518, width: 294, height: 428), under: nil, back: nil),
        DressGarment(id: "pyjamas", slot: .body, title: "Pizsama", top: CGRect(x: 304, y: 522, width: 383, height: 420), under: nil, back: nil),
        DressGarment(id: "rain", slot: .body, title: "Esőkabát", top: CGRect(x: 298, y: 494, width: 396, height: 374), under: CGRect(x: 388, y: 846, width: 215, height: 32), back: nil),
        DressGarment(id: "coat", slot: .body, title: "Télikabát", top: CGRect(x: 292, y: 496, width: 408, height: 381), under: CGRect(x: 384, y: 855, width: 218, height: 33), back: nil),
        DressGarment(id: "hatknit", slot: .hat, title: "Bojtos sapka", top: CGRect(x: 287, y: 34, width: 418, height: 318), under: nil, back: nil),
        DressGarment(id: "hatstraw", slot: .hat, title: "Szalmakalap", top: CGRect(x: 185, y: 79, width: 622, height: 326), under: nil, back: nil),
        DressGarment(id: "wreath", slot: .hat, title: "Virágkoszorú", top: CGRect(x: 273, y: 159, width: 441, height: 144), under: nil, back: nil),
        DressGarment(id: "rainhat", slot: .hat, title: "Esőkalap", top: CGRect(x: 228, y: 91, width: 535, height: 356), under: nil, back: nil),
        DressGarment(id: "bunny", slot: .hat, title: "Nyuszifül", top: CGRect(x: 333, y: 35, width: 325, height: 251), under: nil, back: nil),
        DressGarment(id: "sunglasses", slot: .face, title: "Napszemüveg", top: CGRect(x: 328, y: 315, width: 336, height: 127), under: nil, back: nil),
        DressGarment(id: "scarf", slot: .neck, title: "Sál", top: CGRect(x: 388, y: 488, width: 220, height: 179), under: nil, back: nil),
        DressGarment(id: "cape", slot: .back, title: "Köpeny", top: CGRect(x: 385, y: 517, width: 223, height: 97), under: nil, back: CGRect(x: 175, y: 498, width: 643, height: 386)),
        DressGarment(id: "wings", slot: .back, title: "Pillangószárny", top: nil, under: nil, back: CGRect(x: 75, y: 322, width: 842, height: 533)),
        DressGarment(id: "boots", slot: .feet, title: "Bundás csizma", top: CGRect(x: 356, y: 858, width: 280, height: 132), under: nil, back: nil),
        DressGarment(id: "wellies", slot: .feet, title: "Gumicsizma", top: CGRect(x: 352, y: 842, width: 288, height: 151), under: nil, back: nil),
        DressGarment(id: "ballet", slot: .feet, title: "Balettcipő", top: CGRect(x: 360, y: 897, width: 272, height: 92), under: nil, back: nil),
    ]
}
