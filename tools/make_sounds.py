"""Wind, wormsign, worm roar and the weapons of the house specials, made from noise and sines. Needs numpy, scipy and ffmpeg."""
import os, subprocess, numpy as np
from scipy.signal import butter, sosfilt
R = 44100; OUT = os.path.join(os.path.dirname(__file__), '../game/sounds'); rng = np.random.default_rng(4)

def band(x, lo, hi): return sosfilt(butter(2, [lo, hi], 'band', fs=R, output='sos'), x)

def save(name, x, top=.8):
    x = x / np.abs(x).max() * top
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'f32le', '-ar', str(R), '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '3', f'{OUT}/{name}.ogg'],
                   input=x.astype(np.float32).tobytes(), check=True)

def wind(sec=16, over=3):
    n = R * (sec + over); t = np.arange(n) / R; w = rng.standard_normal(n)
    slow = lambda f, p: .5 + .5 * np.sin(2 * np.pi * f * t + p)
    x = band(w, 90, 420) * 1.0 + band(w, 420, 900) * .5 * slow(1 / 8, 1) + band(w, 900, 1500) * .22 * slow(1 / 5.3, 2) ** 2
    k = R * over; f = np.linspace(0, 1, k); x[:k] = x[:k] * np.sqrt(f) + x[-k:] * np.sqrt(1 - f)      # end runs into the start
    return x[:-k]

def sign(sec=2.6):
    t = np.arange(int(R * sec)) / R; e = np.minimum(t / .5, 1) * np.minimum((sec - t) / 1.1, 1)
    beat = .6 + .4 * np.sin(2 * np.pi * 7 * t)
    return e * (np.sin(2 * np.pi * (46 * t + 3 * np.sin(2 * np.pi * .7 * t))) * beat + band(rng.standard_normal(len(t)), 60, 240) * 2.2 * beat)

def roar(sec=2.3):
    t = np.arange(int(R * sec)) / R; f = 70 + 85 * np.exp(-((t - .55) / .4) ** 2); p = 2 * np.pi * np.cumsum(f) / R
    e = np.minimum(t / .12, 1) * np.exp(-np.maximum(t - .9, 0) * 2.6)
    v = np.tanh(2.5 * (np.sin(p) + .6 * np.sin(2.02 * p) + .4 * np.sin(3.1 * p + 2 * np.sin(2 * np.pi * 23 * t))))
    return e * (v * .8 + band(rng.standard_normal(len(t)), 120, 1400) * 1.6 * np.exp(-((t - .3) / .5) ** 2) + band(rng.standard_normal(len(t)), 40, 160) * 2)

def sonic(sec=1.1):
    t = np.arange(int(R * sec)) / R; f = 90 + 520 * np.exp(-t * 4.5); p = 2 * np.pi * np.cumsum(f) / R
    return np.minimum(t / .02, 1) * np.exp(-t * 3.2) * (np.sin(p) + .5 * np.sin(1.5 * p + 3 * np.sin(2 * np.pi * 31 * t)) + band(rng.standard_normal(len(t)), 200, 900) * .5)

def plasma(sec=.9):
    t = np.arange(int(R * sec)) / R; f = 60 + 900 * np.exp(-t * 14); p = 2 * np.pi * np.cumsum(f) / R
    return np.minimum(t / .004, 1) * np.exp(-t * 5) * (np.tanh(3 * np.sin(p)) + band(rng.standard_normal(len(t)), 300, 3500) * 1.8 * np.exp(-t * 9))

def tube(sec=.6):
    t = np.arange(int(R * sec)) / R
    return np.minimum(t / .003, 1) * (np.sin(2 * np.pi * (150 * t - 90 * t * t)) * np.exp(-t * 16) + band(rng.standard_normal(len(t)), 700, 4000) * np.exp(-t * 11))

def hiss(sec=1.5):
    t = np.arange(int(R * sec)) / R
    return np.minimum(t / .05, 1) * np.exp(-t * 2.6) * band(rng.standard_normal(len(t)), 1800, 7500)

