import Foundation

// Written by tools/dress_up.py: do not edit by hand.

/// One garment of the dress-up game (Öltöztető). The boxes say where its pictures lie on the 1024 x 1024 girl.
struct DressGarment: Identifiable {
    enum Slot: String, CaseIterable { case body, hat, face, neck, back, feet }

    let id: String
    let slot: Slot
    let title: String
    /// `dress_<id>_top` over the girl, `_under` the bare legs under the shoes, `_back` behind the girl.
    let top: CGRect
    let under: CGRect?
    let back: CGRect?
}

enum DressClothes {
    static let girl = CGRect(x: 269, y: 131, width: 453, height: 858)
    static let all: [DressGarment] = [
        DressGarment(id: "dresswinter", slot: .body, title: "Zöld ruha", top: CGRect(x: 293, y: 514, width: 406, height: 370), under: CGRect(x: 389, y: 852, width: 214, height: 39), back: nil),
        DressGarment(id: "dresssummer", slot: .body, title: "Sárga ruha", top: CGRect(x: 333, y: 520, width: 326, height: 354), under: CGRect(x: 390, y: 851, width: 213, height: 29), back: nil),
        DressGarment(id: "rain", slot: .body, title: "Esőkabát", top: CGRect(x: 298, y: 494, width: 396, height: 374), under: CGRect(x: 388, y: 846, width: 216, height: 32), back: nil),
        DressGarment(id: "hatknit", slot: .hat, title: "Bojtos sapka", top: CGRect(x: 287, y: 34, width: 418, height: 319), under: nil, back: nil),
        DressGarment(id: "hatstraw", slot: .hat, title: "Szalmakalap", top: CGRect(x: 185, y: 79, width: 622, height: 326), under: nil, back: nil),
        DressGarment(id: "boots", slot: .feet, title: "Bundás csizma", top: CGRect(x: 356, y: 858, width: 280, height: 132), under: nil, back: nil),
        DressGarment(id: "wellies", slot: .feet, title: "Gumicsizma", top: CGRect(x: 352, y: 842, width: 288, height: 151), under: nil, back: nil),
    ]
}
