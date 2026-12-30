"""Draws desert ground as one continuous isometric picture: sand, dunes, red rock, block cliffs, mountains, stones.

Everything is a height field made of stone blocks (cells of a jittered grid). Each screen pixel looks along the
view direction for the first block it meets, so cliffs have true sides, notches and ledges and nothing repeats.
Units: X, Y are picture pixels at zoom 1 (a tile is 128 x 64); heights are picture pixels too.
"""
import numpy as np, cv2, os, numba
import rocks as R
cv2.setNumThreads(1)
HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../art-source/ground')
f32 = np.float32
H = 66.0                       # height of a plateau
TALL = 112.0                   # highest mountain block
C = lambda *v: np.array(v, f32)
SAND, TOP, FACE, STONE, PEAK = 0, 1, 2, 3, 4
SUN = np.array([-.62, .16, .77], f32)         # where the light comes from: left, a little from the front, above


def lerp(a, b, t): t = np.clip(t, 0, 1)[..., None]; return a + (b - a) * t
def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def rnd(i, k):
    """Random number 0..1 for whole-number array i, stream k."""
    h = (i.astype(np.uint32) * np.uint32(2654435761) + np.uint32(k * 40503 + 12345)); h ^= h >> 15; h *= np.uint32(2246822519); h ^= h >> 13; h *= np.uint32(3266489917); h ^= h >> 16
    return (h & 0xffffff).astype(f32) / 0x1000000


_n = {}
def noise(X, Y, wave, seed, octaves=3):
    """Soft noise with mean 0 and spread 1; wave is the size of its features in pixels."""
    if seed not in _n:
        r = np.random.default_rng(seed); o = 0
        for k in range(octaves):
            g = cv2.resize(np.pad(r.normal(size=(16 << k, 16 << k)), 2, mode='wrap').astype(f32), None, fx=32 >> k, fy=32 >> k, interpolation=cv2.INTER_CUBIC); q = 2 * (32 >> k); o = o + g[q:-q, q:-q] * .5 ** k
        _n[seed] = (o / o.std()).astype(f32)
    s = 32 / wave; return pick(_n[seed], X * s, Y * s)


def pick(t, x, y):
    """Bilinear look-up in a picture that repeats."""
    h, w = t.shape[:2]; x, y = np.mod(x, w).astype(f32), np.mod(y, h).astype(f32); t = np.pad(t, ((0, 1), (0, 1)) + ((0, 0),) * (t.ndim - 2), mode='wrap')
    return cv2.remap(t, x, y, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)


@numba.njit(cache=True)
def _r(i, k):
    m = np.uint64(0xffffffff); h = (np.uint64(np.int64(i) & 0xffffffff) * np.uint64(2654435761) + np.uint64(k * 40503 + 12345)) & m
    h ^= h >> np.uint64(15); h = h * np.uint64(2246822519) & m; h ^= h >> np.uint64(13); h = h * np.uint64(3266489917) & m; h ^= h >> np.uint64(16); return (h & np.uint64(0xffffff)) / 0x1000000


@numba.njit(cache=True)
def _cells(X, Y, size, seed, jitter):
    n, w = X.shape; I = np.zeros((n, w), np.int32); PX = np.zeros((n, w), np.float32); PY = PX.copy(); E = PX.copy(); bx = by = -10 ** 9; px = np.zeros(9); py = np.zeros(9); ids = np.zeros(9, np.int64)
    for r in range(n):
        for c in range(w):
            x = X[r, c] / size; y = Y[r, c] * 2 / size; gx = int(np.floor(x)); gy = int(np.floor(y))
            if gx != bx or gy != by:
                bx, by = gx, gy
                for j in range(9):
                    cx = gx + j % 3 - 1; cy = gy + j // 3 - 1; i = cx * 7919 + cy * 104729 + seed * 1299709; i = (i + 2 ** 31) % 2 ** 32 - 2 ** 31
                    ids[j] = i; px[j] = cx + .5 + (_r(i, 1) - .5) * jitter; py[j] = cy + .5 + (_r(i, 2) - .5) * jitter
            d1 = d2 = 9e9; j1 = j2 = 0
            for j in range(9):
                d = (x - px[j]) ** 2 + (y - py[j]) ** 2
                if d < d1: d2 = d1; j2 = j1; d1 = d; j1 = j
                elif d < d2: d2 = d; j2 = j
            I[r, c] = ids[j1]; PX[r, c] = px[j1] * size; PY[r, c] = py[j1] * size / 2; E[r, c] = (d2 - d1) / (2 * max(np.hypot(px[j1] - px[j2], py[j1] - py[j2]), 1e-3)) * size
    return I, PX, PY, E


