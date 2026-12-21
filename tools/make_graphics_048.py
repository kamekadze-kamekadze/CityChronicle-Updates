#!/usr/bin/env python3
"""Original repeatable tiling neutral albedo maps; stdlib only."""
from pathlib import Path
from math import sin, tau
from random import Random
import struct
import zlib

ROOT = Path(__file__).resolve().parents[1] / "src/assets/graphics_048"
SIZE = 512

def write_png(name, raster):
    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    size = struct.pack(">IIBBBBB", SIZE, SIZE, 8, 0, 0, 0, 0)
    path = ROOT / (name + ".png")
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", size) + chunk(b"IDAT", zlib.compress(raster, 9)) + chunk(b"IEND", b""))

def generate(name):
    rng = Random(4801)
    raster = bytearray()
    for y in range(SIZE):
        raster.append(0)
        for x in range(SIZE):
            xx, yy = x / SIZE, y / SIZE
            broad = sin(tau * (xx * 5 + yy * 3)) * sin(tau * (yy * 7 - xx * 2))
            fine = rng.randrange(-9, 10)
            if name == "brick":
                row = y // 64
                px = (x + (row % 2) * 64) % 128
                seam = min(px, 127 - px, y % 64, 63 - y % 64)
                value = (132 if seam < 3 else 208 + 9 * sin(tau * ((x + (row % 2) * 64) // 128 % 4) / 4 + row)) + broad * 8 + fine
            elif name == "wood":
                grain = sin(tau * (yy * 57 + 0.29 * sin(tau * xx * 2) + broad * 0.31))
                value = 219 + 9 * grain + 11 * broad + fine * 0.5
            else:
                base, contrast = {"asphalt": (209, 13), "concrete": (225, 10), "plaster": (239, 5)}[name]
                value = base + contrast * broad + fine
                if name == "asphalt" and rng.randrange(23) == 0:
                    value -= 25
            raster.append(max(0, min(255, round(value))))
    write_png(name, bytes(raster))

if __name__ == "__main__":
    ROOT.mkdir(parents=True, exist_ok=True)
    for material in ("asphalt", "concrete", "brick", "wood", "plaster"):
        generate(material)
