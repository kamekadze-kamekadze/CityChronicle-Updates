# Graphics Benchmark 0.4.8.2 · architectural resources

All three new GLBs and the two new map sets are original CityChronicle project
resources authored for this revision. No external assets or game extracts are
embedded. The apartment furnishings were rebuilt; the house and café start from
the existing CityChronicle envelopes with selected improvements. The original
0.4.8.1 datasets remain unchanged and can be loaded separately for comparison.
The 0.4.8.1 in-project masonry, wood, stone and plaster texture maps are reused.

| Resource | Authorship / technique | Distribution & modification |
| --- | --- | --- |
| `apartment.glb` | CityChronicle original; parametric upholstered forms, subdivided drapes and quilt, tubular pipework and piping, nested sanitary recess mesh, grouped modular interior fabrications; Blender | Project-owned; same project distribution/modification terms |
| `house.glb`, `cafe.glb` | CityChronicle original; geometry evolution of the existing project reference models; Blender | Project-owned; same project distribution/modification terms |
| `boucle_*`, `terrazzo_*` | CityChronicle original; source is deterministic NumPy/Pillow material patterns | Project-owned; same project distribution/modification terms |

Sources: `tools/make_benchmark_architecture_482.py` and
`tools/make_benchmark_architecture_maps_482.py`. From repository root:

```sh
blender -b -t 2 --python-exit-code 1 --python tools/make_benchmark_architecture_482.py
python tools/make_benchmark_architecture_maps_482.py
```

Coordinates use metres and +Z frontage. New maps offer 512 and 1024-pixel
albedo plus 512-pixel normal and roughness maps; mipmaps are enabled.
They do not claim 4K source detail. Legacy materials can expose the original
2048 maps where available. Texture files use ordinary imported texture assets;
Android GPU compression behavior is not implied by the source file suffixes.

`geometry.json` counts Blender input vertices and triangulated faces prior to
glTF vertex splitting along UV and normal seams, not per-frame draw calls.
Godot places actual fixture lights over the visible luminaire meshes. The two
separate directed daylight lights cue the window positions; they are not a
claim of real-time global illumination or spectral transmission through glass.
The cutaway apartment is a benchmark asset, never a property save. Bath mirror
appearance is a smooth reflective material; exact planar reflections are not
promised on all renderers.
