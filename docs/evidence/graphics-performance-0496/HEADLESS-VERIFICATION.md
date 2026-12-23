# Headless verification — exact Godot 4.7.2

Each command exited 0, isolated XDG_DATA_HOME, no rendering performance claim. Source logs retained by runtime; selected output below.

## graphics_opt_buildings
```text
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
PASS graphics-opt-buildings: LOD, gaps, cutaway, transparency, original materials, viewport lifecycle
```

## graphics_opt_harness
```text
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
PASS graphics_opt_harness
```

## graphics_opt_lights
```text
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
GRAPHICS_OPT_LIGHTS PASS failures=0
```

## graphics_opt_shadows
```text
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
REAL_STREET_GEOMETRY {"affected":21,"candidate_count":21,"enabled":true,"estimated_extra_geometry_bytes":1332096,"indexed_triangles_unchanged":90116,"method":"Exact remapped central-street shadow vertices; no LOD, triangle, cascade or color changes.","ready":true,"shadow_vertices":65950,"source_vertices":168736} affected=21
PASS graphics_opt_shadows
```

## graphics_opt_vegetation
```text
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
VEGETATION_REGRESSION failures=0
```

## performance_formats_0485
```text
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
PASS ZIP/TXT/export schema
```

## performance_reports_0484
```text
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
Telemetry reports/journal: 0 failures
```