def cells(X, Y, size, seed, jitter=.82):
    """Block pattern on the ground: block number, block centre, distance to the border of the block."""
    return dict(zip(('id', 'x', 'y', 'e'), _cells(X.astype(f32), Y.astype(f32), float(size), seed, jitter)))


@numba.njit(cache=True)
def _first(z, n0, n1, m0, m1, top):
    """How far each pixel looks along the view before it meets a surface."""
    out = np.zeros((n1 - n0, m1 - m0), np.int32)
    for c in range(m0, m1):
        for r in range(n0, n1):
            for k in range(top, 0, -1):
                if z[r + k, c] >= k: out[r - n0, c - m0] = k; break
    return out


def geometry(L, x0, y0, w, h, S):
    """Heights and visible surface for the picture area x0, y0, w, h (zoom 1 pixels) at S samples per pixel."""
    left, up, down = 130, 24, int(TALL) + 40
    if not hasattr(L, 'clump'): L.clump = lambda x, y: noise(np.asarray(x, f32)[None], np.asarray(y, f32)[None], 260, 13)[0]
    # soil: the flat top of the plateau and its slopes; the stones stand in front of its edge
    q = .5; ys, xs = np.mgrid[0:int((h + up + down) * q), 0:int((w + left) * q)].astype(f32); X, Y = (xs + .5) / q + x0 - left, (ys + .5) / q + y0 - up
    f = L.sample(X, Y); flat = H * f['high']; dd = np.minimum(f['d'], L.sample(X, Y - flat, 'd')); soil = flat * smooth(-.03, .11, dd); soil = (soil + noise(X, Y * 2, 30, 71) * .8 * smooth(4, 20, soil)).astype(f32)
    o = R.pile(L, rnd, (x0 - left - 60, x0 + w + 60, y0 - up - 40, y0 + h + down), H, TALL)
    # look at it: stones by exact planes, soil by its height map; edges are worn, so the look-up wobbles a little
    ys, xs = np.mgrid[0:int(h * S), 0:int(w * S)].astype(f32); X, Y = (xs + .5) / S + x0, (ys + .5) / S + y0
    wx = noise(X, Y, 15, 72) * 1.25 + noise(X, Y, 5, 73, 2) * .5; wy = noise(X, Y, 15, 74) * .9 + noise(X, Y, 5, 75, 2) * .4
    t, rock, plane, gap, back = R.view(o, X + wx, Y + wy, S, x0, y0)
    big = cv2.resize(soil, None, fx=S / q, fy=S / q, interpolation=cv2.INTER_LINEAR); n0, m0 = int(up * S), int(left * S); hit = _first((big * S).astype(f32), n0, n0 + X.shape[0], m0, m0 + X.shape[1], int(min(np.ceil(big.max() * S), down * S - 2))) / S
    on = (rock >= 0) & (t > hit - .4); z = np.where(on, t, hit).astype(f32); k = np.where(on, o.kind[rock] if len(o.kind) else 0, 0); typ = np.where(on, o.type[plane] if len(o.type) else 0, 0); level = np.where(on, o.level[rock] if len(o.kind) else 0, 0)
    n = np.zeros(X.shape + (3,), f32); n[..., 2] = 1
    if len(o.kind): v = o.planes[plane][..., :3].astype(f32); v /= np.linalg.norm(v, axis=-1, keepdims=True) + 1e-6; n = np.where(on[..., None], v, n)
    wall = on & (n[..., 2] < .62); slope = ~on & (hit > 1.5) & (L.sample(X, Y + hit, 'd') < .36); top = np.where(on, o.top[rock] if len(o.kind) else 0, hit)
    below = cv2.remap(soil, ((X + left - x0) * q - .5).astype(f32), ((Y + z + up - y0) * q - .5).astype(f32), cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE); step = wall & (below > 8) & (z - below < 9)       # a low edge on the plateau is no wall
    cls = np.where(~on, np.where(slope, FACE, np.where((hit > 1.5) | (L.sample(X, Y + hit, 'd') > 0), TOP, SAND)), np.where(k == R.RUBBLE, STONE, np.where(k == R.CRAG, PEAK, np.where((wall & ~step & (k != R.PLATE)) | (k == R.LEAN) & ~step, FACE, TOP)))).astype(np.uint8)
    # height map from above, for shadows and dark gaps
    z2 = R.above(o, soil.astype(np.float64), x0 - left, y0 - up, q, TALL).astype(f32)
    return dict(X=X, Y=Y, hit=z, z=np.maximum(top, z), cls=cls, kind=k, type=typ, on=on, wall=wall, n=n, id=np.where(on, o.ident[rock] * 8 + level if len(o.kind) else 0, 0), one=np.where(on, o.ident[rock] if len(o.kind) else 0, 0), plane=np.where(on, plane, -1), gap=gap, back=back, above=z2, q=q, at=(x0 - left, y0 - up), S=S, high=f, side=wall)


