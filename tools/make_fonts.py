"""Chronie yazı tiplerini üretir.

1. ChroniePixel.ttf: Press Start 2P'nin (OFL) yeniden adlandırılmış kopyası. Özgün yazı tipinde büyük "İ"
   küçük "i" gibi görünüyor; burada tam boy I'nın üstüne bir piksel boşlukla nokta koyuyoruz.
   OFL'deki "Reserved Font Name" kuralı yüzünden değiştirilmiş sürüm başka adla dağıtılmalı.
2. ChronieMini.ttf: Dynamic Island'daki küçük sayaç için 3x5 piksellik rakamlar ve iki nokta.

Kullanım: python3 tools/make_fonts.py <PressStart2P-Regular.ttf> <çıktı klasörü>
"""
import sys
from fontTools.ttLib import TTFont
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.fontBuilder import FontBuilder

src, out = sys.argv[1], sys.argv[2]
PX = 125  # Press Start 2P'de bir piksel = 125 birim (1000 birimlik em, 8x8 ızgara)


def rect(pen, x0, y0, x1, y1):
    """Saat yönünde dikdörtgen kontur (TrueType dış kontur yönü)."""
    pen.moveTo((x0, y0))
    pen.lineTo((x0, y1))
    pen.lineTo((x1, y1))
    pen.lineTo((x1, y0))
    pen.closePath()


def set_names(font, family, full, ps):
    name = font['name']
    for rec in list(name.names):
        if rec.nameID in (1, 3, 4, 6, 16, 17, 21, 22):
            name.removeNames(nameID=rec.nameID)
    for pid, eid, lid in ((3, 1, 0x409), (1, 0, 0)):
        name.setName(family, 1, pid, eid, lid)
        name.setName('Regular', 2, pid, eid, lid)
        name.setName(f'{ps};Chronie', 3, pid, eid, lid)
        name.setName(full, 4, pid, eid, lid)
        name.setName(ps, 6, pid, eid, lid)


# ---------------------------------------------------------------- ChroniePixel
f = TTFont(src)
if 'DSIG' in f:
    del f['DSIG']  # imza değişiklikten sonra geçersiz olur
glyf = f['glyf']
gs = f.getGlyphSet()
pen = TTGlyphPen(gs)
gs['I'].draw(pen)
# Tam boy I: y = 125..1000. Nokta: bir piksel boşluk, sonra 2 piksel genişlikte tek sıra (sütun 3-4).
rect(pen, 3 * PX, 1000 + PX, 5 * PX, 1000 + 2 * PX)
glyf['Idotaccent'] = pen.glyph()
f['hmtx']['Idotaccent'] = f['hmtx']['I']
set_names(f, 'Chronie Pixel', 'Chronie Pixel Regular', 'ChroniePixel-Regular')
f.save(f'{out}/ChroniePixel.ttf')
print('ChroniePixel.ttf yazıldı')

# ---------------------------------------------------------------- ChronieMini (3x5 rakamlar)
DIG = {
    '0': ['###', '#.#', '#.#', '#.#', '###'], '1': ['.#.', '##.', '.#.', '.#.', '###'],
    '2': ['###', '..#', '###', '#..', '###'], '3': ['###', '..#', '###', '..#', '###'],
    '4': ['#.#', '#.#', '###', '..#', '..#'], '5': ['###', '#..', '###', '..#', '###'],
    '6': ['###', '#..', '###', '#.#', '###'], '7': ['###', '..#', '..#', '..#', '..#'],
    '8': ['###', '#.#', '###', '#.#', '###'], '9': ['###', '#.#', '###', '..#', '###'],
    ':': ['.', '#', '.', '#', '.'],
    '.': ['.', '.', '.', '.', '#'],
}
NAMES = {str(d): n for d, n in zip(range(10), ['zero', 'one', 'two', 'three', 'four', 'five', 'six',
                                                 'seven', 'eight', 'nine'])}
NAMES[':'] = 'colon'
NAMES['.'] = 'period'
P = 200  # 5 sıra x 200 = 1000 birim

order = ['.notdef', 'space'] + [NAMES[c] for c in DIG]
fb = FontBuilder(1000, isTTF=True)
fb.setupGlyphOrder(order)
cmap = {32: 'space'}
cmap.update({ord(c): NAMES[c] for c in DIG})
fb.setupCharacterMap(cmap)

glyphs, metrics = {}, {}
empty = TTGlyphPen(None)
glyphs['.notdef'] = empty.glyph()
metrics['.notdef'] = (4 * P, 0)
glyphs['space'] = TTGlyphPen(None).glyph()
metrics['space'] = (2 * P, 0)
for ch, rows in DIG.items():
    pen = TTGlyphPen(None)
    for r, row in enumerate(rows):
        c = 0
        while c < len(row):
            if row[c] != '#':
                c += 1
                continue
            c2 = c
            while c2 + 1 < len(row) and row[c2 + 1] == '#':
                c2 += 1
            y_top = 1000 - r * P
            rect(pen, c * P, y_top - P, (c2 + 1) * P, y_top)
            c = c2 + 1
    glyphs[NAMES[ch]] = pen.glyph()
    metrics[NAMES[ch]] = ((len(rows[0]) + 1) * P, 0)

fb.setupGlyf(glyphs)
fb.setupHorizontalMetrics(metrics)
fb.setupHorizontalHeader(ascent=1000, descent=0)
fb.setupNameTable({'familyName': 'Chronie Mini', 'styleName': 'Regular',
                   'uniqueFontIdentifier': 'ChronieMini-Regular;Chronie',
                   'fullName': 'Chronie Mini Regular', 'psName': 'ChronieMini-Regular',
                   'version': 'Version 1.000'})
fb.setupOS2(sTypoAscender=1000, sTypoDescender=0, sTypoLineGap=0, usWinAscent=1000, usWinDescent=0,
            sxHeight=1000, sCapHeight=1000, achVendID='CHRN')
fb.setupPost()
fb.save(f'{out}/ChronieMini.ttf')
print('ChronieMini.ttf yazıldı')
