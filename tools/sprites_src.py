"""Piksel-art buton sprite'ları (A/B/C seçenekleri)."""
import math

U = 4.75  # bir piksel birimi = kronometre rakamlarındaki piksel (38px / 8)

def circle(d, ox=0, oy=0, k=0.6):
    r = d / 2; cx, cy = ox + r, oy + r
    out = set()
    for y in range(oy, oy + d):
        for x in range(ox, ox + d):
            if (x + .5 - cx) ** 2 + (y + .5 - cy) ** 2 <= r * r - k:
                out.add((x, y))
    return out

def ring_out(body, W, H):
    o = set()
    for (x, y) in body:
        for dx, dy in ((1,0),(-1,0),(0,1),(0,-1)):
            n = (x + dx, y + dy)
            if n not in body and 0 <= n[0] < W and 0 <= n[1] < H:
                o.add(n)
    return o

ICON = {
    'play':  [(0,0,1,7),(1,1,1,5),(2,2,1,3),(3,3,1,1)],
    'pause': [(0,0,2,6),(3,0,2,6)],
    'stop':  [(0,0,6,6)],
}
ICON_WH = {'play': (4,7), 'pause': (5,6), 'stop': (6,6)}

def icon_cells(kind, cx, cy, dx=0, dy=0):
    w, h = ICON_WH[kind]
    x0 = int(round(cx - w / 2)) + (1 if kind == 'play' else 0) + dx
    y0 = int(math.floor(cy - h / 2)) + dy
    cells = set()
    for (x, y, ww, hh) in ICON[kind]:
        for i in range(ww):
            for j in range(hh):
                cells.add((x0 + x + i, y0 + y + j))
    return cells

def shine(face, cx, cy, r, inner=3.4, outer=1.6, a0=-162, a1=-112):
    s = set()
    for (x, y) in face:
        dx, dy = x + .5 - cx, y + .5 - cy
        d = math.hypot(dx, dy)
        a = math.degrees(math.atan2(dy, dx))
        if r - inner <= d <= r - outer and a0 <= a <= a1:
            s.add((x, y))
    return s

PAL = {
    'g': dict(F='#22c55e', L='#9af7bd', D='#15803d', O='#052e14', I='#052e14'),
    'y': dict(F='#ffd400', L='#fff6b0', D='#a88a00', O='#3a2e00', I='#3a2e00'),
    'r': dict(F='#ff3b3b', L='#ffb0b0', D='#a31515', O='#3a0000', I='#3a0000'),
    'c': dict(F='#23d5ff', L='#9fefff', D='#0e8fae', O='#001a24', I='#001a24'),
    # sönük STOP (henüz başlamadan): şeffaflık yok, kendi koyu renkleri
    'rs': dict(F='#4a1a26', L='#4a1a26', D='#2c0f18', O='#14060b', I='#170709'),
}

def opt_A(col, kind, down=False):
    W, H = 22, 25
    p = PAL[col]
    fy = 3 if down else 1
    face = circle(20, 1, fy); rim = circle(20, 1, 4)
    body = face | rim
    layers = [('O', ring_out(body, W, H)), ('D', rim - face), ('F', face),
              ('L', shine(face, 11, fy + 10, 10)), ('I', icon_cells(kind, 11, fy + 10))]
    return W, H, layers, p

def opt_B(col, kind, down=False):
    W, H = 24, 24
    p = PAL[col]
    bez = circle(24, 0, 0)
    btn = circle(16, 4, 4)
    cx = cy = 12
    hi, sh = set(), set()
    for (x, y) in bez - btn:
        dx, dy = x + .5 - cx, y + .5 - cy
        if math.hypot(dx, dy) > 10.4:
            (hi if dx + dy < -3 else sh if dx + dy > 3 else set()).add((x, y))
    lt, dk = set(), set()
    for (x, y) in btn:
        dx, dy = x + .5 - cx, y + .5 - cy
        if math.hypot(dx, dy) > 5.6:
            if dx + dy < -4: lt.add((x, y))
            elif dx + dy > 4: dk.add((x, y))
    if down:
        layers = [('B', bez), ('BH', hi), ('BS', sh), ('F', btn), ('D', lt), ('I', icon_cells(kind, 12, 12, 0, 1))]
    else:
        layers = [('B', bez), ('BH', hi), ('BS', sh), ('F', btn), ('L', lt), ('D', dk), ('I', icon_cells(kind, 12, 12))]
    p = dict(p, B='#1b1b30', BH='#3c3c60', BS='#0b0b16')
    return W, H, layers, p

def opt_C(col, kind, down=False):
    W, H = 22, 22
    p = PAL[col]
    if down:
        disc = circle(20, 2, 2)
        layers = [('F', disc), ('I', icon_cells(kind, 12, 12))]
    else:
        disc = circle(20, 0, 0); shadow = circle(20, 2, 2)
        layers = [('D', shadow - disc), ('F', disc), ('I', icon_cells(kind, 10, 10))]
    return W, H, layers, p

