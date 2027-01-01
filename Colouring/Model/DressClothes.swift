import Foundation

// Written by tools/dress_up.py: do not edit by hand.

/// One garment of the dress-up game (Öltöztető). The boxes say where its pictures lie on the 1024 x 1024 girl.
struct DressGarment: Identifiable {
    enum Slot: String, CaseIterable { case body, coat, legs, skirt, shirt, hat, band, face, neck, jewel, wrist, back, feet, socks, held, bag, hair, tint }

    let id: String
    let slot: Slot
    let title: String
    /// `dress_<id>_top` over the girl and her shoes (of a skirt or a coat only the hem, of trousers nothing), `_back`
    /// behind her. The tray shows `_top`; for a garment for the body, a coat or the back it shows `_tray`.
    let top: CGRect?
    let back: CGRect?
    /// A hairstyle: `dress_<id>_front` over her head (top) and `_back` behind her.
    /// `dress_girl_<id>` in place of the girl: she already wears it. Then the shoes, then `top`.
    let girl: CGRect?
}

enum DressClothes {
    static let girl = CGRect(x: 269, y: 131, width: 454, height: 858)
    /// The ribbons of a hairstyle, `dress_<id>_tie`.
    static let ties: [String: CGRect] = ["hairbraids": CGRect(x: 320, y: 596, width: 352, height: 17), "hairpigtails": CGRect(x: 312, y: 181, width: 369, height: 56)]
    /// The turned-up ends of trousers, `dress_<id>_hem`: they lie over socks.
    static let hems: [String: CGRect] = ["dungarees": CGRect(x: 377, y: 868, width: 237, height: 67), "pyjamas": CGRect(x: 381, y: 868, width: 230, height: 64), "jeans": CGRect(x: 383, y: 868, width: 227, height: 70), "leggings": CGRect(x: 389, y: 868, width: 214, height: 60), "redpants": CGRect(x: 381, y: 868, width: 230, height: 69)]
    static let all: [DressGarment] = [
        DressGarment(id: "dresswinter", slot: .body, title: "Zöld ruha", top: CGRect(x: 294, y: 800, width: 404, height: 84), back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "dresssummer", slot: .body, title: "Sárga ruha", top: CGRect(x: 334, y: 800, width: 324, height: 74), back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "gown", slot: .body, title: "Báli ruha", top: CGRect(x: 285, y: 800, width: 422, height: 127), back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "tutu", slot: .body, title: "Tütü", top: CGRect(x: 316, y: 800, width: 360, height: 50), back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "dotdress", slot: .body, title: "Pöttyös ruha", top: CGRect(x: 346, y: 800, width: 299, height: 67), back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "rainbowdress", slot: .body, title: "Szivárványos ruha", top: CGRect(x: 339, y: 800, width: 314, height: 69), back: nil, girl: CGRect(x: 269, y: 131, width: 454, height: 858)),
        DressGarment(id: "dungarees", slot: .body, title: "Kertésznadrág", top: nil, back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "pyjamas", slot: .body, title: "Pizsama", top: nil, back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "jeans", slot: .legs, title: "Farmernadrág", top: nil, back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "leggings", slot: .legs, title: "Leggings", top: nil, back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "redpants", slot: .legs, title: "Piros nadrág", top: nil, back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "denimshorts", slot: .legs, title: "Farmer rövidnadrág", top: nil, back: nil, girl: CGRect(x: 269, y: 131, width: 454, height: 858)),
        DressGarment(id: "pinkshorts", slot: .legs, title: "Rózsaszín rövidnadrág", top: nil, back: nil, girl: CGRect(x: 269, y: 131, width: 454, height: 858)),
        DressGarment(id: "yellowshorts", slot: .legs, title: "Sárga rövidnadrág", top: nil, back: nil, girl: CGRect(x: 269, y: 131, width: 454, height: 858)),
        DressGarment(id: "stripedshorts", slot: .legs, title: "Csíkos rövidnadrág", top: nil, back: nil, girl: CGRect(x: 269, y: 131, width: 454, height: 858)),
        DressGarment(id: "rainbowshorts", slot: .legs, title: "Szivárványos rövidnadrág", top: nil, back: nil, girl: CGRect(x: 269, y: 131, width: 454, height: 858)),
        DressGarment(id: "denimskirt", slot: .skirt, title: "Farmerszoknya", top: nil, back: nil, girl: CGRect(x: 269, y: 131, width: 454, height: 858)),
        DressGarment(id: "pinkskirt", slot: .skirt, title: "Rózsaszín tüllszoknya", top: nil, back: nil, girl: CGRect(x: 269, y: 131, width: 454, height: 858)),
        DressGarment(id: "dotskirt", slot: .skirt, title: "Pöttyös szoknya", top: nil, back: nil, girl: CGRect(x: 269, y: 131, width: 454, height: 858)),
        DressGarment(id: "plaidskirt", slot: .skirt, title: "Kockás szoknya", top: nil, back: nil, girl: CGRect(x: 269, y: 131, width: 454, height: 858)),
        DressGarment(id: "flowerskirt", slot: .skirt, title: "Virágos szoknya", top: nil, back: nil, girl: CGRect(x: 269, y: 131, width: 454, height: 858)),
        DressGarment(id: "starskirt", slot: .skirt, title: "Csillagos szoknya", top: nil, back: nil, girl: CGRect(x: 269, y: 131, width: 454, height: 858)),
        DressGarment(id: "sweater", slot: .shirt, title: "Pulóver", top: CGRect(x: 304, y: 690, width: 383, height: 66), back: nil, girl: CGRect(x: 269, y: 131, width: 454, height: 858)),
        DressGarment(id: "tshirt", slot: .shirt, title: "Csíkos póló", top: CGRect(x: 382, y: 690, width: 228, height: 62), back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "hoodie", slot: .shirt, title: "Kapucnis felső", top: CGRect(x: 306, y: 690, width: 380, height: 64), back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "starsweater", slot: .shirt, title: "Csillagos pulóver", top: CGRect(x: 304, y: 690, width: 383, height: 71), back: nil, girl: CGRect(x: 269, y: 131, width: 454, height: 858)),
        DressGarment(id: "rainbowsweater", slot: .shirt, title: "Szivárványos pulóver", top: CGRect(x: 303, y: 690, width: 386, height: 74), back: nil, girl: CGRect(x: 269, y: 131, width: 454, height: 859)),
        DressGarment(id: "bearsweater", slot: .shirt, title: "Macis pulóver", top: CGRect(x: 305, y: 690, width: 382, height: 67), back: nil, girl: CGRect(x: 269, y: 131, width: 454, height: 858)),
        DressGarment(id: "snowsweater", slot: .shirt, title: "Hópelyhes pulóver", top: CGRect(x: 303, y: 690, width: 385, height: 66), back: nil, girl: CGRect(x: 269, y: 131, width: 454, height: 858)),
        DressGarment(id: "rain", slot: .coat, title: "Esőkabát", top: CGRect(x: 356, y: 800, width: 280, height: 68), back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "coat", slot: .coat, title: "Télikabát", top: CGRect(x: 343, y: 800, width: 306, height: 77), back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "pinkcoat", slot: .coat, title: "Rózsaszín kabát", top: CGRect(x: 353, y: 800, width: 285, height: 65), back: nil, girl: CGRect(x: 269, y: 131, width: 453, height: 858)),
        DressGarment(id: "hatknit", slot: .hat, title: "Bojtos sapka", top: CGRect(x: 288, y: 34, width: 417, height: 317), back: nil, girl: nil),
        DressGarment(id: "hatstraw", slot: .hat, title: "Szalmakalap", top: CGRect(x: 185, y: 79, width: 622, height: 325), back: nil, girl: nil),
        DressGarment(id: "wreath", slot: .hat, title: "Virágkoszorú", top: CGRect(x: 274, y: 165, width: 439, height: 138), back: nil, girl: nil),
        DressGarment(id: "rainhat", slot: .hat, title: "Esőkalap", top: CGRect(x: 228, y: 91, width: 535, height: 354), back: nil, girl: nil),
        DressGarment(id: "bunny", slot: .hat, title: "Nyuszifül", top: CGRect(x: 334, y: 35, width: 324, height: 249), back: nil, girl: nil),
        DressGarment(id: "crown", slot: .hat, title: "Korona", top: CGRect(x: 378, y: 47, width: 238, height: 132), back: nil, girl: nil),
        DressGarment(id: "cap", slot: .hat, title: "Baseballsapka", top: CGRect(x: 299, y: 86, width: 394, height: 224), back: nil, girl: nil),
        DressGarment(id: "cowboy", slot: .hat, title: "Cowboykalap", top: CGRect(x: 212, y: 51, width: 568, height: 295), back: nil, girl: nil),
        DressGarment(id: "catears", slot: .hat, title: "Cicafül", top: CGRect(x: 317, y: 116, width: 357, height: 195), back: nil, girl: nil),
        DressGarment(id: "hairband", slot: .band, title: "Hajpánt", top: CGRect(x: 329, y: 165, width: 335, height: 137), back: nil, girl: nil),
        DressGarment(id: "sunglasses", slot: .face, title: "Napszemüveg", top: CGRect(x: 328, y: 315, width: 336, height: 128), back: nil, girl: nil),
        DressGarment(id: "roundglasses", slot: .face, title: "Kerek szemüveg", top: CGRect(x: 336, y: 312, width: 320, height: 131), back: nil, girl: nil),
        DressGarment(id: "starglasses", slot: .face, title: "Csillagos szemüveg", top: CGRect(x: 338, y: 290, width: 315, height: 145), back: nil, girl: nil),
        DressGarment(id: "cateyeglasses", slot: .face, title: "Lila szemüveg", top: CGRect(x: 329, y: 318, width: 334, height: 117), back: nil, girl: nil),
        DressGarment(id: "scarf", slot: .neck, title: "Sál", top: CGRect(x: 388, y: 488, width: 219, height: 178), back: nil, girl: nil),
        DressGarment(id: "beads", slot: .jewel, title: "Gyöngysor", top: CGRect(x: 422, y: 511, width: 148, height: 106), back: nil, girl: nil),
        DressGarment(id: "pendant", slot: .jewel, title: "Szíves nyaklánc", top: CGRect(x: 443, y: 516, width: 106, height: 157), back: nil, girl: nil),
        DressGarment(id: "starneck", slot: .jewel, title: "Csillagos nyaklánc", top: CGRect(x: 445, y: 517, width: 102, height: 169), back: nil, girl: nil),
        DressGarment(id: "bracelet", slot: .wrist, title: "Karkötő", top: CGRect(x: 302, y: 679, width: 387, height: 49), back: nil, girl: nil),
        DressGarment(id: "bangles", slot: .wrist, title: "Arany karkötők", top: CGRect(x: 304, y: 665, width: 384, height: 64), back: nil, girl: nil),
        DressGarment(id: "cape", slot: .back, title: "Köpeny", top: CGRect(x: 386, y: 519, width: 219, height: 92), back: CGRect(x: 175, y: 498, width: 643, height: 386), girl: nil),
        DressGarment(id: "bluecape", slot: .back, title: "Csillagos köpeny", top: CGRect(x: 385, y: 519, width: 227, height: 78), back: CGRect(x: 273, y: 502, width: 446, height: 408), girl: nil),
        DressGarment(id: "wings", slot: .back, title: "Pillangószárny", top: nil, back: CGRect(x: 75, y: 322, width: 842, height: 533), girl: nil),
        DressGarment(id: "fairywings", slot: .back, title: "Tündérszárny", top: nil, back: CGRect(x: 65, y: 268, width: 863, height: 581), girl: nil),
        DressGarment(id: "backpack", slot: .back, title: "Hátizsák", top: CGRect(x: 384, y: 521, width: 224, height: 183), back: CGRect(x: 358, y: 501, width: 276, height: 250), girl: nil),
        DressGarment(id: "stripesocks", slot: .socks, title: "Szivárványos zokni", top: CGRect(x: 360, y: 879, width: 271, height: 110), back: nil, girl: nil),
        DressGarment(id: "starsocks", slot: .socks, title: "Csillagos zokni", top: CGRect(x: 360, y: 879, width: 271, height: 110), back: nil, girl: nil),
        DressGarment(id: "heartsocks", slot: .socks, title: "Szíves zokni", top: CGRect(x: 360, y: 879, width: 271, height: 110), back: nil, girl: nil),
        DressGarment(id: "frogsocks", slot: .socks, title: "Békás zokni", top: CGRect(x: 360, y: 879, width: 271, height: 110), back: nil, girl: nil),
        DressGarment(id: "boots", slot: .feet, title: "Bundás csizma", top: CGRect(x: 356, y: 885, width: 280, height: 105), back: nil, girl: nil),
        DressGarment(id: "wellies", slot: .feet, title: "Gumicsizma", top: CGRect(x: 352, y: 854, width: 288, height: 139), back: nil, girl: nil),
        DressGarment(id: "sneakers", slot: .feet, title: "Tornacipő", top: CGRect(x: 356, y: 909, width: 280, height: 84), back: nil, girl: nil),
        DressGarment(id: "ballet", slot: .feet, title: "Balettcipő", top: CGRect(x: 360, y: 902, width: 272, height: 86), back: nil, girl: nil),
        DressGarment(id: "sandals", slot: .feet, title: "Szandál", top: CGRect(x: 352, y: 900, width: 287, height: 98), back: nil, girl: nil),
        DressGarment(id: "maryjanes", slot: .feet, title: "Piros cipő", top: CGRect(x: 358, y: 933, width: 276, height: 61), back: nil, girl: nil),
        DressGarment(id: "skates", slot: .feet, title: "Görkorcsolya", top: CGRect(x: 353, y: 887, width: 286, height: 129), back: nil, girl: nil),
        DressGarment(id: "bunnyslippers", slot: .feet, title: "Nyuszis papucs", top: CGRect(x: 345, y: 881, width: 302, height: 115), back: nil, girl: nil),
        DressGarment(id: "partyshoes", slot: .feet, title: "Csillogó cipő", top: CGRect(x: 353, y: 931, width: 285, height: 65), back: nil, girl: nil),
        DressGarment(id: "handbag", slot: .bag, title: "Szíves táska", top: CGRect(x: 221, y: 733, width: 157, height: 166), back: nil, girl: nil),
        DressGarment(id: "basket", slot: .bag, title: "Kosár", top: CGRect(x: 219, y: 723, width: 163, height: 191), back: nil, girl: nil),
        DressGarment(id: "starbag", slot: .bag, title: "Csillagos táska", top: CGRect(x: 211, y: 734, width: 160, height: 179), back: nil, girl: nil),
        DressGarment(id: "suitcase", slot: .bag, title: "Bőrönd", top: CGRect(x: 208, y: 727, width: 167, height: 256), back: nil, girl: nil),
        DressGarment(id: "balloon", slot: .held, title: "Lufi", top: CGRect(x: 676, y: 36, width: 247, height: 675), back: nil, girl: nil),
        DressGarment(id: "wand", slot: .held, title: "Varázspálca", top: CGRect(x: 640, y: 371, width: 238, height: 444), back: nil, girl: nil),
        DressGarment(id: "teddy", slot: .held, title: "Maci", top: CGRect(x: 640, y: 689, width: 205, height: 263), back: nil, girl: nil),
        DressGarment(id: "bouquet", slot: .held, title: "Virágcsokor", top: CGRect(x: 629, y: 502, width: 239, height: 316), back: nil, girl: nil),
        DressGarment(id: "hairbraids", slot: .hair, title: "Copfok", top: CGRect(x: 299, y: 131, width: 394, height: 268), back: CGRect(x: 295, y: 299, width: 402, height: 377), girl: nil),
        DressGarment(id: "hairbob", slot: .hair, title: "Félhosszú haj", top: CGRect(x: 287, y: 131, width: 418, height: 267), back: CGRect(x: 275, y: 299, width: 441, height: 225), girl: nil),
        DressGarment(id: "hairloose", slot: .hair, title: "Hosszú haj", top: CGRect(x: 297, y: 131, width: 397, height: 268), back: CGRect(x: 261, y: 299, width: 470, height: 404), girl: nil),
        DressGarment(id: "haircurly", slot: .hair, title: "Göndör haj", top: CGRect(x: 243, y: 131, width: 500, height: 268), back: CGRect(x: 239, y: 299, width: 510, height: 228), girl: nil),
        DressGarment(id: "hairbuns", slot: .hair, title: "Kontyok", top: CGRect(x: 256, y: 116, width: 480, height: 283), back: nil, girl: nil),
        DressGarment(id: "hairpigtails", slot: .hair, title: "Két lófarok", top: CGRect(x: 182, y: 131, width: 629, height: 268), back: nil, girl: nil),
        DressGarment(id: "hairshort", slot: .hair, title: "Rövid haj", top: CGRect(x: 299, y: 131, width: 394, height: 268), back: nil, girl: nil),
        DressGarment(id: "tintred", slot: .tint, title: "Vörös haj", top: nil, back: nil, girl: nil),
        DressGarment(id: "tintbrown", slot: .tint, title: "Barna haj", top: nil, back: nil, girl: nil),
        DressGarment(id: "tintblonde", slot: .tint, title: "Szőke haj", top: nil, back: nil, girl: nil),
        DressGarment(id: "tintblack", slot: .tint, title: "Fekete haj", top: nil, back: nil, girl: nil),
        DressGarment(id: "tintpink", slot: .tint, title: "Rózsaszín haj", top: nil, back: nil, girl: nil),
        DressGarment(id: "tintpurple", slot: .tint, title: "Lila haj", top: nil, back: nil, girl: nil),
        DressGarment(id: "tintblue", slot: .tint, title: "Kék haj", top: nil, back: nil, girl: nil),
    ]
    /// What the grey hair is multiplied with.
    static let tints: [String: UInt32] = ["tintred": 0xF0785E, "tintbrown": 0x905A3E, "tintblonde": 0xFFDA74, "tintblack": 0x543E47, "tintpink": 0xFF8DC5, "tintpurple": 0xAB7CE5, "tintblue": 0x63ABF2]
}
