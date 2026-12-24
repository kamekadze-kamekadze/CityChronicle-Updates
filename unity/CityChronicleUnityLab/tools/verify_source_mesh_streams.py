#!/usr/bin/env python3
"""Offline verification of source LOD and packed shadow representations.

Reads a private lab ZIP, writes/changes nothing. Requires numpy/scipy. Counts are
file/scene binding entries (including repeated instanced references), NOT frames.
This verifies exporter coordinates and decoder assumptions, not Unity rendering.
"""
import argparse
import collections
import hashlib
import json
import struct
import sys
import zipfile

import numpy as np
from scipy.spatial import cKDTree

def run(path):
    stats=collections.Counter()
    maximum=0.
    worst=[]
    with zipfile.ZipFile(path) as z:
        for name in z.namelist():
            if "/geometry/" not in name or not name.endswith(".glb"): continue
            root=name.split("/geometry/",1)[0]+"/"
            b=z.read(name)
            n=struct.unpack_from("<I",b,12)[0]
            g=json.loads(b[20:20+n]); buffer=b[28+n:]
            d=json.loads(z.read(name[:-3]+"json"))
            def source(rel):
                assert rel.startswith("meshdata/")
                data=z.read(root+rel)
                assert hashlib.sha256(data).hexdigest()==rel.split("/")[-1].split(".")[0]
                return data
            def accessor(i):
                a=g["accessors"][i]; view=g["bufferViews"][a["bufferView"]]
                dtype={5121:"<u1",5123:"<u2",5125:"<u4",5126:"<f4"}[a["componentType"]]
                assert "sparse" not in a
                shape=(a["count"],3) if a["type"]=="VEC3" else (a["count"],)
                w=np.dtype(dtype).itemsize; stride=w*(3 if len(shape)==2 else 1)
                return np.ndarray(shape,dtype,buffer=buffer,offset=view.get("byteOffset",0)+a.get("byteOffset",0),strides=(view.get("byteStride",stride),w) if len(shape)==2 else (view.get("byteStride",stride),))
            seen=set()
            for node in d["nodes"]:
                for r in [node]+node.get("instances",[]):
                    if not r.get("surfaceMaterials"): continue
                    m=r["meshStream"]; gi=g["nodes"][r["gltfIndices"][0]]["mesh"]
                    if (m,gi) in seen:continue
                    seen.add((m,gi))
                    ms=d["meshStreams"][m];prims=g["meshes"][gi]["primitives"]
                    assert len(ms["surfaces"])==len(prims)
                    for s, prim in zip(ms["surfaces"],prims):
                        v=accessor(prim["attributes"]["POSITION"])
                        if not s.get("lods"):continue
                        ov=np.frombuffer(source(s["originalPositions"]),dtype="<f4").reshape(-1,3)
                        oi=np.frombuffer(source(s["originalIndices"]),dtype="<i4").reshape(-1,3)
                        gl=accessor(prim["indices"]).reshape(-1,3)
                        stats["colourSurfaces"]+=1
                        if ov.shape!=v.shape or not np.allclose(ov,v,atol=1e-6,rtol=0): stats["colourPositionFailures"]+=1
                        if oi.shape!=gl.shape or not np.array_equal(oi[:,::-1],gl):stats["colourIndexFailures"]+=1
                        base=np.unique(oi)
                        for l in s["lods"]:
                            li=np.frombuffer(source(l["indices"]),dtype="<u2" if l["indexBytes"]==2 else "<u4")
                            stats["colourLODReferences"]+=1
                            if len(li)!=l["count"] or not np.isin(li,base).all():stats["colourLODMappingFailures"]+=1
                    for s,prim in zip(ms.get("shadow",{}).get("surfaces",[]),prims):
                        if not s.get("vertex_data"):continue
                        vs=accessor(prim["attributes"]["POSITION"])
                        q=np.frombuffer(source(s["vertex_data"]),dtype="<u2").reshape(-1,4)
                        stats["packedShadowReferences"]+=1
                        if s["packedFormat"]!="34896613377" or q.shape[0]!=s["vertices"] or np.any(q[:,3]):stats["packedFormatFailures"]+=1;continue
                        mn,sz=np.array(s["packedBounds"])
                        assert np.all(np.isfinite([mn,sz])) and np.all(sz>=0)
                        positions=mn+sz*q[:,:3]/65535.
                        error=float(cKDTree(vs).query(positions,k=1)[0].max())
                        maximum=max(maximum,error)
                        tolerance=float(np.linalg.norm(sz/65535.)+1e-5)
                        if error>tolerance:stats["packedShadowPositionFailures"]+=1;worst.append((name,error,tolerance))
    result={"counts":dict(stats),"maxShadowDistanceMeters":maximum,"firstShadowMismatches":worst[:8],"rendererParity":None}
    print(json.dumps(result,indent=2));return any(v for k,v in stats.items() if k.endswith("Failures")) or not stats["colourLODReferences"]
if __name__=="__main__":
    parser=argparse.ArgumentParser();parser.add_argument("private_zip")
    sys.exit(bool(run(parser.parse_args().private_zip)))

