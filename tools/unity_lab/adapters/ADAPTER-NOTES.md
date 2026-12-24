# District050 URP source adapter candidate
Control: `3b5d9c4846e669707ceda636c38cb2a28fdb6f9e` (stream). Source shader math,
not a rendered comparison, not physical FPS, not a reviewed binding. Standalone
candidates must be integrated and compiled by the Unity owner. No production change.

**Temporal input:** Original shader uses Godot TIME, but the capture records relative
fixed route t, not the original renderer clock/time origin. In the lab only, set both
engines' water phase to the same recorded t. Apply `replay_water_clock.gd` against the
native prebound world after preparation, before rendering and every pose, not the
public game. Use `Shader.SetGlobalFloat("_City050ReplaySeconds", (float)f.t)` in Unity.
This creates a common phase, not a recovery of historical device wave time.
Water world X coordinates and normal X reflect once in Unity. No displaced geometry,
screen reflections or transparent surface in source; original water's mesh is opaque,
two-sided, shadow-casting off. Keep native receiving shadows. The candidate retains
the exact sinusoidal field, Fresnel, albedo, metallic, roughness and F0 expression.
Godot and URP BRDF/indirect illumination differ. Check perspective, normals (including
back faces), material precision, shadow receiving, and reflective highlights.

**Sky/camera:** `ReplaySky` accepts explicit linear RGB vectors; set from sRGB Godot
colors via one conversion, not a double conversion. "_City050SunDirection" is -sun.forward,
"_City050SunRadiance" = linear sun color × recorded energy, angular distance default 0.
Sky and ambient: Godot procedural gradient exponents 4 / 30 and sun halo exponent
1.6/.15^1.4, cutoff 19°, multiplier 1. Native sky radiance is not the final displayed
background: default sky fog affect=1, aerialPerspective=0, sunScatter=0 => infinitely far
background exactly fog radiance, while IBL pass samples unfogged gradient+sun.
Use skybox for diffuse/specular radiance capture; use fog-colored camera background
separately. Validate linear color readback before tonemap, and screenshots afterward.
Environment ambient source=sky; daytime ambient energy=.62, reflected sky. Unity SH
and reflection probe generation may differ; a matching gradient does not prove
equal indirect illumination. Freeze once per unique day lighting state, record setup
cost outside prebound measured intervals; never call DynamicGI.UpdateEnvironment
every replay pose. Fog on geometry is radial real-world distance: opacity =
1-exp(-.0014 * distance(camera,fragment)); source fog color day #c5d3d5.
Stock URP camera-Z fog is not the same off-axis. Water candidate explicitly uses this
radial expression; standard URP materials remain unresolved until equivalent handling.

**Light attenuation:** café lights source r=4.85, decay=1.35, energy=.8, size=.17,
color #ffd3a2. Godot uses A(d)=max(1-(d/r)^4,0)^2/max(d,.0001)^decay. Nonphysical
source surface-light storage scales energy by PI (sky does not), sRGB colors converted
to linear. BRDF math includes 1/PI terms; URP does not necessarily share normalization,
so a Unity intensity gain is not a proven translation. Neither a radius change nor
a constant intensity gain on inverse-square attenuation matches source exponent.
A real local-light adapter must replace attenuation evaluation on all affected visible
materials using SourcePhotometry.hlsl or a verified custom lighting path. Do NOT add
duplicate extra lights or treat 5 fixtures at matching positions as photometric parity.
Tests: with one source and identical Lambert calibration material, compare pixel intensity
above ambient at several distances, particularly 1/2/3/4/4.85 m; test source fixture size
and specular highlights, then all five simultaneously. Retain exact positions/count.
Directional source shadows remain 100m / 4 cascades / 4096 atlas / blending; source
bias conventions and angular radius do not imply URP equal shadow settings.

**Filmic:** source environment uses TONE_MAPPER_FILMIC, exposure=1, white=1. Mobile
shader curve componentwise F(x)=((x*(.88x+.06)+.002)/(x*(.88x+.6)+.06))-1/30,
normalize F(max(x,0))/F(white). Do not substitute ACES or Neutral and declare parity.
Apply full-screen in linear space once after source fog and before SDR output
encoding. Source Mobile uses a constrained UNORM color target with luminance scaling
(and dithering); HDR FP16 screen effects do not automatically match quantization/clamp.
Use exact target and test ramp (including black, midgray, white and highlights) against
pinned Godot 4.7.2 renderer, not just an equation with CPU values. Helper is formula only,
not a complete Unity RenderGraph pass. Validate full physical 2712x1220 MSAA4 remains
active after resolve; no second postprocessor silently double-tonemaps.

## Evidence
CPU `python test_equations.py`: 3/3 passed, including 200 asymmetric mirrored wave
cases and Fresnel dot products, attenuation monotonicity/range, filmic curve.
Separate Godot 4.8 HEADLESS dummy scene: cloned material & explicit phase setter passed,
original source shader unchanged. It is neither pinned 4.7.2 district verification
nor rendered output. Unity shader compilation/URP17.3 runtime execution, source
IBL/lighting/filmic full pipeline, MSAA target checks and matched physical image
acceptance are explicitly open until verified by implementer.

## Primary source references (Godot 4.7.2 stable tag)
- `scene/resources/3d/sky_material.cpp` (ProceduralSkyMaterial constructor and sky shader)
- `scene/resources/environment.h` (environment defaults)
- `servers/rendering/renderer_rd/environment/sky.cpp` (sky-light direction, linear color and energy)
- `servers/rendering/renderer_rd/shaders/environment/sky.glsl` (fog behavior, radiance pass)
- `servers/rendering/renderer_rd/shaders/forward_mobile/scene_forward_mobile.glsl` (fog and mobile luminance)
- `servers/rendering/renderer_rd/shaders/effects/tonemap_mobile.glsl` (exact filmic)
- `servers/rendering/storage/environment_storage.cpp` (white normalization)
- `servers/rendering/renderer_rd/storage_rd/light_storage.cpp` (energy, light data)
- `servers/rendering/renderer_rd/shaders/scene_forward_lights_inc.glsl` (F0 and attenuation)
- `scene/3d/light_3d.cpp` (source light defaults)
These files are available at https://github.com/godotengine/godot/tree/4.7.2-stable
Adapted math from Godot Engine used under MIT (license notice included).
Project-specific water source remains CityChronicle's own existing material.
