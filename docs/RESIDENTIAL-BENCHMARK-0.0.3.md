# EverLife 0.0.3 — Residential Benchmark
## Scope
Original 24×20 m suburban lot with a one-storey plaster-and-cedar house,
standing-seam gable roof, attached garage, detailed doors and opaque glazing,
porch, rear deck, outdoor dining table and chairs, asphalt road, sidewalk,
driveway, fencing, four trees, shrubs and flower beds. No external files,
marketplace assets, logos or copyrighted references. Geometry, colors and grain
texture are procedural originals created for this candidate. This is a stylized
architectural blockout, not final photorealistic art or an accessible interior.
No characters, simulation, construction mode, collision, navmesh or new saves.
TechnicalLab is retained separately; the ResidentialLot scene launches first
in the residential APK and reuses TechnicalLab's proven frame recording and export.

## Render and test
Keep 0.0.2 renderer configuration (URP Mobile Vulkan, ARM64, 0.8 scale, MSAA 1×,
60 FPS cap). Meshes batched by material at startup, no per-frame mesh creation;
17 material groups, each material batch is not necessarily one GPU draw call
because shadow passes and URP may add draws. The original procedural grain
texture is 64×64 with mipmaps. Opaque windows intentionally avoid transparency
overhead; physically accurate/refraction materials, interiors and high-res
textures are future work. Fixed daylight and real-time directional shadows.
Preview controls: rotate 45°, zoom toggle and reset. Benchmark camera performs
a full deterministic 90 s orbit in A and B. Start and end configurations record
workload identity, mesh triangle count and material batch count.
Manual preview: -RunTests -Build -Install -Residential.
Qualification: -Qualification -Residential (six 90 s runs and one 30 min run).
The host verifies correct 0.0.3 workload, stable settings, above 45 average FPS
and 30 FPS 1% low per run, A/B overhead, thermal coverage, frame >100 ms checks,
and long-run stability. These are provisional benchmark gates; target remains
45–60 FPS and smooth gameplay without lowering the approved quality settings.
The ZIP contains a best-effort screenshot taken after the benchmark, not during it.

## Verification
14 Python unit tests passed (including residential identity).
New Unity PlayMode smoke test checks ResidentialLot geometry, orthographic camera,
control, mesh batch count and 60 FPS target. Unity 6000.3.31f1 and Android device
are available only on the owner's PC: C# compilation, actual appearance,
performance and build installation are unverified until owner runs sync.
No public release. Existing package and save directory remain unchanged.
