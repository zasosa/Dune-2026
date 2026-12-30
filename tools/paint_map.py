"""Paints the ground of a map as one picture and writes the rules the game reads from it.

The whole ground is painted at once, so there are no repeating tiles and no seams. Grid x runs down-right on
the screen and grid y down-left. Usage: python3 tools/paint_map.py NAME [--rules]
The land of each map is in tools/maps.py; --rules writes only the rules, without the pictures.
How the land is drawn is in tools/terrain (needs numpy, scipy, opencv-python-headless, pillow and numba).
"""
import json, os, sys, time
from multiprocessing import Pool
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.join(HERE, '..')
sys.path[:0] = [HERE, HERE + '/terrain']
from maps import MAPS
from land import Land
import ground as G

NAME = sys.argv[1] if len(sys.argv) > 1 and sys.argv[1] in MAPS else 'twin_plateaus'
M = MAPS[NAME]; SIZE = M['size']; OUT = f'{ROOT}/game/art/ground/{NAME}'; DATA = f'{ROOT}/game/data/maps'
CHUNK, MARGIN, QUALITY = 1024, 512, 88
CHUNKS = (-(-(SIZE * 128 + 2 * MARGIN) // CHUNK), -(-(SIZE * 64 + 2 * MARGIN) // CHUNK))
LAND = None


def outside(X, Y):
    """How many tiles a picture point lies beyond the edge of the map."""
    u, v = (Y / 32 + X / 64) / 2, (Y / 32 - X / 64) / 2; return np.maximum(np.maximum(-u, u - SIZE), np.maximum(-v, v - SIZE))


def corner(cx, cy): return cx * CHUNK - MARGIN - SIZE * 64, cy * CHUNK - MARGIN


def look(job):
    """What each point of a piece shows (sand, top, wall, stone, mountain) and how high it lies, at half size."""
    x0, y0 = corner(*job); Y, X = np.mgrid[0:512, 0:512] * 2 + 1
    if outside(X + x0, Y + y0).min() > 0: return job, None, None
    g = G.geometry(LAND, x0, y0, CHUNK, CHUNK, .5); return job, g['cls'], (g['z'] - g['side'] * 0).astype(np.float32)


def rules(pool):
    cls = np.zeros((CHUNKS[1] * 512, CHUNKS[0] * 512), np.uint8); high = np.zeros(cls.shape, np.float32)
    for (cx, cy), c, z in pool.imap_unordered(look, [(x, y) for y in range(CHUNKS[1]) for x in range(CHUNKS[0])]):
        if c is not None: cls[cy * 512:cy * 512 + 512, cx * 512:cx * 512 + 512] = c; high[cy * 512:cy * 512 + 512, cx * 512:cx * 512 + 512] = z
    k = (np.arange(10) + .5) / 10; a, b = np.meshgrid(k, k); gy, gx = np.mgrid[0:SIZE, 0:SIZE]; u, v = gx[..., None] + a.ravel(), gy[..., None] + b.ravel(); X, Y = (u - v) * 64, (u + v) * 32
    ix, iy = ((X + MARGIN + SIZE * 64) / 2).astype(int), ((Y + MARGIN) / 2).astype(int); c, z = cls[iy, ix], high[iy, ix]; f = LAND.sample(X, Y); share = lambda q: q.mean(-1)
    sand, rock, wall, peak = share(c == G.SAND), share(c == G.TOP), share(c == G.FACE), share(c == G.PEAK); level = np.where(c == G.TOP, z, np.nan); tall = share((c == G.TOP) & (z > 20))
    t = np.where((wall > .10) | (peak > .10) | ((sand > .10) & (tall > .10)), 'c', np.where(f['d'].mean(-1) > .1, 'r', 's'))
    # nobody steps over the rim: where high rock and sand still touch, close the tile that shows more of both
    lift = np.where(share(c == G.TOP) > .4, np.nanmedian(np.where(np.isnan(level), 0, level), -1), 0); mixed = np.minimum(sand, tall)
    for dy, dx in ((0, 1), (1, 0), (1, 1), (1, -1)):
        for y in range(SIZE - dy):
            for x in range(max(0, -dx), SIZE - max(dx, 0)):
                p, q = (y, x), (y + dy, x + dx)
                if 'c' not in (t[p], t[q]) and t[p] != t[q] and abs(lift[p] - lift[q]) > 24: t[p if mixed[p] >= mixed[q] and t[p] == 'r' or t[q] != 'r' else q] = 'c'
    good = (t == 'r') & (share((c == G.TOP) | (c == G.STONE)) > .92) & (f['d'] > .3).all(-1) & (f['rough'].mean(-1) < .3) & (np.percentile(z, 94, -1) - np.percentile(z, 6, -1) < 42)      # a crack or a low ledge does not stop a building
    kind = np.where(peak > .3, 'm', np.where((t == 'r') & (f['rough'].mean(-1) > .35), 'h', np.where((t == 's') & (f['dune'].mean(-1) > .55), 'd', '.')))
    rows, build = [''.join(r) for r in t], [''.join('1' if q else '0' for q in r) for r in good]; amount = {}
    from scipy.ndimage import gaussian_filter
    lumps = gaussian_filter(np.random.default_rng(9).normal(size=(SIZE, SIZE)), 1.7); lumps = lumps / lumps.std() * .30 * (not M.get('mirror'))
    for x0, y0, r0 in M['ember']:
        for y in range(SIZE):
            for x in range(SIZE):
                q = np.hypot(x + .5 - x0, y + .5 - y0) / (r0 + .5 * np.sin(3 * np.arctan2(y + .5 - y0, x + .5 - x0))) * (1 if M.get('mirror') else .78) + lumps[y, x]
                if q < 1 and rows[y][x] == 's': amount[f'{x},{y}'] = max(amount.get(f'{x},{y}', 0), int(round(22 + 40 * (1 - q))))
    os.makedirs(DATA, exist_ok=True)
    json.dump(dict(name=NAME, title=M['title'], chunks=CHUNKS, margin=MARGIN, size=SIZE, terrain=rows, build=build, kind=[''.join(r) for r in kind], ember=amount, spires=[list(s) for s in M['spires']], start=M['start'], chunk=CHUNK), open(f'{DATA}/{NAME}.json', 'w'), indent=0)
    return rows, build


def growth(x0, y0, w, h):
    """Dry plants near the rock and a few broken slabs in the sand: picture name and place."""
    X, Y = np.array([x0, x0 + w, x0, x0 + w]), np.array([y0, y0, y0 + h, y0 + h]); u, v = (Y / 32 + X / 64) / 2, (Y / 32 - X / 64) / 2; gx, gy = np.meshgrid(np.arange(int(u.min()) - 2, int(u.max()) + 3), np.arange(int(v.min()) - 2, int(v.max()) + 3)); gx, gy = gx.ravel(), gy.ravel()
    i = (gx * 7919 + gy * 104729 + M.get('seed', 77) * 31).astype(np.int32); r = [G.rnd(i, k) for k in range(4)]; u, v = gx + r[0], gy + r[1]; X, Y = (u - v) * 64, (u + v) * 32; f = LAND.sample(X, Y); d = f['d']; out = []
    free = np.array([all(np.hypot(a - x, b - y) > e + 1.2 for x, y, e in M['ember']) for a, b in zip(u, v)]) & (outside(X, Y) < -.5) & (f['m'] < -.5)
    p = np.where((d < -.45) & (d > -3), .055, np.where((d > 1.2) & (d < 3.2), .030, .003)) * free; q = np.where((d < -.7) & (d > -4) & (f['dune'] < .5), .012, 0) * free
    for k in np.nonzero(r[2] < p + q)[0]: n = ['plant1', 'plant2', 'plant4', 'plant6'][int(r[3][k] * 4)] if r[2][k] < p[k] else ['slab2', 'slab3', 'slab4', 'slab5'][int(r[3][k] * 4)]; out.append((Y[k], X[k], n))
    return sorted(out)


def paint(job):
    cx, cy = job; x0, y0 = corner(cx, cy); yy, xx = np.mgrid[0:CHUNK, 0:CHUNK] + .5; far = outside(xx + x0, yy + y0)
    if far.min() > 6.6: im = Image.new('RGB', (CHUNK, CHUNK), (20, 12, 11))       # nothing but the dark border
    else:
        half = [G.paint(LAND, x0, y0 + k * 512, CHUNK, 512, 2)[0].reshape(512, 2, CHUNK, 2, 3).mean((1, 3)) if far[k * 512:k * 512 + 512].min() <= 6.6 else np.zeros((512, CHUNK, 3)) for k in (0, 1)]
        im = Image.fromarray(np.concatenate(half).clip(0, 255).astype(np.uint8))
        for y, x, n in growth(x0, y0, CHUNK, CHUNK): p = Image.open(f'{G.HERE}/{n}.png'); s = .48 if n[0] == 'p' else .5; p = p.resize((int(p.width * s), int(p.height * s)), Image.LANCZOS); im.paste(p, (int(round(x - x0 - p.width / 2)), int(round(y - y0 - p.height * .7))), p)
        c = np.asarray(im).astype(np.float32); dark = lambda c, t, k: c + (np.array(t, np.float32) - c) * np.clip(k, 0, 1)[..., None]
        c = c + (c * .30 + np.array([16, 9, 8]) - c) * np.clip(far / .9, 0, 1)[..., None]; c = dark(c, (20, 12, 11), (far - .5) / 6); c = dark(c, (60, 28, 20), (np.abs(far) < .02) * .8); im = Image.fromarray(c.clip(0, 255).astype(np.uint8))
    im.save(f'{OUT}/g{cx}_{cy}.webp', quality=QUALITY, method=5); return cx, cy, im.resize((128, 128), Image.BOX)


def first(c):
    """With --first u,v,u,v the pieces around those tiles are painted before the rest."""
    if '--first' not in sys.argv: return 0
    q = np.array(sys.argv[sys.argv.index('--first') + 1].split(','), float).reshape(-1, 2); x0, y0 = corner(*c); return min(max(abs(x0 + 512 - (u - v) * 64) / 1.6, abs(y0 + 512 - (u + v) * 32)) for u, v in q)


if __name__ == '__main__':
    t = time.time(); G.load(); LAND = Land(M)
    with Pool(4) as pool:
        rows, build = rules(pool); print('rules', round(time.time() - t), 's', flush=True)
        if '--rules' not in sys.argv:
            os.makedirs(OUT, exist_ok=True); m = Image.new('RGB', (CHUNKS[0] * 128, CHUNKS[1] * 128))
            for n, (x, y, i) in enumerate(pool.imap_unordered(paint, sorted([(x, y) for y in range(CHUNKS[1]) for x in range(CHUNKS[0])], key=first))): m.paste(i, (x * 128, y * 128)); print(n + 1, 'of', CHUNKS[0] * CHUNKS[1], round(time.time() - t), 's', flush=True)
            k = MARGIN * 128 // CHUNK; m.crop((k, k, k + SIZE * 16, k + SIZE * 8)).save(OUT + '/minimap.png')
    for r, b in zip(rows, build): print(''.join('B' if q == '1' else c for c, q in zip(r, b)))
