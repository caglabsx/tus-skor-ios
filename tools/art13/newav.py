import sys; 
from PIL import Image
K=0x0a0a14
def mirror(rows): return [r + r[::-1] for r in rows]
AV={}
# KEDİ (yeniden): turuncu, iri gözlü
AV['kedi']=(0x2a3a5e,{'k':K,'o':0xff9a3c,'d':0xd96d1e,'p':0xf59ab0,'w':0xffffff,'c':0xffe0c0},mirror([
"........",
".kk.....",
".kpk....",
".kppk...",
".kppokkk",
".kooodod",
"kooooooo",
"koowkooo",
"kookkooo",
"kookkooo",
"kppooooc",
"kooookok",
".koooooc",
"..kooooo",
"...kkkkk",
"........"]))
# PANDA (yeniden): yuvarlak, iri parlak gözler
AV['panda']=(0x2e5a3a,{'k':K,'w':0xf4f4f8,'g':0xc8c8d8,'p':0xf59ab0},mirror([
"........",
".kk.....",
"kkkk.kkk",
"kkkkkwww",
".kkwwwww",
".kwwwwww",
"kwwkkkww",
"kwkwkkww",
"kwkkkkww",
"kwwkkwww",
"kppwwwwk",
"kwwwwkwk",
".kwwwwww",
".kgwwwww",
"..kkkkkk",
"........"]))
# KÖPEK
AV['kopek']=(0x3a2a5e,{'k':K,'o':0xe0a060,'c':0xfff0d8,'n':0x3a2018,'p':0xf59ab0},mirror([
"........",
".kk.....",
".kok....",
".kook...",
".koookkk",
".koooooo",
"kooooooo",
"kookoooc",
"kookoocc",
"kocccccc",
"kcccccck",
"kcccccnk",
".kccckcc",
"..kcccck",
"...kkkkk",
"........"]))
# TAVŞAN
AV['tavsan']=(0x5e2a4a,{'k':K,'w':0xf4f4f8,'p':0xffa8c8,'g':0xd8d8e8},mirror([
"..kk....",
"..kpk...",
"..kpk...",
"..kpk...",
"..kpk...",
".kwwkkkk",
"kwwwwwww",
"kwwkkwww",
"kwwkwwww",
"kppwwwww",
"kwwwwwpp",
"kwwwwkwk",
".kwwwwww",
"..kgwwww",
"...kkkkk",
"........"]))
# AHTAPOT
AV['ahtapot']=(0x1e3a6e,{'k':K,'v':0xb06cff,'l':0xd8a8ff,'w':0xffffff,'p':0xff8cc8},mirror([
"........",
"....kkkk",
"...kvvvv",
"..kvvlvv",
".kvvvvvv",
".kvwkvvv",
".kvkkvvv",
".kvvvvvv",
".kpvvvkk",
".kvvvvvv",
"kvvkvvkv",
"kvkvvkvv",
"kvkvkvvk",
".k.kvk.k",
"...k.k..",
"........"]))
# KAHVE
AV['kahve']=(0x4a2e1e,{'k':K,'w':0xfff4e0,'b':0x7a4a28,'s':0xc8c8d8,'p':0xffa8c8},[
"................",
"....s..s..s.....",
".....s..s..s....",
"....s..s..s.....",
"..kkkkkkkkkk....",
"..kbbbbbbbbk....",
"..kwwwwwwwwkkk..",
"..kwkwwwwkwk.k..",
"..kwkwwwwkwk.k..",
"..kpwwkkwwpkkk..",
"..kwwwwwwwwk....",
"...kwwwwwwk.....",
".kkkkkkkkkkkkk..",
".kssssssssssk...",
"..kkkkkkkkkkk...",
"................"])
# KİTAP
AV['kitap']=(0x2a4a3a,{'k':K,'r':0xe84a4a,'d':0xa82a2a,'w':0xfff4e0,'y':0xffd400},[
"................",
"...kkkkkkkkkk...",
"..krrrrrrrrrrk..",
"..kdrrrrrrrrrk..",
"..kdryyyyyyrrk..",
"..kdrrrrrrrrrk..",
"..kdrwkrrrwkrk..",
"..kdrkkrrrkkrk..",
"..kdrrrrrrrrrk..",
"..kdrrkrrrkrrk..",
"..kdrrrkkkrrrk..",
"..kdrrrrrrrrrk..",
"..kdwwwwwwwwwk..",
"..kdkkkkkkkkkk..",
"...kk...........",
"................"])
# MANTAR
AV['mantar']=(0x22382a,{'k':K,'r':0xe83a3a,'w':0xffffff,'c':0xfff0d8,'p':0xffa8c8},mirror([
"........",
".....kkk",
"...kkrrr",
"..krrwwr",
".krrrwwr",
".kwwrrrr",
"kwwwrrrw",
"krrrrrrw",
"kkkkkkkk",
"..kccccc",
"..kckccc",
"..kckccc",
"..kpcccc",
"..kccckc",
"...kcccc",
"....kkkk"]))
# ÖRDEK
AV['ordek']=(0x1e4a6e,{'k':K,'y':0xffd84a,'o':0xff8c2a,'w':0xffffff,'p':0xffa8c8},mirror([
"........",
"....kkkk",
"...kyyyy",
"..kyyyyy",
".kyyyyyy",
".kyywkyy",
".kyykkyy",
".kpyyyyy",
".kyyykkk",
".kyykooo",
".kyykooo",
"..kyykkk",
"..kyyyyy",
"...kyyyy",
"....kkkk",
"........"]))
# KALP
AV['kalp']=(0x3a1e3a,{'k':K,'r':0xff4a6a,'l':0xff9ab0,'w':0xffffff,'p':0xffc0d0},mirror([
"........",
"........",
"..kkkk..",
".krrrrk.",
"krlrrrrk",
"krlrrrrr",
"krrwkrrr",
"krrkkrrr",
"kprrrrrr",
".krrrrkr",
".krrrrrk",
"..krrrrr",
"...krrrr",
"....krrr",
".....krr",
"......kk"]))
def to_sprite(name):
    bg,pal,rows=AV[name]
    assert len(rows)==16 and all(len(r)==16 for r in rows),(name,[len(r) for r in rows])
    layers={}
    for y,r in enumerate(rows):
        for x,ch in enumerate(r):
            c=bg if ch=='.' else pal[ch]
            layers.setdefault(c,[]).append((x,y))
    return layers
def render(name,scale=6):
    L=to_sprite(name); im=Image.new('RGB',(16*scale,16*scale)); px=im.load()
    for c,pts in L.items():
        col=((c>>16)&255,(c>>8)&255,c&255)
        for x,y in pts:
            for a in range(scale):
                for b in range(scale): px[x*scale+a,y*scale+b]=col
    return im
if __name__=='__main__':
    names=list(AV)
    im=Image.new('RGB',(len(names)*104,104),(40,40,50))
    for i,n in enumerate(names): im.paste(render(n),(i*104+4,4))
    im.save('/tmp/art/new_avatars.png')
