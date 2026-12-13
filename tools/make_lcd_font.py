"""ChronieLCD.ttf: CHRONIE OS'un 5x9 piksellik süre rakamları, yazı tipi olarak.

Kilit ekranı ve Dynamic Island'daki sayaç kendi kendine ilerlesin diye sistemin saat yazısıyla
çizilir; bu yüzden uygulamadaki OSDigits çizimleri burada yazı tipine dönüşür. Rakamlar
App/ChronieOS.swift içindeki OSDigits tablosundan okunur, ikisi hep aynı kalır.

Bir piksel = 100 birim, em = 900 (9 sıra): yazı boyu / 9 = bir piksel.
Her harf genişliğinin bir piksel fazlası kadar yer kaplar; boşluk iki yana yarım yarım bölünür ki
ortalanan yazı tam ortada dursun. Bütün rakamlar aynı genişlikte (sayaç titremesin).

Kullanım: python3 tools/make_lcd_font.py
"""
import os
import re

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
P = 100
EM = 9 * P


def glyph_table():
    src = open(os.path.join(ROOT, "App", "ChronieOS.swift"), encoding="utf-8").read()
    block = src[src.index("enum OSDigits"):]
    block = block[:block.index("static func sprite")]
    return {m.group(1): re.findall(r'"([.#]+)"', m.group(2))
            for m in re.finditer(r'"(.)": \[([^\]]*)\]', block)}


def rect(pen, x0, y0, x1, y1):
    """Saat yönünde dikdörtgen (TrueType dış kontur yönü)."""
    pen.moveTo((x0, y0))
    pen.lineTo((x0, y1))
    pen.lineTo((x1, y1))
    pen.lineTo((x1, y0))
    pen.closePath()


def main():
    dig = glyph_table()
    assert all(str(d) in dig for d in range(10)) and ":" in dig, "OSDigits tablosu okunamadı"
    names = {str(d): n for d, n in zip(range(10), ["zero", "one", "two", "three", "four", "five", "six",
                                                     "seven", "eight", "nine"])}
    names[":"] = "colon"
    order = [".notdef", "space"] + [names[c] for c in names]
    fb = FontBuilder(EM, isTTF=True)
    fb.setupGlyphOrder(order)
    cmap = {32: "space"}
    cmap.update({ord(c): names[c] for c in names})
    fb.setupCharacterMap(cmap)

    glyphs, metrics = {}, {}
    glyphs[".notdef"] = TTGlyphPen(None).glyph()
    metrics[".notdef"] = (6 * P, 0)
    glyphs["space"] = TTGlyphPen(None).glyph()
    metrics["space"] = (3 * P, 0)
    for ch, name in names.items():
        rows = dig[ch]
        pen = TTGlyphPen(None)
        for r, row in enumerate(rows):
            c = 0
            while c < len(row):
                if row[c] != "#":
                    c += 1
                    continue
                c2 = c
                while c2 + 1 < len(row) and row[c2 + 1] == "#":
                    c2 += 1
                top = EM - r * P
                rect(pen, c * P + P // 2, top - P, (c2 + 1) * P + P // 2, top)
                c = c2 + 1
        glyphs[name] = pen.glyph()
        metrics[name] = ((len(rows[0]) + 1) * P, P // 2)

    fb.setupGlyf(glyphs)
    fb.setupHorizontalMetrics(metrics)
    fb.setupHorizontalHeader(ascent=EM, descent=0)
    fb.setupNameTable({"familyName": "Chronie LCD", "styleName": "Regular",
                       "uniqueFontIdentifier": "ChronieLCD-Regular;Chronie",
                       "fullName": "Chronie LCD Regular", "psName": "ChronieLCD-Regular",
                       "version": "Version 1.000"})
    fb.setupOS2(sTypoAscender=EM, sTypoDescender=0, sTypoLineGap=0, usWinAscent=EM, usWinDescent=0,
                sxHeight=EM, sCapHeight=EM, achVendID="CHRN")
    fb.setupPost()
    out = os.path.join(ROOT, "Resources", "Fonts", "ChronieLCD.ttf")
    fb.save(out)
    print("yazıldı:", out)


if __name__ == "__main__":
    main()
