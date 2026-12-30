"""Art, sound, music, AI and mode INIs."""
from rules import sec,lst,HOUSES,SPIRES,NAMES,HL,BUILD,per
import json, os, glob, hud
HERE=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
def art():
    sp={}
    for m in sorted(glob.glob(os.path.join(HERE,'art','sprites','sprites*.json'))): sp.update(json.load(open(m)))
    def pic(n): 
        a=sp[n]; return dict(Picture=n.lower()+'.png',PictureSize=f'{a[0]},{a[1]}')   # a missing picture must stop the build, or the thing is invisible in the game
    s=''
    F=dict(DYARD='3x3',DPOWER='2x2',DREF='4x3',DBARR='3x2',DRADAR='2x2',DWORKS='4x3',DGUN='1x1',DROCK='1x1')
    H=dict(DYARD=3,DPOWER=4,DREF=5,DBARR=3,DRADAR=4,DWORKS=4,DGUN=2,DROCK=2)
    for n,f in [(h+k[1:],v) for h in HL for k,v in F.items()]:
        k=dict(Foundation=f,Height=H['D'+n[1:]],Buildup=n.lower()+'mk',CameoPicture=n.lower()+'icon.png',Remapable='yes',NewTheater='no',Theater='no',DemandLoadBuildup='yes',FreeBuildup='yes',CanHideThings='yes',CanBeHidden='yes',OccupyHeight=H['D'+n[1:]])
        k.update(pic(n))
        if n[1:]=='REF': k.update(QueueingCell='4,1',DockingOffset0='128,0,0')
        if n[1:] in('GUN','ROCK'): k.update(PrimaryFireFLH='170,0,110')
        s+=sec(n,**k)
    for n in [h+k for h in HL for k in('MCV','HAUL','RAID','TANK','SALVO')]:
        k=dict(Voxel='no',Remapable='yes',CameoPicture=n.lower()+'icon.png',WalkFrames='1',FiringFrames='0',StandingFrames='0',Facings='32',Shadow='yes'); k.update(pic(n))
        k.update(PrimaryFireFLH=dict(TANK='190,0,95',RAID='90,0,85',SALVO='60,0,130').get(n[1:],'0,0,100'))
        s+=sec(n,**k)
    for n in [h+k for h in HL for k in('TROOP','LANCE')]:
        k=dict(Voxel='no',Remapable='yes',CameoPicture=n.lower()+'icon.png',Sequence='FootSequence',Crawls='no',FireUp='2',PrimaryFireFLH='60,0,75'); k.update(pic(n)); s+=sec(n,**k)
    # 8 facings: 0 stand, 8.. walk 6 each, 56.. fire 2 each, 72 die 6
    s+=sec('FootSequence',Ready='0,1,1',Guard='0,1,1',Prone='0,1,1',Walk='8,6,6',FireUp='56,2,2',Down='0,1,1',Crawl='8,6,6',Up='0,1,1',FireProne='56,2,2',Idle1='0,1,1',Idle2='0,1,1',Die1='72,6,0',Die2='72,6,0',Die3='72,6,0',Die4='72,6,0',Die5='72,6,0',Cheer='0,1,1',Panic='8,6,6',Paradrop='0,1,1')
    for n in BUILD: s+=sec(n+'MK',NewTheater='no',Theater='no',Normalized='yes',Shadow='yes',**pic(n+'MK'))
    for n in SPIRES: s+=sec(n,Foundation='1x1',Theater='no',**pic(n))
    for n,k in dict(BOOMS=dict(Rate='450',ZAdjust='-90',Report='BoomSmall'),BOOML=dict(Rate='450',ZAdjust='-90',Report='BoomLarge'),PUFF=dict(Rate='450',ZAdjust='-90'),DUST=dict(Rate='450'),SMOKE=dict(Rate='225',ZAdjust='-90'),FLASH=dict(Rate='900')).items():
        a=sp.get(n); s+=sec(n,Normalized='yes',Translucent='no',Layer='ground' if n!='SMOKE' else 'top',LoopCount='1',Start='0',End=a[2] if a else 1,**k,**pic(n))
    s+=sec('MOUSE',PictureSize='55,43')
    for n,v in hud.SIZES.items(): s+=sec(n.upper(),PictureSize=v)
    s+=sec('SHELL',Rotates='no',**pic('SHELL'))+sec('ROCKET',Rotates='yes',**pic('ROCKET'))
    for i in range(12): s+=sec(f'TIB{i+1:02d}',Theater='no',**({'Picture':f'ember{i%4+1}.png','PictureSize':f'{sp["EMBER1"][0]},{sp["EMBER1"][1]}'} if 'EMBER1' in sp else {}))
    return s
