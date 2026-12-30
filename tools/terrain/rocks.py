"""Weathered rock made of real, irregular stones.

Every stone is a convex body cut out by planes: a slightly tilted top, broken corners, sides that lean outwards and
cracks across. Walls are pillars of such stones with smaller ones leaning against them and rubble at the foot.
World units: x = picture x, y = 2 * picture y, z upwards; one pixel of height in the picture is Z world units.
"""
import numpy as np, numba
from scipy.spatial import cKDTree
f32 = np.float32
Z = 1.155
CAP, SIDE, CUT, JOINT = 0, 1, 2, 3
PILLAR, PLATE, LEAN, RUBBLE, CRAG = 1, 2, 3, 4, 5


@numba.njit(cache=True)
def _view(X, Y, S, start, planes, box, x0, y0, t, rock, plane, gap, back):
    """For each picture point the stone surface nearest to the viewer: height t, stone, plane, distance to the next edge."""
    n, w = X.shape
    for i in range(len(start) - 1):
        c0 = max(0, int((box[i, 0] - x0) * S)); c1 = min(w, int((box[i, 1] - x0) * S) + 1); r0 = max(0, int((box[i, 2] - y0) * S)); r1 = min(n, int((box[i, 3] - y0) * S) + 1)
        for r in range(r0, r1):
            for c in range(c0, c1):
                x = X[r, c]; y = 2 * Y[r, c]; hi = 1e9; hi2 = 1e9; lo = 0.; k = -1; ok = True
                for p in range(start[i], start[i + 1]):
                    num = planes[p, 0] * x + planes[p, 1] * y - planes[p, 3]; den = 2 * planes[p, 1] + Z * planes[p, 2]
                    if den > 1e-6:
                        q = -num / den
                        if q < hi: hi2 = hi; hi = q; k = p
                        elif q < hi2: hi2 = q
                    elif den < -1e-6:
                        q = -num / den
                        if q > lo: lo = q
                    elif num > 0: ok = False; break
                    if hi < lo: ok = False; break
                if ok and k >= 0 and hi > t[r, c] and hi > 0: t[r, c] = hi; rock[r, c] = i; plane[r, c] = k; gap[r, c] = hi2 - hi; back[r, c] = hi - lo


@numba.njit(cache=True)
def _above(z, x0, y0, s, start, planes, box, tall):
    """Height map seen from straight above, for shadows."""
    n, w = z.shape
    for i in range(len(start) - 1):
        c0 = max(0, int((box[i, 0] - x0) * s)); c1 = min(w, int((box[i, 1] - x0) * s) + 1); r0 = max(0, int((box[i, 2] - y0) * s)); r1 = min(n, int((box[i, 3] - y0) * s) + 1)
        for r in range(r0, r1):
            for c in range(c0, c1):
                x = x0 + (c + .5) / s; y = 2 * (y0 + (r + .5) / s); hi = 1e9; lo = 0.
                for p in range(start[i], start[i + 1]):
                    v = planes[p, 3] - planes[p, 0] * x - planes[p, 1] * y; g = planes[p, 2]
                    if g > 1e-6: hi = min(hi, v / g)
                    elif g < -1e-6: lo = max(lo, v / g)
                    elif v < 0: hi = -1; break
                if hi > lo and hi / Z > z[r, c]: z[r, c] = hi / Z


def scatter(rnd, box, size, seed, jitter=.86):
    """Points of a jittered grid: number, x, y in world units."""
    gx, gy = np.meshgrid(np.arange(int(np.floor(box[0] / size)) - 1, int(np.ceil(box[1] / size)) + 1), np.arange(int(np.floor(box[2] / size)) - 1, int(np.ceil(box[3] / size)) + 1)); gx, gy = gx.ravel(), gy.ravel()
    i = (gx * 7919 + gy * 104729 + seed * 1299709).astype(np.int64).astype(np.int32); return i, (gx + .5 + (rnd(i, 1) - .5) * jitter) * size, (gy + .5 + (rnd(i, 2) - .5) * jitter) * size


