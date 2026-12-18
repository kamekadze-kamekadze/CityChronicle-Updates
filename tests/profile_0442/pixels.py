#!/usr/bin/env python3
"""Test corresponding framebuffer pixels across a fixed-camera, fixed-root walk."""
import argparse
import json
from pathlib import Path
from PIL import Image
import numpy as np

p = argparse.ArgumentParser()
p.add_argument('captures', type=Path)
args = p.parse_args()

for view in ['front','side','back']:
    paths = sorted(args.captures.glob(f'walk_{view}_*.png'))
    if len(paths) < 2:
        raise SystemExit(f'No frame sequence for {view}')
    images = [np.asarray(Image.open(f).convert('RGB'), dtype=np.int16) for f in paths]
    # Each view's camera and actor root stay fixed. Ignore the startup blend
    # rather than judging just the transition out of a standing pose.
    changes = [np.abs(b-a).max(2) for a,b in zip(images[4:-1], images[5:])]
    peak = int(max(np.count_nonzero(d > 16) for d in changes))
    median = float(np.median([np.count_nonzero(d > 16) for d in changes]))
    mask = np.maximum.reduce(changes) > 16
    ys, xs = np.where(mask)
    print(json.dumps(dict(view=view, frames=len(images), peak_changed_pixels=peak,
                          median_changed_pixels=median,
                          change_box=[int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())] if len(xs) else [])))