def ai():
    """Attack teams for the computer players: per house a scout raid, an infantry push, a mixed column and a siege group."""
    T=dict(SCOUT=[(3,'RAID')],PUSH=[(5,'TROOP'),(2,'LANCE')],COLUMN=[(3,'TANK'),(4,'TROOP')],SIEGE=[(4,'TANK'),(2,'SALVO')],GUARD=[(2,'TANK'),(2,'LANCE')])
    W=dict(SCOUT=40,PUSH=50,COLUMN=60,SIEGE=50,GUARD=30); G=lambda n: f'0{n:07X}-G'; tf=sc=tt=tr=''; k=0; L1=L2=L3=''
    S=dict(HUNT=[(0,'2'),(0,'1')],BASE=[(0,'7'),(0,'1')],HOLD=[(5,'60')])
    use=dict(SCOUT='HUNT',PUSH='BASE',COLUMN='BASE',SIEGE='BASE',GUARD='HOLD'); sid={n:G(0x900+i) for i,n in enumerate(S)}
    for i,(n,a) in enumerate(S.items()): L2+=f'{i}={sid[n]}\n'; sc+=sec(sid[n],Name=n,**{str(j):f'{x},{y}' for j,(x,y) in enumerate(a)})
    for hi,h in enumerate(HL):
        for n,m in T.items():
            f,t,g=G(0x100+k),G(0x300+k),G(0x500+k); L1+=f'{k}={f}\n'; L3+=f'{k}={t}\n'; own=HOUSES[hi][0]
            tf+=sec(f,Name=f'{own} {n}',**{str(j):f'{c},{h}{u}' for j,(c,u) in enumerate(m)},Group='-1')
            tt+=sec(t,Name=f'{own} {n}',Script=sid[use[n]],TaskForce=f,House='<none>',VeteranLevel='1',Max='2',Priority='5',TechLevel='0',Group='-1',Full='no',Loadable='no',Annoyance='no',GuardSlower='no',Recruiter='no',Autocreate='yes',Prebuild='no',Reinforce='no',Droppod='no',UseTransportOrigin='no',Whiner='no',LooseRecruit='no',Aggressive='yes' if n!='GUARD' else 'no',Suicide='no',OnTransOnly='no',AvoidThreats='no',IonImmune='no',TransportsReturnOnUnload='no',AreTeamMembersRecruitable='yes',IsBaseDefense='yes' if n=='GUARD' else 'no',OnlyTargetHouseEnemy='no',Waypoint='A',MindControlDecision='0')
            need=h+('BARR' if n=='PUSH' else 'WORKS'); base=1 if n=='GUARD' else 0
            tr+=f'{g}={own} {n},{t},{own},1,1,{need},{"01000000"+"03000000"+"0"*48},{W[n]}.000000,10.000000,{W[n]+20}.000000,1,0,{[1,2,3,1][hi]},{base},<none>,1,1,1\n'; k+=1
    return f'[TaskForces]\n{L1}\n{tf}[ScriptTypes]\n{L2}\n{sc}[TeamTypes]\n{L3}\n{tt}[AITriggerTypes]\n{tr}'
SOUNDS=['MenuClick','BuildingSlam','CreditUp','CreditDown','BoomSmall','BoomLarge','ShotRifle','ShotCannon','ShotRocket','InfDie','TankMove','AckSelect','AckMove']
def sound():
    s=lst('SoundList',SOUNDS,1)+sec('Defaults',Limit='3',Range='12',Volume='70',Type='screen')
    for n in SOUNDS: s+=sec(n,Sounds=n.lower(),Volume={'TankMove':'25','CreditUp':'25','CreditDown':'25'}.get(n,'70'),Limit='4',Type='global' if n[:4] in('Menu','Cred','Ack') or n.startswith('Ack') else 'screen',Range='14')
    return s
def eva(): return '[DialogList]\n'
def theme(): return '[Themes]\n1=MARCH\n2=INTRO\n\n'+sec('INTRO',Name='THEME:Intro',Sound='riftmenu',Normal='no',Repeat='yes')+sec('MARCH',Name='THEME:March',Sound='riftgame',Normal='yes',Repeat='yes')
def modes(): return '[Battle]\n1=GUI:Battle,STT:ModeBattle,MPBattleMD.ini,standard,false\n\n[FreeForAll]\n2=GUI:FreeForAll,STT:ModeFreeForAll,MPFFAMD.ini,standard,false\n'