def thump(sec=.7):
    t = np.arange(int(R * sec)) / R; p = 2 * np.pi * np.cumsum(38 + 70 * np.exp(-t * 30)) / R
    return np.exp(-t * 8) * np.sin(p) + band(rng.standard_normal(len(t)), 80, 500) * np.exp(-t * 35) * 1.5

def blade(sec=.45):
    t = np.arange(int(R * sec)) / R; w = rng.standard_normal(len(t))
    swish = band(w, 900, 6500) * np.exp(-((t - .07) / .045) ** 2) * 2
    ring = sum(a * np.sin(2 * np.pi * f * t) for f, a in ((2310, .5), (3470, .35), (5120, .2))) * np.exp(-np.maximum(t - .1, 0) * 14) * (t > .1) * .5
    return swish + ring + band(w, 90, 500) * np.exp(-np.maximum(t - .1, 0) * 40) * (t > .1) * 2

def dart(sec=.3):
    t = np.arange(int(R * sec)) / R; w = rng.standard_normal(len(t))
    return np.minimum(t / .004, 1) * (band(w, 1500, 8000) * np.exp(-t * 26) + np.sin(2 * np.pi * (900 * t - 1100 * t * t)) * np.exp(-t * 30) * .6)

def leap(sec=.7):
    t = np.arange(int(R * sec)) / R; w = rng.standard_normal(len(t))
    return band(w, 250, 1100) * np.exp(-((t - .18) / .13) ** 2) * 1.6 + band(w, 1100, 4200) * np.exp(-((t - .3) / .11) ** 2) + band(w, 60, 260) * np.exp(-t * 22) * 2

def shield_up(sec=1.5):
    t = np.arange(int(R * sec)) / R; f = 95 + 130 * (1 - np.exp(-t * 3.5)); p = 2 * np.pi * np.cumsum(f) / R
    hum = np.sin(p) + .6 * np.sin(2 * p + .8 * np.sin(2 * np.pi * 5 * t)) + .35 * np.sin(3.01 * p) + .2 * np.sin(5 * p)
    return np.minimum(t / .08, 1) * np.minimum((sec - t) / .6, 1) * (hum + band(rng.standard_normal(len(t)), 2500, 7000) * .5 * np.exp(-t * 5))

def shield_hit(sec=.5):
    t = np.arange(int(R * sec)) / R; p = 2 * np.pi * np.cumsum(260 + 520 * np.exp(-t * 18)) / R
    return np.minimum(t / .003, 1) * np.exp(-t * 11) * (np.sin(p) + .5 * np.sin(1.51 * p) + band(rng.standard_normal(len(t)), 1800, 6000) * .9 * np.exp(-t * 20))

def shimmer(sec=1.1):
    t = np.arange(int(R * sec)) / R; x = np.zeros(len(t))
    for i, f in enumerate((880, 1046, 1318, 1568, 2093, 1760)):
        q = t - i * .07; x += (q > 0) * np.sin(2 * np.pi * f * q * (1 + .004 * np.sin(2 * np.pi * 7 * t))) * np.minimum(np.maximum(q, 0) / .03, 1) * np.exp(-np.maximum(q, 0) * 5)
    return x * .6 + band(rng.standard_normal(len(t)), 3000, 9000) * np.exp(-((t - .35) / .25) ** 2) * .5

HERO = dict(shotblade=(blade, .55), shotdart=(dart, .45), leap=(leap, .6), shieldup=(shield_up, .55), shieldhit=(shield_hit, .45), shimmer=(shimmer, .4))

if __name__ == '__main__':
    import sys
    for n in (sys.argv[1:] or HERO): save(n, HERO[n][0](), HERO[n][1])      # names of hero sounds make only those
    if sys.argv[1:]: sys.exit()
    save('shotsonic', sonic(), .6); save('shotplasma', plasma(), .7); save('shotgas', tube(), .6); save('gas', hiss(), .35); save('thump', thump()); save('wind', wind(), .5); save('wormsign', sign()); save('wormroar', roar())
