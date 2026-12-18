"""UZAY temasının kilit ekranı ve Dynamic Island resimleri (Gemini'nin çizdiği panel ve gemi).

Kaynak (depoda değil, taslak klasöründe): /home/claude/mock/uzay/src/kilit/
  panel_calisiyor.jpg / panel_molada.jpg  2576x1104; aynı panel, yalnızca sağdaki düğme farklı
  gemi.jpg                                 siyah zeminde gemi
Çıktılar (Widget/Assets.xcassets):
  UzayPanel            panel (yazılar Swift'te; düğme bölgesi üstüne ayrıca konur)
  UzayDugmeCalisiyor   yeşil duraklat düğmesi, paneldeki yerinden kesilmiş (DUGME kutusu)
  UzayDugmeMolada      turuncu devam düğmesi, aynı yerden
  UzayGemi / UzayGemiSonuk           alevli ve alevsiz gemi, Dynamic Island açılınca (54 nokta)
  UzayGemiKucuk / UzayGemiKucukSonuk  aynısı küçük hâli için (36 nokta)
Canlı etkinlikteki resimler kartın boyunu geçmemeli: panel 360 x 154 nokta (3x: 1080 piksel) olarak
yazılır; daha geniş telefonlarda biraz büyütülerek çizilir.

Kullanım: python3 tools/make_uzay_live.py
"""
import io
import json
import os

import numpy as np
from PIL import Image

SRC = "/home/claude/mock/uzay/src/kilit/"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "Widget", "Assets.xcassets")
PANEL_W = 1080
# Düğmenin paneldeki kutusu (kaynak piksel): iki resim yalnızca bunun içinde ayrışıyor.
# Widget/UzayLive.swift'teki UzayLive.button ile aynı olmalı.
DUGME = (1830, 300, 2320, 800)
SHIP_CROP = (250, 600, 1716, 1408)
# Gemi kesitinde alevin bittiği, motor ağzının başladığı yer (piksel)
FLAME_EDGE = 286


def imageset(name, data, ext):
    d = os.path.join(ASSETS, f"{name}.imageset")
    os.makedirs(d, exist_ok=True)
    for f in os.listdir(d):
        os.remove(os.path.join(d, f))
    fn = f"{name}@3x.{ext}"
    with open(os.path.join(d, fn), "wb") as fh:
        fh.write(data)
    json.dump({"images": [{"idiom": "universal", "scale": "1x"}, {"idiom": "universal", "scale": "2x"},
                          {"idiom": "universal", "filename": fn, "scale": "3x"}],
               "info": {"author": "xcode", "version": 1}}, open(os.path.join(d, "Contents.json"), "w"), indent=2)
    return len(data)


def jpeg(img, q=86):
    b = io.BytesIO()
    img.convert("RGB").save(b, "JPEG", quality=q, optimize=True)
    return b.getvalue()


def png(img):
    b = io.BytesIO()
    img.save(b, "PNG", optimize=True)
    return b.getvalue()


def ship(flame, width):
    g = Image.open(SRC + "gemi.jpg").convert("RGB").crop(SHIP_CROP)
    a = np.asarray(g).astype(np.float32)
    lum = a.max(axis=2)
    alpha = np.clip((lum - 8) * 6, 0, 255)
    if not flame:
        # alev motor ağzının solunda (x < 290); ağzın gri metali 290'da başlar. Sola doğru her şey saydam,
        # ağzın kenarına yumuşak geçiş.
        xs = np.arange(a.shape[1], dtype=np.float32)[None, :]
        alpha = alpha * np.clip((xs - FLAME_EDGE) / 6, 0, 1)
    im = g.convert("RGBA")
    im.putalpha(Image.fromarray(alpha.astype(np.uint8)))
    h = round(im.height * width / im.width)
    return im.resize((width, h), Image.LANCZOS)


def main():
    run = Image.open(SRC + "panel_calisiyor.jpg").convert("RGB")
    rest = Image.open(SRC + "panel_molada.jpg").convert("RGB")
    s = PANEL_W / run.width
    size = (PANEL_W, round(run.height * s))
    n = imageset("UzayPanel", jpeg(run.resize(size, Image.LANCZOS)), "jpg")
    print("UzayPanel", size, n)
    x0, y0, x1, y1 = DUGME
    bsize = (round((x1 - x0) * s), round((y1 - y0) * s))
    for name, img in (("UzayDugmeCalisiyor", run), ("UzayDugmeMolada", rest)):
        n = imageset(name, jpeg(img.crop(DUGME).resize(bsize, Image.LANCZOS), q=90), "jpg")
        print(name, bsize, n)
    for name, flame, width in (("UzayGemi", True, 162), ("UzayGemiSonuk", False, 162),
                               ("UzayGemiKucuk", True, 108), ("UzayGemiKucukSonuk", False, 108)):
        im = ship(flame, width)
        n = imageset(name, png(im), "png")
        print(name, im.size, n)
    root = os.path.join(ASSETS, "Contents.json")
    json.dump({"info": {"author": "xcode", "version": 1}}, open(root, "w"), indent=2)


if __name__ == "__main__":
    main()
