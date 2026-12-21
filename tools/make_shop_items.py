"""Dükkân ürünlerinin çizimleri (1.2, 4. aşama; 1.3'te bayraklar, çıkartmalar, imleçler, Elmas ve Kedi kulağı kalktı).

Taslak klasöründeki çizimlerden (urun/profil.py, esya/wallpapers.py, urun/out/simge_*.png) uygulamanın
parçalarını üretir:

- App/ShopArt.swift: profil simgeleri (16x16, arka plan rengiyle) ve profil çerçeveleri (24x24, ortası boş)
- App/Assets.xcassets/Duvar-<ad>: Chronie OS duvar kâğıdı desenleri (bir desen pikseli = bir nokta)
- App/Assets.xcassets/AppIcon-OS, AppIcon-Gece, AppIcon-Neon: alternatif uygulama simgeleri (1024)
- App/Assets.xcassets/Simge-<ad>: dükkândaki küçük önizlemeleri (180)

Kullanım: python3 tools/make_shop_items.py
"""
import contextlib
import io
import json
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "App", "Assets.xcassets")
MOCK = "/home/claude/mock"
sys.path.insert(0, os.path.join(MOCK, "urun"))
sys.path.insert(0, os.path.join(MOCK, "esya"))
sys.path.insert(0, os.path.join(ROOT, "tools"))
with contextlib.redirect_stdout(io.StringIO()):
    import profil as P  # noqa: E402
    import wallpapers as WP  # noqa: E402

TR = str.maketrans("ÇĞİIÖŞÜçğıiöşü ", "CGIIOSUcgiiosu-")


def slug(name):
    return name.translate(TR).lower()


def layers(rows, pal):
    rects, order = {}, []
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
    return [(pal[c], rects[c]) for c in order]


def sprite(name, rows, pal, doc):
    out = [f"    /// {doc}", f"    static let {name} = Sprite(w: {len(rows[0])}, h: {len(rows)}, layers: ["]
    out.append(",\n".join(f"        SpriteLayer(0x{rgb:06x}, [{', '.join(map(str, r))}])" for rgb, r in layers(rows, pal)))
    out.append("    ])")
    return out


def imageset(name, im, scale="1x"):
    d = os.path.join(ASSETS, f"{name}.imageset")
    os.makedirs(d, exist_ok=True)
    for f in os.listdir(d):
        os.remove(os.path.join(d, f))
    im.save(os.path.join(d, f"{name}.png"))
    images = [{"idiom": "universal", "filename": f"{name}.png", "scale": scale}]
    images += [{"idiom": "universal", "scale": s} for s in ("1x", "2x", "3x") if s != scale]
    json.dump({"images": images, "info": {"author": "xcode", "version": 1}}, open(os.path.join(d, "Contents.json"), "w"),
              indent=2)


def appicon(name, path):
    d = os.path.join(ASSETS, f"{name}.appiconset")
    os.makedirs(d, exist_ok=True)
    for f in os.listdir(d):
        os.remove(os.path.join(d, f))
    Image.open(path).convert("RGB").resize((1024, 1024), Image.LANCZOS).save(os.path.join(d, "icon-1024.png"))
    json.dump({"images": [{"filename": "icon-1024.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}],
               "info": {"author": "xcode", "version": 1}}, open(os.path.join(d, "Contents.json"), "w"), indent=2)


def main():
    lines = ["// Bu dosya tools/make_shop_items.py ile üretilir; elle değiştirmeyin.", "", "import SwiftUI", "",
             "/// Dükkân ürünlerinin piksel çizimleri", "enum ShopArt {"]
    names = {}

    # Profil simgeleri: arka plan rengi dahil 16x16
    av = []
    for name, bg, rows in P.AVATARS:
        s = slug(name)
        rows = [r.replace(".", "T") for r in P.outline(rows)]
        pal = dict(P.PAL)
        pal["T"] = bg
        var = "avatar_" + s.replace("-", "_")
        lines += sprite(var, rows, pal, f"Profil simgesi: {name}")
        av.append((s, var))
    names["avatars"] = av

    fr = []
    for kind in P.FRAMES:
        s = slug(kind)
        if s in ("elmas", "kedi-kulagi"):
            continue
        var = "frame_" + s.replace("-", "_")
        lines += sprite(var, P.frame_rows(kind), P.PAL, f"Profil çerçevesi: {kind}")
        fr.append((s, var))
    names["frames"] = fr

    for key, items in names.items():
        lines.append("")
        lines.append(f"    static let {key}: [String: Sprite] = [")
        lines += [f"        \"{s}\": {v}," for s, v in items]
        lines.append("    ]")
    lines.append("}")
    open(os.path.join(ROOT, "App", "ShopArt.swift"), "w").write("\n".join(lines) + "\n")

    # Duvar kâğıtları: bir desen pikseli = bir nokta (1x)
    for name, fn, _ in WP.WALLS:
        imageset("Duvar-" + slug(name), fn().convert("RGB"))

    # Uygulama simgeleri (UZAY simgesi kaldırıldı)
    out = os.path.join(MOCK, "urun", "out")
    icons = {"os": "simge_1.png", "gece": "simge_3.png", "neon": "simge_neon2.png"}
    for key, file in icons.items():
        appicon({"os": "AppIcon-OS", "gece": "AppIcon-Gece", "neon": "AppIcon-Neon"}[key], os.path.join(out, file))
        imageset("Simge-" + key, Image.open(os.path.join(out, file)).convert("RGB").resize((180, 180), Image.LANCZOS),
                 "3x")
    klasik = os.path.join(ASSETS, "AppIcon.appiconset", "icon-1024.png")
    imageset("Simge-klasik", Image.open(klasik).convert("RGB").resize((180, 180), Image.LANCZOS), "3x")
    print("ShopArt.swift:", {k: len(v) for k, v in names.items()})


if __name__ == "__main__":
    main()
