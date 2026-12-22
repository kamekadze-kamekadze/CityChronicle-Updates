"""Original repeatable CityChronicle stone paver maps, 3 m square tile.
No external images. Periodic staggered joints and independent aggregate.
"""
from pathlib import Path
import numpy as np
from PIL import Image
OUT=Path(__file__).resolve().parents[1]/"src/assets/city_original_049/paving"
OUT.mkdir(parents=True,exist_ok=True)
N=2048
rng=np.random.default_rng(490923)
y,x=np.mgrid[:N,:N]
# 6 columns of 0.5 m, 8 rows of .375 m.
u=(x+.5)/N*6
v=(y+.5)/N*8
row=np.floor(v).astype(np.int32)
shift=(row%2)*.5
col=np.floor(u+shift).astype(np.int32)%6
dx=np.minimum((u+shift)%1,1-(u+shift)%1)*.50
dy=np.minimum(v%1,1-v%1)*.375
edge=np.minimum(dx,dy)
grout=edge<.005
bevel=np.clip((edge-.005)/.008,0,1)
bevel=bevel*bevel*(3-2*bevel)
tile=rng.uniform(-9,9,(8,6))
tone=tile[row,col]
# Noise is synthesized at periodic frequencies; no large repetitive checker.
noise=rng.normal(0,3,(N,N))
fine=rng.normal(0,1.6,(N,N))
stone=np.stack([118+tone+noise,113+tone+noise,104+tone+noise],axis=-1)
mortar=np.stack([73+fine,72+fine,67+fine],axis=-1)
color=mortar+(stone-mortar)*bevel[...,None]
height=bevel*.012+fine*.00012
# Physical height derivative using a wrapping 3 m domain.
normal_x=-(np.roll(height,-1,1)-np.roll(height,1,1))/(2*3/N)
normal_y=(np.roll(height,-1,0)-np.roll(height,1,0))/(2*3/N)
norm=np.stack([normal_x,normal_y,np.ones_like(height)],axis=-1)
norm/=np.linalg.norm(norm,axis=-1,keepdims=True)
normal=(norm*.5+.5)*255
for size in (512,1024,2048):
 for name,array in (("color",color),("normal",normal)):
  img=Image.fromarray(np.clip(array,0,255).astype("uint8"))
  if size!=N:img=img.resize((size,size),Image.Resampling.LANCZOS)
  img.save(OUT/f"{name}_{size}.jpg",quality=91,subsampling=0,optimize=True)
