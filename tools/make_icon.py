"""Geçici uygulama simgesi: siyah zemin üzerinde piksel saat (asıl simge 3. adımda çizilecek).

Kullanım: python3 tools/make_icon.py App/Assets.xcassets/AppIcon.appiconset/icon-1024.png
"""
import sys
from PIL import Image, ImageDraw

out = sys.argv[1]
N = 1024
im = Image.new('RGB', (N, N), (0, 0, 0))  # App Store simgesi saydamlık içermemeli
d = ImageDraw.Draw(im)

BODY = [(4, 0, 3, 1), (5, 1, 1, 1), (3, 2, 5, 1), (2, 3, 7, 1), (1, 4, 9, 4), (2, 8, 7, 1), (3, 9, 5, 1)]
HAND = [(5, 4, 1, 3), (6, 6, 2, 1)]
u = 60
W, H = 12 * u, 11 * u
ox, oy = (N - W) // 2 + u // 2, (N - H) // 2 + u // 2


def fill(rects, col, dx=0, dy=0):
    for x, y, w, h in rects:
        d.rectangle([ox + (x + dx) * u, oy + (y + dy) * u, ox + (x + dx + w) * u - 1, oy + (y + dy + h) * u - 1], fill=col)


fill(BODY, (255, 59, 59), 1, 1)
fill(BODY, (255, 212, 0))
fill(HAND, (58, 46, 0))
for x, y, s, col in ((120, 150, 24, (255, 255, 255)), (860, 210, 24, (255, 212, 0)), (170, 820, 16, (35, 213, 255)),
                     (880, 860, 16, (140, 140, 168)), (520, 110, 16, (140, 140, 168))):
    d.rectangle([x, y, x + s - 1, y + s - 1], fill=col)
im.save(out)
print('simge yazıldı:', out)
