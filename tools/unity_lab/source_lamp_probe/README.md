# District050: five source point lights (private desktop diagnostic)
This directory holds only project-authored tools. It does **not** enable a runtime change. No imported content, generated shaders/includes, frames, binary, capture or numeric report belongs in the repository. Only use a disposable, isolated lab checkout. No Android, simulation, quality, production or time measurement is implied.

## Pinned controls and procedure
* Source Godot stream: `3b5d9c4846e669707ceda636c38cb2a28fdb6f9e`; Unity lab base: `0001e7bcaf3c245c955b3dfaf47c8b05ca5a0dcf`. Use its normal grouped PlayMode harness, matched private GLTF/rig/label/trace imports and source Filmic; Unity 6000.3.31f1, URP 17.3.0, glTFast 6.22.0. Do not use an empty scene as an engine comparator.
* With Editor closed, create `Assets/LabImportProbe/AttenTools/Editor` in the disposable Unity project. Copy `AttenShaderExtract.cs` there. Run Unity once on that project with `-batchmode -force-vulkan -executeMethod City050.Lab.Editor.AttenShaderExtract.Run -quit`. This is editor-only extraction via the pinned ShaderGraph importer, an internal version-dependent API; it is not a supported runtime extension point.
* Run `python build_private_variant.py <absolute-unity-project>` then `python prepare_private_runner.py <absolute-unity-project>`, without Python optimization flags. They fail on unreviewed hashes. Generated content remains local under `Assets/LabImportProbe`, never under Packages or PackageCache. Do not distribute or version the generated files.
* For each row set `CITY050_PLAYLOOP_SEGMENT`, `CITY050_EXPECT_GROUPS`, `CITY050_EXPECT_MATRICES`, and `CITY050_PLAYLOOP_OUT` (a different, empty, absolute directory). Supply `CITY050_CAPTURE_DIR` (private replay root) and `CITY050_LABEL_BUNDLE` (private labels.json). Launch one Editor at a time with `-projectPath <project> -batchmode -force-vulkan -executeMethod City050.Lab.Editor.AttenPlayLoop.Run -logFile <private-log>`. Do **not** use -nographics or -quit for PlayMode. It exits itself after the captures.
  
| segment | tick | groups | matrices |
|---|---:|---:|---:|
|first_cafe|321|126|770|
|bus_approach|2388|220|1466|
|bus_arrival|2917|225|1632|
|day_park|3176|223|1825|

## What changes
Five real cafe OmniLight3D fixtures only. Replace the direct-light distance factor on glTF PBR receivers with the source radial power and the source quartic fade; range, color, recorded energy, shadows, BRDF, exposure, lamps, camera, groups and labels are held fixed. The implementation intentionally does **not** replace Unity BRDF with Godot BRDF, rescale brightness, claim per-fixture contribution, or infer equivalent cross-engine culling. No extra lights for the three outdoor views. The position lookup loop and pow are strictly a diagnostic, not a proposed mobile optimization.

The six arms in each run are stock, clone with stock law, clone with source law, clone restored to stock law, all local lights off with stock shader, and stock restored. Check the JSON receipts and both PNG hashes per arm against native dimensions, 4x MSAA, half-float RGBA inputs, actual grouped submissions, warm-repeat stability and clone/stock/restoration equality. Additionally require a changed candidate cafe frame and byte-identical stock/candidate PNGs in *all three* zero-lamp controls. Do not use images taken from the wrong camera/tick.
  
## Private measurement
Build `LampImageMetrics.cs` locally (Windows .NET Framework csc, reference System.Drawing.dll); pass five **verified native PNG paths**, in order: Unity stock/on, Unity source/on, Godot source/on, Unity stock/off, Godot source/off. Verify Godot on/off/on provenance and hashes independently. Save the exact file hashes, frame tick and trace identity beside the private report. The RGB MAE and Rec.709 weighted brightness here are differences of **sRGB output code values**, not linear radiance, perceptual guarantees, frame timing or GPU effect. The unchanged PBR/IBL and filmic differences can dominate residual errors. No qualifying Android build until visual content and actual draw workloads are independently matched.
