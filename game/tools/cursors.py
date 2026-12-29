"""The mouse pointers: one 517-frame picture in the engine's frame order."""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw
W,H=55,43; K=6; INK=(26,14,16,255); G=(126,232,110,255); R=(240,72,44,255); O=(255,190,84,255); B=(110,214,240,255); X=(150,140,136,255)
def canvas(): im=Image.new('RGBA',(W*K,H*K)); return im,ImageDraw.Draw(im)
def poly(d,p,c,w=1.6): p=[(x*K,y*K) for x,y in p]; d.line(p+[p[0],p[1]],fill=INK,width=int(w*2*K),joint='curve'); d.polygon(p,fill=c)
def line(d,p,c,w=2): p=[(x*K,y*K) for x,y in p]; d.line(p,fill=INK,width=int((w+2.2)*K),joint='curve'); d.line(p,fill=c,width=int(w*K),joint='curve')
def ring(d,x,y,r,c,w=2): d.ellipse([(x-r-1.1)*K,(y-r-1.1)*K,(x+r+1.1)*K,(y+r+1.1)*K],outline=INK,width=int((w+2.2)*K)); d.ellipse([(x-r)*K,(y-r)*K,(x+r)*K,(y+r)*K],outline=c,width=int(w*K))
def arrow(d,x,y,a,s,c): ca,sa=math.cos(a),math.sin(a); poly(d,[(x+(px*ca-py*sa)*s,y+(px*sa+py*ca)*s) for px,py in((0,0),(-9,-7),(-9,-3),(-17,-3),(-17,3),(-9,3),(-9,7))],c)
CX,CY=W/2,H/2
def pointer(s=1,c=(250,226,176,255)): im,d=canvas(); poly(d,[(x*s+1.5,y*s+1.5) for x,y in((0,0),(0,19),(4.6,15),(8,23),(11.6,21.4),(8.3,14),(14,13.6))],c,1.3); return im
def select(t): im,d=canvas(); q=11+2.2*math.cos(t*2*math.pi); [line(d,[(CX+sx*q,CY+sy*(q*.8-5)),(CX+sx*q,CY+sy*q*.8),(CX+sx*(q-6),CY+sy*q*.8)],G) for sx in(-1,1) for sy in(-1,1)]; return im
def move(t,c=G,s=1): im,d=canvas(); q=(5+6*(1-t))*s; [poly(d,[(CX+math.cos(a)*q,CY+math.sin(a)*q*.75),(CX+math.cos(a-.42)*(q+8*s),CY+math.sin(a-.42)*(q+8*s)*.75),(CX+math.cos(a+.42)*(q+8*s),CY+math.sin(a+.42)*(q+8*s)*.75)],c,1.2) for a in(math.pi/4+i*math.pi/2 for i in range(4))]; return im
def no(s=1): im,d=canvas(); ring(d,CX,CY,9*s,R,2.6); line(d,[(CX-6*s,CY-6*s),(CX+6*s,CY+6*s)],R,2.6); return im
def attack(t,c=R,s=1): im,d=canvas(); q=(8.5+1.6*math.cos(t*2*math.pi))*s; ring(d,CX,CY,q,c); [line(d,[(CX+math.cos(a)*(q-3*s),CY+math.sin(a)*(q-3*s)),(CX+math.cos(a)*(q+4*s),CY+math.sin(a)*(q+4*s))],c) for a in(0,math.pi/2,math.pi,-math.pi/2)]; return im
def badge(kind,t,c=O):
    im,d=canvas(); y=CY+1.5*math.sin(t*2*math.pi)
    if kind=='enter': arrow(d,CX,y+7,math.pi/2,.95,G); line(d,[(CX-10,CY+4),(CX-10,CY+12),(CX+10,CY+12),(CX+10,CY+4)],G)
    if kind=='deploy': [arrow(d,CX+math.cos(a)*(13+2*math.sin(t*6.28)),CY+math.sin(a)*(11+2*math.sin(t*6.28)),a,.5,O) for a in(0,math.pi/2,math.pi,-math.pi/2)]; poly(d,[(CX-3,CY),(CX,CY-3),(CX+3,CY),(CX,CY+3)],O)
    if kind=='sell': ring(d,CX,CY,10,O); line(d,[(CX+4,CY-5),(CX-4,CY-5),(CX-4,CY),(CX+4,CY),(CX+4,CY+5),(CX-4,CY+5)],O,2); line(d,[(CX,CY-8),(CX,CY+8)],O,1.4)
    if kind=='repair': a=.5*math.sin(t*6.28); r=lambda x,yy:(CX+x*math.cos(a)-yy*math.sin(a),CY+x*math.sin(a)+yy*math.cos(a)); poly(d,[r(*p) for p in((-10,9),(2,-3),(1,-8),(5,-11),(6,-7),(9,-6),(11,-9),(11,-3),(7,1),(4,0),(-8,12))],O)
    if kind=='guard': poly(d,[(CX,CY-11),(CX+9,CY-7),(CX+8,CY+3),(CX,CY+11),(CX-8,CY+3),(CX-9,CY-7)],B)
    if kind=='power': poly(d,[(CX+3,CY-12),(CX-7,CY+2),(CX-1,CY+2),(CX-3,CY+12),(CX+7,CY-3),(CX+1,CY-3)],O)
    if kind=='star': r=11+1.5*math.sin(t*6.28); poly(d,[(CX+(r if i%2==0 else r*.45)*math.sin(i*math.pi/5),CY-(r if i%2==0 else r*.45)*math.cos(i*math.pi/5)) for i in range(10)],c)
    if kind=='beacon': ring(d,CX,CY,4+7*t,B); line(d,[(CX,CY),(CX,CY-13)],B); poly(d,[(CX,CY-14),(CX+9,CY-10),(CX,CY-6)],B)
    return im
