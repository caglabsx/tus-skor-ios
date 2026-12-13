"""CHRONIE OS temasının piksel çizimlerini App/ChronieOSSprites.swift olarak üretir.

Her çizim satır satır yazılır; her harf bir rengi gösterir, nokta boş demektir.
Aynı renkteki yan yana pikseller tek dikdörtgende birleşir (make_sprites.py ile aynı biçim).

Kullanım: python3 tools/make_os_sprites.py > App/ChronieOSSprites.swift
"""

PAL = {
    "k": 0x1E1B16,  # mürekkep (çizgiler)
    "w": 0xFFFCF2,  # kırık beyaz
    "g": 0x8C8473,  # gri
    "r": 0xB83A2E,  # kiremit kırmızısı
    "y": 0xE8B13B,  # hardal sarısı
    "n": 0x1F3A6E,  # lacivert
    "b": 0x6D9BD1,  # açık mavi
    "p": 0xF0C9A0,  # ten rengi
    "s": 0xC9BFA6,  # gölge
}

SPRITES = {
    # Mola oyunu: mayın (başlıkta ve oyun bitince tahtada)
    "osMine": [
        "........k.......",
        "........k.......",
        "...k..kkkkk..k..",
        "....kkkkkkkkk...",
        "....kwwkkkkkk...",
        "...kkwwkkkkkkk..",
        "...kkkkkkkkkkk..",
        ".kkkkkkkkkkkkkkk",
        "...kkkkkkkkkkk..",
        "...kkkkkkkkkkk..",
        "....kkkkkkkkk...",
        "....kkkkkkkkk...",
        "...k..kkkkk..k..",
        "........k.......",
        "........k.......",
        "................",
    ],
    # Mola oyunu: bayrak
    "osFlag": [
        ".krr...",
        ".krrrr.",
        ".krrrrr",
        ".krrr..",
        ".k.....",
        ".k.....",
        ".k.....",
        "kkk....",
        "kkkk...",
    ],
    # Chronie OS logosu: lacivert başlıklı pencerede saat
    "osLogo": [
        "kkkkkkkkkkkkkkkk",
        "knnnnnnnnnnnnnnk",
        "knnnnnnnnnnwwnnk",
        "kkkkkkkkkkkkkkkk",
        "kwwwwwkkkkwwwwwk",
        "kwwwkkwwwwkkwwwk",
        "kwwkwwwwkwwwkwwk",
        "kwwkwwwwkwwwkwwk",
        "kwkwwwwwkwwwwkwk",
        "kwkwwwwwkkkwwkwk",
        "kwkwwwwwwwwwwkwk",
        "kwwkwwwwwwwwkwwk",
        "kwwwkkwwwwkkwwwk",
        "kwwwwwkkkkwwwwwk",
        "kwwwwwwwwwwwwwwk",
        "kkkkkkkkkkkkkkkk",
    ],
    # SAAT sekmesi: kronometre
    "osClock": [
        "......krrk......",
        ".......kk.......",
        ".....kkkkkk.....",
        "...kkwwwwwwkk...",
        "..kwwwwwwwwwwk..",
        "..kwwwwkwwwwwk..",
        ".kwwwwwkwwwwwwk.",
        ".kwwwwwkwwwwwwk.",
        ".kwwwwwkkkkwwwk.",
        ".kwwwwwwwwwwwwk.",
        ".kwwwwwwwwwwwwk.",
        "..kwwwwwwwwwwk..",
        "..kwwwwwwwwwwk..",
        "...kkwwwwwwkk...",
        ".....kkkkkk.....",
        "................",
    ],
    "osCal": [
        "................",
        "...k.......k....",
        ".kkkkkkkkkkkkkk.",
        ".krrrrrrrrrrrrk.",
        ".krrrrrrrrrrrrk.",
        ".kkkkkkkkkkkkkk.",
        ".kwwwwwwwwwwwwk.",
        ".kwgwgwgwgwgwwk.",
        ".kwwwwwwwwwwwwk.",
        ".kwgwgwnnnwgwwk.",
        ".kwwwwwnnnwwwwk.",
        ".kwgwgwnnnwgwwk.",
        ".kwwwwwwwwwwwwk.",
        ".kwgwgwgwgwwwwk.",
        ".kkkkkkkkkkkkkk.",
        "..ssssssssssssss",
    ],
    "osGrup": [
        "................",
        "..........kkk...",
        "....kkk..kpppk..",
        "...kpppk.kpppk..",
        "...kpppk.kpppk..",
        "...kpppk..kkk...",
        "....kkk..kkkkk..",
        "...kkkkk.kbbbbk.",
        "..krrrrrkkbbbbk.",
        ".krrrrrrrkbbbbk.",
        ".krrrrrrrkbbbbk.",
        ".krrrrrrrkbbbbk.",
        ".krrrrrrrkkkkkk.",
        ".kkkkkkkkk......",
        "................",
        "................",
    ],
    "osChart": [
        "................",
        ".k..............",
        ".k.........kkk..",
        ".k.........kyk..",
        ".k.........kyk..",
        ".k.....kkk.kyk..",
        ".k.....krk.kyk..",
        ".k.....krk.kyk..",
        ".k.....krk.kyk..",
        ".k.kkk.krk.kyk..",
        ".k.kbk.krk.kyk..",
        ".k.kbk.krk.kyk..",
        ".k.kbk.krk.kyk..",
        ".kkkkkkkkkkkkkk.",
        "................",
        "................",
    ],
    "osTrophy": [
        "................",
        "...kkkkkkkkkk...",
        ".kkkyyyyyyyykkk.",
        "kk.kywyyyyyyk.kk",
        "k..kywyyyyyyk..k",
        "kk.kywyyyyyyk.kk",
        ".kkkyyyyyyyykkk.",
        "....kyyyyyyk....",
        ".....kyyyyk.....",
        "......kyyk......",
        "......kyyk......",
        ".....kkkkkk.....",
        "....krrrrrrk....",
        "....krrrrrrk....",
        "....kkkkkkkk....",
        "................",
    ],
    # Durum çubuğundaki kum saati (saniyede bir döner)
    "osHourA": [
        "kkkkkkkkk",
        ".kwwwwwk.",
        ".kyyyyyk.",
        "..kyyyk..",
        "...kyk...",
        "....k....",
        "...kwk...",
        "..kwywk..",
        ".kwyyywk.",
        ".kyyyyyk.",
        "kkkkkkkkk",
    ],
    "osHourB": [
        "kkkkkkkkk",
        ".kwwwwwk.",
        ".kwwwwwk.",
        "..kwwwk..",
        "...kyk...",
        "....k....",
        "...kyk...",
        "..kyyyk..",
        ".kyyyyyk.",
        ".kyyyyyk.",
        "kkkkkkkkk",
    ],
    # Molada: çay bardağı
    "osCup": [
        ".........",
        ".k.k.k...",
        ".........",
        "kkkkkkk..",
        "kwwwwwkkk",
        "kwwwwwk.k",
        "kwwwwwkkk",
        ".kwwwk...",
        "..kkk....",
    ],
    "osPause": ["kk.kk"] * 7,
    "osPlay": [
        "k....",
        "kk...",
        "kkk..",
        "kkkk.",
        "kkk..",
        "kk...",
        "k....",
    ],
    "osStop": ["rrrrr"] * 5,
    "osStopDim": ["ggggg"] * 5,
    # Menüde seçili olanın yanındaki işaret
    "osCheck": [
        "......k",
        ".....kk",
        "k...kk.",
        "kk.kk..",
        ".kkk...",
        "..k....",
        ".......",
    ],
    # Başlık çubuğundaki kapat düğmesi
    "osClose": [
        "kk...kk",
        ".kk.kk.",
        "..kkk..",
        "..kkk..",
        ".kk.kk.",
        "kk...kk",
        ".......",
    ],
}


def layers(rows):
    """Renk harfi -> [x, y, w, 1, ...], renkler ilk göründükleri sırayla."""
    out = {}
    order = []
    for y, row in enumerate(rows):
        x = 0
        while x < len(row):
            c = row[x]
            if c == ".":
                x += 1
                continue
            x2 = x
            while x2 + 1 < len(row) and row[x2 + 1] == c:
                x2 += 1
            if c not in out:
                out[c] = []
                order.append(c)
            out[c].extend([x, y, x2 - x + 1, 1])
            x = x2 + 1
    return [(c, out[c]) for c in order]


def main():
    print("// Bu dosya tools/make_os_sprites.py ile üretilir; elle değiştirmeyin.")
    print()
    print("extension Sprite {")
    for name, rows in SPRITES.items():
        w = len(rows[0])
        assert all(len(r) == w for r in rows), name
        print(f"    static let {name} = Sprite(w: {w}, h: {len(rows)}, layers: [")
        parts = []
        for c, rects in layers(rows):
            nums = ", ".join(str(n) for n in rects)
            parts.append(f"        SpriteLayer(0x{PAL[c]:06x}, [{nums}])")
        print(",\n".join(parts))
        print("    ])")
    print("}")


if __name__ == "__main__":
    main()
