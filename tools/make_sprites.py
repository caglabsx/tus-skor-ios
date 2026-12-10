"""Tasarımdaki piksel çizimlerini Shared/Sprites.swift olarak üretir.

Her çizim, renk katmanlarından oluşur; her katman satır satır birleştirilmiş dikdörtgenlerdir
(x, y, genişlik, yükseklik; birim = bir piksel). Uygulama ve kilit ekranı aynı veriyi kullanır.

Kullanım: python3 tools/make_sprites.py > Shared/Sprites.swift
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sprites_src import opt_C2  # noqa: E402


def runs(grid, W, H):
    """{(x, y): '#rrggbb'} -> {renk: [x, y, w, 1, ...]} (yatay birleştirme)."""
    out = {}
    for y in range(H):
        x = 0
        while x < W:
            c = grid.get((x, y))
            if c is None:
                x += 1
                continue
            x2 = x
            while x2 + 1 < W and grid.get((x2 + 1, y)) == c:
                x2 += 1
            out.setdefault(c, []).extend([x, y, x2 - x + 1, 1])
            x = x2 + 1
    return out


def from_layers(W, H, layers, pal):
    grid = {}
    order = []
    for name, cells in layers:
        col = pal[name]
        if col not in order:
            order.append(col)
        for c in cells:
            grid[c] = col
    r = runs(grid, W, H)
    return W, H, [(col, r[col]) for col in order if col in r]


def from_rects(W, H, spec):
    """spec: [(renk, [(x, y, w, h), ...]), ...] — sonraki katman öncekinin üstüne çizilir."""
    grid = {}
    order = []
    for col, rects in spec:
        order.append(col)
        for x, y, w, h in rects:
            for i in range(w):
                for j in range(h):
                    grid[(x + i, y + j)] = col
    r = runs(grid, W, H)
    return W, H, [(col, r[col]) for col in order if col in r]


def shadowed(rects, fg, sh='#ff3b3b'):
    return [(sh, [(x + 1, y + 1, w, h) for x, y, w, h in rects]), (fg, rects)]


S = {}
# Kronometre düğmeleri (C2): normal ve basılı hâl
for col, kind in (('y', 'pause'), ('g', 'play'), ('r', 'stop')):
    S[f'c2_{col}_{kind}'] = from_layers(*opt_C2(col, kind, False))
    S[f'c2_{col}_{kind}_down'] = from_layers(*opt_C2(col, kind, True))
S['c2_rs_stop'] = from_layers(*opt_C2('rs', 'stop', False))

# Süre pencerelerindeki +/- düğmeleri (camgöbeği)
for kind in ('plus', 'minus'):
    S[f'c2_c_{kind}'] = from_layers(*opt_C2('c', kind, False))
    S[f'c2_c_{kind}_down'] = from_layers(*opt_C2('c', kind, True))

# İzin günü kedisi
S['cat'] = from_rects(13, 10, [
    ('#c9b6ff', [(1, 0, 1, 1), (11, 0, 1, 1), (0, 1, 3, 1), (10, 1, 3, 1), (0, 2, 13, 6), (1, 8, 11, 1), (2, 9, 9, 1)]),
    ('#ff8fc7', [(1, 1, 1, 1), (11, 1, 1, 1), (1, 6, 2, 1), (10, 6, 2, 1), (6, 6, 1, 1)]),
    ('#2a1f4d', [(2, 4, 1, 1), (4, 4, 1, 1), (3, 5, 1, 1), (8, 4, 1, 1), (10, 4, 1, 1), (9, 5, 1, 1), (5, 7, 1, 1), (7, 7, 1, 1)])])

# Kronometre ekranındaki ayarlar düğmesi: atari kolu
JOY_ROWS = ['...RRR...', '..RRRRR..', '..RRRRR..', '...RRR...', '....G....', '....G....', '..YYGYY..', '.YYYYYYY.',
            'YYDYYYDYY', 'YYYYYYYYY']
JOY_COL = {'Y': '#ffd400', 'D': '#3a2e00', 'G': '#8c8ca8', 'R': '#ff3b3b'}
S['joystick'] = from_rects(9, 10, [(JOY_COL[ch], [(x, y, 1, 1) for y, row in enumerate(JOY_ROWS)
                                                   for x, v in enumerate(row) if v == ch]) for ch in 'YDGR'])

# Kilit ekranı ve Dynamic Island: küçük saat ve mola işareti
WATCH_BODY = [(4, 0, 3, 1), (5, 1, 1, 1), (3, 2, 5, 1), (2, 3, 7, 1), (1, 4, 9, 4), (2, 8, 7, 1), (3, 9, 5, 1)]
WATCH_HAND = [(5, 4, 1, 3), (6, 6, 2, 1)]
S['mini_watch'] = from_rects(12, 11, shadowed(WATCH_BODY, '#ffd400') + [('#3a2e00', WATCH_HAND)])
PAUSE_BARS = [(0, 0, 2, 6), (4, 0, 2, 6)]
S['mini_pause'] = from_rects(7, 7, shadowed(PAUSE_BARS, '#ffd400'))
S['mini_pause_dim'] = from_rects(7, 7, shadowed(PAUSE_BARS, '#a88a00', '#5e1a1a'))

# Tek renkli simgeler (renk, kullanıldığı yerde verilir)
MONO = {
    'chevron': (3, 5, [(0, 0, 1, 1), (1, 1, 1, 1), (2, 2, 1, 1), (1, 3, 1, 1), (0, 4, 1, 1)]),
    'ic_clock': (7, 7, [(2, 0, 3, 1), (2, 6, 3, 1), (0, 2, 1, 3), (6, 2, 1, 3), (1, 1, 1, 1), (5, 1, 1, 1),
                        (1, 5, 1, 1), (5, 5, 1, 1), (3, 2, 1, 2), (4, 3, 1, 1)]),
    'ic_cal': (7, 7, [(0, 0, 7, 2), (0, 3, 1, 1), (2, 3, 1, 1), (4, 3, 1, 1), (6, 3, 1, 1), (0, 5, 1, 1),
                      (2, 5, 1, 1), (4, 5, 1, 1), (6, 5, 1, 1)]),
    'ic_grup': (9, 7, [(1, 1, 2, 2), (1, 4, 2, 1), (0, 5, 4, 2), (6, 0, 2, 2), (6, 3, 2, 1), (5, 4, 4, 3)]),
    'ic_bars': (8, 7, [(0, 4, 2, 3), (3, 2, 2, 5), (6, 0, 2, 7)]),
    'ic_trophy': (7, 7, [(1, 0, 5, 3), (0, 0, 1, 2), (6, 0, 1, 2), (2, 3, 3, 1), (3, 4, 1, 2), (1, 6, 5, 1)]),
    'ic_back': (4, 7, [(3, 0, 1, 7), (2, 1, 1, 5), (1, 2, 1, 3), (0, 3, 1, 1)]),
    'ic_fwd': (4, 7, [(0, 0, 1, 7), (1, 1, 1, 5), (2, 2, 1, 3), (3, 3, 1, 1)]),
    'play_s': (3, 5, [(0, 0, 1, 5), (1, 1, 1, 3), (2, 2, 1, 1)]),
    'pause_s': (5, 5, [(0, 0, 2, 5), (3, 0, 2, 5)]),
    'plus_s': (5, 5, [(2, 0, 1, 5), (0, 2, 5, 1)]),
    'x_s': (5, 5, [(0, 0, 1, 1), (4, 0, 1, 1), (1, 1, 1, 1), (3, 1, 1, 1), (2, 2, 1, 1), (1, 3, 1, 1), (3, 3, 1, 1),
                   (0, 4, 1, 1), (4, 4, 1, 1)]),
    'up_s': (5, 3, [(2, 0, 1, 1), (1, 1, 3, 1), (0, 2, 5, 1)]),
    'down_s': (5, 3, [(0, 0, 5, 1), (1, 1, 3, 1), (2, 2, 1, 1)]),
    'flag': (7, 7, [(0, 0, 5, 1), (0, 1, 7, 1), (0, 2, 5, 1), (0, 3, 1, 4)]),
    'disk': (7, 8, [(0, 0, 6, 1), (0, 1, 1, 7), (6, 1, 1, 7), (1, 7, 5, 1), (2, 1, 3, 2), (2, 5, 3, 2)]),
}
for name, (W, H, rects) in MONO.items():
    S[name] = from_rects(W, H, [('#ffffff', rects)])


def camel(n):
    a = n.split('_')
    return a[0] + ''.join(p[:1].upper() + p[1:] for p in a[1:])


lines = ['// Bu dosya tools/make_sprites.py ile üretilir; elle değiştirmeyin.', '',
         'extension Sprite {']
for name, (W, H, layers) in S.items():
    parts = []
    for col, rects in layers:
        parts.append(f'SpriteLayer(0x{col[1:]}, [{", ".join(str(v) for v in rects)}])')
    body = ',\n        '.join(parts)
    lines.append(f'    static let {camel(name)} = Sprite(w: {W}, h: {H}, layers: [\n        {body}\n    ])')
lines.append('}')
print('\n'.join(lines))
