// Bu dosya tools/make_uzay_icons.py ile üretilir; elle değiştirmeyin.

import CoreGraphics

/// Durak simgeleri: hücre sayısı ve bir hücrenin nokta boyu (UzayIkon-<tür>-a/-d resimleri)
enum UzayIcons {
    static let sizes: [String: (w: Int, h: Int, unit: CGFloat)] = [
        "earth": (15, 15, 1.3333),
        "iss": (15, 15, 1.0000),
        "moon": (15, 15, 1.3333),
        "jwst": (15, 15, 1.0000),
        "mars": (15, 15, 1.3333),
        "phobos": (15, 15, 1.3333),
        "belt": (15, 15, 1.0000),
        "jupiter": (15, 15, 1.3333),
        "io": (15, 15, 1.3333),
        "europa": (15, 15, 1.3333),
        "ganymede": (15, 15, 1.3333),
        "saturn": (19, 19, 1.3333),
        "enceladus": (21, 21, 1.3333),
        "titan": (15, 15, 1.3333),
        "uranus": (19, 19, 1.3333),
        "neptune": (15, 15, 1.3333),
        "triton": (15, 15, 1.3333),
        "comet": (15, 15, 1.0000),
        "pluto": (15, 15, 1.3333),
        "arrokoth": (15, 15, 1.0000),
        "voyager": (15, 15, 1.0000),
        "oort": (15, 15, 1.0000),
        "proxima": (15, 15, 1.0000),
        "sirius": (15, 15, 1.0000),
        "pleiades": (15, 15, 1.0000),
        "betelgeuse": (15, 15, 1.3333),
        "orion": (15, 15, 1.0000),
        "blackhole": (15, 15, 1.0000),
        "andromeda": (15, 15, 1.0000),
    ]
}

extension Sprite {
    /// Haritadaki gemi (burnu yukarıda, alevli)
    static let uzayShip = Sprite(w: 7, h: 20, layers: [
        SpriteLayer(0x96ff96, [3, 0, 1, 1, 3, 1, 1, 1, 2, 2, 3, 1, 2, 3, 3, 1, 2, 4, 1, 1, 4, 4, 1, 1, 2, 5, 3, 1, 2, 6, 3, 1, 2, 7, 3, 1, 2, 8, 3, 1, 2, 9, 3, 1, 1, 10, 5, 1, 0, 11, 7, 1, 0, 12, 7, 1, 2, 13, 3, 1, 2, 14, 3, 1]),
        SpriteLayer(0x061c0c, [3, 4, 1, 1]),
        SpriteLayer(0xffbe50, [2, 15, 1, 1, 4, 15, 1, 1, 2, 16, 1, 1, 4, 16, 1, 1, 2, 17, 1, 1, 4, 17, 1, 1]),
        SpriteLayer(0xffe496, [3, 15, 1, 1, 3, 16, 1, 1, 3, 17, 1, 1, 3, 18, 1, 1, 3, 19, 1, 1])
    ])
}