class Pile:
    def __init__(self, rnd): self.rnd, self.start, self.planes, self.box, self.kind, self.ident, self.top, self.type, self.level = rnd, [0], [], [], [], [], [], [], []

    def add(self, i, kind, x, y, r, z, near=(), tiers=1, lean=.06, slope=(2.9, 6.2), cuts=(2, 4), cut=.16, sides=7, aim=None, base=0.):
        """One stone or a pillar of stones. near: directions and distances of the stones beside it; z: height in the picture."""
        q = self.q; j = [0]
        def u(a=0., b=1.): j[0] += 1; return a + (b - a) * q[(j[0] * 7 + 3) % 97 if j[0] > 96 else j[0]]
        z = z * Z; tx, ty = u(-lean, lean), u(-lean, lean)
        if aim is not None: tx, ty = tx + aim[0], ty + aim[1]
        turn0 = u(0, 6.28); dirs = [(turn0 + 6.283 * (k + u(-.30, .30)) / sides, r * u(.90, 1.28), u(*slope)) for k in range(sides)]
        lev = [0.] + sorted(u(.16, .88) for _ in range(tiers - 1)) + [1.]; lev = [a for k, a in enumerate(lev) if k in (0, len(lev) - 1) or a - lev[k - 1] > .13]
        for m in range(len(lev) - 1):
            lo, hi = lev[m] * (z - base) + base, lev[m + 1] * (z - base) + base; last = m == len(lev) - 2; P = []; out = 0. if last else u(-2.2, 2.6)
            if last: P.append((-tx, -ty, 1., z - tx * x - ty * y, CAP))
            else: jx, jy = u(-.16, .16), u(-.16, .16); P.append((-jx, -jy, 1., hi - .9 - jx * x - jy * y, JOINT))
            if m: P.append((0., 0., -1., -(lo - 5.), JOINT))
            for a, pos, k in dirs:
                a += u(-.16, .16) * (not last); k *= u(.8, 1.3); ca, sa = np.cos(a), np.sin(a); P.append((ca, sa, 1 / k, ca * x + sa * y + pos + out + u(-1.4, 1.4) + z / k, SIDE))
            for ca, sa, pos in near: k = 9.; P.append((ca, sa, 1 / k, ca * x + sa * y + pos + z / k, SIDE))
            for _ in range(int(u(cuts[0], cuts[1] + .99))):
                a = u(0, 6.28); ca, sa = np.cos(a), np.sin(a); s = u(.35, 1.5); P.append((ca, sa, 1 / s, ca * x + sa * y + r * u(1 - cut * 2.2, 1.12) + hi / s, CUT))
            reach = max(p for _, p, _ in dirs) + z / slope[0] * .8 + 6; reach = min(reach, r * 1.5 + 26)
            self.planes += [p[:4] for p in P]; self.type += [p[4] for p in P]; self.start.append(len(self.planes)); self.kind.append(kind); self.ident.append(i); self.top.append(z / Z); self.level.append(m)
            self.box.append((x - reach, x + reach, y / 2 - reach / 2 - hi / Z - 6, y / 2 + reach / 2 + 4))

    def done(self):
        self.start = np.array(self.start, np.int64); self.planes = np.array(self.planes, np.float64).reshape(-1, 4); self.box = np.array(self.box, np.float64).reshape(-1, 4)
        self.kind, self.ident, self.top, self.type, self.level = np.array(self.kind, np.int32), np.array(self.ident, np.int64), np.array(self.top, f32), np.array(self.type, np.int32), np.array(self.level, np.int32); return self


def beside(x, y, r, reach=1.25):
    """For each stone the cut towards each neighbour, larger stones take more room."""
    if len(x) < 2: return [()] * len(x)
    t = cKDTree(np.c_[x, y]); out = []
    for i, l in enumerate(t.query_ball_point(np.c_[x, y], r * reach + r.max() * reach)):
        o = []
        for j in l:
            if j == i: continue
            dx, dy = x[j] - x[i], y[j] - y[i]; d = np.hypot(dx, dy)
            if d < (r[i] + r[j]) * reach and d > 1: o.append((dx / d, dy / d, (d * d + r[i] ** 2 - r[j] ** 2) / (2 * d) - .7))
        out.append(o)
    return out


