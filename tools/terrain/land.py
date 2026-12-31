"""The land of one map as fields that ground.py can look up: distance to the rock edge, cliff height, slopes, mountains, dunes."""
import numpy as np, cv2
from scipy.ndimage import gaussian_filter, distance_transform_edt
from scipy.spatial import cKDTree
f32 = np.float32
FIELD, PAD = 20, 12


def to_grid(X, Y): return (Y / 32 + X / 64) / 2, (Y / 32 - X / 64) / 2


def most(fields, out):
    """The largest value of many fields, one after the other to save memory."""
    for q in fields: np.maximum(out, q, out=out)
    return out


class Land:
    def __init__(self, M, grow=.95):
        self.M = M; SIZE = self.size = M['size']; n = (SIZE + 2 * PAD) * FIELD; y, x = np.mgrid[0:n, 0:n].astype(f32) / FIELD - PAD; mir = M.get('mirror'); WILD = 3.2 if mir else 7.5
        r = np.random.default_rng(M.get('seed', 77)); w = sum(a * (lambda q: q / q.std())(gaussian_filter(r.normal(size=(n, n)).astype(f32), s * FIELD)) for a, s in ((.24, 3.4), (.13, 1.6), (.075, .62)))
        if mir: w = (w + w.T) / 2
        rocks = M['rocks']; ridges = M.get('ridges', []); f = np.full((n, n), -9., f32); small = f.copy()
        for a, b, rx, ry in rocks:
            q = 1 - np.hypot((x - a) / (rx + grow), (y - b) / (ry + grow)) + w * (WILD if min(rx, ry) > 9 else 3.2) / max(rx, 3.2); f = np.maximum(f, q)
            if min(rx, ry) < 7: small = np.maximum(small, q)
        # every start gets firm ground for a whole base around it, whatever the noise does to the edge
        base = [(min(max(a + 1.5, 14.), SIZE - 14.), min(max(b + 1.5, 14.), SIZE - 14.)) for a, b in M['start']]
        for a, b in base: f = np.maximum(f, 1 - np.hypot(x - a, y - b) / 12.6 + w * .16)
        peak = np.full((n, n), -9., f32)
        for x0, y0, x1, y1, wide in ridges:
            t = np.clip(((x - x0) * (x1 - x0) + (y - y0) * (y1 - y0)) / ((x1 - x0) ** 2 + (y1 - y0) ** 2), 0, 1); q = 1 - np.hypot(x - x0 - t * (x1 - x0) + w * 4, y - y0 - t * (y1 - y0) + w * 4) / wide + w * .8
            if wide < 2: peak = np.maximum(peak, q)
            else: f = np.maximum(f, q)
        edge = np.minimum(np.minimum(x, SIZE - x), np.minimum(y, SIZE - y))
        dist = lambda m: gaussian_filter((distance_transform_edt(m) - distance_transform_edt(~m)).astype(f32) / FIELD, .06 * FIELD)
        d = dist((f > 0) & (edge > .8)); self.peaks = bool(ridges) and (peak > 0).any(); m = dist((peak > 0) & (edge > .8)) if self.peaks else np.full_like(d, -9)
        ramps = M['ramps'] if 'ramps' in M else [q for a, b, rx, ry in rocks if min(rx, ry) > 9 for q in ((a + rx * .98, b + ry * .08, 3.4), (a + rx * .12, b + ry * .98, 3.4))]
        # the rim is closed, so every large plateau also gets ways up towards the middle of the map and the nearest
        # ember fields, and one wherever a third of its edge would be without
        ramps = list(ramps); cell = lambda px, py: f[min(max(int((py + PAD) * FIELD), 0), n - 1), min(max(int((px + PAD) * FIELD), 0), n - 1)]
        def rim(a, b, turn):
            for t in np.arange(4, 26, .1):
                px, py = a + np.cos(turn) * t, b + np.sin(turn) * t
                if cell(px, py) <= 0: return px, py
        fits = lambda at: at and -1 < at[0] < SIZE + 1 and -1 < at[1] < SIZE + 1 and min(at[0], at[1], SIZE - at[0], SIZE - at[1]) > 2.5 and all(np.hypot(at[0] - p - 1.5, at[1] - q - 1.5) > 9 for p, q in M['start'])
        for a, b in base:                       # from each base the short way to its two nearest fields
            for e in sorted(M['ember'], key=lambda e: np.hypot(e[0] - a, e[1] - b) - e[2])[:2]:
                at = rim(a, b, np.arctan2(e[1] - b, e[0] - a))
                if fits(at) and all(np.hypot(at[0] - q[0], at[1] - q[1]) > 6 for q in ramps): ramps.append((*at, 5.))
        for a, b, rx, ry in rocks:
            if min(rx, ry) <= 9: continue
            near = sorted(M['ember'], key=lambda e: np.hypot(e[0] - a, e[1] - b) - e[2])[:2]; wish = [np.arctan2(SIZE / 2 - b, SIZE / 2 - a)] if np.hypot(SIZE / 2 - a, SIZE / 2 - b) > 14 else []
            wish += [np.arctan2(e[1] - b, e[0] - a) for e in near]; mine = [np.arctan2(q[1] - b, q[0] - a) for q in ramps if np.hypot(q[0] - a, q[1] - b) < max(rx, ry) + 5]
            for k in range(9):
                if k < len(wish): turn = wish[k]
                else:
                    o = np.sort(np.mod(mine, 2 * np.pi)); gap = np.diff(np.r_[o, o[0] + 2 * np.pi]); i = gap.argmax()
                    if gap[i] < 2.1: break
                    turn = o[i] + gap[i] / 2
                if min(abs((turn - q + np.pi) % (2 * np.pi) - np.pi) for q in mine) < .62: continue
                at = rim(a, b, turn); mine.append(turn)
                if fits(at): ramps.append((*at, 5. if k < len(wish) else 4.2))
        ramps += [(a, b, float(r0)) for a, b, r0 in M.get('gates', [])]
        self.ramps = ramps
        ramp = most((np.clip(1.5 - np.hypot(x - a, y - b) / r0 * 1.15, 0, 1).astype(f32) for a, b, r0 in ramps), np.zeros_like(d))
        high = 1 - np.clip(ramp * 1.7, 0, 1); high = high * high * (3 - 2 * high)
        em = most(((1 - np.hypot(x - a, y - b) / (r0 + 2.5)).astype(f32) for a, b, r0 in M['ember']), np.zeros_like(d) - 99)
        q = gaussian_filter(r.normal(size=(n, n)).astype(f32), 4.5 * FIELD); q = (q + q.T) / 2 if mir else q; q /= q.std(); ease = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
        dune = ease(-.1, .7, q) * ease(.6, 2.6, -d) * ease(.3, 1.8, -m) * (1 - ease(-.05, .25, em)) * (1 - ease(0, .4, ramp))
        q = gaussian_filter(r.normal(size=(n, n)).astype(f32), 1.3 * FIELD); q = (q + q.T) / 2 if mir else q; q /= q.std(); rough = ease(-.2, .5, q) * (small > .05) * ease(.5, .9, d)
        rut, worn, way = self.ruts(x, y, r, d, n)
        self.f = dict(rut=rut, worn=worn, way=way, d=d, high=high.astype(f32), dune=dune.astype(f32), rough=rough.astype(f32), m=m, ramp=ramp.astype(f32))

    def sample(self, X, Y, only=None):
        shape = np.shape(X); X, Y = np.asarray(X).reshape(shape[0], -1), np.asarray(Y).reshape(shape[0], -1); u, v = to_grid(X, Y); a, b = ((u + PAD) * FIELD - .5).astype(f32), ((v + PAD) * FIELD - .5).astype(f32); g = lambda t: cv2.remap(t, a, b, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE).reshape(shape)
        return g(self.f[only]) if only else {k: g(t) for k, t in self.f.items()}

    def ruts(self, x, y, r, d, n):
        """Old tracks that lead from the ways up out to the ember fields: distance across, how clear, distance along."""
        pts, val = [], []; em = np.array([(a, b) for a, b, _ in self.M['ember']], float); seen = set()
        for a, b, r0 in self.ramps:
            if not len(em): break
            to = int(np.hypot(em[:, 0] - a, em[:, 1] - b).argmin()); e = em[to]; away = np.hypot(*(e - (a, b)))
            if away > 26 or away < 4: continue
            rock = min(self.M['rocks'], key=lambda q: np.hypot(q[0] - a, q[1] - b)); inn = np.array([a + (rock[0] - a) * .30, b + (rock[1] - b) * .30]); p = np.array([inn, (a, b), (a, b) + (np.array((a, b)) - inn) * .8, e]); side = np.array([-(e - p[2])[1], (e - p[2])[0]]); p = np.insert(p, 3, (p[2] + e) / 2 + side * r.uniform(-.22, .22), 0)
            t = np.linspace(0, 1, 400); k = np.linspace(0, 1, len(p)); from scipy.interpolate import PchipInterpolator, CubicSpline
            c = CubicSpline(k, p)(t); s = np.r_[0, np.cumsum(np.hypot(*np.diff(c, axis=0).T))]; pts.append(c); val.append(np.c_[s, np.minimum(1, np.minimum(s / 3, (s[-1] - s) / 5)), np.gradient(c, axis=0)])
        z = np.zeros((n, n), f32)
        if not pts: return z + 9, z, z
        c, w = np.concatenate(pts), np.concatenate(val); tree = cKDTree(c); flat = np.stack([x, y], -1).reshape(-1, 2); i = np.concatenate([tree.query(k, distance_upper_bound=1.2, workers=4)[1].astype(np.int32) for k in np.array_split(flat, 24)]); ok = i < len(c); i = np.where(ok, i, 0); w = w.astype(f32); q = w[i]
        rel = flat - c.astype(f32)[i]; across = (rel[:, 0] * q[:, 3] - rel[:, 1] * q[:, 2]) / (np.hypot(q[:, 2], q[:, 3]) + 1e-6)
        return np.where(ok, across, 9).reshape(n, n).astype(f32), np.where(ok, q[:, 1], 0).reshape(n, n).astype(f32), np.where(ok, q[:, 0] + (rel[:, 0] * q[:, 2] + rel[:, 1] * q[:, 3]) / (np.hypot(q[:, 2], q[:, 3]) + 1e-6), 0).reshape(n, n).astype(f32)
