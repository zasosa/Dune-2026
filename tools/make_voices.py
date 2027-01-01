"""Spoken replies and the announcer, made with the Kokoro speech model (weights Apache 2.0, https://github.com/hexgrad/kokoro).
   Needs kokoro-onnx, scipy, ffmpeg and the files kokoro-v1.0.onnx and voices-v1.0.bin:
   python3 tools/make_voices.py kokoro-v1.0.onnx voices-v1.0.bin [names of announcer lines, to make only those]"""
import os, subprocess, sys
import numpy as np
from scipy.signal import butter, sosfilt, resample_poly
from kokoro_onnx import Kokoro
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../game/sounds/voice'); rng = np.random.default_rng(2)

ANNOUNCER = dict(built='Construction complete.', upgraded='Upgrade complete.', unit_ready='Unit ready.', hero_ready='Your hero has arrived.', hero_enemy='An enemy hero has been sighted.', hero_lost='We have lost our hero.', harvester_ready='Harvester ready.',
    base_attacked='Our base is under attack.', harvester_attacked='Our harvester is under attack.', unit_lost='Unit lost.', building_lost='We have lost a building.',
    enemy_building='Enemy building destroyed.', enemy_beaten='An enemy has been defeated.', wormsign='Warning. Wormsign!', swallowed='A sandworm took one of our units.',
    low_power='Power is low.', no_credits='We need more credits.', won='Victory. The desert is ours.', lost='Our base has fallen.')
LINES = dict(
    soldier_select=['Yes, sir?', 'Ready.', 'Your orders?'], soldier_move=['Moving out.', 'On our way.', 'Understood.'], soldier_attack=['Attacking!', 'Open fire!', 'Target in sight!'],
    vehicle_select=['Crew ready.', 'Engine running.', 'Listening.'], vehicle_move=['Rolling out.', 'Course set.', 'Acknowledged.'], vehicle_attack=['Gun loaded!', 'Engaging!', 'We have them in range!'],
    harvester_select=['Harvester here.', 'Harvester standing by.'], harvester_move=['Moving the harvester.', 'Driving there now.'], harvester_gather=['Heading for the spice.', 'Back to the spice field.'])
# house: voice for soldiers, voice for crews, pitch (below 1 is deeper), grit
HOUSES = dict(atreides=('bm_george', 'bf_emma', 1.0, .0), harkonnen=('am_onyx', 'am_fenrir', .88, .9), ordos=('bm_fable', 'af_nicole', 1.0, .4), fremen=('am_michael', 'af_kore', .95, .0))


def band(x, lo, hi, r): return sosfilt(butter(3, [lo, hi], 'band', fs=r, output='sos'), x)


def trim(x):
    loud = np.nonzero(np.abs(x) > .02 * np.abs(x).max())[0]
    return x[max(loud[0] - 400, 0):loud[-1] + 1200]


def save(name, x, r):
    x = x / np.sqrt(np.mean(x[np.abs(x) > .05 * np.abs(x).max()] ** 2)) * .17; x = np.tanh(x * 1.1); n = 200; x[:n] *= np.linspace(0, 1, n); x[-n:] *= np.linspace(1, 0, n)
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'f32le', '-ar', str(r), '-ac', '1', '-i', '-', '-ar', '32000', '-c:a', 'libvorbis', '-q:a', '3', f'{OUT}/{name}.ogg'], input=x.astype(np.float32).tobytes(), check=True)


def radio(x, r, grit):
    y = band(x, 330, 3600, r); y = np.tanh(y / np.abs(y).max() * (3 + 3 * grit)); e = int(r * .07)
    y = np.concatenate([np.zeros(e), y, np.zeros(e)]); hiss = band(rng.standard_normal(len(y)), 900, 3800, r) * .035; hiss[:e // 2] *= 4; hiss[-e // 2:] *= 4
    return y + hiss


def main():
    k = Kokoro(sys.argv[1], sys.argv[2]); os.makedirs(OUT, exist_ok=True)
    only = sys.argv[3:]
    for n, t in ANNOUNCER.items():
        if only and n not in only: continue
        x, r = k.create(t, voice='bf_isabella', speed=1.0, lang='en-gb'); save(f'announcer_{n}', trim(x), r)
    if only: return
    for h, (soldier, crew, pitch, grit) in HOUSES.items():
        for group, texts in LINES.items():
            for i, t in enumerate(texts, 1):
                v = soldier if group.startswith('soldier') else crew
                x, r = k.create(t, voice=v, speed=1.12 / pitch ** .5, lang='en-gb' if v[0] == 'b' else 'en-us'); x = trim(x)
                if pitch != 1: x = resample_poly(x, 100, round(100 * pitch))
                save(f'{h}_{group}_{i}', np.tanh(band(x, 160, 7000, r) * (2 + 2 * grit)) if group.startswith('soldier') else radio(x, r, grit), r)


if __name__ == '__main__': main()