def pile(L, rnd, box, H, TALL):
    """All stones that can show in the picture area box = x0, x1, y0, y1 (picture units, y on the ground)."""
    B = (box[0], box[1], box[2] * 2, box[3] * 2); o = Pile(rnd); W = lambda i: np.stack([rnd(i, 20 + k) for k in range(98)], 1)
    def land(x, y): f = L.sample(x[None], (y / 2)[None]); f = {k: v[0] for k, v in f.items()}; hs = H * f['high']; f['dd'] = np.minimum(f['d'], L.sample(x[None], (y / 2 - hs)[None])['d'][0]); f['hs'] = hs; return f
    def out(x, y, only='d'):                        # which way the land falls, in world units
        e = 14.; g = lambda a, b: L.sample((x + a)[None], ((y + b) / 2)[None], only)[0]; gx, gy = g(-e, 0) - g(e, 0), g(0, -e) - g(0, e); n = np.hypot(gx, gy) + 1e-6; return gx / n, gy / n
    # pillars along the rim, plates behind them
    i1, x1, y1 = scatter(rnd, B, 44., 3); i2, x2, y2 = scatter(rnd, B, 88., 53, .7); f2 = land(x2, y2); keep = (rnd(i2, 4) < .62) & (f2['dd'] > .30) & (f2['dd'] < .78 + .5 * rnd(i2, 6)) & (f2['high'] > .12); i2, x2, y2 = i2[keep], x2[keep], y2[keep]; r2 = 34 + 13 * rnd(i2, 5)
    f1 = land(x1, y1); p = np.clip(1.55 - f1['dd'] * 1.35, 0, 1); keep = (f1['dd'] > .13) & (rnd(i1, 4) < p) & (f1['high'] > .10); i1, x1, y1 = i1[keep], x1[keep], y1[keep]; r1 = 24 + 11 * rnd(i1, 5)
    if len(x2) and len(x1): d, j = cKDTree(np.c_[x2, y2]).query(np.c_[x1, y1]); keep = d > r2[j] * .80 + r1 * .35; i1, x1, y1, r1 = i1[keep], x1[keep], y1[keep], r1[keep]
    i, x, y, r = np.r_[i1 * 5, i2 * 5 + 3], np.r_[x1, x2], np.r_[y1, y2], np.r_[r1, r2]
    i3, x3, y3 = scatter(rnd, B, 27., 23); f3 = land(x3, y3); keep = (f3['dd'] > .06) & (f3['dd'] < .64) & (f3['high'] > .10); i3, x3, y3 = i3[keep], x3[keep], y3[keep]          # close the holes that are left
    if len(x) and len(x3):
        d, j = cKDTree(np.c_[x, y]).query(np.c_[x3, y3], k=min(3, len(x))); d, j = d.reshape(len(x3), -1), j.reshape(len(x3), -1); keep = (d - r[j] * .78).min(1) > 3; i3, x3, y3 = i3[keep], x3[keep], y3[keep]; i, x, y, r = np.r_[i, i3 * 5 + 2], np.r_[x, x3], np.r_[y, y3], np.r_[r, 17 + 7 * rnd(i3, 5)]
    if len(x):
        f = land(x, y); n = beside(x, y, r); q = W(i); a, b, c = rnd(i, 7), rnd(i, 8), rnd(i, 9); rim = np.clip(1 - f['dd'] / .75, 0, 1)
        for k in range(len(x)):
            o.q = q[k]; plate = f['dd'][k] > .80; z = f['hs'][k] + ((-1.6 + 3.4 * a[k]) if plate else (1. + 5 * a[k] - (14 + 14 * b[k]) * (c[k] < .16) * (rim[k] > .55)))
            if z < 5: continue
            o.add(int(i[k]), PLATE if plate else PILLAR, x[k], y[k], r[k], z, n[k], tiers=1 if plate or z < 24 else 2 + int(2.4 * b[k]), lean=.03 if plate else .07)
    # smaller stones that lean against the wall
    for size, seed, lo, hi, share in ((31., 4, -.05, .26, .58), (21., 14, -.13, .14, .50)):
        i, x, y = scatter(rnd, B, size, seed); f = land(x, y); keep = (f['dd'] > lo) & (f['dd'] < hi) & (rnd(i, 4) < share) & (f['high'] > .16); i, x, y = i[keep] * 5 + 1, x[keep], y[keep]
        if not len(x): continue
        dd, hs = f['dd'][keep], f['hs'][keep]; gx, gy = out(x, y); q = W(i); a, b = rnd(i, 7), rnd(i, 8); part = np.clip((dd - lo) / (hi - lo), 0, 1)
        for k in range(len(x)): o.q = q[k]; z = hs[k] * (.12 + .30 * a[k] + .50 * part[k] * b[k] ** .7); o.add(int(i[k]), LEAN, x[k], y[k], size * (.42 + .26 * a[k]), max(z, 5), (), tiers=1 + (z > 20) + (z > 32) * (b[k] > .5), lean=.16, slope=(2.2, 6.), cut=.30, aim=(-gx[k] * .22, -gy[k] * .22))
    # crags: free-standing ridges
    if L.peaks or hasattr(L, 'needle'):
        needle = hasattr(L, 'needle'); s1, s2 = (17., 30.) if needle else (42., 98.)
        i2, x2, y2 = scatter(rnd, B, s2, 9); i1, x1, y1 = scatter(rnd, B, s1, 19); m = lambda x, y: L.needle(x, y / 2) if needle else L.sample(x[None], (y / 2)[None], 'm')[0]
        k2 = (rnd(i2, 4) < .78) & (m(x2, y2) > (4 if needle else .20)); i2, x2, y2 = i2[k2], x2[k2], y2[k2]; r2 = s2 * (.38 + .12 * rnd(i2, 5)); k1 = m(x1, y1) > (4 if needle else .02); i1, x1, y1 = i1[k1], x1[k1], y1[k1]; r1 = s1 * (.42 + .20 * rnd(i1, 5))
        if len(x2) and len(x1): d, j = cKDTree(np.c_[x2, y2]).query(np.c_[x1, y1]); k1 = d > r2[j] * .72 + r1 * .3; i1, x1, y1, r1 = i1[k1], x1[k1], y1[k1], r1[k1]
        i, x, y, r = np.r_[i1 * 5 + 2, i2 * 5 + 4], np.r_[x1, x2], np.r_[y1, y2], np.r_[r1, r2]
        if len(x):
            pk = m(x, y); a, b, c = rnd(i, 7), rnd(i, 8), rnd(i, 9); q = W(i)
            if needle: z = pk * (.78 + .22 * a); aim = np.zeros((len(x), 2))
            else:
                room = np.zeros(len(x))
                for k in range(8, int(TALL) + 1, 6): room = np.where((room >= k - 8) & (m(x, y - 2 * k) > -.04), k, room)
                gx, gy = out(x, y, 'm'); z = np.minimum(room + 6, 14 + (TALL - 14) * np.clip(pk * .95, 0, 1) ** .75 * (.42 + .58 * a) * np.where(np.arange(len(x)) < len(x1), .86, 1.)); aim = np.c_[-gx, -gy] * .20
            n = beside(x, y, r, 1.1)
            for k in range(len(x)):
                if z[k] < 7: continue
                o.q = q[k]; o.add(int(i[k]), CRAG, x[k], y[k], r[k], z[k], n[k], tiers=1 + int(z[k] > 22) + int(z[k] > 40) + int(z[k] > 66), lean=.20, slope=(2.6, 6.5), cuts=(3, 5), cut=.34, aim=aim[k])
    # rubble at the foot of walls, a few stones out in the sand
    if not hasattr(L, 'needle'):
        for size, seed, big in ((34., 7, 1.), (17., 17, .52)):
            i, x, y = scatter(rnd, B, size, seed); f = land(x, y); foot = f['high'] * np.clip(1.15 - np.abs(f['dd'] + .22) / .36, 0, 1) * (f['dd'] < .10)
            if L.peaks: foot = np.maximum(foot, np.clip(1 - np.abs(f['m'] + .16) / .30, 0, 1))
            c = np.clip(L.clump(x, y) * .8 - .5, 0, 1); p = foot * (.80 if big == 1 else .85) + .0018 + .028 * c * (f['d'] < 0) + f['rough'] * (.16 if big == 1 else .22); keep = rnd(i, 4) < p; i, x, y, rough = i[keep] * 5 + 1, x[keep], y[keep], f['rough'][keep]; under = np.where(f['d'][keep] > .1, f['hs'][keep], 0) * (f['dd'][keep] > .3)
            if not len(x): continue
            q = W(i); a, b = rnd(i, 7), rnd(i, 8)
            for k in range(len(x)): R = (4 + 15 * a[k] ** 2.4) * (1 if big == 1 else .55) * (1 + .25 * (rough[k] > .4)); o.q = q[k]; o.add(int(i[k]), RUBBLE, x[k], y[k], R, under[k] + R * (.55 + .55 * b[k]), (), lean=.42, slope=(.9, 3.4), cuts=(3, 5), cut=.30, sides=6, base=under[k] * Z)
    return o.done()


def view(o, X, Y, S, x0, y0):
    t = np.zeros(X.shape, f32); rock = np.full(X.shape, -1, np.int32); plane = rock.copy(); gap = np.zeros(X.shape, f32); back = gap.copy()
    if len(o.kind): _view(X.astype(np.float64), Y.astype(np.float64), float(S), o.start, o.planes, o.box, float(x0), float(y0), t, rock, plane, gap, back)
    return t, rock, plane, gap, back


def above(o, z, x0, y0, s, tall):
    if len(o.kind): _above(z, float(x0), float(y0), float(s), o.start, o.planes, o.box, float(tall))
    return z
