"""Gives new ground pieces and unfold sheets the import settings of the others (compressed with loss, or the game grows too large)."""
import glob, os, re
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
for f in glob.glob('game/art/ground/*/g*.webp.import') + glob.glob('game/art/unfold/*.import'):
    s = open(f).read(); t = re.sub(r'compress/lossy_quality=\S+', 'compress/lossy_quality=0.92', re.sub(r'compress/mode=\d', 'compress/mode=1', s)); t = re.sub(r'mipmaps/generate=\w+', 'mipmaps/generate=true', t)
    if s != t: open(f, 'w').write(t)
