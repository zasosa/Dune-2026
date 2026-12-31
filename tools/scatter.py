"""Lays wrecks and bones on the maps, away from bases, spice and narrow ways. Usage: python3 tools/scatter.py [NAME...]

Run it after tools/make_assets.py (which knows the props) and tools/paint_map.py (which writes the rules anew).
Places that belong to a map are in SET below, everything else is strewn at random, the same on every run.
"""
import json, os, sys, zlib
import numpy as np
from scipy.ndimage import distance_transform_edt as edt

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'); DATA = ROOT + '/game/data'
SET = json.load(open(ROOT + '/tools/scatter.json'))
PROPS = json.load(open(DATA + '/art.json'))['props']


def run(name):
    f = f'{DATA}/maps/{name}.json'; m = json.load(open(f)); S = m['size']; r = np.random.default_rng(zlib.crc32(name.encode()))
    t = np.array([list(q) for q in m['terrain']]); y, x = np.mgrid[0:S, 0:S]; spice = np.zeros((S, S), bool)
    for k in m['ember']: a, b = map(int, k.split(',')); spice[b, a] = True
    base = np.min([np.hypot(x - a - 1, y - b - 1) for a, b in m['start']], 0); needle = np.min([np.hypot(x - a, y - b) for a, b, _ in m['spires']], 0)
    wall, field = edt(t != 'c'), edt(~spice); put = []; used = np.zeros((S, S), bool)

    def room(n, a, b, strict=True):
        p = PROPS[n]; w, h = p['foot']
        if a < 5 or b < 5 or a + w > S - 5 or b + h > S - 5: return False
        q = (slice(b, b + h), slice(a, a + w)); solid = bool(p['blocks']); gap = 3 if strict else 1; g = set(t[q].ravel())
        if used[max(b - gap, 0):b + h + gap, max(a - gap, 0):a + w + gap].any() or 'c' in g or spice[q].any(): return False
        if not strict: return not solid or wall[q].min() > 2.2
        if len(g) > 1 or p['ground'] != 'both' and g != {p['ground'][0]}: return False
        return base[q].min() > (19 if solid else 14) and needle[q].min() > 3 and wall[q].min() > (3.5 if solid else 2) and field[q].min() > (1.5 if solid else 1)

    def add(n, a, b): w, h = PROPS[n]['foot']; put.append([n, int(a), int(b)]); used[b:b + h, a:a + w] = True
    for n, a, b in SET['places'].get(name, []):
        near = [(a + i, b + j) for i, j in sorted(((i, j) for i in range(-6, 7) for j in range(-6, 7)), key=lambda q: np.hypot(*q)) if room(n, a + i, b + j, False)]
        if near: add(n, *near[0])
        else: print(name, 'has no room for', n, a, b)
    names = [n for n in PROPS if SET['weights'].get(n, 1) > 0]; share = np.array([SET['weights'].get(n, 1) for n in names], float); share /= share.sum()
    for _ in range(int(S * S / SET['tiles_per_prop'])):
        n = names[r.choice(len(names), p=share)]
        for _ in range(60):
            a, b = r.integers(5, S - 8, 2); big = max(PROPS[n]['foot']) > 2
            if room(n, a, b) and all(np.hypot(a - c, b - d) > (34 if o == n and big else 16 if o == n else 7) for o, c, d in put): add(n, a, b); break
    m['props'] = put; json.dump(m, open(f, 'w'), indent=0); print(name, len(put), 'props', {n: sum(p[0] == n for p in put) for n in names})


for n in sys.argv[1:] or sorted(q[:-5] for q in os.listdir(DATA + '/maps')): run(n)