def frames():
    f=[None]*517
    def put(a,n,fn): 
        for i in range(n): f[a+i]=fn(i/n)
    f[0]=pointer(); f[1]=pointer(.7)
    HOT=[(W/2,1.5),(W-1.5,1.5),(W-1.5,H/2),(W-1.5,H-1.5),(W/2,H-1.5),(1.5,H-1.5),(1.5,H/2),(1.5,1.5)]
    for i,(x,y) in enumerate(HOT):
        a=math.radians(-90+45*i)
        for b,c in((2,G),(10,X)): im,d=canvas(); arrow(d,x,y,a,.95,c); f[b+i]=im
        im,d=canvas(); arrow(d,CX+math.cos(a)*14,CY+math.sin(a)*14,a,.95,G); f[386+i]=im
    f[385]=move(.5); put(18,13,select); put(31,10,move); f[41]=no(); put(42,10,lambda t:move(t,G,.65)); f[52]=no(.65); put(53,5,attack); put(58,5,lambda t:attack(t,O)); put(63,5,lambda t:attack(t,R,.65)); put(68,5,lambda t:badge('guard',t)); put(73,5,lambda t:badge('guard',t))
    put(78,10,lambda t:badge('deploy',t)); put(89,10,lambda t:badge('enter',t)); f[99]=no(); put(100,10,lambda t:badge('enter',t)); put(110,9,lambda t:badge('deploy',t)); f[119]=no(); put(129,20,lambda t:badge('sell',t)); f[149]=no(); put(150,40,lambda t:badge('repair',t*2%1)); f[190]=no(); put(239,10,lambda t:badge('deploy',t))
    put(339,6,lambda t:badge('power',t)); f[384]=no(); put(404,9,lambda t:attack(t,O)); f[431]=no(); put(435,15,lambda t:badge('beacon',t)); put(460,10,lambda t:no())
    s=[badge('star',i/5) for i in range(5)]
    return [np.asarray((x or s[i%5]).resize((W*2,H*2),Image.LANCZOS)) for i,x in enumerate(f)]
