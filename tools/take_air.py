"""Copies aircraft-age pictures delivered by the art thread into art-source: python3 tools/take_air.py FOLDER"""
import json, os, shutil, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'art-source')
src = sys.argv[1]
for h in ('tiraun', 'karvoss', 'ixemar', 'veydran'):
    a, b = f'{src}/buildings/{h}', f'{ROOT}/final/{h}'
    if os.path.exists(a + '/buildings.json'):
        new = json.load(open(a + '/buildings.json'))['buildings']; have = json.load(open(b + '/buildings.json'))
        for n, d in new.items():
            for f in os.listdir(a):
                if f.startswith((n + '.', n + '_')) and 'unfold' not in f and not f.endswith('_team.png'): shutil.copyfile(f'{a}/{f}', f'{b}/{f}')
            for p in d.get('anim', []): shutil.copyfile(f"{a}/{p['sheet']}", f"{b}/{p['sheet']}")
            u = d.pop('unfold', None)
            if u:
                e = json.load(open(f'{ROOT}/unfold/{h}/buildings.json')); e.get('buildings', e)[n] = dict(unfold=u); shutil.copyfile(f"{a}/{u['sheet']}", f"{ROOT}/unfold/{h}/{u['sheet']}"); json.dump(e, open(f'{ROOT}/unfold/{h}/buildings.json', 'w'), indent=1)
            have['buildings'][n] = d; print(h, n)
        json.dump(have, open(b + '/buildings.json', 'w'), indent=1)
    v = f'{src}/vehicles/{h}'
    if os.path.isdir(v):
        for f in os.listdir(v):
            if not f.endswith('_team.png'): shutil.copyfile(f'{v}/{f}', f'{b}/vehicles/{f}'); print(h, f)
