"""UZAY yolculuk haritasının durak simgelerini ve geminin piksel çizimini üretir.

Simgeler yeşil fosfor tonlarında, 2x2 titreşimli piksel çizimdir (taslak klasöründeki icons.py çizer).
Her simge iki hâlde: varılmış (parlak, "-a") ve henüz varılmamış (sönük, "-d"). Bir hücre = bir piksel;
uygulama hücreyi `unit` noktaya büyütür (küreler 4/3, diğerleri 1 nokta).

Ayrıca Onur Panosu'ndaki yolculuk şeridi için durağın kendi boyunda simgeler (UzayRota-<tür>-a/-d, hücre 5/3 nokta),
yana bakan gemi ve birincilik tacı.

Çıktılar: App/Assets.xcassets/UzayIkon-<tür>-a/-d, UzayRota-<tür>-a/-d, App/UzayIcons.swift
Kullanım: python3 tools/make_uzay_icons.py
"""
import io
import json
import os
import sys

sys.path.insert(0, "/home/claude/mock/uzay")
from icons import STOPS, SPHERES, LIT, DIMP, sphere, special, to_img  # noqa: E402
from pazar import ICONS as SHOP_ICONS  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "App", "Assets.xcassets")

# Burnu yukarı bakan gemi (haritadaki "ŞU AN BURADASIN" satırı): # gövde, O pencere, a/A alev
SHIP = [
    "..##...........",
    "..###..........",
    "#############..",
    "##########O####",
    "#############..",
    "..###..........",
    "..##...........",
]


def imageset(name, im):
    d = os.path.join(ASSETS, f"{name}.imageset")
    os.makedirs(d, exist_ok=True)
    for f in os.listdir(d):
        os.remove(os.path.join(d, f))
    b = io.BytesIO()
    im.save(b, "PNG")
    open(os.path.join(d, f"{name}.png"), "wb").write(b.getvalue())
    json.dump({"images": [{"idiom": "universal", "filename": f"{name}.png", "scale": "1x"},
                          {"idiom": "universal", "scale": "2x"}, {"idiom": "universal", "scale": "3x"}],
               "info": {"author": "xcode", "version": 1},
               "properties": {"preserves-vector-representation": False}},
              open(os.path.join(d, "Contents.json"), "w"), indent=2)


def ship_rows():
    h, w = len(SHIP), len(SHIP[0])
    rows = []
    for r in range(w):
        rows.append("".join(SHIP[c][w - 1 - r] for c in range(h)))
    # alev: üç sütun, ortası uzun
    flame = [".." + "a" + "A" + "a" + "..", ".." + "aAa" + "..", ".." + "aAa" + "..", "...A...", "...A..."]
    return rows + flame


CROWN = [
    "#..#..#",
    "##.#.##",
    "#######",
    "#######",
]


def ship_right_rows():
    """Yana (sağa) bakan gemi: gövde 15x7, solunda alev (3, 5, 3 hücre)."""
    rows = []
    flame = {2: "a" * 3, 3: "A" * 5, 4: "a" * 3}
    for y, row in enumerate(SHIP):
        f = flame.get(y, "")
        rows.append("." * (5 - len(f)) + f + row)
    return rows


def sprite_expr(rows, pal):
    rects = {}
    order = []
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
            if c not in rects:
                rects[c] = []
                order.append(c)
            rects[c] += [x, y, x2 - x + 1, 1]
            x = x2 + 1
    layers = ", ".join(f"SpriteLayer(0x{pal[c]:06x}, [{', '.join(map(str, rects[c]))}])" for c in order)
    return f"Sprite(w: {len(rows[0])}, h: {len(rows)}, layers: [{layers}])"


# Uzay Pazarı'ndaki bölüm simgeleri (taç ve rakam ayrı çizilir)
SHOP_NAMES = ["monitor", "rain", "speaker", "tile", "person", "frame", "flag", "share", "star", "cursor"]


def sprite_lines(name, rows, pal, doc):
    rects = {}
    order = []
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
            if c not in rects:
                rects[c] = []
                order.append(c)
            rects[c] += [x, y, x2 - x + 1, 1]
            x = x2 + 1
    out = [f"    /// {doc}", f"    static let {name} = Sprite(w: {len(rows[0])}, h: {len(rows)}, layers: ["]
    out.append(",\n".join(f"        SpriteLayer(0x{pal[c]:06x}, [{', '.join(map(str, rects[c]))}])" for c in order))
    out.append("    ])")
    return out


