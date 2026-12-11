"""App Store ekran görüntülerini hazırlar.

iPhone 14 Pro görüntüsü (1179x2556) -> durum çubuğu temizlenmiş hâli (orta boy Dynamic Island sınıfı)
ve 1290x2796 büyütülmüş hâli (büyük Dynamic Island sınıfı).
Kullanım: python3 tools/store_screens.py ÇIKIŞ_KLASÖRÜ 01-ad=giriş.png 02-ad=giriş.png ...
"""
import os
import sys

import numpy as np
from PIL import Image

STATUS_BAR = 150      # bu yüksekliğe kadar saat, pil ve odak simgeleri var; uygulama içeriği başlamıyor
LARGE = (1290, 2796)


def clean_status_bar(im):
    a = np.array(im.convert("RGB"))
    h, w, _ = a.shape
    assert (w, h) == (1179, 2556), f"beklenmeyen boyut {w}x{h}"
    edge = a[:STATUS_BAR, 20:60]
    # Sol kenarda durum çubuğu yazısı yok (saat x≈110'da başlar); her satırın arka planı oradan alınır.
    # Dynamic Island'da gösterilen şeyler (ör. kişisel erişim noktası) de böylece temizlenir.
    if edge.max() > 20:
        raise SystemExit("durum çubuğunun sol kenarı boş değil; görüntüyü kontrol et")
    rows = np.median(edge, axis=1).astype(np.uint8)
    a[:STATUS_BAR] = rows[:, None, :]
    return Image.fromarray(a)


def main():
    out = sys.argv[1]
    os.makedirs(os.path.join(out, "orta"), exist_ok=True)
    os.makedirs(os.path.join(out, "buyuk"), exist_ok=True)
    for arg in sys.argv[2:]:
        name, src = arg.split("=", 1)
        im = clean_status_bar(Image.open(src))
        im.save(os.path.join(out, "orta", name + ".png"))
        im.resize(LARGE, Image.LANCZOS).save(os.path.join(out, "buyuk", name + ".png"))
        print(name, "hazır")


main()
