"""CHRONIE OS temasının piksel çizimlerini Shared/ChronieOSSprites.swift olarak üretir.

Uygulama ve kilit ekranı (ChronieLive) aynı çizimleri kullanır; dosya bu yüzden Shared altında.

Her çizim satır satır yazılır; her harf bir rengi gösterir, nokta boş demektir.
Aynı renkteki yan yana pikseller tek dikdörtgende birleşir (make_sprites.py ile aynı biçim).

Kullanım: python3 tools/make_os_sprites.py > Shared/ChronieOSSprites.swift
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
    "G": 0x43B04F,  # yeşil ışık
    "D": 0x1D5A2A,  # yeşil ışığın kenarı
    "L": 0xD4F5CF,  # yeşil ışığın parıltısı
    "F": 0xB8B09C,  # sönük ışık
    "O": 0x6E6758,  # sönük ışığın kenarı
    "H": 0xE9E3D3,  # sönük ışığın parıltısı
    "S": 0x5E574C,  # kareli (dither) gölge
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


# 2. aşama: pencereler, listeler ve uyarılar için küçük çizimler
EXTRA = {
    # Şu an çalışıyor (yeşil) ve çalışmıyor (sönük) ışığı
    "osLedOn": ["..DDD..", ".DGGGD.", "DGLGGGD", "DGGGGGD", "DGGGGGD", ".DGGGD.", "..DDD.."],
    "osLedOff": ["..OOO..", ".OFFFO.", "OFHFFFO", "OFFFFFO", "OFFFFFO", ".OFFFO.", "..OOO.."],
    # Geçen haftanın birincisi
    "osCrown": ["y...y...y", "yy.yyy.yy", "yyyyyyyyy", "yyyyyyyyy", "yryyryyry", "kkkkkkkkk"],
    "osShare": ["....k....", "...kkk...", "..k.k.k..", "....k....", "....k....", "kk..k..kk", "k.......k",
                "k.......k", "kkkkkkkkk"],
    "osGear": ["...k.k...", ".k.kkk.k.", "..kkkkk..", "kkkk.kkkk", "..kkkkk..", ".k.kkk.k.", "...k.k..."],
    "osPlus": ["..k..", "..k..", "kkkkk", "..k..", "..k.."],
    "osX": ["k...k", ".k.k.", "..k..", ".k.k.", "k...k"],
    "osUp": ["..k..", ".kkk.", "kkkkk"],
    "osDown": ["kkkkk", ".kkk.", "..k.."],
    "osTrendUp": ["..k..", ".kkk.", "kkkkk", "..k..", "..k.."],
    "osTrendDown": ["..k..", "..k..", "kkkkk", ".kkk.", "..k.."],
    "osDisk": ["kkkkkkkkkkk.", "kwwkwwwwkwwk", "kwwkwwwwkwwk", "kwwkkkkkkwwk", "kwwwwwwwwwwk", "kwnnnnnnnnwk",
               "kwnwwwwwwnwk", "kwnnnnnnnnwk", "kwnwwwwwwnwk", "kwnnnnnnnnwk", "kkkkkkkkkkkk"],
    "osDownload": ["....k....", "....k....", "..k.k.k..", "...kkk...", "....k....", "kk.....kk", "k.......k",
                   "k.......k", "kkkkkkkkk"],
    "osUpload": ["....k....", "...kkk...", "..k.k.k..", "....k....", "....k....", "kk..k..kk", "k.......k",
                 "k.......k", "kkkkkkkkk"],
    "osInfo": [".....nnnnnn.....", "...nnnnnnnnnn...", "..nnnnnwwnnnnn..", ".nnnnnnwwnnnnnn.",
               ".nnnnnnnnnnnnnn.", "nnnnnnwwwnnnnnnn", "nnnnnnnwwnnnnnnn", "nnnnnnnwwnnnnnnn",
               "nnnnnnnwwnnnnnnn", "nnnnnnnwwnnnnnnn", "nnnnnnnwwnnnnnnn", ".nnnnnwwwwnnnnn.",
               ".nnnnnnnnnnnnnn.", "..nnnnnnnnnnnn..", "...nnnnnnnnnn...", ".....nnnnnn....."],
    "osQuestion": [".....nnnnnn.....", "...nnnnnnnnnn...", "..nnnnwwwwnnnn..", ".nnnnwwnnwwnnnn.",
                   ".nnnnnnnnwwnnnn.", "nnnnnnnnwwnnnnnn", "nnnnnnnwwnnnnnnn", "nnnnnnnwwnnnnnnn",
                   "nnnnnnnnnnnnnnnn", "nnnnnnnwwnnnnnnn", "nnnnnnnwwnnnnnnn", ".nnnnnnnnnnnnnn.",
                   ".nnnnnnnnnnnnnn.", "..nnnnnnnnnnnn..", "...nnnnnnnnnn...", ".....nnnnnn....."],
    "osStopSign": [".....rrrrrr.....", "...rrrrrrrrrr...", "..rrrrrrrrrrrr..", ".rrrwwrrrrwwrrr.",
                   ".rrrwwwrrwwwrrr.", "rrrrrwwwwwwrrrrr", "rrrrrrwwwwrrrrrr", "rrrrrrwwwwrrrrrr",
                   "rrrrrwwwwwwrrrrr", ".rrrwwwrrwwwrrr.", ".rrrwwrrrrwwrrr.", ".rrrrrrrrrrrrrr.",
                   "..rrrrrrrrrrrr..", "...rrrrrrrrrr...", ".....rrrrrr.....", "................"],
    "osWarn": [".......kk.......", "......kyyk......", "......kyyk......", ".....kyyyyk.....",
               ".....kykkyk.....", "....kyykkyyk....", "....kyykkyyk....", "...kyyykkyyyk...",
               "...kyyykkyyyk...", "..kyyyykkyyyyk..", "..kyyyyyyyyyyk..", ".kyyyyykkyyyyyk.",
               ".kyyyyykkyyyyyk.", "kyyyyyyyyyyyyyyk", "kkkkkkkkkkkkkkkk", "................"],
}
SPRITES.update(EXTRA)
SPRITES["osPlayL"] = [r[::-1] for r in SPRITES["osPlay"]]

# 3. aşama: fare imleci. Ok kendi çizimimiz (krem dolgu, mürekkep çizgi).
SPRITES["osCursor"] = [
    "k...........",
    "kk..........",
    "kwk.........",
    "kwwk........",
    "kwwwk.......",
    "kwwwwk......",
    "kwwwwwk.....",
    "kwwwwwwk....",
    "kwwwwwwwk...",
    "kwwwwwwwwk..",
    "kwwwwwwwwwk.",
    "kwwwwwkkkkkk",
    "kwwkwwk.....",
    "kwk.kwwk....",
    "kk..kwwk....",
    "k....kwwk...",
    ".....kwwk...",
    "......kk....",
]


def shadow(rows):
    """Çizimin kareli gölgesi: aynı şekil, bir piksel dolu bir piksel boş."""
    return ["".join("S" if c != "." and (x + y) % 2 == 0 else "." for x, c in enumerate(r))
            for y, r in enumerate(rows)]


SPRITES["osCursorShadow"] = shadow(SPRITES["osCursor"])
SPRITES["osHourShadow"] = shadow(SPRITES["osHourA"])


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
