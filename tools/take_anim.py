"""Takes a delivery of moving parts into art-source/final: python3 tools/take_anim.py FOLDER (with buildings/<house>/ and vehicles/<house>/)"""
import glob, json, os, shutil, sys
FINAL = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../art-source/final')
os.makedirs(os.path.join(FINAL, '../smoke'), exist_ok=True)
for f in glob.glob(sys.argv[1] + '/buildings/*/buildings.json'):
    house = f.split('/')[-2]; mine = f'{FINAL}/{house}/buildings.json'; new = json.load(open(f)); all_ = json.load(open(mine))
    all_['buildings'].update(new['buildings']); json.dump(all_, open(mine, 'w'), indent=1); print(house, *new['buildings'])
for f in glob.glob(sys.argv[1] + '/smoke.*'): shutil.copy(f, os.path.join(FINAL, '../smoke/'))
for f in glob.glob(sys.argv[1] + '/*/*/*.*'):
    kind, house, name = f.split('/')[-3:]
    if kind not in ('buildings', 'vehicles') or name.endswith('_team.png') or name == 'buildings.json': continue
    shutil.copy(f, f'{FINAL}/{house}/' + ('vehicles/' if kind == 'vehicles' else '') + name)
