from PIL import Image
FR={}
def blank(): return {}
def put(d,x,y,c):
    if 0<=x<24 and 0<=y<24 and not (4<=x<20 and 4<=y<20): d[(x,y)]=c
def rect(d,x0,y0,x1,y1,c):
    for y in range(y0,y1+1):
        for x in range(x0,x1+1): put(d,x,y,c)
def ring(d,inset,c):
    for i in range(inset,24-inset):
        put(d,i,inset,c); put(d,i,23-inset,c); put(d,inset,i,c); put(d,23-inset,i,c)
# EKG
d=blank(); ring(d,1,0x0d3a22); ring(d,2,0x0d3a22); ring(d,3,0x1a5c34)
trace=[(0,2),(1,2),(2,2),(3,2),(4,2),(5,2),(6,1),(7,0),(8,3),(9,2),(10,2),(11,2),(12,2),(13,2),(14,2),(15,1),(16,0),(17,3),(18,2),(19,2),(20,2),(21,2),(22,2),(23,2)]
prev=None
for x,y in trace:
    ys=[y] if prev is None else list(range(min(prev,y),max(prev,y)+1))
    for yy in ys:
        put(d,x,yy,0x4dff7a); put(d,x,23-yy,0x4dff7a)
    prev=y
for y in range(4,20):
    put(d,1,y,0x2bcf5a); put(d,22,y,0x2bcf5a)
put(d,7,0,0xb0ffc0); put(d,16,0,0xb0ffc0)
FR['ekg']=d
# ALEV
d=blank(); ring(d,3,0x7a1a0a)
import math
for x in range(24):
    h=3+((x*7)%5==0)+((x%3)==1)
    for k in range(h):
        y=23-k; c=0xff3a1a if k<1 else (0xff8c1a if k<3 else 0xffd84a)
        put(d,x,y,c)
for y in range(0,24):
    w=2+((y*5)%4==0)
    for k in range(w):
        c=0xff8c1a if k==0 else 0xffd84a
        if y>=8: put(d,k,y,c); put(d,23-k,y,c)
FR['alev']=d
# BULUT
d=blank(); ring(d,3,0x9ad8ff)
import random
random.seed(3)
pts=[(2,2),(7,1),(12,2),(17,1),(21,2),(2,8),(1,13),(2,18),(21,8),(22,13),(21,18),(6,21),(12,22),(17,21),(2,21),(21,21)]
for cx,cy in pts:
    for y in range(cy-2,cy+3):
        for x in range(cx-2,cx+3):
            if (x-cx)**2+(y-cy)**2<=4: put(d,x,y,0xffffff)
    put(d,cx+1,cy+1,0xd8ecff)
FR['bulut']=d
# BUZ
d=blank(); ring(d,0,0x2a7ab8); ring(d,1,0x8ee0ff); ring(d,2,0xd8f6ff); ring(d,3,0x5ab8e8)
for cx,cy in [(2,2),(21,2),(2,21),(21,21),(12,1),(12,22),(1,12),(22,12)]:
    for k in (-2,-1,0,1,2):
        put(d,cx+k,cy,0xffffff); put(d,cx,cy+k,0xffffff)
    put(d,cx,cy,0x8ee0ff)
FR['buz']=d
# KAHVE
d=blank(); ring(d,0,0x3a2010); ring(d,1,0x6a3e1e); ring(d,2,0x6a3e1e); ring(d,3,0x3a2010)
for i,(x,y) in enumerate([(3,1),(9,1),(15,1),(20,1),(1,6),(1,12),(1,18),(21,6),(21,12),(21,18),(4,21),(10,21),(16,21)]):
    put(d,x,y,0xc88a4a); put(d,x+1,y,0xc88a4a); put(d,x,y+1,0xc88a4a); put(d,x+1,y+1,0x3a2010 if i%2 else 0xc88a4a)
FR['kahve']=d
# STETOSKOP (yeniden): iki kulaklık, iki yanda hortum, altta göğüs parçası
d=blank()
T=0x2f9c8c; TD=0x1b5e55; M=0xb8b8c8; MD=0x7a7a92; W=0xffffff
for y in range(4,18):
    put(d,1,y,T); put(d,2,y,TD); put(d,22,y,T); put(d,21,y,TD)
for y in range(1,4):
    put(d,2,y,M); put(d,21,y,M)
put(d,3,1,MD); put(d,20,1,MD); put(d,2,0,W); put(d,21,0,W)
for x in range(2,10): put(d,x,18+min(3,(x-2)//2),T)
for x in range(14,22): put(d,x,18+min(3,(21-x)//2),T)
for x in range(9,15): put(d,x,21,T)
rect(d,10,20,13,23,M); rect(d,11,21,12,22,W); put(d,10,23,MD); put(d,13,23,MD)
FR['stetoskop']=d
def render(name,scale=5):
    d=FR[name]; im=Image.new('RGB',(24*scale,24*scale),(18,18,28)); px=im.load()
    for (x,y),c in d.items():
        col=((c>>16)&255,(c>>8)&255,c&255)
        for a in range(scale):
            for b in range(scale): px[x*scale+a,y*scale+b]=col
    return im
if __name__=='__main__':
    names=list(FR)
    im=Image.new('RGB',(len(names)*125,125),(40,40,50))
    for i,n in enumerate(names): im.paste(render(n),(i*125+2,2))
    im.save('/tmp/art/new_frames.png')
