"""Original section of asphalt, physically tiled, using supersampled source maps."""
from pathlib import Path
import numpy as np
from PIL import Image
root=Path(__file__).resolve().parents[1]/'src/benchmark/ground'
root.mkdir(parents=True,exist_ok=True)
n=4096
rng=np.random.default_rng(481)
h=np.zeros((n,n),np.float32)
for res,scale in [(16,.08),(64,.10),(256,.15),(1024,.24),(4096,.28)]:
    a=rng.uniform(-1,1,(res,res)).astype(np.float32)
    if n!=res:
        a=np.asarray(Image.fromarray(a).resize((n,n),Image.Resampling.BICUBIC))
    h+=a*scale
col=np.stack([60+h*69,64+h*68,70+h*65],-1)
dx=(np.roll(h,1,axis=1)-np.roll(h,-1,axis=1))*.70
dy=(np.roll(h,1,axis=0)-np.roll(h,-1,axis=0))*.70
length=np.sqrt(1+dx**2+dy**2)
normal=np.stack([127.5+127.5*dx/length,127.5+127.5*dy/length,127.5+127.5/length],-1)
def write(data,prefix):
    im=Image.fromarray(data.clip(0,255).astype(np.uint8))
    for size in [512,1024,2048,4096]:
        sampled=im if size==n else im.resize((size,size),Image.Resampling.LANCZOS)
        sampled.save(root/f'{prefix}_{size}.jpg',quality=89 if prefix=='color' else 92,subsampling=0,optimize=True)
write(col,'color')
write(normal,'normal')
