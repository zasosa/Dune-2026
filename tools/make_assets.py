"""Turns the source art into the sheets the game loads.

Buildings are cut from the four faction sheets, always inside their footprint; the game lays the concrete.
Vehicles and soldiers come as frame strips; every sheet gets the box its picture can ever fill, which the
game uses to keep pictures from covering each other.
All sizes in catalog.json are screen pixels at zoom 1, where one map tile is 128 x 64.
"""
import json, os, shutil, sys
from multiprocessing import Pool
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, label

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
SRC, OUT = ROOT + '/art-source', ROOT + '/game/art'
HOUSES = dict(t='tiraun', k='karvoss', i='ixemar', v='veydran')
TW, TH, Q = 128, 64, 1.5      # tile size on screen; buildings are stored at 1.5x so they stay sharp when zoomed in
CELL = 8                      # screen pixels per silhouette cell

# sheet column, row, footprint (down-right, down-left), share of the footprint width the art fills
BUILDINGS = dict(yard=(0, 0, 3, 3, .86), refinery=(1, 0, 3, 3, .86), works=(2, 0, 3, 3, .84), power=(3, 0, 2, 2, .80),
                 radar=(1, 1, 2, 2, .74), rocket_post=(2, 1, 1, 1, .84), barracks=(3, 1, 2, 2, .90))
# source strip, turret strip present, drawing scale, ground point below the canvas centre (source px)
VEHICLES = dict(tank=('tank', True, .68, 20), launcher=('salvo', True, .72, 28), buggy=('raid', False, .68, 16), harvester=('haul', False, .62, 20))
SOLDIERS = dict(rifleman=('troop', 1.0, 18), rocketeer=('lance', 1.0, 18))
# units only one house has; make_assets.py units NAME... packs just these and the effects
SPECIALS = dict(sonic_tank='i', devastator='k', deviator='v', saboteur='v', fedaykin='t', thumper='t', rocket_buggy='t', sand_crawler='t', muaddib='t', feyd='k', duncan='i', dancer='v')
DROPPED = ('ttank', 'tlauncher', 'trocketeer', 'vlauncher')      # drawn once, but these houses do not have them
UNIT_CELL = dict(tank=(0, 2), buggy=(1, 2), harvester=(2, 2), rifleman=(3, 2), launcher=(0, 3))


def sheet(h): return Image.open(f'{SRC}/sheets/{HOUSES[h]}.png').convert('RGBA')


def lift(h, cx, cy):
    a = np.asarray(sheet(h).crop((cx * 512, cy * 512, cx * 512 + 512, cy * 512 + 512))).copy()
    a[a[..., 3] < 110] = 0                       # soft halo and thin smoke
    lb, k = label(a[..., 3] > 0)
    for i, n in enumerate(np.bincount(lb.ravel())[1:], 1):
        if n < 900: a[lb == i] = 0
    im = Image.fromarray(a, 'RGBA')
    return im.crop(im.getbbox())


def slab(w, d, W, H, ox, oy, dark):
    """The painted slab on a w x d footprint whose top corner is at ox, oy (stored pixels)."""
    x, y = (245, 475) if dark else (245, 98)
    k = 2720 / 1400
    t = np.asarray(Image.open(f'{SRC}/sheets/slabs.png').convert('RGB').crop([int(v * k) for v in (x + 1, y + 1, x + 107, y + 107)])).astype(float)
    S = 2
    yy, xx = np.mgrid[0:H * S, 0:W * S]
    X, Y = ((xx + .5) / S - ox) / Q, ((yy + .5) / S - oy) / Q
    u, v = (Y / 32 + X / 64) / 2, (Y / 32 - X / 64) / 2
    m = .04
    e = np.minimum(np.minimum(u, w - u), np.minimum(v, d - v)) - m
    ins = e >= 0
    c = t[((v % 1) * (t.shape[0] - 1)).astype(int), ((u % 1) * (t.shape[1] - 1)).astype(int)]
    c[e < .035] = (40, 26, 22)
    q = np.dstack([c, ins * 255.]).reshape(H, S, W, S, 4)
    al = q[..., 3:]
    s = (q[..., :3] * al).sum((1, 3)) / np.maximum(al.sum((1, 3)), 1)
    return Image.fromarray(np.dstack([s, al.mean((1, 3))[..., 0]]).clip(0, 255).astype(np.uint8), 'RGBA')


