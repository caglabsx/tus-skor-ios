"""1.3'te eklenen profil simgeleri ve çerçeveler: App/ShopArt13.swift'i üretir.

Çizimler /tmp/art/newav.py ve /tmp/art/newfr.py taslaklarından buraya taşındı (tavşan ve alev seçilmedi).
Çalıştırma: python3 tools/make_shop_items_13.py
"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "art13"))
import newav, newfr  # noqa: E402

def rects(points):
    # Aynı satırdaki yan yana noktaları birleştir
    rows = {}
    for x, y in points:
        rows.setdefault(y, []).append(x)
    out = []
    for y in sorted(rows):
        xs = sorted(rows[y])
        start = prev = xs[0]
        for x in xs[1:] + [None]:
            if x is not None and x == prev + 1:
                prev = x
                continue
            out += [start, y, prev - start + 1, 1]
            if x is not None:
                start = prev = x
    return out

def layer_lines(layers):
    lines = []
    for c, pts in layers.items():
        nums = ", ".join(str(n) for n in rects(pts))
        lines.append(f"        SpriteLayer(0x{c:06x}, [{nums}])")
    return ",\n".join(lines)

AVATARS = ["kedi", "panda", "kopek", "ahtapot", "kahve", "kitap", "mantar", "ordek", "kalp"]
FRAMES = ["ekg", "bulut", "buz", "kahve", "stetoskop"]

out = ["// Bu dosya tools/make_shop_items_13.py ile üretilir; elle değiştirmeyin.",
       "// 1.3: yeniden çizilen kedi, panda ve stetoskop; yeni profil simgeleri ve çerçeveler.",
       "// ShopArt'takilerle aynı adda olanlar onların yerine geçer.", "", "enum ShopArt13 {"]
for a in AVATARS:
    L = newav.to_sprite(a)
    out.append(f"    static let avatar_{a} = Sprite(w: 16, h: 16, layers: [\n{layer_lines(L)}\n    ])")
for f in FRAMES:
    d = newfr.FR[f]
    L = {}
    for (x, y), c in sorted(d.items(), key=lambda kv: (kv[0][1], kv[0][0])):
        L.setdefault(c, []).append((x, y))
    out.append(f"    static let frame_{f} = Sprite(w: 24, h: 24, layers: [\n{layer_lines(L)}\n    ])")
out.append("")
out.append("    static let avatars: [String: Sprite] = [")
for a in AVATARS:
    out.append(f'        "{a}": avatar_{a},')
out.append("    ]")
out.append("")
out.append("    static let frames: [String: Sprite] = [")
for f in FRAMES:
    out.append(f'        "{f}": frame_{f},')
out.append("    ]")
out.append("}")
path = os.path.join(os.path.dirname(__file__), "..", "App", "ShopArt13.swift")
open(path, "w").write("\n".join(out) + "\n")
print("yazıldı:", path)
