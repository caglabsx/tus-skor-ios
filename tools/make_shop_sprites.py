"""Dükkânın piksel çizimlerini App/ShopSprites.swift olarak üretir.

Bölüm simgeleri 12x12'dir: '#' çizgi, '+' dolgu. ARCADE'de camgöbeği, CHRONIE OS'ta lacivert ve açık mavi çizilir.
Aynı renkteki yan yana pikseller tek dikdörtgende birleşir (make_sprites.py ile aynı biçim).

Kullanım: python3 tools/make_shop_sprites.py > App/ShopSprites.swift
"""

ICONS = {
    "monitor": ["############", "#..........#", "#.++++++++.#", "#.++++++++.#", "#.++++++++.#", "#.++++++++.#",
                "#..........#", "############", ".....##.....", "...######...", "............", "............"],
    "rain": ["....####....", "..##++++##..", ".#++++++++#.", "#++++++++++#", "############", "............",
             ".#...#...#..", "..#...#...#.", ".#...#...#..", "..#...#...#.", "............", "............"],
    "speaker": ["......#.....", ".....##..#..", "....#+#...#.", "#####+#.#..#", "#++++++#.#.#", "#++++++#.#.#",
                "#####+#.#..#", "....#+#...#.", ".....##..#..", "......#.....", "............", "............"],
    "tile": ["..########..", ".#++++++++#.", "#++++##++++#", "#++++##++++#", "#++######++#", "#++######++#",
             "#++++##++++#", "#++++##++++#", "#++++++++++#", ".#++++++++#.", "..########..", "............"],
    "digit": ["...######...", "..#......#..", "..#......#..", "..#......#..", "...######...", "..#......#..",
              "..#......#..", "..#......#..", "...######...", "............", "............", "............"],
    "person": ["....####....", "...#++++#...", "...#++++#...", "...#++++#...", "....####....", "..########..",
               ".#++++++++#.", "#++++++++++#", "#++++++++++#", "############", "............", "............"],
    "frame": ["############", "#..........#", "#.########.#", "#.#++++++#.#", "#.#++++++#.#", "#.#++++++#.#",
              "#.#++++++#.#", "#.########.#", "#..........#", "############", "............", "............"],
    "crown": ["............", "#....##....#", "##..####..##", "###.####.###", "############", "#++++++++++#",
              "#++++++++++#", "############", "............", "............", "............", "............"],
    "flag": ["#...........", "##########..", "#+++++++++#.", "#+++++++++#.", "#+++++++++#.", "##########..",
             "#...........", "#...........", "#...........", "#...........", "#...........", "##.........."],
    "share": [".....##.....", "....####....", "...#.##.#...", ".....##.....", ".....##.....", "..##.##.##..",
              "..#......#..", "..#......#..", "..#......#..", "..########..", "............", "............"],
    "star": [".....##.....", ".....##.....", "....####....", "############", ".##########.", "..########..",
             "...######...", "..###..###..", ".##......##.", "............", "............", "............"],
    "cursor": ["#...........", "##..........", "#+#.........", "#++#........", "#+++#.......", "#++++#......",
               "#+++++#.....", "#++++++#....", "#++####.....", "#+#.#+#.....", "##...#+#....", ".....##....."],
    "lock": ["...######...", "..##....##..", "..#......#..", "..#......#..", "############", "#++++++++++#",
             "#++++##++++#", "#++++##++++#", "#++++++++++#", "############", "............", "............"],
}

# ARCADE: camgöbeği çizgi, koyu camgöbeği dolgu; kilit gri
ARCADE = {"#": 0x23D5FF, "+": 0x0E5A70}
ARCADE_LOCK = {"#": 0x8C8CA8, "+": 0x1A1A32}
# CHRONIE OS: lacivert çizgi, açık mavi dolgu (make_os_sprites.py'deki "n" ve "b")
OS = {"#": 0x1F3A6E, "+": 0x6D9BD1}

# SEÇİLİ işareti (ARCADE, yeşil)
CHECK = [".......#", "......##", "#....##.", "##..##..", ".####...", "..##...."]

# Dükkân penceresinin başlık simgesi (CHRONIE OS): kırmızı şeritli hardal torba
BAG = ["................", ".....kkkkkk.....", "....k......k....", "....k......k....", ".kkkkkkkkkkkkkk.",
       ".krrrrrrrrrrrrk.", ".kyyyyyyyyyyyyk.", ".kyyyyyyyyyyyyk.", ".kyyyyyyyyyyyyk.", ".kyyyyyyyyyyyyk.",
       ".kyyyyyyyyyyyyk.", ".kyyyyyyyyyyyyk.", ".kyyyyyyyyyyyyk.", ".kkkkkkkkkkkkkk.", "................",
       "................"]
BAG_PAL = {"k": 0x1E1B16, "r": 0xB83A2E, "y": 0xE8B13B}


def layers(rows, pal):
    out, order = {}, []
    for y, row in enumerate(rows):
        x = 0
        while x < len(row):
            c = row[x]
            if c not in pal:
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
    return [(pal[c], out[c]) for c in order]


def sprite(rows, pal, indent):
    w = len(rows[0])
    assert all(len(r) == w for r in rows)
    pad = " " * indent
    parts = [f"{pad}    SpriteLayer(0x{rgb:06x}, [{', '.join(str(n) for n in rects)}])" for rgb, rects in layers(rows, pal)]
    return f"Sprite(w: {w}, h: {len(rows)}, layers: [\n" + ",\n".join(parts) + f"\n{pad}])"


def table(name, pal, lock_pal=None):
    print(f"    static let {name}: [String: Sprite] = [")
    for key, rows in ICONS.items():
        p = lock_pal if (key == "lock" and lock_pal) else pal
        print(f'        "{key}": {sprite(rows, p, 8)},')
    print("    ]")


def main():
    print("// Bu dosya tools/make_shop_sprites.py ile üretilir; elle değiştirmeyin.")
    print()
    print("extension Sprite {")
    print("    /// Dükkân bölümlerinin simgeleri (ARCADE)")
    table("shopArcade", ARCADE, ARCADE_LOCK)
    print("    /// Dükkân bölümlerinin simgeleri (CHRONIE OS)")
    table("shopOS", OS)
    print(f"    static let shopCheck = {sprite(CHECK, {'#': 0x2BFF6A}, 4)}")
    print(f"    static let osBag = {sprite(BAG, BAG_PAL, 4)}")
    print("}")


if __name__ == "__main__":
    main()
