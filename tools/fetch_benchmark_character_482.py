"""Fetch only the reviewed, CC0 MakeHuman inputs pinned for the experimental actor."""
from argparse import ArgumentParser
from hashlib import sha256
from pathlib import Path
from urllib.request import urlopen

PIN = "a8bc2d54ff0ac92e78ff71431b1023eda42bf482"
REPO = f"https://raw.githubusercontent.com/makehumancommunity/makehuman/{PIN}"
SOURCE = {
    "3dobjs/base.obj": "8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c",
    "targets/macrodetails/african-female-young.target": "92d61eeb3c164b421fd5a7c3537ee45e7e1a51de4d49bf312e19c3df2be1d8fc",
    "targets/macrodetails/asian-female-young.target": "095fe79694fa19e1fe98d93009ec116199bd524e081c640351a10eccf2cca1eb",
    "targets/macrodetails/caucasian-female-young.target": "118379f6e8ba9266247fdb8788a20e1df40a239f97ced0b9905bcbcc74f6e820",
    "eyes/high-poly/high-poly.mhclo": "b183cfe37120ab726f9b3f2ea6cd3a64c44ce7b4bd91a77c841cf70c04f83a0d",
    "eyes/high-poly/high-poly.obj": "da2493215b708a344c33dc72f2a9a5b8fa985dcc5a70ad3b208995cf871da8e1",
    "eyes/materials/brown_eye.png": "4659691c7295ad6206c78b003e5fd0e5f91dcd53032fa914a229bb48cabe424b",
}
if __name__ == "__main__":
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    args.destination.mkdir(parents=True, exist_ok=True)
    for rel, digest in SOURCE.items():
        path = args.destination / Path(rel).name
        if path.exists() and sha256(path.read_bytes()).hexdigest() == digest:
            continue
        with urlopen(f"{REPO}/makehuman/data/{rel}", timeout=25) as response:
            payload = response.read(4_000_000)
        if sha256(payload).hexdigest() != digest:
            raise SystemExit(f"Unexpected source bytes: {rel}")
        path.write_bytes(payload)
