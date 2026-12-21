"""Regression for the 0.4.8.2 uniform white/blue eyes at the actual eyelid opening.
Requires numpy and Pillow. Test samples projected front triangles; not a GPU or Android test.
"""
import argparse
import json
from pathlib import Path
import struct

import numpy as np
from PIL import Image


def inspect(model: Path) -> bool:
    contents = model.read_bytes()
    assert contents[:4] == b"glTF"
    json_size, = struct.unpack_from("<I", contents, 12)
    gltf = json.loads(contents[20:20 + json_size])
    binary = contents[28 + json_size:]

    def accessor(index: int):
        acc = gltf["accessors"][index]
        view = gltf["bufferViews"][acc["bufferView"]]
        kinds = {5126: "<f4", 5123: "<u2", 5125: "<u4"}
        width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[acc["type"]]
        byte = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
        return np.frombuffer(binary, kinds[acc["componentType"]],
                             count=acc["count"] * width, offset=byte).reshape((-1, width))

    def surface(name: str):
        node = next(x for x in gltf["nodes"] if x["name"] == name)
        geom = gltf["meshes"][node["mesh"]]["primitives"][0]
        p = accessor(geom["attributes"]["POSITION"])
        i = accessor(geom["indices"]).reshape((-1, 3))
        return geom, p[i], i

    def probe(x, y, p):
        xy = p[:, :, :2]
        x1, x2 = xy[:, 1] - xy[:, 0], xy[:, 2] - xy[:, 0]
        q = np.array([x, y]) - xy[:, 0]
        d = x1[:, 0] * x2[:, 1] - x1[:, 1] * x2[:, 0]
        with np.errstate(divide="ignore", invalid="ignore"):
            u = (q[:, 0] * x2[:, 1] - q[:, 1] * x2[:, 0]) / d
            v = (x1[:, 0] * q[:, 1] - x1[:, 1] * q[:, 0]) / d
            w = 1 - u - v
            visible = (u >= 0) & (v >= 0) & (w >= 0)
            z = np.where(visible, p[:, 0, 2] * w + p[:, 1, 2] * u + p[:, 2, 2] * v, -1.0)
        idx = int(np.argmax(z))
        return z[idx], idx, np.array([w[idx], u[idx], v[idx]])

    _, head, _ = surface("Arianna_Head")
    passed = True
    for sign, side in ((1, "L"), (-1, "R")):
        geom, orb, face = surface(f"Fitted iris and sclera {side}")
        texcoord = accessor(geom["attributes"]["TEXCOORD_0"])
        material = gltf["materials"][geom["material"]]["pbrMetallicRoughness"]
        tex = gltf["textures"][material["baseColorTexture"]["index"]]
        photo = Image.open(model.parent / gltf["images"][tex["source"]]["uri"]).convert("RGB")
        colors = []
        for y in np.arange(1.608, 1.589, -0.0008):
            for x in np.arange(0.013, 0.046, 0.0008) * sign:
                ez, tri, mix = probe(x, y, orb)
                hz, _, _ = probe(x, y, head)
                if ez <= max(0, hz):
                    continue
                u, v = (texcoord[face[tri]] * mix[:, None]).sum(axis=0)
                colors.append(photo.getpixel((int(u * (photo.width - 1)), int(v * (photo.height - 1)))))
        pupil = sum(max(c) < 24 for c in colors)
        iris = sum(35 < r < 125 and r > g + 8 and g > b + 5 for r, g, b in colors)
        sclera = sum(145 < r and 135 < g and 115 < b and r >= g >= b for r, g, b in colors)
        print(f"{model.name} {side}: {len(colors)} visible samples, pupil {pupil}, iris {iris}, sclera {sclera}")
        passed &= min(pupil, iris, sclera) >= 6
    return passed


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("model", type=Path)
    cli.add_argument("--expect-broken", action="store_true")
    args = cli.parse_args()
    raise SystemExit(0 if inspect(args.model) != args.expect_broken else 1)
