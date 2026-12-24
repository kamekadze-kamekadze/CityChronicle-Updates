# CityChronicle — live NPC and café performance
Base 9a60f9ba962df2e59003e879367c7c21bea66a36 (Light & Shadow Lab), public 0.4.9.6 code84. The owner submitted CityChronicle-LightShadowLive-POCO-F6.md, one physical run. Original referenced HTML not accessible in Library, so numbers are supplied summary not independently recomputed raw data. Preserve Extreme 2712×1220 scale100 MSAA4×, Mobile Vulkan, 176 IDs, Host/economy/save and original graphical quality. No 10k target, no public release.
| Phase | Frames | FPS | GPU median ms | P95 ms | Max ms | >50ms | >100ms |
|---|---:|---:|---:|---:|---:|---:|---:|
| Warmup |180|30.36|26.13|41.91|51.13|1|0|
| Square |360|27.55|26.74|47.55|172.44|10|2|
| Camera |2|30.94|29.54|44.96|44.96|0|0|
| Walking |69|26.43|29.91|47.24|99.81|3|0|
| Café approach/entry |92|19.57|40.81|80.77|170.73|39|2|
| Café |120|20.42|40.39|58.60|244.21|50|1|
| Return |88|27.59|27.58|46.87|111.83|3|1|
| Save |3|24.92|27.82|46.34|46.34|0|0|
734 non-warmup frames, 29.63s, 89/105 long intervals >50ms in café/approach. Café excluding worst still 21.13 FPS. 30 FPS requires mean 48.98→33.33ms, not a measured achievable GPU saving. Asynchronous GPU timings; thermal unavailable. Shadow prim median café 4.704M vs square 4.682M not causal evidence. Event #10 frame986 monitor244.352ms; npc_visual205.368 includes npc_visual_create200.217 (nested); phase max244.209; event #6 square visual127.413/172.531ms. Source confirms 4500µs budget can't interrupt synchronous call, existing refresh misses start.
## Work
Independent NPC stage attribution and bounded preparation; reversible café attribution of exterior shadows/color, light, glass/transparency and reflection, candidate only if no visual contribution proven. Real live route on isolated canonical save restored for each trial; three repeats per stock/candidate and combined only for independently legitimate candidates, raw FPS/P95/P99/max >50/>100, GPU/memory, native shots and actual sampled motion, no fake video or missing data. No production save access. Graphify indexed f26bf72; inspected actual crowd/character visual/appearance/route/posture and monitor source. GPT-6.2 Astra specialists, Superpowers and exact Godot4.7.2.
## Infrastructure
First transient cloud executor disconnected and reset during concurrent tests; source was reconstructed from recorded engineering steps and checkpointed. Pre-reset isolated NPC and café headless evidence is historical, not proof of reconstructed binary. All final tests distinguished.
