# Карта зависимостей production 0.4.9.6

Базовая ревизия `f26bf72a1bbe7196fbb36dcb94c475a7cb58021f`. Graphify индекс совпал с GitHub: 7 678 узлов, 15 115 рёбер, 625 сообществ. Это **граф исходников, не SceneTree и не замер нагрузки**. `main.gd`: 44 уникальных буквальных preload и 45 соседних файлов графа; `host.gd`: 29 preload, 30 соседних файлов. Соседи включают входящие/исходящие связи и не только импорт.

```mermaid
flowchart LR
 P[project.godot] --> S[startup_0485]
 P --> M[PerformanceMonitor autoload]
 S -->|ensure_ready| G[graphics_pack_049]
 S -->|threaded load main.tscn| C[main.gd]
 C -->|local request / tick| H[host.gd]
 C -->|LAN HTTP / relay| N[network_session + link]
 N -. network request .-> H
 H -->|snapshot / seq / pending| C
 H --> L[npc_life + npc_routes + npc_capacity]
 H --> E[bank + business_company + workforce + housing]
 H -->|validated bytes| W[world_save]
 H -->|detached snapshot| A[autosave_worker]
 A --> F[(quarter.json / last-good)]
 W -. file contract .-> F
 C -->|confirmed snapshot| V[world_presentation + crowd + character_visual]
 C --> I[mobile + apartment + flat_view]
 C --> T[boulevard + landscape + skyline LOD]
 C --> M
 H --> M
 M -. diagnostic snapshot .-> R[report_service + HTML export]
 C --> U[updates: signed v2 + Android installer]
```

| Файл | Соседи Graphify | Примеры подтверждённых связей |
|---|---:|---|
| src/main.gd | 45 | `command → city.place_at`; `person → character_appearance`; `open_world → PerformanceMonitor.marker/span_end` |
| src/host.gd | 30 | `_save_profiled → world_save.encode`; `restore_backup → world_save.read`; `_living_city_profiled → NpcLife.step, Workforce, NpcSocial` |
| src/npc_life_047.gd | 8 | `plan → npc_capacity.free_count/vacancies`; `profile → Residents.citizen`; `world_save.valid → NpcLife.valid` |
| src/perf/performance_monitor.gd | 21 | `_poll → android_metrics.sample_viewport_timing`; кадры → frame_histogram; вызовы из Main, Host, Crowd, FlatView |

Перед изменением: сверить Graphify commitSha с рабочей ревизией, запросить file neighbors/impact/tests_for; динамические вызовы, сигналы, пути SceneTree и загрузку по строке проверить по коду/исполнению. Статический поиск дубликатов не доказывает FPS-регрессию. Найдено повторение в генераторах образцов 481/482/483 (в том числе 11 общих функций; 156 потенциально удаляемых строк), не удалять исторические инструменты автоматически.
