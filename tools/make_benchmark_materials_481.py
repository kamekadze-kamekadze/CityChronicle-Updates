"""Original periodic architectural surfaces. Requires numpy/Pillow; no external inputs."""
from pathlib import Path
import numpy as np
from PIL import Image

OUT=Path(__file__).resolve().parents[1]/"src/benchmark/architecture_assets"
N=2048

def fnoise(x,y,r,octaves=(1,2,4,8,16,32),power=1.45):
    n=np.zeros_like(x); norm=0
    for i in octaves:
        for j in range(3):
            fx,fy=(int(k) for k in r.integers(max(1,i//2),i*2+1,2))
            amp=i**(-power)
            n+=amp*np.sin(np.pi*2*(fx*x+fy*y)+r.uniform(0,np.pi*2))
            norm+=amp
    return n/norm

def compute(kind,n):
    rng=np.random.default_rng(60247)
    uv=np.arange(n,dtype=np.float32)/n
    x,y=np.meshgrid(uv,uv,sparse=False)
    colored=fnoise(x,y,rng); grain=rng.normal(0,1,x.shape).astype(np.float32)
    aggregates=fnoise(x,y,rng,(17,26,43,81),.4)
    dust=fnoise(x,y,rng,(5,7,11,19,43),.9)
    if kind=="brick":
        row=np.floor(y*10)
        by=y*10-row
        xx=x*8+(row%2)*.5
        px=xx%1
        bx=np.floor(xx)%8
        tile=rng.uniform(-18,14,(10,8)).astype(np.float32)[row.astype(int),bx.astype(int)]
        # Joint 1.6% of tile; weathering and occasional broken chips remain tiled.
        edge=np.minimum(np.minimum(px,1-px),np.minimum(by,1-by))
        shape=np.clip((edge-.023)*23 + aggregates*.11,0.,1.)
        v=(194+tile+colored*16+dust*13+grain*2.2)*shape + (171+dust*10+grain*1.8)*(1-shape)
        h=shape*.37+aggregates*.025+grain*.002
        rough=176+(1-shape)*42+dust*4
    elif kind=="oak":
        grain_vec=np.sin(2*np.pi*(11*y+colored*.49+np.sin(2*np.pi*(x*2+y*3))*.18))
        fine=np.sin(2*np.pi*(116*y+colored*1.9+grain_vec*.55))
        high=np.sin(2*np.pi*(329*y+np.sin(x*np.pi*10)*.26+colored*1.26))
        color_o=dust*12+grain_vec*8+fine*3+high*1.4+colored*10+grain*1.6
        v=222+color_o;h=grain_vec*.032+fine*.008+high*.003+dust*.015
        rough=160+(grain_vec+dust)*12
    elif kind=="stone":
        lines=np.abs(np.sin(np.pi*(x*4+y*3 + .46*colored + .22*aggregates)))
        bands=np.exp(-7*lines)*.7+np.exp(-37*lines)*.66
        v=227-bands*55+colored*21+grain*1.9
        h=colored*.085+aggregates*.048+grain*.006
        rough=185+colored*10
    elif kind=="asphalt":
        grit=np.clip(aggregates*1.4,0,1)
        flecks=np.maximum(0.,grain-1.28)*6
        v=195+colored*16+grit*32+dust*8+grain*4+flecks
        h=aggregates*.093+dust*.055+grain*.013
        rough=210+aggregates*11
    else:
        v=236+dust*8+aggregates*11+grain*1.7
        h=dust*.029+aggregates*.059+grain*.0065
        rough=218+aggregates*9
    return v,h,rough

def rgb(img):return np.uint8(np.clip(img,0,255))
def output_maps(kind):
    size=2048 if kind in ['brick','oak','stone'] else 1024
    v,h,g=compute(kind,size)
    ts=[0,0,0]
    ts[:]=[3,1,-3] if kind in ['brick','oak'] else [1,0,-1]
    albedo=Image.fromarray(rgb(np.stack([v+v0 for v0 in ts],axis=-1)))
    albedo.save(OUT/f'{kind}_base_{size}.jpg',quality=90,subsampling=0,optimize=True)
    small=albedo.resize((512,512),Image.Resampling.LANCZOS)
    small.save(OUT/f'{kind}_base_512.jpg',quality=88,subsampling=0,optimize=True)
    hn=np.asarray(Image.fromarray(h).resize((512,512),Image.Resampling.BILINEAR))
    # Smooth baked normals encode the derivatives of the seamless height field.
    gx=(np.roll(hn,-1,1)-np.roll(hn,1,1))*2.3
    gy=(np.roll(hn,-1,0)-np.roll(hn,1,0))*2.3
    nz=1/np.sqrt(1+gx*gx+gy*gy)
    normal=rgb((np.stack([-gx*nz,gy*nz,nz],axis=-1)*.5+.5)*255)
    Image.fromarray(normal).save(OUT/f'{kind}_normal.png',optimize=True)
    rough=Image.fromarray(rgb(g)).resize((512,512),Image.Resampling.BILINEAR)
    rough.save(OUT/f'{kind}_rough.jpg',quality=82,optimize=True)

if __name__=='__main__':
    OUT.mkdir(parents=True,exist_ok=True)
    for k in ('brick','oak','stone','asphalt','plaster'): output_maps(k)