def main():
    route = {}
    for s in STOPS:
        kind, r = s[4], s[5]
        if kind in SPHERES:
            lit, dim = to_img(sphere(kind, r), 1, LIT), to_img(sphere(kind, r), 1, DIMP)
        else:
            lit, dim = to_img(special(kind), 1, LIT), to_img(special(kind), 1, DIMP)
        imageset(f"UzayRota-{kind}-a", lit)
        imageset(f"UzayRota-{kind}-d", dim)
        route[kind] = (lit.width, lit.height)
    sizes = {}
    for s in STOPS:
        kind = s[4]
        if kind in sizes:
            continue
        if kind in SPHERES:
            r = 4 if kind in ("saturn", "uranus") else 5
            v_lit = to_img(sphere(kind, r), 1, LIT)
            v_dim = to_img(sphere(kind, r), 1, DIMP)
            unit = 4 / 3
        else:
            v_lit = to_img(special(kind), 1, LIT)
            v_dim = to_img(special(kind), 1, DIMP)
            unit = 1.0
        imageset(f"UzayIkon-{kind}-a", v_lit)
        imageset(f"UzayIkon-{kind}-d", v_dim)
        sizes[kind] = (v_lit.width, v_lit.height, unit)
    lines = ["// Bu dosya tools/make_uzay_icons.py ile üretilir; elle değiştirmeyin.", "",
             "import CoreGraphics", "",
             "/// Durak simgeleri: hücre sayısı ve bir hücrenin nokta boyu (UzayIkon-<tür>-a/-d resimleri)",
             "enum UzayIcons {",
             "    static let sizes: [String: (w: Int, h: Int, unit: CGFloat)] = ["]
    for k, (w, h, u) in sizes.items():
        lines.append(f'        "{k}": ({w}, {h}, {u:.4f}),')
    lines.append("    ]")
    lines.append("    /// Onur Panosu'ndaki yolculuk şeridinin simgeleri: hücre sayısı (UzayRota-<tür>-a/-d, hücre 5/3 nokta)")
    lines.append("    static let route: [String: (w: Int, h: Int)] = [")
    for k, (w, h) in route.items():
        lines.append(f'        "{k}": ({w}, {h}),')
    lines.append("    ]")
    lines.append("}")
    lines.append("")
    lines.append("extension Sprite {")
    lines += sprite_lines("uzayShipRight", ship_right_rows(), {"#": 0x96FF96, "O": 0x061C0C, "a": 0xFFBE50, "A": 0xFFE496},
                          "Onur Panosu'ndaki gemi (burnu sağda, alevli)")
    lines += sprite_lines("uzayCrown", CROWN, {"#": 0xFFBE50}, "En iyi günün tacı")
    lines += sprite_lines("uzayShipBody", SHIP, {"#": 0x96FF96, "O": 0x061C0C}, "Filo: parlak gemi (alevsiz)")
    lines += sprite_lines("uzayShipDim", SHIP, {"#": 0x70E17A, "O": 0x061C0C}, "Filo: çalışmayan üyenin gemisi")
    lines += sprite_lines("uzayShipFaint", SHIP, {"#": 0x3E914E, "O": 0x061C0C}, "Filo: boş yeri bekleyen soluk gemi")
    lines.append("    /// Uzay Pazarı bölüm simgeleri (12x12)")
    lines.append("    static let uzayShop: [String: Sprite] = [")
    for name in SHOP_NAMES:
        lines.append(f'        "{name}": {sprite_expr(SHOP_ICONS[name], {"#": 0x70E17A, "+": 0x20682F})},')
    lines.append("    ]")
    lines.append("    /// Haritadaki gemi (burnu yukarıda, alevli)")
    rows = ship_rows()
    pal = {"#": 0x96FF96, "O": 0x061C0C, "a": 0xFFBE50, "A": 0xFFE496}
    rects = {}
    order = []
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
            if c not in rects:
                rects[c] = []
                order.append(c)
            rects[c] += [x, y, x2 - x + 1, 1]
            x = x2 + 1
    lines.append(f"    static let uzayShip = Sprite(w: {len(rows[0])}, h: {len(rows)}, layers: [")
    lines.append(",\n".join(f"        SpriteLayer(0x{pal[c]:06x}, [{', '.join(map(str, rects[c]))}])" for c in order))
    lines.append("    ])")
    lines.append("}")
    open(os.path.join(ROOT, "App", "UzayIcons.swift"), "w").write("\n".join(lines) + "\n")
    print(len(sizes), "simge")


if __name__ == "__main__":
    main()
