"""Paints the ground of the map as one picture and writes the rules the game reads from it.

The whole ground is painted at once, so there are no repeating tiles and no seams. Grid x runs down-right on
the screen and grid y down-left. Usage: python3 tools/paint_map.py NAME [--rules]
The land of each map is in tools/maps.py; --rules writes only the rules, without the pictures.
"""
import json, os, sys
from multiprocessing import Pool
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates, distance_transform_edt
from scipy.spatial import cKDTree

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from maps import MAPS
NAME = sys.argv[1] if len(sys.argv) > 1 else 'twin_plateaus'
M = MAPS[NAME]; TITLE = M['title']
OUT = f'{ROOT}/game/art/ground/{NAME}'
SIZE = M['size']                 # tiles along each side
P, RES = 16, 80; N = P * RES   # the brushwork pattern spans 16 tiles
F = P / 8
FIELD, PAD = 20, 4             # resolution and margin of the shape field
CLIFF = .80
CHUNK = 1024
WILD = 3.2 if M.get('mirror') else 7.5       # how far the edge of a large plateau wanders
MARGIN = 512                   # dark border around the picture, so the view never runs off it
CHUNKS = (-(-(SIZE * 128 + 2 * MARGIN) // CHUNK), -(-(SIZE * 64 + 2 * MARGIN) // CHUNK))

ROCKS, EMBER, SPIRES, START = M['rocks'], M['ember'], M['spires'], M['start']


def ramps():
    """Where a map names none, every large plateau gets a wide way down on each of its two cliff sides."""
    if 'ramps' in M: return M['ramps']
    return [r for x, y, a, b in ROCKS if min(a, b) > 9 for r in ((x + a * .98, y + b * .08, 3.4), (x + a * .12, y + b * .98, 3.4))]


RAMPS = ramps()

C = lambda *v: np.array(v, float)


def lerp(a, b, t): t = np.clip(t, 0, 1)[..., None]; return a * (1 - t) + b * t


def noise(seed, f, oct=5, gain=.5):
    r = np.random.default_rng(seed); o = np.zeros((N, N)); a = 1
    for k in range(oct):
        s = N / (f * F * 2 ** k) / 2.6; n = gaussian_filter(r.normal(size=(N, N)), s, mode='wrap'); o += a * n / n.std(); a *= gain
    return o / o.std()


def light(h, k):
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * RES / 2; gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * RES / 2
    return np.clip(1 + k * (gx * .95 + gy * .25), .45, 1.6)


def bands(l, steps, val, soft):
    o = np.full(l.shape, val[0])
    for s, a, b in zip(steps, val, val[1:]): o += (b - a) * np.clip((l - s) / soft + .5, 0, 1)
    return o


def sand():
    base = noise(1, 2, 3); w = noise(2, 2, 3) * .30; yy, xx = np.mgrid[0:N, 0:N] / RES
    ph = (xx * .5 + yy * .25 + w * 1.2) % 1; dune = np.where(ph < .74, ph / .74, (1 - ph) / .26)
    dune = gaussian_filter(dune ** 1.5, 3, mode='wrap') * np.clip(.42 + noise(6, 1.2, 3) * .5, 0, 1)
    l = gaussian_filter(light(base * .05 + dune * .26, 1.0), 1.6, mode='wrap'); c = lerp(C(203, 152, 92), C(224, 179, 120), .5 + base * .3)
    c = c * (bands(l, (.70, .86, 1.10), (.86, .94, 1.0, 1.06), .09) * .75 + l * .25)[..., None]
    g = noise(4, 70, 2); c *= (1 + np.where(np.abs(g) > 1.9, np.sign(g) * .07, g * .010))[..., None]
    return np.clip(c, 0, 255)


def plates(n, seed):
    r = np.random.default_rng(seed); p = r.random((n, 2)) * P; q = np.concatenate([p + np.array([i, j]) * P for i in (-1, 0, 1) for j in (-1, 0, 1)])
    yy, xx = np.mgrid[0:N, 0:N] / RES; wx, wy = noise(seed + 1, 4, 4) * .10, noise(seed + 2, 4, 4) * .10
    d, i = cKDTree(q).query(np.stack([yy + wy, xx + wx], -1).reshape(-1, 2), k=2)
    return (d[:, 1] - d[:, 0]).reshape(N, N), r.normal(size=n)[i[:, 0] % n].reshape(N, N)


def rock():
    b = noise(11, 2, 5, .55); e1, t1 = plates(34 * 4, 31); e2, t2 = plates(150 * 4, 41); vis = np.clip(.55 + noise(17, 2, 3) * .7, 0, 1)
    ink = np.clip(1.25 - e1 / .030, 0, 1) * vis; fine = np.clip(1.2 - e2 / .016, 0, 1) * np.clip(noise(18, 3, 3) * .9 - .15, 0, 1); lip = np.clip(1 - np.abs(e1 - .06) / .035, 0, 1) * vis
    h = b * .030 + t1 * .012 - np.clip(1 - e1 / .10, 0, 1) * .035; l = gaussian_filter(light(gaussian_filter(h, 1.2, mode='wrap'), 1.1), .8, mode='wrap')
    c = lerp(C(176, 88, 50), C(206, 116, 70), .5 + b * .22 + t1 * .10); c = c * (bands(l, (.76, .90, 1.10), (.80, .91, 1.0, 1.10), .05))[..., None]; c = lerp(c, C(228, 146, 94), lip * .30)
    c = lerp(c, C(74, 34, 22), np.maximum(ink * .80, fine * .5)); g = noise(16, 55, 2); c *= (1 + np.where(np.abs(g) > 1.8, np.sign(g) * .09, g * .012))[..., None]
    return pebbles(c, 46 * 4, 5, C(222, 138, 90), C(168, 84, 50))


def pebbles(c, n, seed, lit, dark):
    r = np.random.default_rng(seed)
    for _ in range(n):
        px, py, q = r.random() * P, r.random() * P, r.uniform(.025, .075); R0 = int(.2 * RES)
        iy, ix = (np.arange(-R0, R0) + int(py * RES)) % N, (np.arange(-R0, R0) + int(px * RES)) % N; g = np.ix_(iy, ix); t = c[g]
        dy, dx = np.mgrid[-R0:R0, -R0:R0] / RES; an = np.arctan2(dy, dx); R = np.hypot(dx, dy) / (q * (1 + .18 * np.cos(3 * an + px * 9) + .10 * np.cos(5 * an + py * 7)))
        t = lerp(t, dark * .65, (np.hypot(dx - q * .6, dy - q * .15) / q < 1.05) * .6); t = lerp(t, C(66, 30, 20), (R < 1.22) * .9)
        c[g] = np.where((R < 1)[..., None], np.where((dx * .9 + dy * .3 < q * .15)[..., None], lit, dark), t)
    return np.clip(c, 0, 255)


def shape():
    """Distance to the rock edge (inside positive), cliff height and how much of a ramp each point is."""
    n = (SIZE + 2 * PAD) * FIELD; y, x = np.mgrid[0:n, 0:n] / FIELD - PAD
    r = np.random.default_rng(M.get('seed', 77)); w = sum(a * (lambda q: q / q.std())(gaussian_filter(r.normal(size=(n, n)), s * FIELD)) for a, s in ((.24, 3.4), (.13, 1.6), (.045, .6)))
    if M.get('mirror'): w = (w + w.T) / 2
    f = np.max([1 - np.hypot((x - a) / rx, (y - b) / ry) + w * (WILD if min(rx, ry) > 9 else 3.2) / max(rx, 3.2) for a, b, rx, ry in ROCKS], 0)
    for x0, y0, x1, y1, wide in M.get('ridges', []):
        t = np.clip(((x - x0) * (x1 - x0) + (y - y0) * (y1 - y0)) / ((x1 - x0) ** 2 + (y1 - y0) ** 2), 0, 1)
        f = np.maximum(f, 1 - np.hypot(x - x0 - t * (x1 - x0) + w * 4, y - y0 - t * (y1 - y0) + w * 4) / wide + w * .8)
    edge = np.minimum(np.minimum(x, SIZE - x), np.minimum(y, SIZE - y))
    m = (f > 0) & (edge > .8)
    d = (distance_transform_edt(m) - distance_transform_edt(~m)) / FIELD; d = gaussian_filter(d, .10 * FIELD)
    s = gaussian_filter(d, .5 * FIELD); gy, gx = np.gradient(s, 1 / FIELD); south = np.clip(-(gx + gy) / np.maximum(np.hypot(gx, gy), .3) / 1.35, -1, 1)
    ramp = np.max([np.clip(1.5 - np.hypot(x - a, y - b) / r0 * 1.15, 0, 1) for a, b, r0 in RAMPS], 0)
    h = np.maximum(.045, CLIFF * np.clip(south + .15, 0, 1) * (1 - np.clip(ramp * 1.6, 0, 1)))
    return d, h, south, ramp


def at(f, u, v): return map_coordinates(f, [(v + PAD) * FIELD - .5, (u + PAD) * FIELD - .5], order=1, mode='nearest')


def tex(t, u, v):
    c = [v * RES, u * RES]
    return np.stack([map_coordinates(t[..., k], c, order=1, mode='grid-wrap') for k in range(3)], -1) if t.ndim == 3 else map_coordinates(t, c, order=1, mode='grid-wrap')


def paint(job):
    cx, cy = job; S = 2; n = CHUNK * S
    yy, xx = np.mgrid[0:n, 0:n]; X = ((xx + .5) / S + cx * CHUNK - MARGIN - SIZE * 64) / 64; Y = ((yy + .5) / S + cy * CHUNK - MARGIN) / 32
    u, v = (Y + X) / 2, (Y - X) / 2
    if np.maximum(np.maximum(-u, u - SIZE), np.maximum(-v, v - SIZE)).min() > 6.6:       # nothing but the dark border
        im = Image.new('RGB', (CHUNK, CHUNK), (20, 12, 11)); im.save(f'{OUT}/g{cx}_{cy}.webp', quality=93); return cx, cy, im.resize((128, 128))
    d, h, south, ramp = [at(f, u, v) for f in G['shape']]
    A, B, jj, big = tex(G['sand'], u, v), tex(G['rock'], u, v), tex(G['jag'], u, v), tex(G['big'], u / 3.1, v / 3.1)
    A = A * (1 + .055 * big)[..., None]; B = B * (1 + .05 * big)[..., None]
    q = d + tex(G['edge'], u, v) * .045
    hgt = h; top = q - hgt * (1 + .10 * jj); face = (q > 0) & (top <= 0); k = np.clip(q / hgt, 0, 1); steep = hgt > .12
    soft = np.clip(ramp * 1.6, 0, 1)
    sh = np.clip(1 + q / .30, 0, 1) * (q <= 0) * np.clip(.35 + south, 0, 1) * (1 - soft); A = lerp(A, C(120, 70, 44), (sh > .35) * .55 + (sh > 0) * .12)
    s0 = (u - v) * 3.6 + jj * .35 + k * .3; st = np.floor(s0); hh = np.sin(st * 12.9898) * 43758.5453; hh -= np.floor(hh); fr = s0 - st
    W = lerp(C(120, 54, 34), C(180, 90, 52), hh); W = lerp(W, C(92, 40, 27), (k < .34 + .12 * jj) * .55); W = lerp(W, C(66, 30, 20), np.clip(1 - np.minimum(fr, 1 - fr) / .07, 0, 1) * .85)
    W = lerp(W, C(66, 30, 20), (np.abs(k - .5 - .3 * (hh - .5)) < .035) * .6)
    rim = (top > 0) & (top < .075) & steep; B = lerp(B, C(240, 164, 110), rim * .6)
    c = np.where((q <= 0)[..., None], A, np.where((face & steep)[..., None], W, B))
    line = np.where(steep, np.minimum(np.abs(q), np.abs(top)), np.abs(q)); ink = np.clip(1.5 - line / .018, 0, 1) * .92 * (1 - soft)
    c = lerp(c, C(54, 24, 17), ink)
    blend = np.clip(.5 + (q + tex(G['jag'], u * 2, v * 2) * .16) / .5, 0, 1); blend = np.floor(blend * 4 + .5) / 4      # sand drifts up the ramps
    c = lerp(c, lerp(A, B, blend), soft * (np.abs(q) < .8))
    out = np.maximum(np.maximum(-u, u - SIZE), np.maximum(-v, v - SIZE)); c = lerp(c, c * .30 + C(16, 9, 8), np.clip(out / .9, 0, 1)); c = lerp(c, C(20, 12, 11), np.clip((out - .5) / 6, 0, 1))
    c = lerp(c, C(60, 28, 20), (np.abs(out) < .02) * .8)
    im = c.reshape(CHUNK, S, CHUNK, S, 3).mean((1, 3)).clip(0, 255).astype(np.uint8)
    Image.fromarray(im).save(f'{OUT}/g{cx}_{cy}.webp', quality=93, method=4); return cx, cy, Image.fromarray(im).resize((128, 128), Image.BOX)


def rules():
    d, h, south, ramp = G['shape']; rows, build = [], []
    k = (np.arange(6) + .5) / 6
    for y in range(SIZE):
        r = b = ''
        for x in range(SIZE):
            uu, vv = np.meshgrid(x + k, y + k); dd, hh = at(d, uu, vv), at(h, uu, vv); face = ((dd > -.02) & (dd < hh) & (hh > .22)).mean()
            ch = 'c' if face > .14 else ('r' if dd.mean() > .1 else 's'); r += ch
            b += '1' if ch == 'r' and (dd > hh + .12).all() and (dd > .3).all() else '0'
        rows.append(r); build.append(b)
    amount = {}
    rng = np.random.default_rng(9)
    lumps = gaussian_filter(rng.normal(size=(SIZE, SIZE)), 1.7); lumps = lumps / lumps.std() * .30 * (not M.get('mirror'))
    for x0, y0, r0 in EMBER:
        for y in range(SIZE):
            for x in range(SIZE):
                q = np.hypot(x + .5 - x0, y + .5 - y0) / (r0 + .5 * np.sin(3 * np.arctan2(y + .5 - y0, x + .5 - x0))) * (1 if M.get('mirror') else .78) + lumps[y, x]
                if q < 1 and rows[y][x] == 's': amount[f'{x},{y}'] = max(amount.get(f'{x},{y}', 0), int(round(22 + 40 * (1 - q))))
    os.makedirs(ROOT + '/game/data/maps', exist_ok=True)
    json.dump(dict(name=NAME, title=TITLE, chunks=CHUNKS, margin=MARGIN, size=SIZE, terrain=rows, build=build, ember=amount, spires=[list(s) for s in SPIRES], start=START, chunk=CHUNK), open(ROOT + '/game/data/maps/' + NAME + '.json', 'w'), indent=0)
    return rows, build


G = {}
if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    G.update(shape=shape())
    rows, build = rules()
    if '--rules' in sys.argv: sys.exit()
    G.update(sand=sand(), rock=rock(), edge=noise(21, 5, 4), jag=noise(23, 9, 3), big=noise(29, 1, 3))
    with Pool(4) as p: parts = p.map(paint, [(x, y) for y in range(CHUNKS[1]) for x in range(CHUNKS[0])], chunksize=1)
    m = Image.new('RGB', (CHUNKS[0] * 128, CHUNKS[1] * 128)); [m.paste(i, (x * 128, y * 128)) for x, y, i in parts]
    k = MARGIN * 128 // CHUNK; m.crop((k, k, k + SIZE * 16, k + SIZE * 8)).save(OUT + '/minimap.png')
    for r, b in zip(rows, build): print(''.join('B' if q == '1' else c for c, q in zip(r, b)))