# finished pictures from the art thread, in art-source/final/<house>; houses without them use the faction sheets
FINAL = dict(yard='yard', refinery='refinery', works='works', power='powerplant', radar='outpost', rocket_post='rocketpost', barracks='barracks', yard2='yard2', yard3='yard3', airfield='airfield')
LATER = ('yard2', 'yard3', 'airfield')          # came after the first set; the game borrows a picture where one is missing


def moving(d, h, n, path, im):
    """Sheets of the moving parts, lamps and smoke. The first frame of each part is put on `im`, for the icon."""
    parts, extra = [], {}; os.makedirs(f'{OUT}/anim', exist_ok=True)
    for i, p in enumerate(d.get('anim', [])):
        name = f'{h}_{n}_{i}'; shutil.copy(f"{path}/{p['sheet']}", f'{OUT}/anim/{name}.png'); w, hh = p['frame']
        parts.append(dict(sheet=name, size=p['frame'], at=p['at'], cols=p['columns'], frames=p['frames'], fps=p['fps'], loop=p.get('loop', 'cycle'), when=p.get('when', 'always'), under=p.get('under', False), add=p.get('add', False)))
        first = Image.open(f"{path}/{p['sheet']}").convert('RGBA').crop((0, 0, w, hh))
        if not p.get('add'): im.alpha_composite(first, (int(p['at'][0]), int(p['at'][1])))
    if parts: extra['anim'] = parts
    if os.path.exists(f'{path}/{FINAL[n]}_glow.png'): shutil.copy(f'{path}/{FINAL[n]}_glow.png', f'{OUT}/anim/{h}_{n}_glow.png'); extra['glow'] = True
    u = f'{SRC}/unfold/{HOUSES[h]}'
    if os.path.exists(u + '/buildings.json'):
        e = json.load(open(u + '/buildings.json')); e = e.get('buildings', e).get(FINAL[n], {}).get('unfold')
    else: e = None
    if e:
        os.makedirs(f'{OUT}/unfold', exist_ok=True); shutil.copy(f"{u}/{e['sheet']}", f'{OUT}/unfold/{h}_{n}.png')
        extra['unfold'] = dict(size=e['frame'], cols=e['columns'], frames=e['frames'], fps=e['fps'], at=e['at'])
    if d.get('smoke'): extra['smoke'] = d['smoke']
    if d.get('pads'): extra['pads'] = [[x / 2, y / 2] for x, y in d['pads']]
    return parts, extra


