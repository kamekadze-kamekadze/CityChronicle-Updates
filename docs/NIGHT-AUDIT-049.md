# 0.4.9 Night Graphics PRO — diagnostic A/B stage
The expanded owner brief was applied to the existing working branch (public 0.4.8.6 unchanged). Godot 4.7.2 Mobile Vulkan on cloud Mesa llvmpipe, isolated synthetic saves, 960×540, Ultra, night 1320, exact camera, same uncapped setting. Whole game scene processing disabled for the diagnostic frame; monitor collection remains active but its panel is hidden in all cases. These new conditions differ from earlier main-process-only paused tests; compare only this new series. Every trial changes exactly one property group, then restores it. No diagnostic toggle is a production setting. 36 frames per condition after 18 warmup; short, exploratory, not reliable 1% Low/P99 acceptance. Render CPU/GPU times are latest viewport readings, asynchronous; GPU time measures software driver, not Android utilisation. Viewport visible/shadow/canvas counts use engine get_render_info.

## Root-cause evidence
- Both versions have four active lamp sources. At night there are **zero actual shadow draw calls**. Directional sun is already invisible; disabling night shadows is not an optimisation.
- Baseline intact around 199–209 ms, lamps diagnostically off 141.99 ms, then 199.41 restored. Candidate intact 246.39, lights off 192.46, restored 235.60. Lamp cost substantial in both, but removing all lamps **does not erase the candidate-vs-baseline difference**. No blanket light deletion.
- Candidate visible materials contain 13 enabled normal maps and 13 roughness textures, baseline 0. Normal-only off 231.30 ms between 235.60 and 252.41 ms intact; plausible ~13ms cost in this short trial. Roughness-only off 245.15 ms between 252.41 and 238.89, no clear saving. Exact world-triplanar-to-planar baked UV trial justified for static axis-aligned surfaces, preserving normal/roughness resources and tangent orientation. The existing triplanar function samples all three directions even on approximately axis-aligned surfaces. Source: Godot 4.7.2 scene/resources/material.cpp.
- Fog, emissive and fully alpha-blended material trials are in the table; some adjacent restores vary materially, so do not treat a noisy contrast as established causal proof. Mixed transparent surface passes are not isolated by this test. Glow disabled in both, skip. Per-shader-variant and overdraw heatmap counters unavailable via this harness. PSS/RSS unavailable in first cloud capture (proc pseudo file getter returned no data); engine memory retained in raw JSON. Physical Android measurement unavailable.
- Graphify actual repo baseline 94f97dc: 4314 nodes, 8335 edges. Impact query src/visual_lighting_048.gd::exterior links main district.update and lab benchmark_481._time; current candidate source inspected directly because promoted graph describes baseline only. Superpowers systematic debugging used; independent read-only reviewer checked exact light/UV/sky opportunities. Godot renderer used real rendered software Vulkan, Blender available but not required for this shader audit, RenderDoc CLI/Perfetto/adb/AGI not available in cloud PATH; do not claim they were used.
- Engine source scene/resources/3d/sky_material.cpp and servers/rendering/renderer_rd/storage_rd/material_storage.cpp show repeated sky material setter calls always queue a material update; scene/resources/environment.cpp fog energy setter calls update. This is exact redundant work in the live main process. Candidate guard compares actual representable values, not cached inputs, and shall be tested with active repeated sky update. No visual setting change.

