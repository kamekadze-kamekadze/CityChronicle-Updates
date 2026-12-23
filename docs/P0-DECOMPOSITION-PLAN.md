# План поэтапной декомпозиции Main и Host (проект, не исполнение)

P0 не реализует перечисленные изменения. Один независимый коммит и ревью на этап; критерий — эквивалентное поведение, а не число строк. Публичные Main.command/show_world и Host.request/tick неизменны. Не создавать новых Autoload без измерения необходимости.

| Этап | Граница и действия | Обязательный gate перед последующим этапом |
|---|---|---|
| 0 | Зафиксировать текущий снимок, кадры/сценарии, seq, профиль, save; определить golden fixtures. | P0 diagnostic runner, журнал исходных данных; проверять headless и физику раздельно. |
| 1 | Main: чистые вычисления HUD, положения/видимости; переиспользовать world_presentation_0494; дерево/сигналы оставить координатору. | tests/ui_043.gd, world_presentation_cache_0494, location_interior_0492; окна/квартира не перестраиваются на обычный ACK. |
| 2 | Main: клиентские подтверждения/повторы отделить от визуала через network_session; pending.seq/action/world_epoch, таймеры и приватность без изменения. | network_lan_039, network_policy_039, pending_save_reply_0494, company_transfer_receipt_0465; local/LAN/relay/disconnect, точное seq. |
| 3 | Main: явные упорядоченные вызовы существующих адаптеров кадра (камера, транспорт, интерьер, визуал, сеть), сохранить dt, early returns и порядок snapshot/Host.tick. | npc_projection_equivalence_0491, adaptive_gpu_0491, crowd_entry_viewport_0492; сравнить кадры и профили при тех же условиях. |
| 4 | Host: выделить чистое построение приватной/публичной проекции, **не** командный commit. Один согласованный снимок и контекст получателя, прежний JSON. | network_economy_045, npc_authority_047, npc_projection_equivalence_0491; сравнить DTO двух клиентов и отсутствие утечки приватных полей. |
| 5 | Host: явные границы tick при едином времени и фиксированном порядке доменов. Сохранить deferred_location_dt, ID, маршруты и деньги. | npc_night_0492, nav_catalog_equivalence_0494, finance_host_045; golden сутки ×1/×3, сравнение экономики. |
| 6 | Host: граница планировщика записи последней (после диагностики отказов); единственный писатель, coherency, очередь 0/1, durable ACK. | save_interrupt_0485, save_compat_0486, save_command_contention_0491, autosave_backup_contention_0496, location_commit_safety_0492, banking_stress_0465; новый LAN-гость при writer, fault injection, rollback. |

На каждом шаге: Graphify impact+source, Superpowers план/контрольный тест/ревью, Build Godot import/headless, Gameplay Systems контракт, предыдущие тесты и новая регрессия; A/B неизменное состояние, профиль, маршрут, размеры, N≥3; физические результаты не заменяются headless. Обновлять ARCHITECTURE.md и ADR. Требовать совпадения ID/seq/денег/сохранений, отсутствия новых ошибок и ухудшения контрольных сценариев. Откат независимым коммитом без миграции схемы. Публикация только после отдельной технической готовности и проверки подписи/установщика.
