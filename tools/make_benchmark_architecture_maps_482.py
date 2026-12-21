"""Original repeatable material maps, authored from seeded analytical patterns."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
OUT=Path(__file__).resolve().parents[1]/"src/benchmark/architecture482_assets"
OUT.mkdir(parents=True,exist_ok=True)
n=1024
v,u=np.mgrid[:n,:n]/n
rng=np.random.default_rng(482)

def save(kind, color, field, rough):
    rgb=np.clip(color,0,255).astype(np.uint8)
    im=Image.fromarray(rgb)
    im.save(OUT/f"{kind}_base_1024.jpg", quality=83,optimize=True,subsampling=0)
    im.resize((512,512),Image.Resampling.LANCZOS).save(OUT/f"{kind}_base_512.jpg",quality=84,optimize=True)
    gx=(np.roll(field,1,axis=1)-np.roll(field,-1,axis=1))*0.5
    gy=(np.roll(field,-1,axis=0)-np.roll(field,1,axis=0))*0.5
    nz=1/np.sqrt(1+gx*gx+gy*gy)
    normal=np.stack((gx*nz,gy*nz,nz),axis=2)*127.5+127.5
    Image.fromarray(normal.astype(np.uint8)).resize((512,512)).save(OUT/f"{kind}_normal.png",optimize=True)
    Image.fromarray(np.clip(rough,0,255).astype(np.uint8)).resize((512,512)).save(OUT/f"{kind}_rough.jpg",quality=84,optimize=True)

warp=.030*np.sin(v*2*np.pi*4)+.013*np.sin((u*2+v)*2*np.pi*2)
weft=.41*np.sin((u+warp*.006)*2*np.pi*95)+.32*np.cos((v+warp*.007)*2*np.pi*102)
loop=np.cos(u*2*np.pi*48+np.sin(v*2*np.pi*96)*.7)*np.cos(v*2*np.pi*49)
base=218+weft*23+loop*12+warp*140+rng.normal(0,2.5,(n,n))
save("boucle",np.stack((base,base*.987,base*.966),axis=2),weft*1.2+loop*.9,233+weft*21)

im=Image.new("RGB",(n,n),(218,211,199))
field=Image.new("L",(n,n),0)
d1,d2=ImageDraw.Draw(im),ImageDraw.Draw(field)
palette=[(171,148,129),(239,234,220),(71,75,73),(148,155,142),(181,164,150),(128,131,119),(207,184,164)]
for i in range(1250):
    x,y=rng.uniform(0,n,2)
    r=rng.uniform(1,10) if i<950 else rng.uniform(5,20)
    k=rng.integers(5,9)
    a0=rng.uniform(0,2*np.pi)
    a=np.linspace(0,2*np.pi,k,endpoint=False)+a0
    sx=rng.uniform(.65,1.55)
    dy=rng.uniform(.60,1.23)
    r2=r*rng.uniform(.50,1.31,k)
    vx=r2*np.cos(a)*sx+np.sin(a)*.18*r2
    vy=r2*np.sin(a)*dy
    c=palette[rng.integers(len(palette))]
    for ax in (x-n,x,x+n):
        for ay in (y-n,y,y+n):
            if -r*2<ax<n+r*2 and -r*2<ay<n+r*2:
                p=list(zip(ax+vx,ay+vy))
                d1.polygon(p,c)
                d2.polygon(p,int(rng.integers(33,125)))
chips=np.asarray(field)/255
stone=np.asarray(im).astype(float)+rng.normal(0,1.8,(n,n,1))
save("terrazzo",stone,.34*chips,181-29*chips+4*np.sin(u*4*np.pi)*np.cos(v*6*np.pi))