## Core measured results
| Version | A/B case | Changed targets | Avg frame ms | P95 | P99 | CPU render ms | GPU render ms (software) | Visible draws | Visible primitives | Shadow draws |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| baseline | intact_start | 0 | 209.31 | 263.20 | 268.39 | 0.94 | 199.37 | 296.00 | 402254.00 | 0.00 |
| baseline | restored_emission | 0 | 196.29 | 227.79 | 234.26 | 0.88 | 186.23 | 296.00 | 402254.00 | 0.00 |
| baseline | restored_fog | 0 | 198.71 | 226.63 | 227.49 | 0.82 | 189.73 | 296.00 | 402254.00 | 0.00 |
| baseline | restored_lamps | 0 | 199.41 | 219.73 | 252.63 | 1.02 | 189.20 | 296.00 | 402254.00 | 0.00 |
| baseline | restored_transparent | 0 | 251.02 | 422.04 | 425.68 | 1.00 | 233.70 | 296.00 | 402254.00 | 0.00 |
| baseline | without_emission | 78 | 194.27 | 237.20 | 237.34 | 0.84 | 185.19 | 296.00 | 402254.00 | 0.00 |
| baseline | without_fog | 1 | 184.81 | 233.02 | 240.62 | 0.83 | 177.82 | 296.00 | 402254.00 | 0.00 |
| baseline | without_lamps | 4 | 141.99 | 159.59 | 166.30 | 0.88 | 134.20 | 296.00 | 402254.00 | 0.00 |
| baseline | without_transparent | 2 | 188.85 | 198.46 | 200.86 | 0.83 | 180.95 | 294.00 | 402230.00 | 0.00 |
| candidate | intact_start | 0 | 246.39 | 305.91 | 395.47 | 1.14 | 235.92 | 320.00 | 421223.00 | 0.00 |
| candidate | restored_emission | 0 | 238.90 | 265.32 | 290.56 | 1.04 | 229.13 | 320.00 | 421223.00 | 0.00 |
| candidate | restored_fog | 0 | 247.38 | 268.91 | 293.08 | 0.94 | 239.37 | 320.00 | 421223.00 | 0.00 |
| candidate | restored_lamps | 0 | 235.60 | 287.49 | 294.00 | 1.05 | 224.86 | 320.00 | 421223.00 | 0.00 |
| candidate | restored_normal | 0 | 252.41 | 283.93 | 308.71 | 1.03 | 242.46 | 320.00 | 421223.00 | 0.00 |
| candidate | restored_roughness | 0 | 238.89 | 264.37 | 298.55 | 0.96 | 229.48 | 320.00 | 421223.00 | 0.00 |
| candidate | restored_transparent | 0 | 219.49 | 263.05 | 301.33 | 0.87 | 213.23 | 320.00 | 421223.00 | 0.00 |
| candidate | without_emission | 79 | 230.31 | 255.40 | 291.29 | 0.96 | 221.68 | 320.00 | 421223.00 | 0.00 |
| candidate | without_fog | 1 | 241.88 | 271.94 | 279.82 | 0.96 | 237.33 | 320.00 | 421223.00 | 0.00 |
| candidate | without_lamps | 4 | 192.46 | 246.70 | 352.21 | 1.66 | 176.76 | 320.00 | 421223.00 | 0.00 |
| candidate | without_normal | 13 | 231.30 | 259.60 | 263.33 | 0.86 | 223.57 | 320.00 | 421223.00 | 0.00 |
| candidate | without_roughness | 13 | 245.15 | 300.69 | 336.45 | 1.09 | 235.91 | 320.00 | 421223.00 | 0.00 |
| candidate | without_transparent | 2 | 235.88 | 258.23 | 306.53 | 0.98 | 227.67 | 318.00 | 421199.00 | 0.00 |

## Restoration verification
Luminance SSIM (Gaussian 11×11 sigma=1.5) and exact RGB fraction for restored images versus intact start. Same scene frozen and panel hidden. Any mismatch merits inspection, not automatic classification.
| Version | Restored case | Exact pixels | SSIM |
|---|---|---:|---:|
| baseline | restored_emission | 100.0000% | 1.000000 |
| baseline | restored_fog | 100.0000% | 1.000000 |
| baseline | restored_lamps | 100.0000% | 1.000000 |
| baseline | restored_transparent | 100.0000% | 1.000000 |
| candidate | restored_emission | 100.0000% | 1.000000 |
| candidate | restored_fog | 100.0000% | 1.000000 |
| candidate | restored_lamps | 100.0000% | 1.000000 |
| candidate | restored_normal | 100.0000% | 1.000000 |
| candidate | restored_roughness | 100.0000% | 1.000000 |
| candidate | restored_transparent | 100.0000% | 1.000000 |

[Full measured sample arrays](evidence/night_049_ab_core.json).

## Completed exact update optimisation
See [NIGHT-OPTIMIZATION-049.md](NIGHT-OPTIMIZATION-049.md): guarded redundant atmosphere setters, independent review and measured repeat-update test.
