# ARCHITECTURE.md — Архитектура CityChronicle

Godot 4.7 (GDScript), OpenGL Compatibility, Android ARM64 + Windows. Без глобальных автозагрузок (`[autoload]`) и без `class_name`: скрипты подключаются через `preload("res://...")` и создаются как объекты (`RefCounted`/`Node`/`Window`/`Control`).

## Точка входа
- `main.gd` — основная сцена (`Node3D`), корень игры: город, камера, HUD, очереди команд, сетевая оркестрация, мир игрока.

## Ключевые модули по зонам

| Зона | Файлы | Роль |
|---|---|---|
| Ядро/мир | `main.gd`, `host.gd` | `main` — клиент/рендер + цикл; `host` — сервер мира, диспетчер действий, сохранение (`user://quarter.json`), TCP-сервер 8787. |
| Потребности/действия | `life.gd`, `domestic.gd`, `handling.gd` | `life` — потребности и команды `style:`; `domestic`/`handling` — клиентская анимация действий (кафе, дом). |
| Жители/семья | `residents.gd`, `household.gd`, `community.gd`, `messages.gd` | Жители, семья/дети/поколения, соцдействия, переписка. |
| Город/навигация | `city.gd`, `paths.gd`, `city_map.gd`, `district.gd`, `boulevard.gd`, `crowd.gd`, `landscape.gd`, `cottages.gd`, `decor.gd` | Места/услуги, A* навигация, 2D-карта, интерьеры кафе/дома, бульвар/транспорт, толпа (MultiMesh), рельеф (MultiMesh), дачи, сад/мебель. |
| Недвижимость/интерьер | `apartment.gd`, `estate.gd`, `property_market.gd`, `interior.gd`, `housing.gd`, `flat_view.gd`, `styles.gd`, `lots.gd`, `stairs.gd` | Квартиры/дома, рынок, мебель/отделка, 3D-сцена квартиры, генерация моделей, участки, лестницы. |
| Смартфон/UI | `mobile.gd`, `phone_shell.gd`, `street_chat.gd`, `street_dialog.gd`, `portrait.gd`, `ribbon.gd`, `material_art.gd`, `dream.gd`, `purchase.gd`, `supplies.gd` | Окно-телефон, приложения, уличные диалоги, портреты, карусель, SVG-иконки, превью/сон, подтверждение покупок, стройматериалы. |
| Обновления | `updates.gd`, `update_key.gd` | Проверка версии, RSA-подпись `update.json`, sha256/size, загрузка и установка APK. |
| Данные/стиль | `fashion.gd`, `link.gd`, `prices.json` | Одежда (битовые слоты), WebSocket relay, цены. |

## Иерархия `extends`
- Сцена: `main.gd` = `Node3D`.
- Окна: `mobile.gd`, `estate.gd`, `street_dialog.gd` = `Window`.
- Панели: `apartment.gd`, `phone_shell.gd`, `portrait.gd`, `stairs.gd`, `city_map.gd` = `Control`; `ribbon.gd` = `HBoxContainer`; `flat_view.gd` = `SubViewportContainer`; `updates.gd` = `VBoxContainer`.
- Сервисная логика (без узлов): всё остальное = `RefCounted`.

## Поток данных
1. **Клиент → сервер:** `game.command(action)` → `host.apply_action` (авторитетное состояние). Клиент ждёт подтверждения по `me.seq`.
2. **Сервер → клиент:** мир сериализуется (`JSON.stringify(world)`) и рассылается (LAN-поллинг ~каждые 0.7 с); `main.gd.show_world` перестраивает людей/район.
3. **Сохранение:** `host.gd` — `user://quarter.json` (атомарно: `.tmp` + rename), ротация бэкапов (6 слотов).
4. **Сеть:** LAN TCP (host.gd:8787) + опциональный WebSocket relay (`link.gd`, `ws://127.0.0.1:8790`).
5. **Обновления:** `updates.gd` читает `update.json` из GitHub raw (+fallback API), проверяет RSA-подпись (открытый ключ в `update_key.gd`), sha256/size, скачивает APK в `user://`, установка через Android FileProvider Intent.

## Ключевые соглашения
- Деньги/состояние — только на хосте; клиент делает предикт, но авторитет у `host.gd`.
- Персонажи: `main.gd.person()` (делегирует в `people.gd` в ветке `visual/people-upgrade`) возвращает `Node3D` со строгой структурой детей (0/2 — hip, 1/3 — shoulder; `hip.get_child(1)` — knee; `shoulder.get_child(0/1)` — sleeve/forearm; последний ребёнок — `Label3D`-подпись). Анимация опирается на эти индексы.
- Толпа: один `MultiMeshInstance3D` (24 чел. × 26 частей), рельеф и ландшафт — батчинг в `MultiMesh` (`landscape.flush`, `decor.batch`).

## Уточнения к 13a2ea8

Локальный владелец вызывает Host.request напрямую. Ограничение TCP на ключ владельца сохраняется. Host.valid_world проверяет базовые поля v1 при загрузке и отборе резервных копий. Life.safe_style возвращает отдельный массив. В apartment и estate сигнал used разрешает отправку, flush_task ждёт свободной очереди, затем действует прежний механизм seq.

## Этап 3А: сохранение операций с жильём

Хост сохраняет операции с жильём до подтверждения `me.seq`. При неудачной записи восстанавливает предыдущее состояние мира и историю декорации, возвращает `rejected_seq` и сообщение; клиент удаляет отклонённую команду из очереди без запуска действия. Схема файла v1 не менялась. Отсутствие основного файла при наличии резервной копии требует явного выбора восстановления, а не запуска нового мира.
