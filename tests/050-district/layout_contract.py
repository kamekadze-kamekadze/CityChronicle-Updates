"""Offline GLB/source contract; runtime parity belongs in district_art_test.gd."""
from pathlib import Path
import json, struct
repo=Path(__file__).resolve().parents[2]; src=repo/'src'
plan=(src/'new_city_050/district_plan.gd').read_text(); art=(src/'new_city_050/district_art.gd').read_text()
for key in ('apartment','house1','house2','house3','cafe','stop','park','waterfront','spawn'):
    assert '"'+key+'"' in plan,key
def measures(path):
    with path.open('rb') as f:
        assert f.read(4)==b'glTF'; f.seek(12); n=struct.unpack('<I',f.read(4))[0]; f.read(4); doc=json.loads(f.read(n))
    return sum(doc['accessors'][p['indices']]['count']//3 for m in doc['meshes'] for p in m['primitives'])
assert measures(src/'benchmark/architecture483_assets/cafe.glb')==47282
assert measures(src/'assets/city_original_049/residential_4.glb')>50000
assert 'MultiMesh' in art and 'build_cell' in art and 'add_to_group("district_050_cafe_shell")' in art
print('layout source contract: native assets and anchors present')
