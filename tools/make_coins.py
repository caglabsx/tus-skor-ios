"""Rozet paralarının piksel verisini App/CoinArt.swift olarak üretir.

Para: kronometre düğmeleriyle aynı yuvarlak disk (20x20), sağ alta 1 birim sert gölge,
ortada simge ya da 3x5 piksel rakamlar.

Kullanım: python3 tools/make_coins.py > App/CoinArt.swift
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sprites_src import disc20  # noqa: E402

DIG = {
    '0': ['###', '#.#', '#.#', '#.#', '###'], '1': ['.#.', '##.', '.#.', '.#.', '###'],
    '2': ['###', '..#', '###', '#..', '###'], '3': ['###', '..#', '###', '..#', '###'],
    '4': ['#.#', '#.#', '###', '..#', '..#'], '5': ['###', '#..', '###', '..#', '###'],
    '6': ['###', '#..', '###', '#.#', '###'], '7': ['###', '..#', '..#', '..#', '..#'],
    '8': ['###', '#.#', '###', '#.#', '###'], '9': ['###', '#.#', '###', '..#', '###'],
    'K': ['#.#', '#.#', '##.', '#.#', '#.#'], '+': ['...', '.#.', '###', '.#.', '...'],
}
GLYPHS = {
    'trophy': ['#######', '#######', '.#####.', '..###..', '...#...', '..###..', '.#####.'],
    'flag': ['#####..', '#######', '#####..', '#......', '#......', '#......', '#......'],
    'crown': ['#..#..#', '##.#.##', '#######', '#######', '#######'],
    'sun': ['...#...', '.#.#.#.', '..###..', '#######', '..###..', '.#.#.#.', '...#...'],
    'glass': ['#####', '.###.', '..#..', '..#..', '.###.', '#####'],
    'sword': ['.#.', '.#.', '.#.', '.#.', '.#.', '###', '.#.'],
    'target': ['.#####.', '#.....#', '#.###.#', '#.#.#.#', '#.###.#', '#.....#', '.#####.'],
    'people': ['......##.', '.##...##.', '.##......', '......##.', '.##..####', '####.####', '####.####'],
    'cat': ['#.......#', '##.....##', '#########', '##.###.##', '#########', '.#######.', '..#####..'],
    'cal': ['#######', '#######', '.......', '#.#.#.#', '.......', '#.#.#.#'],
    '?': ['###', '..#', '.##', '...', '.#.'],
    'back': ['...###.', '......#', '..#...#', '.##...#', '######.', '.##....', '..#....'],
    'sprout': ['##.....', '###..##', '.##.###', '..###..', '...#...', '...#...', '.#####.'],
    'star': ['...#...', '..###..', '#######', '.#####.', '..###..', '.##.##.', '#.....#'],
    'rings': ['.###.###.', '#...#...#', '#...#...#', '#...#...#', '.###.###.'],
    # gizli rozetler (kazanılınca görünür)
    # dükkân puanı
    'P': ['###.', '#..#', '###.', '#...', '#...'],
    'moon': ['..###..', '.###...', '###....', '###....', '###....', '.###...', '..###..'],
    'burst': ['#..#..#', '.#.#.#.', '..###..', '###.###', '..###..', '.#.#.#.', '#..#..#'],
}
# Rozetlerde kullanılan simgeler ve sayılar
IDS = (['1', '3', '4', '5', '7', '10', '14', '20', '25', '30', '35', '50', '60', '100', '150', '200', '250', '365',
        '500', '1K', '2K', '6+1'] + list(GLYPHS))


def glyph_cells(g):
    if g in GLYPHS:
        grid = GLYPHS[g]
        return [(x, y) for y, row in enumerate(grid) for x, v in enumerate(row) if v == '#'], len(grid[0]), len(grid)
    cells, x = [], 0
    for ch in g:
        rows = DIG[ch]
        cells += [(x + c, r) for r, row in enumerate(rows) for c, v in enumerate(row) if v == '#']
        x += len(rows[0]) + 1
    return cells, x - 1, 5


def runs(cells):
    rows = {}
    for x, y in cells:
        rows.setdefault(y, []).append(x)
    out = []
    for y in sorted(rows):
        xs = sorted(rows[y])
        start = prev = xs[0]
        for x in xs[1:] + [None]:
            if x is not None and x == prev + 1:
                prev = x
                continue
            out += [start, y, prev - start + 1, 1]
            if x is not None:
                start = prev = x
    return out


face = disc20(0, 0, 'hand')
shade = disc20(1, 1, 'hand') - face
lines = ['// Bu dosya tools/make_coins.py ile üretilir; elle değiştirmeyin.', '',
         '/// Rozet paralarının piksel verisi (21x21 birim): disk, gölge ve ortadaki simgeler.',
         'enum CoinArt {',
         f'    static let face: [Int] = [{", ".join(map(str, runs(face)))}]',
         f'    static let shade: [Int] = [{", ".join(map(str, runs(shade)))}]',
         '    static let glyphs: [String: [Int]] = [']
for g in IDS:
    cells, gw, gh = glyph_cells(g)
    ox, oy = 10 - (gw + 1) // 2, 10 - (gh + 1) // 2
    assert gw <= 17, g
    r = runs([(ox + x, oy + y) for x, y in cells])
    lines.append(f'        "{g}": [{", ".join(map(str, r))}],')
lines.append('    ]')
lines.append('}')
print('\n'.join(lines))
