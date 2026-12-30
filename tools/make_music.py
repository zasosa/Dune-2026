"""The game's own desert music, composed and played by this script: plucked strings, reed, hand drums, metal and drones.
   Needs numpy, scipy and ffmpeg. python3 tools/make_music.py [NAME ...]"""
import os, subprocess, sys
import numpy as np
from multiprocessing import Pool
from scipy.signal import butter, sosfilt, fftconvolve, lfilter
R = 44100; OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../game/sounds')
HIJAZ = [0, 1, 4, 5, 7, 8, 10]; KURD = [0, 1, 3, 5, 7, 8, 10]; NIKRIZ = [0, 2, 3, 6, 7, 9, 10]
hz = lambda m: 440 * 2 ** ((m - 69) / 12)


def filt(x, kind, f, order=2): return sosfilt(butter(order, f, kind, fs=R, output='sos'), x)
def env(n, a, r):
    e = np.ones(n); a, r = min(int(a * R), n // 2), min(int(r * R), n // 2)
    e[:a] = np.linspace(0, 1, a) ** .7; e[n - r:] = np.linspace(1, 0, r) ** 1.5; return e


class Song:
    def __init__(self, bpm, bars, seed, tonic, scale):
        self.b = 60 / bpm; self.bars = bars; self.n = int((bars * 4 * self.b + 6) * R); self.dry = np.zeros((2, self.n)); self.wet = np.zeros((2, self.n))
        self.r = np.random.default_rng(seed); self.tonic, self.scale = tonic, scale; self._c = {}

    def put(self, x, beat, vol=1., pan=0., send=.25):
        i = int(beat * self.b * R + self.r.normal(0, .004) * R); i = max(i, 0); x = x[:self.n - i]
        if len(x) == 0: return
        l, rr = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
        for c, g in ((0, l), (1, rr)): self.dry[c, i:i + len(x)] += x * vol * g * (1 - send * .4); self.wet[c, i:i + len(x)] += x * vol * g * send

    def note(self, step): return self.tonic + 12 * (step // 7) + self.scale[step % 7]

    # ---- instruments
    def pluck(self, m, dur=1.6, bright=.5):
        key = ('p', m, round(dur, 1), bright, int(self.r.integers(3)))
        if key in self._c: return self._c[key]
        n = int(dur * R); f = hz(m); o = np.zeros(n)
        for det in (-.0012, .0015):                 # double strings
            p = R / (f * (1 + det)); N = int(p - .5); frac = p - .5 - N
            ex = np.zeros(n); burst = self.r.uniform(-1, 1, N); burst = lfilter([1 - .62 * (1 - bright)], [1, -.62 * (1 - bright)], burst); burst -= np.roll(burst, N // 5) * .7; ex[:N] = burst
            damp = .5 ** (1 / (f * (.55 * dur)))    # delay line with an averaging filter
            a = np.zeros(N + 3); a[0] = 1; a[N] -= damp * .5 * (1 - frac); a[N + 1] -= damp * .5; a[N + 2] -= damp * .5 * frac
            o += lfilter([1], a, ex)
        body = filt(o, 'bandpass', [110, 260]) * .9 + filt(o, 'bandpass', [420, 900]) * .5 + o * .55
        x = body * env(n, .001, .15); x /= np.abs(x).max() + 1e-9; self._c[key] = x; return x

    def reed(self, notes, vol=1.):                  # notes: [(midi, beats)], sung in one breath with slides
        n = int(sum(d for _, d in notes) * self.b * R); f = np.zeros(n); amp = np.zeros(n); i = 0; last = hz(notes[0][0]) * .94
        for m, d in notes:
            k = min(int(d * self.b * R), n - i); t = np.arange(k) / R; to = hz(m)
            f[i:i + k] = to + (last - to) * np.exp(-t / .045); vib = np.clip((t - .25) / .5, 0, 1); f[i:i + k] *= 1 + .011 * vib * np.sin(2 * np.pi * 5.1 * t + self.r.uniform(0, 6))
            amp[i:i + k] = .82 + .18 * np.sin(np.pi * np.clip(t / (k / R), 0, 1)); amp[i:i + min(900, k)] *= .8; last = to; i += k
        amp = lfilter([.0015], [1, -.9985], amp) * env(n, .09, .35); p = 2 * np.pi * np.cumsum(f) / R
        x = sum(np.sin(h * p + .3 * h) * g for h, g in ((1, 1), (2, .42), (3, .62), (4, .2), (5, .26), (6, .08), (7, .1)))
        breath = filt(self.r.standard_normal(n), 'bandpass', [900, 3200]) * .07; x = np.tanh((x + breath) * .7) * amp
        return filt(filt(x, 'lowpass', 2600), 'highpass', 160) * vol

    def drum(self, kind):
        key = ('d', kind, int(self.r.integers(4)))
        if key in self._c: return self._c[key]
        z = self.r; t = np.arange(int(R * (1.1 if kind in ('boom', 'metal') else .45))) / R; w = z.standard_normal(len(t))
        if kind == 'dum': x = np.sin(2 * np.pi * (78 * t + 5.5 * (1 - np.exp(-t / .03)))) * np.exp(-t / .16) + filt(w, 'lowpass', 900) * np.exp(-t / .012) * .5
        elif kind == 'tek': x = filt(w, 'bandpass', [1500, 5200]) * np.exp(-t / .022) + np.sin(2 * np.pi * 410 * t) * np.exp(-t / .035) * .45
        elif kind == 'ka': x = filt(w, 'bandpass', [2300, 7000]) * np.exp(-t / .013) * .8 + np.sin(2 * np.pi * 620 * t) * np.exp(-t / .02) * .2
        elif kind == 'boom': x = np.sin(2 * np.pi * (43 * t + 4 * (1 - np.exp(-t / .05)))) * np.exp(-t / .38) + filt(w, 'lowpass', 300) * np.exp(-t / .07) * .8
        elif kind == 'shake': x = filt(w, 'highpass', 5200) * np.minimum(t / .02, 1) * np.exp(-t / .035)
        elif kind == 'metal':
            x = sum(np.sin(2 * np.pi * f * (1 + z.uniform(-.004, .004)) * t + z.uniform(0, 6)) * np.exp(-t / d) for f, d in ((311, .5), (537, .35), (811, .3), (1240, .2), (1873, .14), (2710, .1))) + filt(w, 'bandpass', [900, 6000]) * np.exp(-t / .03) * 2
            x = np.tanh(x)
        x = x / np.abs(x).max(); self._c[key] = x; return x

    def bass(self, m, beats, dirt=0.):
        n = int(beats * self.b * R); t = np.arange(n) / R; f = hz(m); x = sum(np.sin(2 * np.pi * f * h * t) / h for h in range(1, 14)) + np.sin(2 * np.pi * f * t) * .8
        x = filt(x, 'lowpass', 260 + 900 * dirt); x = np.tanh(x * (1 + 5 * dirt)); return x / np.abs(x).max() * env(n, .006, .06)

    def pad(self, ms, beats, bright=700):
        n = int(beats * self.b * R); t = np.arange(n) / R; x = np.zeros(n)
        for m in ms:
            for d in (-.09, -.03, .04, .1):
                f = hz(m + d); ph = self.r.uniform(0, 1); s = 2 * ((f * t + ph) % 1) - 1; x += s
        lo, hi = filt(x, 'lowpass', bright * .45), filt(x, 'lowpass', bright); lfo = .5 + .5 * np.sin(2 * np.pi * t / (beats * self.b) * 1.5 - 1); x = lo * (1 - lfo) + hi * lfo
        return x / np.abs(x).max() * env(n, 1.6, 2.2)

    # ---- parts
    def groove(self, bars, pattern, vol=1., fills=True):
        for bar in bars:
            p = pattern if not (fills and bar % 8 == 7) else pattern[:9] + 'tkttkt' + 'D'
            for i, c in enumerate(p):
                if c == '.': continue
                kind, v, pan = dict(D=('dum', .95, 0), d=('dum', .5, 0), T=('tek', .6, .25), t=('tek', .32, .25), k=('ka', .3, -.25), K=('ka', .5, -.25))[c]
                self.put(self.drum(kind), bar * 4 + i / 4 + (.02 if i % 2 else 0), vol * v * self.r.uniform(.85, 1.08), pan, .16)

    def phrase(self, low, high, beats):              # a tune that moves mostly by steps and comes home
        o = []; at = int(self.r.integers(low, high)); left = beats
        while left > 0:
            d = float(self.r.choice([.5, .5, 1, 1, .25, 1.5])); d = min(d, left)
            if d == .25 and left >= .5: o += [(at, .25), (at + 1, .25)]; left -= .5
            else: o.append((at, d)); left -= d
            at += int(self.r.choice([-2, -1, -1, 1, 1, 2])); at = min(max(at, low), high)
        o[-1] = (7 * round(o[-1][0] / 7) if self.r.random() < .6 else 7 * (o[-1][0] // 7) + 4, o[-1][1]); return o

    def strings(self, starts, tune, vol=.5, pan=-.2, octave=0):
        for s in starts:
            b = s
            for i, (st, d) in enumerate(tune):
                m = self.note(st) + 12 * octave; self.put(self.pluck(m, 1.1 + .5 * d, .5), b, vol * self.r.uniform(.8, 1.05), pan, .3)
                if d >= 1 and self.r.random() < .45:  # quick repeats, as on an oud
                    for q in (.5, .75): self.put(self.pluck(m, .7, .4), b + q, vol * .45, pan, .3)
                b += d

    def drone(self, frm, to, vol=.16, bright=600):
        for bar in range(frm, to, 4): self.put(self.pad([self.tonic - 12, self.tonic - 5, self.tonic], 18, bright), bar * 4, vol, self.r.uniform(-.3, .3), .5)

    def wind(self, vol=.05):
        n = self.n; w = filt(self.r.standard_normal(n), 'bandpass', [250, 1100]); t = np.arange(n) / R; s = .5 + .5 * np.sin(2 * np.pi * t / 17.) * np.sin(2 * np.pi * t / 7.3)
        self.dry[0] += w * vol * s; self.dry[1] += np.roll(w, 700) * vol * s[::-1]

    def finish(self, name, size=2.6):
        k = int(size * R); t = np.arange(k) / R; ir = np.stack([filt(self.r.standard_normal(k), 'lowpass', 5200) * np.exp(-t * 6.9 / size) * np.minimum(t / .018, 1) for _ in range(2)]); ir /= np.sqrt((ir ** 2).sum(1, keepdims=True))
        x = self.dry + np.stack([fftconvolve(self.wet[c], ir[c])[:self.n] for c in (0, 1)]) * .9
        x = np.stack([filt(c, 'highpass', 32) for c in x]); lvl = np.sqrt(lfilter([1 / (R * .3)], [1, -(1 - 1 / (R * .3))], (x ** 2).mean(0))) + 1e-4
        x *= np.minimum((np.percentile(lvl, 80) / lvl) ** .35, 2.); x = x / np.percentile(np.abs(x), 99.7) * .62; x = np.tanh(x * 1.15) / 1.02
        f = int(R * 4.5); x[:, -f:] *= np.linspace(1, 0, f) ** 1.5; x[:, :400] *= np.linspace(0, 1, 400)
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'f32le', '-ar', str(R), '-ac', '2', '-i', '-', '-c:a', 'libvorbis', '-q:a', '3.5', f'{OUT}/{name}.ogg'], input=x.T.astype(np.float32).tobytes(), check=True)
        print(name, round(self.n / R), 's')


def sing(s, starts, tune, vol=.3, octave=0, pan=.15):
    for b in starts: s.put(s.reed([(s.note(st) + 12 * octave, d) for st, d in tune]), b, vol, pan, .55)


def bassline(s, bars, steps, vol=.4, dirt=.1, low=-12):
    for bar in bars:
        for at, st, d in steps: s.put(s.bass(s.note(st) + low, d, dirt), bar * 4 + at, vol, 0, .05)


def erg():                                           # a slow caravan
    s = Song(84, 56, 11, 50, HIJAZ); s.wind(); s.drone(0, 56); a, b, c = s.phrase(3, 10, 8), s.phrase(5, 12, 8), s.phrase(0, 7, 8)
    s.strings([8, 24], a); s.groove(range(8, 28), 'D.t.T.k.D.D.T.kt'); bassline(s, range(8, 28), [(0, 0, 1.5), (2, 0, .5), (2.5, 4, 1.4)])
    s.strings([32, 48, 64, 80], a); s.strings([40, 56, 72, 88], b); sing(s, [64, 96], [(7, 3), (8, 1), (7, 2), (5, 1), (4, 1), (4, 6)]); sing(s, [80], [(9, 2), (8, 1), (7, 1), (8, 1), (7, 1), (5, 2), (4, 6)])
    s.strings([112, 128], c, octave=0); s.groove(range(32, 52), 'D.tkT.k.DkD.T.kt'); bassline(s, range(32, 52), [(0, 0, 1.5), (2, 0, .5), (2.5, 1, .9), (3.5, 0, .5)])
    s.strings([144, 160, 176, 192], a); s.strings([152, 168, 184, 200], b, pan=.3); sing(s, [160, 192], [(11, 2), (10, 1), (9, 1), (8, 2), (7, 2), (7, 5)], octave=0); s.finish('music_erg')


def iron():                                          # furnaces and marching
    s = Song(104, 72, 23, 45, KURD); s.drone(0, 72, .13, 900); a, b = s.phrase(2, 9, 8), s.phrase(6, 13, 8)
    for bar in range(0, 70):
        if 4 <= bar and not 34 <= bar < 40: s.put(s.drum('boom'), bar * 4, .75, 0, .3); s.put(s.drum('boom'), bar * 4 + 2.5, .4, 0, .3)
        if bar >= 2 and bar % 2: s.put(s.drum('metal'), bar * 4 + 2, .17, .35, .5)
        if bar >= 12 and bar % 4 == 3: s.put(s.drum('metal'), bar * 4 + 3.5, .11, -.4, .5)
    pulse = [(i / 2, [0, 0, 7, 0, 0, 1, 0, 3][i], .42) for i in range(8)]
    bassline(s, range(4, 34), pulse, .3, .8); bassline(s, range(40, 68), pulse, .33, .9)
    s.groove(range(12, 34), 'D..kT.k.D.tkT.tk', .8); s.groove(range(40, 68), 'D.kkT.kkD.tkT.tk', .9)
    s.strings([64, 80, 112], a, .42, octave=1); s.strings([72, 88, 120], b, .4, .3); sing(s, [136, 148], [(4, 3), (3, 1), (1, 2), (0, 6)], .32, 1); s.strings(range(160, 264, 16), a, .42, octave=1); s.strings(range(168, 264, 16), b, .38, .3)
    sing(s, [192, 224, 256], [(7, 3), (8, 1), (10, 2), (8, 1), (7, 1), (7, 6)], .3, 1); s.finish('music_iron', 2.)


def spice():                                         # wide and still
    s = Song(66, 40, 37, 48, NIKRIZ); s.wind(.09); s.drone(0, 40, .24, 520); a = s.phrase(4, 11, 6)
    for bar in range(2, 38, 4): s.put(s.pad([s.note(4), s.note(7), s.note(9 if bar % 8 == 2 else 8)], 14, 1300), bar * 4, .1, s.r.uniform(-.5, .5), .7)
    sing(s, [16, 48, 112], [(7, 4), (9, 1), (8, 1), (7, 2), (4, 6)], .34); sing(s, [32, 80, 128], [(11, 3), (10, 1), (9, 1), (8, 1), (7, 6)], .3)
    s.strings([24, 40, 64, 72, 96, 104, 120, 140], a, .4); s.groove(range(12, 34), 'D.....t.d...T...', .6, False); bassline(s, range(12, 36), [(0, 0, 3.4)], .3, .02)
    for bar in range(4, 38, 3): s.put(s.drum('metal'), bar * 4 + 1, .05, s.r.uniform(-.7, .7), .9)
    s.finish('music_spice', 4.2)


def raid():                                          # battle
    s = Song(118, 80, 41, 47, HIJAZ); s.drone(0, 80, .11, 1000); a, b, c = s.phrase(4, 11, 8), s.phrase(7, 14, 8), s.phrase(0, 7, 8)
    run = [(0, 0, .45), (.75, 0, .2), (1, 0, .45), (1.5, 1, .45), (2, 0, .45), (2.75, 4, .2), (3, 3, .45), (3.5, 1, .45)]
    for lo, hi in ((4, 36), (44, 78)):
        bassline(s, range(lo, hi), run, .32, .6); s.groove(range(lo, hi), 'D.tkT.D.DktkT.kt', 1.)
        for bar in range(lo, hi):
            for i in range(8): s.put(s.drum('shake'), bar * 4 + i / 2 + .25, .13 if i % 2 else .08, -.45, .1)
            if bar % 2 == 0: s.put(s.drum('boom'), bar * 4, .6, 0, .25)
            if bar % 8 == 0: s.put(s.drum('metal'), bar * 4, .16, .3, .6)
    s.groove(range(36, 44), 'D.......D..kt...', .8, False); s.strings(range(32, 128, 16), a, .46, octave=1); s.strings(range(40, 128, 16), c, .44, .3, 1)
    sing(s, [96, 144, 160], [(7, 2), (8, 1), (9, 1), (8, 1), (7, 1), (5, 1), (4, 5)], .32, 1); s.strings(range(176, 304, 16), a, .46, octave=1); s.strings(range(184, 304, 16), b, .4, .3); sing(s, [208, 240, 272], [(11, 2), (10, 1), (9, 1), (8, 1), (7, 5)], .3, 1); s.finish('music_raid', 1.9)


def theme():                                         # menu
    s = Song(76, 36, 53, 50, HIJAZ); s.wind(.06); s.drone(0, 36, .2, 700); a = s.phrase(4, 11, 8)
    sing(s, [8], [(4, 2), (5, 1), (4, 1), (7, 3), (8, 1), (7, 6)], .36); sing(s, [72, 104], [(7, 2), (8, 1), (9, 1), (8, 2), (7, 1), (5, 1), (4, 6)], .34); s.strings([24, 40, 56, 88, 120], a, .5)
    for bar in range(8, 33, 2): s.put(s.drum('boom'), bar * 4, .6, 0, .5)
    s.groove(range(14, 33), 'D.t.T...D.D.T.k.', .75); bassline(s, range(14, 34), [(0, 0, 1.9), (2, 4, .9), (3, 1, .9)], .34, .06); s.finish('music_theme', 3.4)


ALL = dict(music_theme=theme, music_erg=erg, music_iron=iron, music_spice=spice, music_raid=raid)
def play(n): ALL[n]()
if __name__ == '__main__':
    with Pool(4) as p: p.map(play, sys.argv[1:] or list(ALL))