def final_building(h, n, path):
    """A finished picture at double size with its shadow apart; the front row of a gate stays free."""
    d = json.load(open(f'{path}/buildings.json'))['buildings'][FINAL[n]]
    im = Image.open(f'{path}/{FINAL[n]}.png').convert('RGBA'); W, H = im.size
    sh = Image.open(f'{path}/{FINAL[n]}_shadow.png'); sh = np.asarray(sh.convert('RGBA'))[..., 3] * (np.asarray(sh.convert('L')) / 255.) if 'A' in sh.getbands() else np.asarray(sh.convert('L')).astype(float)
    os.makedirs(f'{OUT}/shadows', exist_ok=True)
    Image.fromarray(np.dstack([np.full((H, W), v) for v in (24, 10, 10)] + [sh * .5]).astype(np.uint8), 'RGBA').save(f'{OUT}/shadows/{h}_{n}.png')
    solid = np.asarray(Image.open(f'{path}/{FINAL[n]}_solid.png').convert('L'))     # the building without the sand at its foot
    im.save(f'{OUT}/buildings/{h}_{n}.png'); anim, extra = moving(d, h, n, path, im); a = np.asarray(im).copy(); a[..., 3] = np.minimum(a[..., 3], solid); icon(Image.fromarray(a, 'RGBA'), h, n)
    c = CELL * 2; gh, gw = -(-H // c), -(-W // c); pad = np.zeros((gh * c, gw * c)); pad[:H, :W] = solid > 60
    grid = pad.reshape(gh, c, gw, c).max((1, 3)) > 0; w, dd = d['footprint']; ax, ay = d['anchor']
    return f'{h}_{n}', dict(origin=[(w - dd) * 32 - ax / 2, (w + dd) * 16 - ay / 2], scale=.5, foot=[w, dd], cell=CELL, free_rows=d['exit_rows'], shadow=True, **extra,
                            mask=[''.join('#' if v else '.' for v in r) for r in grid])


def building(job):
    h, n = job
    path = f'{SRC}/final/{HOUSES[h]}'
    if os.path.exists(path + '/buildings.json'): return final_building(h, n, path)
    cx, cy, w, d, fit = BUILDINGS[n]
    art = lift(h, cx, cy)
    k = (w + d) * 64 * fit * Q / art.width
    art = art.resize((round(art.width * k), round(art.height * k)), Image.LANCZOS)
    base = (w + d) * TH / 2 * Q                                # height of the footprint diamond
    drop = base * (1 - (1 - fit) * .5) - 5 * Q                 # where the lowest point of the art stands
    top = max(0, art.height - drop) + 4 * Q
    W, H = round((w + d) * 64 * Q), round(top + base)
    ox, oy = W / 2, top
    im = Image.new('RGBA', (W, H)); ground = np.asarray(slab(w, d, W, H, ox, oy, h == 'k'))[..., 3] > 0      # concrete is laid by the game
    px, py = round(ox - art.width / 2), round(oy + drop - art.height)
    al = np.zeros((H, W)); a = np.asarray(art)[..., 3]
    al[py:py + a.shape[0], px:px + a.shape[1]] = a[:H - py]
    low = np.mgrid[0:H, 0:W][0] > oy + base * .30
    sh = np.zeros((H, W))
    for i in range(1, int(26 * Q)): sh = np.maximum(sh, np.roll(np.roll((al > 0) * low, i, 1), -(i // 3), 0))
    sh = gaussian_filter(sh, 2.) * ground * 115
    im.alpha_composite(Image.fromarray(np.dstack([np.full((H, W), v) for v in (20, 10, 10)] + [sh]).astype(np.uint8), 'RGBA'))
    im.alpha_composite(art, (px, py))
    im.save(f'{OUT}/buildings/{h}_{n}.png')
    icon(art, h, n)
    c = round(CELL * Q)
    gh, gw = -(-H // c), -(-W // c)
    pad = np.zeros((gh * c, gw * c)); pad[:H, :W] = al > 60
    grid = pad.reshape(gh, c, gw, c).max((1, 3)) > 0
    return f'{h}_{n}', dict(origin=[-ox / Q, -oy / Q], scale=1 / Q, foot=[w, d], cell=CELL, mask=[''.join('#' if v else '.' for v in r) for r in grid])


def icon(art, h, n):
    W, H = 264, 176
    art = art.crop(art.getbbox())
    k = min((W - 4) / art.width, (H - 4) / art.height)
    art = art.resize((max(1, round(art.width * k)), max(1, round(art.height * k))), Image.LANCZOS)
    c = Image.new('RGBA', (W, H))
    c.alpha_composite(art, ((W - art.width) // 2, (H - art.height) // 2))
    c.save(f'{OUT}/icons/{h}_{n}.png')


def with_launcher(im):
    """The sheet's soldier with a rocket tube across the shoulder."""
    W, H = im.width + 200, im.height + 40
    c = Image.new('RGBA', (W, H)); t = Image.new('RGBA', (440 * 3, 90 * 3)); d = ImageDraw.Draw(t)
    ink, steel, lit, tip = (26, 18, 18, 255), (112, 116, 120, 255), (176, 180, 182, 255), (206, 74, 40, 255)
    P = lambda *v: [(x * 3, y * 3) for x, y in v]
    d.polygon(P((60, 8), (60, 82), (0, 45)), fill=ink); d.polygon(P((58, 18), (58, 72), (12, 45)), fill=tip)
    d.rectangle(P((56, 12), (400, 78)), fill=ink); d.rectangle(P((62, 18), (394, 72)), fill=steel); d.rectangle(P((62, 24), (394, 36)), fill=lit)
    for x in (120, 300): d.rectangle(P((x, 10), (x + 26, 80)), fill=ink); d.rectangle(P((x + 5, 16), (x + 21, 74)), fill=(70, 66, 64, 255))
    d.polygon(P((394, 14), (438, 2), (438, 88), (394, 76)), fill=ink); d.polygon(P((398, 22), (430, 12), (430, 78), (398, 68)), fill=(84, 78, 74, 255))
    t = t.resize((330, 68), Image.LANCZOS).rotate(-24, expand=True, resample=Image.BICUBIC)
    c.alpha_composite(im, (100, 40)); c.alpha_composite(t, (W // 2 - t.width // 2, 40 + int(im.height * .20) - t.height // 2 + 14))
    return c.crop(c.getbbox())


def frames(path):
    im = Image.open(path); o = []
    for i in range(im.n_frames):
        im.seek(i); o.append(np.asarray(im.convert('RGBA')))
    return np.stack(o)


def bbox(fr):
    a = fr[..., 3].max(0) > 0
    ys, xs = np.nonzero(a.any(1))[0], np.nonzero(a.any(0))[0]
    return xs[0], ys[0], xs[-1] + 1, ys[-1] + 1


def pack(fr, box, cols, path):
    x0, y0, x1, y1 = box; w, h = x1 - x0 + 2, y1 - y0 + 2      # one clear pixel around each frame
    rows = -(-len(fr) // cols); s = np.zeros((rows * h, cols * w, 4), np.uint8)
    for i, f in enumerate(fr):
        r, c = divmod(i, cols); s[r * h + 1:r * h + h - 1, c * w + 1:c * w + w - 1] = f[y0:y1, x0:x1]
    Image.fromarray(s, 'RGBA').save(path)
    return dict(size=[int(w), int(h)], corner=[int(x0) - 1, int(y0) - 1], cols=cols)


def final_unit(h, n, path):
    """Finished frames at double size. Points are kept relative to the anchor, the spot on the ground the unit turns around."""
    d = json.load(open(f'{path}.json')); W, H = d['frame']; ax, ay = d['anchor']
    def cut(f):
        im = Image.open(f); cols = im.width // W; a = np.asarray(im.convert('RGBA')) if im.mode != 'L' else np.dstack([np.zeros((*im.size[::-1], 3), np.uint8), np.asarray(im)])
        return a.reshape(-1, H, cols, W, 4).swapaxes(1, 2).reshape(-1, H, W, 4)
    soldier = 'columns' in d and isinstance(d['columns'], dict)
    parts = {'body': '', 'body_shadow': '_shadow'} if soldier else {'body': '_hull', 'body_shadow': '_hull_shadow', 'turret': '_turret', 'turret_shadow': '_turret_shadow'}
    parts = {k: cut(path + v + '.png') for k, v in parts.items() if os.path.exists(path + v + '.png')}
    if soldier and 'fall' in d: parts |= {'fall': cut(path + '_fall.png'), 'fall_shadow': cut(path + '_fall_shadow.png')}
    if soldier and 'power' in d: parts |= {k: cut(path + v) for k, v in (('power', '_power.png'), ('power_shadow', '_power_shadow.png'))}      # a hero's gesture
    if os.path.exists(path + '_run.png') and 'phases' in d: parts['run'] = cut(path + '_run.png')
    facings = d.get('facings', 8 if soldier else 32); row = len(parts['body']) // facings
    size = .5 if soldier else .45                 # at .5 a tank's barrel would reach the next tile
    o = dict(scale=size, sheets={}, clockwise=True, facings=facings)
    if soldier:                                   # one row of pictures per facing
        c = d['columns']; o |= dict(row=row, walk=c['walk'], fire=c['fire'] if isinstance(c['fire'], list) else [c['fire']], idle=c.get('idle', [c['stand']]), cycle=d.get('cycle_tiles', 1.2))
        o['idle'] = o['idle'] if isinstance(o['idle'], list) else [o['idle']]; o['idle_fps'] = d.get('idle_fps', 4)
        if 'fall' in d: o['fall'] = len(parts['fall']) // facings
        if 'power' in d: o['power'] = {k: v for k, v in d['power'].items() if k not in ('note', 'sheet')}
    if 'run' in parts: o |= dict(phases=d['phases'], pitch=d['pitch_tiles'])
    for k, f in parts.items():
        half = 'shadow' in k                      # soft shadows at half size need a quarter of the memory
        if half:
            fh, fw = f.shape[1] // 2, f.shape[2] // 2; g = f[:, :fh * 2, :fw * 2].astype(np.uint16)
            f = ((g[:, ::2, ::2] + g[:, 1::2, ::2] + g[:, ::2, 1::2] + g[:, 1::2, 1::2] + 2) // 4).astype(np.uint8)
        m = pack(f, bbox(f), len(f) // facings if 'fall' in k or 'power' in k else row if soldier else 8 if len(f) <= 64 else 16, f'{OUT}/units/{h}_{n}_{k}.png'); z = 2 if half else 1; m['offset'] = [m['corner'][0] * z - ax, m['corner'][1] * z - ay]; del m['corner']; m['zoom'] = z; o['sheets'][k] = m
    solid = parts['body']
    if 'hit_column' in d and soldier: solid = solid[[i for i in range(len(solid)) if i % row not in d['columns']['fire']]]      # a swinging sword needs no room of its own
    x0, y0, x1, y1 = bbox(solid); hw = max(ax - x0, x1 - ax); top, low = y0 - ay, y1 - ay
    if 'scoop' in d:                              # digs while it harvests; every phase belongs to the unit's outline
        s = d['scoop']; (w, hh), c = s['frame'], s['columns']; file = f"{os.path.dirname(path)}/{s['sheet']}"
        shutil.copy(file, f'{OUT}/units/{h}_{n}_scoop.png'); a = np.asarray(Image.open(file).convert('RGBA'))[..., 3]
        for i in range(s['facings'] * s['phases']):
            r, q = divmod(i, c); fr = a[r * hh:r * hh + hh, q * w:q * w + w] > 8; px, py = s['at'][i // s['phases']]
            if not fr.any(): continue
            xs, ys = np.nonzero(fr.any(0))[0], np.nonzero(fr.any(1))[0]
            hw = max(hw, ax - px - xs[0], px + xs[-1] + 1 - ax); top = min(top, py + ys[0] - ay); low = max(low, py + ys[-1] + 1 - ay)
        o['sheets']['scoop'] = dict(size=s['frame'], cols=c, offset=[0, 0], zoom=1)
        o['scoop'] = dict(at=[[px - ax, py - ay] for px, py in s['at']], phases=s['phases'], fps=s['fps'], rest=s['rest'])
    if 'turret' in parts:
        off = np.array(d['turret_offset']); x0, y0, x1, y1 = bbox(parts['turret'])
        hw = max(hw, ax - x0 - off[:, 0].min(), x1 - ax + off[:, 0].max()); top = min(top, y0 - ay + off[:, 1].min()); low = max(low, y1 - ay + off[:, 1].max())
        o['turret_offset'] = d['turret_offset']
    if 'set_down' in d: o['set_down'] = [[round(px - ax, 1), round(py - ay, 1)] for px, py in d['set_down']]
    if 'muzzle' in d: o['muzzle'] = [[[px - ax, py - ay] for px, py in (m if isinstance(m[0], list) else [m])] for m in d['muzzle']]
    o['box'] = [round(float(v) * size, 1) for v in (-hw, top, 2 * hw, low - top)]
    if os.path.exists(path + '_power_icon.png'): shutil.copy(path + '_power_icon.png', f'{OUT}/icons/{h}_{n}_power.png')
    if os.path.exists(path + '_icon.png'): shutil.copy(path + '_icon.png', f'{OUT}/icons/{h}_{n}.png')
    elif n in UNIT_CELL: icon(lift(h, *UNIT_CELL[n]), h, n)
    else:                                          # facing the viewer
        im = Image.fromarray(parts['body'][facings // 2 * row], 'RGBA'); icon(im.crop(im.getbbox()), h, n)
    return f'{h}_{n}', o


def unit(job):
    h, n = job
    path = f'{SRC}/final/{HOUSES[h]}/vehicles/{dict(rifleman="soldier", rocketeer="trooper").get(n, n)}'
    if os.path.exists(path + '.json'): return final_unit(h, n, path)
    veh = n in VEHICLES
    src, turret, scale, down = VEHICLES[n] if veh else (SOLDIERS[n][0], False, *SOLDIERS[n][1:])
    fr = frames(f'{SRC}/sprites/{h}{src}.png'); half = len(fr) // 2
    H, W = fr.shape[1:3]; gx, gy = W / 2, H / 2 + down
    parts = dict(body=fr[:32], turret=fr[32:64], body_shadow=fr[64:96], turret_shadow=fr[96:128]) if turret else dict(body=fr[:half], body_shadow=fr[half:])
    d = dict(scale=scale, sheets={})
    for k, f in parts.items():
        m = pack(f, bbox(f), 8 if veh else 13, f'{OUT}/units/{h}_{n}_{k}.png')
        m['offset'] = [m['corner'][0] - gx, m['corner'][1] - gy]; del m['corner']; d['sheets'][k] = m
    solid = fr[:64] if turret else (fr[:half] if veh else fr[:72])   # a falling soldier may lie wider
    x0, y0, x1, y1 = bbox(solid)
    hw = max(gx - x0, x1 - gx) * scale
    d['box'] = [round(-hw, 1), round((y0 - gy) * scale, 1), round(2 * hw, 1), round((y1 - y0) * scale, 1)]
    if n in UNIT_CELL: icon(lift(h, *UNIT_CELL[n]), h, n)
    else: icon(with_launcher(lift(h, 3, 2)), h, n)
    return f'{h}_{n}', d


def concrete():
    """Finished pictures: single concrete tiles, sand patches for the house without concrete, and their icons."""
    for d in ('concrete', 'sand', 'marks', 'spice'): os.makedirs(f'{OUT}/{d}', exist_ok=True)
    for n in ('tan', 'dark'):
        for i in range(1, 10): shutil.copy(f'{SRC}/concrete/{n}_{i}.png', f'{OUT}/concrete/')
        for i in (1, 2, 3): shutil.copy(f'{SRC}/concrete/{n}_cracked{i}.png', f'{OUT}/concrete/')
    for i in range(1, 7): shutil.copy(f'{SRC}/drift/drift{i}.png', f'{OUT}/sand/')
    for n in json.load(open(f'{SRC}/pieces/pieces.json')):
        if n.startswith(('crater', 'scorch')): shutil.copy(f'{SRC}/pieces/{n}.png', f'{OUT}/marks/')
    shutil.copy(f'{SRC}/spice/spice_tint.png', f'{OUT}/spice/')
    for i in (1, 2, 3): shutil.copy(f'{SRC}/sand/patch_{i}x{i}.png', f'{OUT}/sand/')
    for h in 'kiv':
        for i in (1, 2, 3): shutil.copy(f'{SRC}/concrete/slab_{"dark" if h == "k" else "tan"}_{i}x{i}.png', f'{OUT}/icons/{h}_slab{i}.png')


def props():
    """Wrecks and bones on the map: picture, shadow, footprint and the strips the picture covers."""
    cat, path = {}, f'{SRC}/props'; os.makedirs(f'{OUT}/props', exist_ok=True)
    if not os.path.exists(path + '/props.json'): return cat
    d = json.load(open(path + '/props.json'))
    for n, p in d.get('props', d).items():
        if not isinstance(p, dict) or 'foot' not in p: continue
        e = dict(foot=p['foot'], blocks=p['blocks'], ground=p.get('ground', 'both'), picture=dict(file=n, at=p['at'])); shutil.copy(f"{path}/{p['file']}", f'{OUT}/props/{n}.png')
        if p.get('shadow'):
            sh = np.asarray(Image.open(f"{path}/{p['shadow']}").convert('L')).astype(float); Image.fromarray(np.dstack([np.full(sh.shape, v) for v in (24, 10, 10)] + [sh * .5]).astype(np.uint8), 'RGBA').save(f'{OUT}/props/{n}_shadow.png'); e['shadow'] = dict(file=n + '_shadow', at=p['shadow_at'])
        a = np.asarray(Image.open(f"{path}/{p['file']}").convert('RGBA'))[..., 3] > 110; strips = []; step = CELL * 2
        for y in range(0, a.shape[0], step):
            c = np.nonzero(a[y:y + step].any(0))[0]
            if len(c): strips.append([(int(c[0]) - p['at'][0]) / 2, (y - p['at'][1]) / 2, (int(c[-1] - c[0]) + 1) / 2, CELL])
        e['strips'] = strips; cat[n] = e
    return cat


def effects():
    e = json.load(open(f'{SRC}/effects/effects.json')); o = {}
    for n, d in e['effects'].items():
        shutil.copy(f"{SRC}/effects/{d['sheet']}", f'{OUT}/effects/{n}.png')
        o[n] = dict(size=d['frame'], cols=d['columns'], frames=d['frames'], fps=d['fps'], anchor=d['anchor'], scale=d.get('draw', e['scale']), add=d.get('add', False), **({'facings': d['facings']} if 'facings' in d else {}))
    return o


def aircraft(h, n):
    """Aircraft from art-source/final/<house>/vehicles: the box is that of the body, the shadow is moved by the game."""
    path = f'{SRC}/final/{HOUSES[h]}/vehicles/{n}'; d = json.load(open(path + '.json')); W, H = d['frame']; ax, ay = d['anchor']; size = .45
    def cut(f):
        im = Image.open(f); cols = im.width // W; a = np.asarray(im.convert('RGBA')) if im.mode != 'L' else np.dstack([np.zeros((*im.size[::-1], 3), np.uint8), np.asarray(im)])
        return a.reshape(-1, H, cols, W, 4).swapaxes(1, 2).reshape(-1, H, W, 4)
    names = dict(body='_hull', body_shadow='_hull_shadow', loaded='_loaded', loaded_shadow='_loaded_shadow', glow='_glow') | {f'w{i}{t}': f'_w{i}{t}' for i in range(6) for t in ('', '_shadow')}      # w0 to w5: wings from high to low, then folded
    o = dict(scale=size, facings=d.get('facings', 32), sheets={}); body = None
    for k, tail in names.items():
        f = path + tail + '.png'
        if not os.path.exists(f) and k == 'body_shadow': f = path + '_shadow.png'
        if not os.path.exists(f): continue
        a = cut(f)
        if not a[..., 3].any(): continue          # no lamps on this one
        if k == 'body' or k in ('w0', 'w1', 'w2', 'w3', 'w4', 'w5'): body = a if body is None else np.maximum(body, a)      # for the box
        z = 1
        if 'shadow' in k:
            fh, fw = a.shape[1] // 2, a.shape[2] // 2; g = a[:, :fh * 2, :fw * 2].astype(np.uint16); z = 2
            a = ((g[:, ::2, ::2] + g[:, 1::2, ::2] + g[:, ::2, 1::2] + g[:, 1::2, 1::2] + 2) // 4).astype(np.uint8)
        m = pack(a, bbox(a), 8, f'{OUT}/units/{h}_{n}_{k}.png'); m['offset'] = [m['corner'][0] * z - ax, m['corner'][1] * z - ay]; del m['corner']; m['zoom'] = z; o['sheets'][k] = m
    x0, y0, x1, y1 = bbox(body); hw = max(ax - x0, x1 - ax)
    o['box'] = [round(float(v) * size, 1) for v in (-hw, y0 - ay, 2 * hw, y1 - y0)]
    if 'hang' in d: o['hang'] = d['hang']
    if 'rotor' in d:                              # wheels that turn below the holes of the hull
        r = d['rotor']; shutil.copy(f"{os.path.dirname(path)}/{r['sheet']}", f'{OUT}/units/{h}_{n}_rotor.png')
        o['rotor'] = dict(size=r['frame'], cols=r['columns'], frames=r['frames'], fps=r['fps'], anchor=r['anchor']); o['rotors'] = [[[px - ax, py - ay] for px, py in f] for f in d['rotors']]
    if 'muzzle' in d: o['muzzle'] = [[[px - ax, py - ay] for px, py in (m if isinstance(m[0], list) else [m])] for m in d['muzzle']]
    shutil.copy(path + '_icon.png', f'{OUT}/icons/{h}_{n}.png')
    return f'{h}_{n}', o


def fleet():
    """Every aircraft that has been drawn."""
    return dict(aircraft(h, n) for h in HOUSES for n in ('carryall', 'ornithopter') if os.path.exists(f'{SRC}/final/{HOUSES[h]}/vehicles/{n}.json'))


def some_buildings(names):
    path = ROOT + '/game/data/art.json'; cat = json.load(open(path))
    for h in HOUSES:
        for n in names:
            if n not in json.load(open(f'{SRC}/final/{HOUSES[h]}/buildings.json'))['buildings']: print('missing', h, n); continue
            k, d = final_building(h, n, f'{SRC}/final/{HOUSES[h]}'); cat['buildings'][k] = d; print(k, len(d['mask']), d['origin'], d.get('pads'), 'unfold' in d)
    json.dump(cat, open(path, 'w'), indent=0)


def some_units(names):
    path = ROOT + '/game/data/art.json'; cat = json.load(open(path))
    cat['effects'] |= effects()
    for n in names:
        k, d = unit((SPECIALS[n], n)); cat['units'][k] = d; print(k, d['box'], {p: (s['size'], s['cols']) for p, s in d['sheets'].items()})
    json.dump(cat, open(path, 'w'), indent=0)


def main():
    if sys.argv[1:2] == ['units']: return some_units(sys.argv[2:])
    if sys.argv[1:2] == ['buildings']: return some_buildings(sys.argv[2:])
    if sys.argv[1:2] == ['aircraft']:
        path = ROOT + '/game/data/art.json'; cat = json.load(open(path)); cat['aircraft'] = fleet(); print({k: (d['box'], {p: s['size'] for p, s in d['sheets'].items()}) for k, d in cat['aircraft'].items()})
        return json.dump(cat, open(path, 'w'), indent=0)
    for d in ('buildings', 'units', 'icons', 'effects'): os.makedirs(f'{OUT}/{d}', exist_ok=True)
    concrete()
    with Pool(4) as p:
        b = p.map_async(building, [(h, n) for h in HOUSES for n in [*BUILDINGS, *LATER] if n in BUILDINGS or n in json.load(open(f'{SRC}/final/{HOUSES[h]}/buildings.json'))['buildings']]); u = p.map_async(unit, [(h, n) for h in HOUSES for n in [*VEHICLES, *SOLDIERS] if h + n not in DROPPED] + [(h, n) for n, h in SPECIALS.items() if os.path.exists(f'{SRC}/final/{HOUSES[h]}/vehicles/{n}.json')])
        cat = dict(buildings=dict(b.get()), units=dict(u.get()), effects={}, spires={})
    cat['effects'] |= effects()
    s = json.load(open(f'{SRC}/smoke/smoke.json')); shutil.copy(f'{SRC}/smoke/smoke.png', f'{OUT}/anim/smoke.png')
    cat['smoke'] = dict(size=s['frame'], cols=s['columns'], frames=s['frames'], fps=s['fps'], anchor=s['anchor'])
    w = json.load(open(f'{SRC}/worm/worm.json')); (fw, fh), (ax, ay) = w['frame'], w['anchor']
    for n in ('worm_strike', 'worm_strike_shadow', 'worm_hole'): shutil.copy(f'{SRC}/worm/{n}.png', f'{OUT}/effects/')
    cat['effects']['worm_strike'] = dict(size=[fw, fh], cols=w['columns'], frames=w['frames'], fps=w['fps'], scale=w['scale'], offset=[-ax, -ay])
    cat['effects']['worm_hole'] = dict(size=w['hole']['frame'])
    pieces = json.load(open(f'{SRC}/pieces/pieces.json'))
    for i in (1, 2, 3, 4):
        shutil.copy(f'{SRC}/pieces/spire{i}.png', f'{OUT}/effects/'); cat['spires'][str(i)] = pieces[f'spire{i}']
    cat['aircraft'] = fleet(); cat['props'] = props(); cat['panel'] = {}; os.makedirs(f'{OUT}/panel', exist_ok=True)
    for h, name in HOUSES.items():
        cat['panel'][h] = json.load(open(f'{SRC}/panel/{name}/panel.json'))['colors']
        for f in os.listdir(f'{SRC}/panel/{name}'):
            if f.endswith('.png'): shutil.copy(f'{SRC}/panel/{name}/{f}', f'{OUT}/panel/{h}_{f}')
    json.dump(cat, open(ROOT + '/game/data/art.json', 'w'), indent=0)
    for k in ('t', 'k'):
        for n, d in cat['units'].items():
            if n[0] == k: print(n, d['box'])


if __name__ == '__main__': main()
