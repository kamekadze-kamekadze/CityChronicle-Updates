"""Derive selectable hair and iris tints from the approved original atlas.
The iris-only masks keep the same UV projection, pupil and sclera pixels.
Hair neutral maps retain individual strand luminance and exact alpha.
"""
from pathlib import Path
from PIL import Image
import numpy as np
root=Path(__file__).resolve().parent.parent/'src'
source=root/'benchmark/character483_assets'
out=root/'assets/city_original_049/characters'
out.mkdir(parents=True,exist_ok=True)
for name,new in [('hair_strands.png','hair_neutral.png'),('scalp_grain.png','scalp_neutral.png')]:
    img=np.array(Image.open(source/name).convert('RGBA'))
    lum=img[:,:,:3].astype(np.float32) @ np.array([.2126,.7152,.0722])
    med=np.median(lum[img[:,:,3]>100])
    neutral=np.clip(lum/max(med,1)*190,0,255).astype('uint8')
    img[:,:,:3]=neutral[:,:,None]
    Image.fromarray(img,'RGBA').save(out/new)
img=np.array(Image.open(source/'iris_front.png').convert('RGBA'))
n=img.shape[0]
y,x=np.mgrid[0:n,0:n]
r=np.hypot(((x+.5)/n-.5)*2,((y+.5)/n-.5)*2)
# Source atlas iris r=.13-.323; blend only inner/outer iris transition.
mask=np.minimum(np.clip((r-.130)/.016,0,1),np.clip((.34-r)/.023,0,1))
mask=mask[:,:,None]
rgb=img[:,:,:3].astype('float32')
lum=rgb@np.array([.2126,.7152,.0722]);ref=np.median(lum[(r>.155)&(r<.28)])
for name,colour in [('brown',(96,65,57)),('blue',(97,132,134)),('green',(77,103,76)),('dark',(69,56,51))]:
    tint=np.clip(lum[:,:,None]/max(ref,1)*np.array(colour),0,255)
    pixels=img.copy()
    pixels[:,:,:3]=np.clip(rgb*(1-mask)+tint*mask,0,255).astype('uint8')
    assert np.array_equal(pixels[r>=.34],img[r>=.34])
    assert np.array_equal(pixels[r<=.13],img[r<=.13])
    assert np.array_equal(pixels[:,:,3],img[:,:,3])
    Image.fromarray(pixels,'RGBA').save(out/f'iris_{name}.png')

face=np.array(Image.open(source/'facial_tones.png').convert('RGBA'))
n=face.shape[0];yy,xx=np.mgrid[0:n,0:n];u=(xx+.5)/n;v=(yy+.5)/n
cheek=(np.exp(-((u-.205)/.12)**2-((v-.57)/.105)**2)+np.exp(-((u-.795)/.12)**2-((v-.57)/.105)**2))[:,:,None]
face[:,:,:3]=np.clip(face[:,:,:3].astype('float32')+cheek*np.array([12,-3,-1]),0,255).astype('uint8')
Image.fromarray(face,'RGBA').save(out/'face_blush.png')

for input_file,output_file in [(source/'facial_tones.png',out/'skin_face_normalized.png'),(out/'face_blush.png',out/'skin_blush_normalized.png')]:
    a=np.array(Image.open(input_file).convert('RGBA'))
    med=np.median(a[:,:,:3].reshape(-1,3),axis=0)
    a[:,:,:3]=np.clip(a[:,:,:3].astype('float32')/np.maximum(med,1)*219,0,255).astype('uint8')
    Image.fromarray(a,'RGBA').save(output_file)
