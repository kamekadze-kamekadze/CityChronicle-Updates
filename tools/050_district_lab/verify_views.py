"""Registration/provenance check. Not a visual-quality judgement."""
import hashlib,sys
from pathlib import Path
from PIL import Image, ImageStat, ImageChops
d=Path(sys.argv[1])
images={}
for n in ['day_quay','street_day','street_night','cafe_night']:
    f=d/(n+'.png')
    with Image.open(f) as im:
        assert im.size==(960,540),im.size
        roi=im.convert('RGB').crop((180,160,635,450))
    assert max(ImageStat.Stat(roi).stddev)>3,n+' empty view'
    images[n]=roi
    print(n, hashlib.sha256(f.read_bytes()).hexdigest(), f.stat().st_size)
assert max(ImageStat.Stat(ImageChops.difference(images['street_day'],images['street_night'])).mean)>2,'identical day/night scene'
