"""Every Sunrift sound and both music loops, synthesised from scratch. Usage: sounds.py OUT"""
import numpy as np, wave, sys, os
from scipy.signal import butter, lfilter
SR=22050; r=np.random.default_rng(7)
t_=lambda s: np.arange(int(SR*s))/SR
def lp(x,f): b,a=butter(2,min(f,SR*.45)/(SR/2)); return lfilter(b,a,x)
def hp(x,f): b,a=butter(2,f/(SR/2),'high'); return lfilter(b,a,x)
def save(out,n,x,g=.85,st=False):
    x=x/np.abs(x).max()*g; d=(x*32767).astype('<i2')
    with wave.open(f'{out}/{n}.wav','wb') as w: w.setnchannels(2 if st else 1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(d.tobytes())
def boom(s,f0,lo,c): t=t_(s); return lp(r.normal(size=len(t)),lo)*np.exp(-t*c)*2+np.sin(2*np.pi*(f0*t-f0*.35*t*t/s))*np.exp(-t*c*.8)*1.1
def tone(s,fs,c): t=t_(s); return sum(np.sin(2*np.pi*f*t)*np.exp(-t*c) for f in fs)
def effects(o):
    save(o,'menuclick',tone(.07,(900,1800),60)); save(o,'creditup',tone(.04,(1500,),90),.4); save(o,'creditdown',tone(.04,(1000,),90),.4)
    save(o,'buildingslam',boom(.7,70,900,7)); save(o,'boomsmall',boom(.7,95,1600,7)); save(o,'boomlarge',boom(1.7,55,900,3)); save(o,'shotcannon',boom(.55,130,2600,11))
    t=t_(.32); g=sum(np.where((t>=k*.085)&(t<k*.085+.08),np.exp(-(t-k*.085)*70),0) for k in range(3)); save(o,'shotrifle',hp(r.normal(size=len(t)),700)*g)
    t=t_(.9); save(o,'shotrocket',lp(r.normal(size=len(t)),3200)*np.exp(-t*3.2)*(1-np.exp(-t*40))); t=t_(.35); save(o,'infdie',np.sin(2*np.pi*(260*t-260*t*t))*np.exp(-t*8)+.4*lp(r.normal(size=len(t)),900)*np.exp(-t*14),.6)
    t=t_(.8); save(o,'tankmove',lp(np.sign(np.sin(2*np.pi*46*t))+.6*r.normal(size=len(t)),420)*np.hanning(len(t)),.6)
    save(o,'ackselect',np.concatenate([tone(.07,(660,),25),tone(.10,(880,),25)]),.5); save(o,'ackmove',np.concatenate([tone(.07,(880,),25),tone(.10,(590,),25)]),.5)
SC=[0,1,4,5,7,8,11]   # double-harmonic scale, original tunes made by a seeded walk
def note(k,b=146.8): return b*2**((SC[k%7]+12*(k//7))/12)
def pluck(f,s,br=.5):
    n=int(SR/f); b=r.uniform(-1,1,n); N=int(SR*s); o=np.empty(N)
    for i in range(0,N,n): o[i:i+n]=b[:min(n,N-i)]; b=.996*((1-br*.5)*b+br*.5*np.roll(b,1))
    return o
def music(o,n,bpm,bars,seed,drums):
    q=np.random.default_rng(seed); st=60/bpm/2; N=int(SR*st*8*bars); L=np.zeros(N+SR*4); R=np.zeros(N+SR*4); t=np.arange(len(L))/SR
    def put(x,at,pan,g): i=int(at*SR); L[i:i+len(x)]+=x[:len(L)-i]*g*(1-pan); R[i:i+len(x)]+=x[:len(R)-i]*g*pan
    k=4; mot=[(q.choice(8,q.integers(4,6),replace=False)) for _ in range(4)]
    for b in range(bars):
        root=[0,0,1,0,3,3,1,0][b%8]; T=b*8*st; s=st*8+1.0; tt=t_(s); e=np.clip(tt/1.2,0,1)*np.clip((s-tt)/1.0,0,1)
        for d,a in((root-7,.16),(root,.09),(root+4,.07)): f=note(d+7)/2; put(lp(sum(np.sin(2*np.pi*f*h*tt*(1+.0015*j))/h for h in(1,2,3) for j in(-1,1)),700)*e,T,.5+.2*(d%2-.5),a)
        if b>=2:
            for p in sorted(mot[(b//2)%4]): k=int(np.clip(k+q.integers(-2,3),0,11)); put(pluck(note(k)*2,1.4,.45),T+p*st,.35+.3*q.random(),.30)
        if drums and b>=4:
            for p,v in((0,1),(3,.6),(4,.8),(6,.55),(7,.4)): put(boom(.35,82,500,12),T+p*st,.5,.22*v)
            for p in range(8): put(hp(q.normal(size=900),5000)*np.exp(-np.arange(900)/160),T+p*st,.62,.035*(1+p%2))
    x=np.stack([L,R],1); x[:len(x)-N]+=x[N:]; x=x[:N]; save(o,n,np.tanh(x*1.4),.7,True)
if __name__=='__main__':
    o=sys.argv[1]; os.makedirs(o,exist_ok=True); effects(o); music(o,'riftmenu',72,16,11,False); music(o,'riftgame',92,40,23,True)
