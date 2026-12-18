"""ChronieSeg.ttf: UZAY temasının 7 parçalı süre rakamları, yazı tipi olarak.

Kilit ekranı ve Dynamic Island'daki sayaç kendi kendine ilerlesin diye sistemin saat yazısıyla
çizilir; bu yüzden uygulamadaki SevenSegmentShape (App/UzayKit.swift) burada yazı tipine dönüşür.
Oranlar aynı: rakamın boyu enin 1,9 katı, parça kalınlığı enin %20'si, rakamlar arası enin %28'i,
iki noktanın yeri kalınlık + 1,2 x ara.

em = 1000 ve rakam tam bir em boyunda: yazı boyu = rakamın boyu.
Rakam eni 0,6737 em (ara dahil), iki nokta 0,2821 em. Bütün rakamlar aynı genişlikte (sayaç titremesin);
rakamlar arasındaki boşluk iki yana yarım yarım bölünür ki ortalanan yazı tam ortada dursun.
Boşluk karakteri bir rakam kadar yer kaplar (sönük 8'lerin altında boş hane).

Kullanım: python3 tools/make_seg_font.py
"""
import os

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EM = 1000
K = EM / 1.9          # SevenSegmentShape'teki k: rakamın eni
W = K
H = EM
T = 0.2 * K           # parça kalınlığı
GAP = 0.035 * K       # parçalar arası çizgi
SPACE = 0.28 * K      # rakamlar arası
COLON = (0.2 + 0.28 * 1.2) * K
LSB = SPACE / 2

# Her rakamda yanan parçalar (App/UzayKit.swift ile aynı)
ON = {"0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd", "6": "afgedc",
      "7": "abc", "8": "abcdefg", "9": "abcdfg", "-": "g"}
NAMES = {"0": "zero", "1": "one", "2": "two", "3": "three", "4": "four", "5": "five", "6": "six",
         "7": "seven", "8": "eight", "9": "nine", "-": "hyphen", ":": "colon"}


def segment(name):
    """SevenSegmentShape'teki parça (y aşağı doğru, rakamın sol üst köşesine göre)."""
    t, w, h, g = T, W, H, GAP

    def hz(yc):
        return [(t / 2 + g, yc), (t + g, yc - t / 2), (w - t - g, yc - t / 2), (w - t / 2 - g, yc),
                (w - t - g, yc + t / 2), (t + g, yc + t / 2)]

    def vt(xc, ys, ye):
        return [(xc, ys + g), (xc + t / 2, ys + t / 2 + g), (xc + t / 2, ye - t / 2 - g), (xc, ye - g),
                (xc - t / 2, ye - t / 2 - g), (xc - t / 2, ys + t / 2 + g)]

    return {"a": hz(t / 2), "g": hz(h / 2), "d": hz(h - t / 2),
            "f": vt(t / 2, t / 2, h / 2), "b": vt(w - t / 2, t / 2, h / 2),
            "e": vt(t / 2, h / 2, h - t / 2), "c": vt(w - t / 2, h / 2, h - t / 2)}[name]


def contour(pen, pts):
    """Yazı tipi koordinatına çevir (y yukarı) ve saat yönünde çiz (TrueType dış kontur yönü)."""
    q = [(round(x + LSB), round(H - y)) for x, y in pts]
    area = sum(q[i][0] * q[(i + 1) % len(q)][1] - q[(i + 1) % len(q)][0] * q[i][1] for i in range(len(q)))
    if area > 0:
        q.reverse()
    pen.moveTo(q[0])
    for p in q[1:]:
        pen.lineTo(p)
    pen.closePath()


def main():
    order = [".notdef", "space"] + [NAMES[c] for c in NAMES]
    fb = FontBuilder(EM, isTTF=True)
    fb.setupGlyphOrder(order)
    cmap = {32: "space"}
    cmap.update({ord(c): NAMES[c] for c in NAMES})
    fb.setupCharacterMap(cmap)

    glyphs, metrics = {}, {}
    glyphs[".notdef"] = TTGlyphPen(None).glyph()
    metrics[".notdef"] = (round(W + SPACE), 0)
    glyphs["space"] = TTGlyphPen(None).glyph()
    metrics["space"] = (round(W + SPACE), 0)
    for ch, segs in ON.items():
        pen = TTGlyphPen(None)
        for s in segs:
            contour(pen, segment(s))
        glyphs[NAMES[ch]] = pen.glyph()
        metrics[NAMES[ch]] = (round(W + SPACE), round(LSB))
    pen = TTGlyphPen(None)
    s = T * 1.05
    for fy in (0.32, 0.68):
        yc = H * fy
        contour(pen, [(0, yc - s / 2), (s, yc - s / 2), (s, yc + s / 2), (0, yc + s / 2)])
    glyphs["colon"] = pen.glyph()
    metrics["colon"] = (round(COLON), round(LSB))

    fb.setupGlyf(glyphs)
    fb.setupHorizontalMetrics(metrics)
    fb.setupHorizontalHeader(ascent=EM, descent=0)
    fb.setupNameTable({"familyName": "Chronie Seg", "styleName": "Regular",
                       "uniqueFontIdentifier": "ChronieSeg-Regular;Chronie",
                       "fullName": "Chronie Seg Regular", "psName": "ChronieSeg-Regular",
                       "version": "Version 1.000"})
    fb.setupOS2(sTypoAscender=EM, sTypoDescender=0, sTypoLineGap=0, usWinAscent=EM, usWinDescent=0,
                sxHeight=EM, sCapHeight=EM, achVendID="CHRN")
    fb.setupPost()
    out = os.path.join(ROOT, "Resources", "Fonts", "ChronieSeg.ttf")
    fb.save(out)
    print("yazıldı:", out, "| rakam", round((W + SPACE) / EM, 4), "em, iki nokta", round(COLON / EM, 4), "em")


if __name__ == "__main__":
    main()
