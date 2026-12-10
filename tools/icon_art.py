"""Chronie uygulama simgesi (A: piksel kronometre). 32x32 birimlik ızgara, 1024 px'te bir birim 32 px.

icon_grid() -> {(x, y): '#rrggbb'}; icon_svg(size) ve save_png(path) aynı ızgarayı kullanır.
"""
import math

N = 32
BG = '#000000'
RED, YEL, DY, LY, INK = '#ff3b3b', '#ffd400', '#a88a00', '#fff6b0', '#3a2e00'
PROF = [3, 5, 6, 7, 8, 9, 9, 10, 10, 10]   # kronometre düğmeleriyle aynı basamaklı daire


def disc(ox, oy):
    cells = set()
    for i in range(10):
        for row in (i, 19 - i):
            for x in range(10 - PROF[i], 10 + PROF[i]):
                cells.add((ox + x, oy + row))
    return cells


def icon_grid():
    face = disc(6, 9)                                              # x 6..25, y 9..28
    cap = {(x, y) for x in range(13, 19) for y in (4, 5)}          # tepe düğmesi
    stem = {(x, y) for x in (15, 16) for y in (6, 7, 8)}
    side = {(22, 8), (23, 8), (22, 9), (23, 9), (21, 10)}          # yan düğme
    sil = face | cap | stem | side
    shadow = {(x + 1, y + 1) for x, y in sil} - sil                # yazılardaki gibi sert kırmızı gölge
    cx, cy, r = 16.0, 19.0, 10.0
    light, dark = set(), set()
    for (x, y) in face:
        dx, dy = x + .5 - cx, y + .5 - cy
        d = math.hypot(dx, dy)
        a = math.degrees(math.atan2(dy, dx))
        if r - 3.4 <= d <= r - 1.6 and -162 <= a <= -112:
            light.add((x, y))                                      # sol üstte parlama
        if ((x + 1, y) not in face or (x, y + 1) not in face) and dx + dy > 2:
            dark.add((x, y))                                       # sağ altta koyu kenar
    ticks = {(x, y) for x, y0 in ((15, 11), (15, 25)) for x in (x, x + 1) for y in (y0, y0 + 1)} | \
            {(x, y) for x0, y in ((8, 18), (22, 18)) for x in (x0, x0 + 1) for y in (y, y + 1)}
    hands = {(x, y) for x in (15, 16) for y in range(14, 20)} | {(x, y) for x in range(15, 21) for y in (18, 19)}
    grid = {}
    for c in shadow:
        grid[c] = RED
    for c in sil:
        grid[c] = YEL
    for c in stem:
        grid[c] = DY
    for c in dark:
        grid[c] = DY
    for c in light:
        grid[c] = LY
    for c in ticks | hands:
        grid[c] = INK
    for (x, y), col in {(4, 5): '#ffffff', (28, 4): YEL, (3, 16): '#23d5ff', (28, 15): '#ffffff',
                        (4, 27): '#8c8ca8', (27, 28): '#23d5ff'}.items():
        grid[(x, y)] = col
    return grid


def runs(grid):
    out = {}
    for y in range(N):
        x = 0
        while x < N:
            c = grid.get((x, y))
            if c is None:
                x += 1
                continue
            x2 = x
            while x2 + 1 < N and grid.get((x2 + 1, y)) == c:
                x2 += 1
            out.setdefault(c, []).append((x, y, x2 - x + 1))
            x = x2 + 1
    return out


def icon_svg(size, radius=None):
    g = runs(icon_grid())
    body = ''.join(f'<g fill="{c}">' + ''.join(f'<rect x="{x}" y="{y}" width="{w}" height="1"></rect>' for x, y, w in rs) + '</g>'
                   for c, rs in g.items())
    clip = f'border-radius:{radius}px;' if radius is not None else ''
    return (f'<svg width="{size}" height="{size}" viewBox="0 0 {N} {N}" aria-hidden="true" '
            f'style="display:block;{clip}background:{BG}">{body}</svg>')


def save_png(path, px=1024):
    from PIL import Image, ImageDraw
    u = px // N
    im = Image.new('RGB', (px, px), BG)
    d = ImageDraw.Draw(im)
    for (x, y), c in icon_grid().items():
        d.rectangle([x * u, y * u, (x + 1) * u - 1, (y + 1) * u - 1], fill=c)
    im.save(path)


if __name__ == '__main__':
    import sys
    save_png(sys.argv[1] if len(sys.argv) > 1 else 'icon-1024.png')
