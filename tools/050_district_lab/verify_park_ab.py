"""Verify same-camera generated files; report pixel differences, not claimed parity."""
import hashlib,sys
from pathlib import Path
from PIL import Image,ImageStat,ImageChops
root=Path(sys.argv[1]); frames={}
for light in ("day","night"):
    for variant in ("stock","spatial"):
        k=f"park_{light}_{variant}"; p=root/(k+".png")
        with Image.open(p) as im:
            assert im.size==(640,360), im.size
            rgb=im.convert("RGB")
            assert max(ImageStat.Stat(rgb).stddev)>3,k
            frames[k]=rgb
        print(k, hashlib.sha256(p.read_bytes()).hexdigest(), p.stat().st_size)
    diff=ImageStat.Stat(ImageChops.difference(frames[f"park_{light}_stock"],frames[f"park_{light}_spatial"]))
    print("park_AB actual mean RGB differences",light,diff.mean)
