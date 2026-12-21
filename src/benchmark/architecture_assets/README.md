# Original Graphics Lab architecture
© CityChronicle project contributors. These particular meshes and generated maps are original contributions intended for unrestricted modification and redistribution with the CityChronicle project; no third-party meshes, photos, scans, logos, or game assets were used.

Blender 4.3.2 generated the meshes via `tools/make_benchmark_architecture_481.py`.
The model source is the Python geometry instead of an opaque high-poly dump.
Profiles, tapered edges, lathed fixtures, custom branch and foliage silhouettes,
railings, layered panel geometry and the six modeled interior areas have UVs.
Each mesh is batched by material and relevant visibility group; sign text is
not used as a substitute for geometry. UV scales are defined in source in metres.

`tools/make_benchmark_materials_481.py` produces tileable original albedo maps,
baked normals and roughness maps with periodic fields. It needs Python,
Pillow and numpy. Textures include 512 and 1024/2048 albedo variants. All listed
maps and geometry may be redistributed and modified for use by CityChronicle.
Actual GPU memory and physical performance require the Android benchmark.