def shadow(G):
    """Sun from the left: how much of it is blocked at every visible point, and how deep it lies in a gap."""
    z, q = G['above'], G['q']; o = np.zeros_like(z)
    for t in range(2, 120, 2):
        dx, dy = int(round(t * q)), int(round(t * .12 * q)); m = z[:z.shape[0] - dy, :z.shape[1] - dx] - t * .95; a = o[dy:, dx:]; np.maximum(a, m, out=a)
    X, Y, h = G['X'] + G['n'][..., 0] * 5, G['Y'] + G['hit'] + G['n'][..., 1] * 2.5, G['hit']; at = lambda t: cv2.remap(t, ((X - G['at'][0]) * q - .5).astype(f32), ((Y - G['at'][1]) * q - .5).astype(f32), cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
    o = cv2.GaussianBlur(o, (0, 0), 1.3 * q); wide, near = cv2.GaussianBlur(z, (0, 0), 11 * q), cv2.GaussianBlur(z, (0, 0), 4 * q)
    return smooth(.5, 7, at(o) - h), np.clip((at(wide) - h) / 26, 0, 1), np.clip((at(near) - h) / 18, 0, 1)


_t = {}
def texture(n):
    if n not in _t: _t[n] = cv2.imread(f'{HERE}/{n}.png')[..., ::-1].astype(f32)
    return _t[n]


def dunes(X, Y, much):
    """Light on wind-blown sand, 1 = plain. much: 0 calm sand, 1 a field of dunes."""
    tone = np.zeros(X.shape, f32); y = Y * 2
    for size, turn, seed, power in ((430, .42, 31, 1.0), (210, .62, 41, .55)):
        warp = noise(X, y, size * 1.9, seed) * .34 + noise(X, y, size * .62, seed + 1) * .075; a, b = np.cos(turn), np.sin(turn)
        ph = (X * a * .55 + y * b * 1.25) / size + warp; ph = ph - np.floor(ph); rise = .70; amp = smooth(-.75, .9, noise(X, y, size * 1.5, seed + 3) + much * 1.1 - .35)
        up = np.clip(ph / rise, 0, 1); lee = np.clip((ph - rise) / (1 - rise), 0, 1); edge = smooth(rise - .012, rise + .012, ph)
        tone += power * amp * ((1 - edge) * (up ** 2.2 * .55 - .10) - edge * (1 - lee) ** 1.35 * 1.0)
    return tone * (.30 + .70 * much), None


def paint(L, x0, y0, w, h, S=2):
    G = geometry(L, x0, y0, w, h, S); X, Y, cls = G['X'], G['Y'], G['cls']; sh, ao, deep = shadow(G)
    big = noise(X, Y * 2, 900, 21); mid = noise(X, Y * 2, 240, 22); fine = noise(X, Y * 2, 26, 23); here = L.sample(X, Y)
    swap = smooth(-.12, .12, noise(X, Y * 2, 150, 51) + fine * .10)[..., None]
    def tex(n):
        a, b = pick(texture(n), X, Y), pick(texture(n), X * 1.0 + 611, Y + 347); return a * (1 - swap) + b * swap - MEAN[n]
    # sand: calm, with ripples on the dunes
    t, crest = dunes(X, Y, here['dune']); rip = smooth(.35, .85, here['dune'] + mid * .16) * (1 - smooth(-.02, -.30, t)) ; t = t + mid * .06 + big * .07
    s = lerp(C(219, 175, 119), C(240, 203, 146), t * 1.5); s = lerp(s, C(146, 101, 63), -t * 1.15); s = s + tex('calm') * (.75 * (1 - rip))[..., None] + tex('ripple') * (rip * .95)[..., None]
    # soil on the plateau
    rock = tex('rock'); r = lerp(C(188, 113, 70), C(174, 98, 60), big * .30 + mid * .22 + .1) + rock * .92; r = lerp(r, C(212, 138, 90), mid * .16 - .06); drift = smooth(.55, 2.1, noise(X * .8 + Y * .9, Y * 2.2, 300, 24) + fine * .16 + rock.mean(-1) * .012) * .62; r = lerp(r, s * .62 + r * .38 + 3, drift)
    r = lerp(r, C(104, 50, 32), smooth(.35, 1., ao + deep) * .55)
    # stones: light from the left and above on broken, rough surfaces
    on, n = G['on'], G['n']; own, own2, tier = rnd(G['one'], 11), rnd(G['one'], 12), rnd(G['id'], 13); facet = rnd(G['plane'].astype(np.int32) * 13 + G['one'].astype(np.int32), 14); hx, hy = X * 1.0, Y + G['hit'] * .0
    rx, ry = noise(hx, hy, 7, 81, 3), noise(hx, hy, 7, 82, 3); rx2, ry2 = noise(hx, hy, 26, 83, 2), noise(hx, hy, 26, 84, 2); side = smooth(.86, .70, n[..., 2])
    chip = cells(X + rx2 * 2.5 + rx * .8 + G['one'] % 211, Y * .30 + ry2 * .8 + ry * .25 + G['one'] % 157, 19, 87, .95); chip2 = cells(X + rx * .9 + G['one'] % 101, Y * .42 + ry * .3 + G['one'] % 83, 9.5, 88, .95)       # split faces, a few sizes
    turn = lambda c, k: rnd(c['id'] + (G['plane'] * 77).astype(np.int32), k) - .5; v = n + (np.stack([turn(chip, 3) * .85 + turn(chip2, 3) * .34, turn(chip, 4) * .42 + turn(chip2, 4) * .20, turn(chip, 5) * .50 + turn(chip2, 5) * .24], -1)) * side[..., None] + np.stack([rx * .05 + rx2 * .03, ry * .04, 0 * rx], -1); v /= np.linalg.norm(v, axis=-1, keepdims=True)
    lum = v @ SUN; lum = lum * .74 + (facet - .5) * .15 + (tier - .5) * .09 + (own - .5) * .07; t3 = lerp(C(82, 43, 30), C(157, 86, 53), smooth(-.45, .30, lum)); t3 = lerp(t3, C(203, 129, 83), smooth(.24, .78, lum)); t3 = lerp(t3, t3 * C(1.01, .94, .87), own2 - .30); ridge = np.clip(1.2 - chip['e'] / 1.0, 0, 1) * side; t3 = lerp(t3, np.where((lum > .20)[..., None], C(212, 144, 98), C(92, 46, 33)), ridge * .34 * np.clip(.7 + rx * .5, 0, 1))
    face = tex('face') * .55 + rock * .55; grain = noise(X, Y, 2.6, 89, 2)[..., None]; cap = lerp(C(184, 122, 80), C(210, 152, 106), own * .8 + rx2 * .16) + rock * 1.35 + (rx * 4.0)[..., None] + grain * 4.5; flat = smooth(.80, .95, v[..., 2]) * (G['kind'] != R.RUBBLE); t3 = lerp(t3 + face + grain * 5.5, cap, flat * np.where(G['kind'] == R.PLATE, .62, .86) * np.where(G['type'] == R.JOINT, .45, 1.))
    # thin cracks: across the sides at uneven heights, in plates on top
    pc = cells(X + rx2 * 3 + G['one'] % 97, Y + ry2 * 2 + G['one'] % 61, 31, 17, .95); line = np.clip(1.25 - pc['e'] / (.75 + .35 * fine.clip(-1, 1)), 0, 1) * (rnd(pc['id'], 3) < .50) * smooth(-1.1, .3, rx2); t3 = lerp(t3, C(122, 68, 45), line * flat * .62)
    q = G['hit'] / (9 + 8 * own) + own2 * 9 + X * (own - .5) * .10 + rx2 * .22; e = np.abs(q - np.round(q)) * (9 + 8 * own); some = rnd((G['id'] * 31 + np.round(q).astype(np.int64)).astype(np.int32), 5) < .42; t3 = lerp(t3, C(76, 35, 25), np.clip(1.3 - e / .8, 0, 1) * some * (1 - flat) * .60 * np.clip(.7 + rx * .5, 0, 1))
    # worn edges catch light, gaps are dark
    edge = np.clip(1.5 - G['gap'] / 1.5, 0, 1) * np.clip(.65 + rx * .5, 0, 1); t3 = lerp(t3, C(224, 160, 112), edge * smooth(.05, .55, lum + .1) * .40); t3 = lerp(t3, C(230, 176, 132), np.clip(1.4 - G['back'] / 2.2, 0, 1) * flat * .35)
    r = np.where(on[..., None], t3, r); slope = (cls == FACE) & ~on; r = np.where(slope[..., None], C(96, 47, 31) + rock * .6, r)
    hard = on | slope; r = lerp(r, r * C(.48, .43, .43), sh * .80 * hard); r = lerp(r, r * C(.50, .43, .42), np.clip(ao * .75 + deep * .85, 0, 1) * .80 * hard)
    c = np.where((cls == SAND)[..., None], s, r)
    # sand blown over low edges, into the gaps and against the foot of walls
    blow = smooth(-.12, .62, here['d'] + fine * .10 + mid * .10 + rock.mean(-1) * .006); low = np.clip(1 - G['hit'] / 9, 0, 1) * ((cls == TOP) & ~on); c = lerp(c, lerp(s, r, blow), low)
    bank = 2.5 + 15 * np.clip(noise(X, Y * 2, 88, 85) * .8 + .12, 0, 1) + fine * 1.6 + rx * 1.0; foot = np.where(G['kind'] == R.RUBBLE, .15, np.where((G['kind'] == R.LEAN) | (G['kind'] == R.CRAG), .55, 1.)) * bank * (np.where(here['d'] < .9, 1, .0)); heap = smooth(1.15, .25, G['hit'] / np.maximum(foot, .6)) * hard; dust = lerp(s, s * C(.50, .43, .43), sh * .70); dust = lerp(dust, dust * C(.60, .50, .47), np.clip(ao * 1.1 + deep * .7, 0, 1) * .80); c = lerp(c, dust, heap * .94)
    c = lerp(c, s * .92 + 4, smooth(1.0, 2.0, noise(X, Y * 2, 60, 86) + fine * .4 + rock.mean(-1) * .02) * flat * on * (G['kind'] != R.CRAG) * .55)
    # red grit on the sand near the walls
    grit = pick(_grit(), X * 1.7, Y * 1.7); near = smooth(-1.1, 0, here['d'] + mid * .25) * (cls == SAND) * np.clip(here['high'], 0, 1); c = lerp(c, C(150, 86, 56), smooth(.0, .35, grit - 1.05 + near * .42) * .45 * near)
    # old tyre ruts
    if 'rut' in here:
        q = here['rut'] * 90; w = np.clip(1.25 - np.abs(np.abs(q) - 15 - fine * .5) / 5.0, 0, 1) * here['worn'] * np.clip(.62 + mid * .40, 0, 1) * ((cls == SAND) | (cls == TOP)); rib = .5 + .5 * np.sin(here['way'] * 90 / 6.5 * 2 * np.pi / 1.6)
        c = lerp(c, c * C(.66, .57, .50), w * (.38 + .42 * rib)); edge = np.clip(1 - np.abs(np.abs(q) - 21.5) / 2.2, 0, 1) * here['worn'] * (cls == SAND); c = lerp(c, C(243, 206, 150), edge * .35 * np.clip(.6 + mid * .4, 0, 1))
    # shade on the ground
    c = lerp(c, c * C(.50, .43, .43), sh * .70 * ~hard); c = lerp(c, c * C(.60, .50, .47), np.clip(ao * 1.1 + deep * .7, 0, 1) * .80 * (cls == SAND))
    # hardly any ink: a thin soft line only where one stone stands in front of another
    i, k = G['one'], G['hit']; e = np.zeros(X.shape, f32)
    for ax in (0, 1):
        M = lambda t: np.moveaxis(t, ax, 0); kk, ii, m = M(k), M(i), M(e); d = np.abs(kk[1:] - kk[:-1]); q = ((ii[1:] != ii[:-1]) & (d > 1.6)) * np.clip(d / 14, .25, 1); m[1:] = np.maximum(m[1:], q); m[:-1] = np.maximum(m[:-1], q)
    e = cv2.GaussianBlur(e, (0, 0), .36 * S); c = lerp(c, C(66, 31, 23), np.clip(e * (1 - heap) * (.62 + fine * .22), 0, .7))
    c = c + (c - cv2.GaussianBlur(c, (0, 0), 1.1 * S)) * (.28 * hard)[..., None]                       # crisp stone
    return np.clip(c, 0, 255), G


def _grit():
    if 'grit' not in _t:
        r = np.random.default_rng(3); g = cv2.GaussianBlur(np.pad(r.normal(size=(512, 512)), 8, mode='wrap').astype(f32), (0, 0), .85)[8:-8, 8:-8]; m = noise(*np.meshgrid(np.arange(512.), np.arange(512.)), 512 / 4, 77); _t['grit'] = (g / g.std() * .33 + m * .22).astype(f32)
    return _t['grit']


MEAN = {}
def load():
    for n in ('calm', 'ripple', 'rock', 'face'): MEAN[n] = texture(n).mean((0, 1))
