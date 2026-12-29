"""Builds the complete game data folder from nothing but this repository.  Usage: build_data.py OUT [--art DIR]"""
import os, sys, shutil, json, glob
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import formats as F, rules as R, terrain as T, maps as M, artini, ui, hud
HERE=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
def main():
    out=sys.argv[1]; os.makedirs(out,exist_ok=True); w=lambda n,b: open(os.path.join(out,n),'wb').write(b if isinstance(b,bytes) else b.encode())
    for n in 'cache cachemd cameo cameomd conqmd conquer local localmd mapsmd03 movmd03 multimd ra2 ra2md ntrlmd neutral loadmd load language langmd generic genermd isogen isogenmd thememd theme'.split(): w(n+'.mix',F.mix({'sunrift.txt':n.encode()}))
    w('rulesmd.ini',R.rules()); w('artmd.ini',artini.art()); w('aimd.ini',artini.ai()); w('soundmd.ini',artini.sound()); w('evamd.ini',artini.eva()); w('thememd.ini',artini.theme()); w('mpmodesmd.ini',artini.modes()); w('mpbattlemd.ini','; standard rules\n[MultiplayerDialogSettings]\nAlliesAllowed=yes\n'); w('mpffamd.ini','[MultiplayerDialogSettings]\nAlliesAllowed=no\n')
    w('battlemd.ini','[Battles]\n'); w('missionmd.ini','; none\n'); w('mapselmd.ini','; none\n'); w('uimd.ini','; none\n')
    ini,sets=T.theater_ini(); w('desertmd.ini',ini)
    td=os.path.join(HERE,'art','terrain'); 
    if not os.path.exists(td+'/colors.json'): c=T.build(td); json.dump(c,open(td+'/colors.json','w'))
    c=json.load(open(td+'/colors.json')); mid=[(a+b)//2 for a,b in zip(c['sand'],c['rock'])]
    for f in glob.glob(td+'/*.png'): shutil.copy(f,out)
    for n,f,cnt,_,_ in sets:
        land,rgb,ix=(13,c['rock'],2) if f=='rock' else (14,c['sand'],1) if f=='sand' else (14,mid,3)
        for i in range(cnt): w(f'{f}{i+1:02d}.des',F.tmp(land,[int(v)//4 if False else int(v) for v in rgb],ix))
    for d in ('sprites','ui','sounds','music'):
        for f in glob.glob(os.path.join(HERE,'art',d,'*')): shutil.copy(f,out)
    if 'fast' not in sys.argv: ui.build(w,out)
    hud.build(w,out)
    w('sunrift.json',json.dumps({'data':1}))
    for f,name,n,st,seed in (M.ALL if 'fast' not in sys.argv else []):
        t,info=M.make(name,n,st,seed); w(f,t); print(f,info['cells'],'cells',info['ember'],'ember cells')
    strings={'Name:'+k:v for k,v in R.NAMES.items()}; strings.update({'Name:'+h[0]:h[1] for h in R.HOUSES}); strings.update({'Name:Neutral':'Neutral','Name:Special':'Special'}); strings.update(ui.STRINGS); w('ra2md.csf',F.csf(strings))
if __name__=='__main__': main()