def to_svg(W, H, layers, pal, cls, u=U):
    grid = {}
    for name, cells in layers:
        for c in cells:
            grid[c] = pal[name]
    parts = []
    for y in range(H):
        x = 0
        while x < W:
            c = grid.get((x, y))
            if c is None:
                x += 1; continue
            x2 = x
            while x2 + 1 < W and grid.get((x2 + 1, y)) == c:
                x2 += 1
            parts.append((c, x, y, x2 - x + 1))
            x = x2 + 1
    by = {}
    for c, x, y, w in parts:
        by.setdefault(c, []).append(f'<rect x="{x}" y="{y}" width="{w}" height="1"></rect>')
    body = ''.join(f'<g fill="{c}">{"".join(r)}</g>' for c, r in by.items())
    return (f'<svg class="{cls}" width="{W * u:.2f}" height="{H * u:.2f}" viewBox="0 0 {W} {H}" '
            f'aria-hidden="true">{body}</svg>'), grid

OPTS = {'A': opt_A, 'B': opt_B, 'C': opt_C}

def sprite_pair(opt, col, kind, u=U):
    up, gu = to_svg(*OPTS[opt](col, kind, False), 'up', u)
    dn, gd = to_svg(*OPTS[opt](col, kind, True), 'dn', u)
    return up, dn, gu, gd

if __name__ == '__main__':
    from PIL import Image
    S = 7
    rows = []
    for opt in 'ABC':
        tiles = []
        for col, kind in (('y', 'pause'), ('g', 'play'), ('r', 'stop')):
            for down in (False, True):
                W, H, layers, pal = OPTS[opt](col, kind, down)
                _, grid = to_svg(W, H, layers, pal, 'x')
                im = Image.new('RGB', (26 * S, 27 * S), (0, 0, 0))
                px = im.load()
                for (x, y), c in grid.items():
                    rgb = tuple(int(c[i:i + 2], 16) for i in (1, 3, 5))
                    for i in range(S):
                        for j in range(S):
                            px[(x + 1) * S + i, (y + 1) * S + j] = rgb
                tiles.append(im)
        row = Image.new('RGB', (len(tiles) * 26 * S, 27 * S), (0, 0, 0))
        for i, t in enumerate(tiles):
            row.paste(t, (i * 26 * S, 0))
        rows.append(row)
    sheet = Image.new('RGB', (rows[0].width, sum(r.height for r in rows) + 20), (40, 40, 40))
    y = 0
    for r in rows:
        sheet.paste(r, (0, y)); y += r.height + 10
    sheet.save('preview.png')
    print(sheet.size)

# ---- C2: inceltilmiş C (1 piksel gölge, elle düzenlenmiş kenar, çift genişlikli ikonlar)
PROFILES = {
    'auto': [3, 5, 7, 8, 8, 9, 9, 10, 10, 10],   # eşik ile üretilen (mevcut C)
    'hand': [3, 5, 6, 7, 8, 9, 9, 10, 10, 10],   # 3-2-1-1-1-1-1 basamaklı, simetrik
}
ICON2 = {
    'play':  ([(0,0,1,8),(1,1,1,6),(2,2,1,4),(3,3,1,2)], (4, 8), 1),
    'pause': ([(0,0,2,6),(4,0,2,6)], (6, 6), 0),
    'stop':  ([(0,0,6,6)], (6, 6), 0),
    'plus':  ([(2,0,2,6),(0,2,6,2)], (6, 6), 0),
    'minus': ([(0,2,6,2)], (6, 6), 0),
}
def disc20(ox, oy, prof):
    hw = PROFILES[prof]
    cells = set()
    for i in range(10):
        for row in (i, 19 - i):
            for x in range(10 - hw[i], 10 + hw[i]):
                cells.add((ox + x, oy + row))
    return cells
def icon2(kind, ox, oy):
    rects, (w, h), shift = ICON2[kind]
    x0 = ox + 10 - w // 2 + shift; y0 = oy + 10 - h // 2
    return {(x0 + x + i, y0 + y + j) for (x, y, ww, hh) in rects for i in range(ww) for j in range(hh)}
def opt_C2(col, kind, down=False, prof='hand', off=1):
    W = H = 20 + off
    p = PAL[col]
    if down:
        return W, H, [('F', disc20(off, off, prof)), ('I', icon2(kind, off, off))], p
    disc = disc20(0, 0, prof); sh = disc20(off, off, prof)
    return W, H, [('D', sh - disc), ('F', disc), ('I', icon2(kind, 0, 0))], p
OPTS['C2'] = opt_C2
