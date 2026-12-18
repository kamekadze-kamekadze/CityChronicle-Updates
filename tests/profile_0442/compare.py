#!/usr/bin/env python3
"""Assemble a side-by-side GIF from real framebuffer captures, resampled."""
import argparse
from pathlib import Path
from PIL import Image, ImageDraw
p=argparse.ArgumentParser()
p.add_argument('baseline',type=Path)
p.add_argument('candidate',type=Path)
p.add_argument('output',type=Path)
p.add_argument('--patterns',nargs='+',default=['walk_front_*.png','walk_side_*.png','walk_back_*.png'])
args=p.parse_args()
out=[]
for pattern in args.patterns:
    left=sorted(args.baseline.glob(pattern))
    right=sorted(args.candidate.glob(pattern))
    if not left or not right: raise SystemExit(f'Empty sequence: {pattern}')
    count=min(len(left),len(right),25)
    for i in range(count):
        images=[Image.open(path[min(round(i*(len(path)-1)/max(1,count-1)),len(path)-1)]).convert('RGB') for path in (left,right)]
        w,h=images[0].size
        sheet=Image.new('RGB',(w*2,h+22),'#142733')
        d=ImageDraw.Draw(sheet)
        for j,image in enumerate(images):
            sheet.paste(image,(w*j,22))
            label='0.4.4.1 baseline' if j==0 else '0.4.4.2 candidate'
            d.text((w*j+10,5),f'{label} | {pattern.split("_*")[0]}',fill='white')
        out.append(sheet.resize((960,round((h+22)*960/(w*2)))).quantize(colors=128))
out[0].save(args.output,save_all=True,append_images=out[1:],duration=85,loop=0,optimize=False)
