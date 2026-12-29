from PIL import Image, ImageDraw, ImageFont, ImageFilter
import math
def icon(n):
    k=4; S=n*k; im=Image.new('RGBA',(S,S)); d=ImageDraw.Draw(im); r=S*.22; d.rounded_rectangle((S*.03,S*.03,S*.97,S*.97),r,fill=(38,20,22,255)); d.rounded_rectangle((S*.07,S*.07,S*.93,S*.93),r*.85,fill=(196,92,48,255))
    m=Image.new('L',(S,S)); ImageDraw.Draw(m).rounded_rectangle((S*.07,S*.07,S*.93,S*.93),r*.85,fill=255); L=Image.new('RGBA',(S,S)); e=ImageDraw.Draw(L)
    e.rectangle((0,0,S,S*.58),fill=(240,164,72,255)); c=(S*.5,S*.46)
    for i in range(16):
        a=i*math.pi/8; e.polygon([(c[0]+S*.30*math.cos(a-.09),c[1]+S*.30*math.sin(a-.09)),(c[0]+S*.44*math.cos(a),c[1]+S*.44*math.sin(a)),(c[0]+S*.30*math.cos(a+.09),c[1]+S*.30*math.sin(a+.09))],fill=(255,206,110,255))
    e.ellipse((c[0]-S*.25,c[1]-S*.25,c[0]+S*.25,c[1]+S*.25),fill=(255,236,170,255),outline=(60,28,22,255),width=int(S*.022))
    e.rectangle((S*.40,S*.70,S*.60,S),fill=(60,28,22,255)); e.polygon([(0,S*.60),(S*.22,S*.54),(S*.44,S*.62),(S*.47,S),(0,S)],fill=(196,92,48,255),outline=(60,28,22,255),width=int(S*.02)); e.polygon([(S*.56,S*.60),(S*.80,S*.52),(S,S*.58),(S,S),(S*.53,S)],fill=(170,74,40,255),outline=(60,28,22,255),width=int(S*.02))
    im.paste(L,(0,0),m); return im.resize((n,n),Image.LANCZOS)
import os; B='/home/user/dune-2026/game/art/brand'; os.makedirs(B,exist_ok=True); icon(512).save(B+'/icon.png'); icon(256).save('/tmp/w/vera20k/src/app/vera_icon.png'); icon(256).save(B+'/sunrift.ico',sizes=[(16,16),(24,24),(32,32),(48,48),(64,64),(128,128),(256,256)])
f='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
for n,s in(('title_bar_logo.png',1),('title_bar_logo@2x.png',2)):
    im=Image.new('RGBA',(51*s,22*s)); d=ImageDraw.Draw(im); im.alpha_composite(icon(16*s),(0,3*s)); d.text((18*s,6*s),'Sunrift',font=ImageFont.truetype(f,8*s),fill=(246,223,180,255)); im.save('/tmp/w/vera20k/src/app/'+n)
