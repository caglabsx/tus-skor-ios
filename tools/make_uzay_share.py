"""UZAY paylaşım görsellerinin arka planı: kokpitteki monitör, tek başına, koyu zeminde.

Kaynak (depoda değil, taslak klasöründe): /home/claude/mock/uzay/src/temiz.jpg (Gemini kokpiti, 1449x2576).
Monitör (çerçeve, yan menteşeler ve altındaki düğme şeridi) elle çizilen bir maskeyle kesilir, koyu yeşil
zemine hafif gölge ve parıltıyla konur.

Çıktı: App/Assets.xcassets/UzayPaylasMonitor (1080x879 piksel = 360x293 nokta, 3x). Paylaşım görselinin
üst kısmı; altına CHRONIE şeridi gelir. Monitörün camının görseldeki yeri (nokta) ekrana yazılır;
App/UzayShare.swift'teki UzayShareCard.glass ile aynı olmalı.

Kullanım: python3 tools/make_uzay_share.py
"""
import io
import json
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SRC = "/home/claude/mock/uzay/src/temiz.jpg"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "App", "Assets.xcassets")
OUT_W, OUT_H = 1080, 879
BG = (10, 16, 13)
# Kaynakta monitörün parçaları (piksel)
BEZEL = (316, 994, 1132, 1573)
CONSOLE = (366, 1566, 1081, 1650)
HINGE = (269, 1219, 320, 1373)
CAP = (251, 1249, 276, 1342)
CENTER_X = (BEZEL[0] + BEZEL[2]) / 2
# Camın kaynaktaki yeri (yazılar buna göre yerleşir)
GLASS = (390, 1060, 1068, 1520)
MON_W = 1000


def mirror(box):
    x0, y0, x1, y1 = box
    return (2 * CENTER_X - x1, y0, 2 * CENTER_X - x0, y1)


def mask(size, ox, oy, ss=4):
    m = Image.new("L", (size[0] * ss, size[1] * ss), 0)
    d = ImageDraw.Draw(m)

    def rr(box, r):
        x0, y0, x1, y1 = box
        d.rounded_rectangle([(x0 - ox) * ss, (y0 - oy) * ss, (x1 - ox) * ss, (y1 - oy) * ss], radius=r * ss,
                            fill=255)

    rr(BEZEL, 18)
    rr(CONSOLE, 14)
    for b in (HINGE, mirror(HINGE)):
        rr(b, 16)
    for b in (CAP, mirror(CAP)):
        rr(b, 10)
    return m.resize(size, Image.LANCZOS)


def main():
    src = Image.open(SRC).convert("RGB")
    x0 = min(CAP[0], HINGE[0])
    x1 = 2 * CENTER_X - x0
    y0, y1 = BEZEL[1], CONSOLE[3]
    box = (int(x0), int(y0), int(np.ceil(x1)), int(y1))
    crop = src.crop(box)
    m = mask(crop.size, box[0], box[1])
    # menteşelerin köşelerinde kalan gökyüzü (mavi) saydam olsun
    a = np.asarray(crop).astype(np.int32)
    blue = (a[:, :, 2] - a[:, :, 0] > 22) & (a[:, :, 2] > 55)
    side = np.zeros(blue.shape, bool)
    hx = int(HINGE[2] - box[0]) + 2
    side[:, :hx] = True
    side[:, crop.width - hx:] = True
    cut = Image.fromarray(((blue & side) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3))
    m = Image.fromarray((np.asarray(m).astype(np.float32) * (1 - np.asarray(cut) / 255)).astype(np.uint8))
    m = m.filter(ImageFilter.GaussianBlur(0.6))
    s = MON_W / crop.width
    size = (MON_W, round(crop.height * s))
    mon = crop.resize(size, Image.LANCZOS).filter(ImageFilter.UnsharpMask(radius=1.2, percent=40, threshold=2))
    mm = m.resize(size, Image.LANCZOS)
    px = (OUT_W - size[0]) // 2
    py = (OUT_H - size[1]) // 2

    # zemin: koyu yeşil, camın arkasında hafif parıltı
    yy, xx = np.mgrid[0:OUT_H, 0:OUT_W].astype(np.float32)
    gx0, gy0, gx1, gy1 = GLASS
    cx = px + ((gx0 + gx1) / 2 - box[0]) * s
    cy = py + ((gy0 + gy1) / 2 - box[1]) * s
    r = np.sqrt(((xx - cx) / 620) ** 2 + ((yy - cy) / 470) ** 2)
    glow = np.clip(1 - r, 0, 1) ** 2
    base = np.array(BG, np.float32)[None, None, :] + glow[:, :, None] * np.array([10, 30, 14], np.float32)
    bg = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8), "RGB").convert("RGBA")

    # gölge
    sh = Image.new("RGBA", (OUT_W, OUT_H), (0, 0, 0, 0))
    blk = Image.new("RGBA", size, (0, 0, 0, 255))
    blk.putalpha(mm.point(lambda v: int(v * 0.75)))
    sh.alpha_composite(blk, (px, py + 14))
    bg.alpha_composite(sh.filter(ImageFilter.GaussianBlur(18)))

    monr = mon.convert("RGBA")
    monr.putalpha(mm)
    bg.alpha_composite(monr, (px, py))

    b = io.BytesIO()
    bg.convert("RGB").save(b, "JPEG", quality=88, optimize=True)
    d = os.path.join(ASSETS, "UzayPaylasMonitor.imageset")
    os.makedirs(d, exist_ok=True)
    for f in os.listdir(d):
        os.remove(os.path.join(d, f))
    fn = "UzayPaylasMonitor@3x.jpg"
    open(os.path.join(d, fn), "wb").write(b.getvalue())
    json.dump({"images": [{"idiom": "universal", "scale": "1x"}, {"idiom": "universal", "scale": "2x"},
                          {"idiom": "universal", "filename": fn, "scale": "3x"}],
               "info": {"author": "xcode", "version": 1}}, open(os.path.join(d, "Contents.json"), "w"), indent=2)
    g = [(px + (gx0 - box[0]) * s) / 3, (py + (gy0 - box[1]) * s) / 3,
         (gx1 - gx0) * s / 3, (gy1 - gy0) * s / 3]
    print("UzayPaylasMonitor", (OUT_W, OUT_H), len(b.getvalue()), "bayt")
    print("cam (nokta): x %.1f y %.1f en %.1f boy %.1f" % tuple(g))


if __name__ == "__main__":
    main()
