"""Writers for the container formats the engine reads."""
import base64, struct, zlib
import numpy as np
from PIL import Image

def pal(colors):
    b=bytearray()
    for i in range(256):
        c=colors[i] if i<len(colors) else (0,0,0); b+=bytes(min(63,int(v)>>2) for v in c)
    return bytes(b)

def csf(strings,lang=0):
    o=bytearray(struct.pack('<4sIIIII',b' FSC',3,len(strings),len(strings),0,lang))
    for k,v in strings.items():
        k=k.encode(); e=v.encode('utf-16-le'); o+=b' LBL'+struct.pack('<II',1,len(k))+k+b' RTS'+struct.pack('<I',len(e)//2)+bytes(x^255 for x in e)
    return bytes(o)

def mix_id(name):
    n=name.upper().encode('latin1'); l=len(n); a=l//4
    if l&3: n+=bytes([l-(a<<2)]); n+=bytes([n[a<<2]])*(3-(l&3))
    v=zlib.crc32(n)&0xffffffff; return v-(1<<32) if v>>31 else v

def mix(files):
    ents=sorted((mix_id(k),v) for k,v in files.items()); body=b''.join(v for _,v in ents); o=0; h=struct.pack('<IHI',0,len(ents),len(body))
    for i,v in ents: h+=struct.pack('<iII',i,o,len(v)); o+=len(v)
    return h+body

def shp(frames,w,h):
    """Uncompressed SHP(TS): frames are (h,w) uint8 index arrays."""
    n=len(frames); off=8+24*n; hd=struct.pack('<HHHH',0,w,h,n); body=b''
    for f in frames:
        ys,xs=np.nonzero(f)
        if len(ys)==0: hd+=struct.pack('<HHHHIIII',0,0,0,0,0,0,0,0); continue
        y0,y1,x0,x1=ys.min(),ys.max()+1,xs.min(),xs.max()+1; c=f[y0:y1,x0:x1]
        hd+=struct.pack('<HHHHIIII',x0,y0,x1-x0,y1-y0,1,0,0,off+len(body)); body+=c.astype(np.uint8).tobytes(); body+=b'\0'*(-len(body)%8)
    return hd+body

def tmp(terrain,rgb,index,ramp=0,height=0):
    """One 60x30 cell."""
    rows=[4*(i+1) for i in range(15)]+[4*(14-i) for i in range(14)]
    d=bytes([index])*900+b''.join(bytes([70-y])*r for y,r in enumerate(rows))   # depth: each row lies one step nearer; the flat ground stays well behind everything that stands on it
    cell=struct.pack('<iiIIIiiIII',0,0,0,52+900,0,0,0,0,0,2)+bytes([height,terrain,ramp,*rgb,*rgb,0,0,0])
    return struct.pack('<IIII',1,1,60,30)+struct.pack('<I',20)+cell+d

def _blocks(data,enc):
    p=b''
    for s in range(0,len(data),8192):
        b=data[s:s+8192]; e=enc(b); p+=struct.pack('<HH',len(e),len(b))+e
    t=base64.b64encode(p).decode(); return '\n'.join(f'{i//70+1}={t[i:i+70]}' for i in range(0,len(t),70))+'\n'
def lzo(data):
    def e(b):
        n=len(b)
        if n<=238: h=bytes([17+n])
        else: z,t=divmod(n-19,255); h=b'\0'*(z+1)+bytes([t+1])
        return h+b+b'\x11\0\0'
    return _blocks(data,e)
def lcw(data):
    def e(b):
        o=bytearray(); i=0
        while i<len(b):
            j=i+1
            while j<len(b) and b[j]==b[i]: j+=1
            if j-i>=4: o+=b'\xfe'+struct.pack('<H',j-i)+b[i:i+1]; i=j
            else: j=min(i+63,len(b)); o.append(0x80|(j-i)); o+=b[i:j]; i=j
        return bytes(o)+b'\x80'
    return _blocks(data,e)

def apng(frames,path):
    """RGBA uint8 frames, one animation frame each, whole canvas."""
    ims=[Image.fromarray(f,'RGBA') for f in frames]
    if len(ims)==1: ims[0].save(path,optimize=True); return
    import io
    h,w=frames[0].shape[:2]
    def ch(t,d): return struct.pack('>I',len(d))+t+d+struct.pack('>I',zlib.crc32(t+d))
    out=b'\x89PNG\r\n\x1a\n'+ch(b'IHDR',struct.pack('>IIBBBBB',w,h,8,6,0,0,0))+ch(b'acTL',struct.pack('>II',len(ims),0)); seq=0
    for i,im in enumerate(ims):
        b=io.BytesIO(); im.save(b,'PNG',compress_level=9); r=b.getvalue(); p=8; z=b''
        while p<len(r):
            l,=struct.unpack('>I',r[p:p+4])
            if r[p+4:p+8]==b'IDAT': z+=r[p+8:p+8+l]
            p+=12+l
        out+=ch(b'fcTL',struct.pack('>IIIIIHHBB',seq,w,h,0,0,1,10,1,0)); seq+=1
        if i==0: out+=ch(b'IDAT',z)
        else: out+=ch(b'fdAT',struct.pack('>I',seq)+z); seq+=1
    open(path,'wb').write(out+ch(b'IEND',b''))
