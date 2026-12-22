# Происхождение ресурсов 0.4.4

GLB в src/assets/characters созданы для CityChronicle оригинальным процедурным скриптом tools/generate_character_044.py. Сторонние модели, текстуры, моушн-капчур и ресурсы из других игр не использованы. Чужие логотипы и марки не включались. Существующие ресурсы и лицензия Godot не изменились.

Будущие внешние ассеты: перед добавлением фиксировать автора, прямую ссылку, лицензию, разрешение на распространение и необходимую атрибуцию.

0.4.5.1: пять комплектов формы — оригинальные процедурные меши этого проекта, `src/professional_clothing.gd`; внешние игровые ресурсы и лицензируемые модели не импортировались.

- 0.4.6.1: фасадные текстуры создаются процедурно из оригинальных формул CityChronicle; сторонние изображения не используются. Коммерческие мини-интерьеры и лестницы используют исходную геометрию проекта и оригинальные параметрические элементы.

## Graphics PRO 1.0
`src/assets/graphics_048/*.png`: пять оригинальных бесшовных нейтральных карт
512×512; воспроизводятся `python tools/make_graphics_048.py` без внешних ассетов.
Основное назначение: асфальт, бетон, кирпич, штукатурка, древесина.
Исходники и результаты поставляются на условиях проекта. Ресурсы inZOI не использованы.

## 0.4.8.2
- Архитектура, мягкая мебель, машины и материалы площадки — оригинальные
  работы из Blender и процедурных генераторов.
- Детали исходной головы и карты глаза персонажа — исходные данные MakeHuman
  из закреплённого upstream commit под CC0. Производная модель, одежда,
  скелет и волосы — авторская работа для CityChronicle. См. сопроводительный
  реестр модели под `src/benchmark/character482_assets` или `tools/`.
- Не используются библиотеки без разрешённой поставки исходников.

## 0.4.8.3 · Лаборатория
- Архитектура, новая мягкая мебель, оборудование кафе и растительность: оригинальные производные CityChronicle, генераторы Blender в `tools/`; [реестр архитектуры](docs/BENCHMARK-ARCHITECTURE-0483.md).
- Новые кузова и салоны такси и автобуса: оригинальная геометрия CityChronicle из Blender, не сканы и не коммерческий импорт. [Реестр транспорта](docs/VEHICLES-0483.md).
- Персонаж: производная базовых данных MakeHuman CC0, оригинальная геометрия волос, кистей, одежды и материалов проекта. Ссылки и пункты воспроизведения — в документации к модели.

## 0.4.9 main-world derivatives
- `src/assets/city_049/{house_upper,tree,bed,sofa,bench,espresso,taxi,bus}.glb`: original project-owned lab geometry/tools, adapted with Blender 4.3.2 by `tools/city_assets_049.py`. Same rights for modification and distribution as original `src/benchmark/architecture_assets/README.md` and the 0.4.8.3 vehicle assets. No third-party models or paid tools.
- Material maps reused from `src/benchmark/architecture_assets` and `architecture482_assets`: original generated maps; no new downloaded external textures. Inventory in `src/assets/city_049/geometry.json`.

### 0.4.9 original integration (draft, not published)
- src/assets/city_original_049/residential_{2,3}.glb — original CityChronicle
  generation-483 house modules rebuilt with the original Blender script,
  adapted to the existing number of storeys, dual entry elevations and
  dimensions. Project-owned geometry; modification/distribution permitted.
- src/assets/city_original_049/tree_{0,1,2}.glb — three exact authored
  street-tree seeds and original geometry/materials, translated to their
  local origin and trunk base fitted to soil; no decimation.
- src/assets/city_original_049/furniture/*.glb — independently exported
  complete original authored furniture modules from generation-483
  apartment, no polygon reduction; rigid transforms and fit in-engine.
  Author: CityChronicle original asset authoring tools; same rights as the
  original architecture resources. Generation scripts:
  tools/make_city_residential_049.py and tools/make_city_interior_049.py.
- Existing texture maps are reused from original architecture packs. 47
  original GLB/PNG/JPG byte-level Git blob hashes match the approved commit;
  no new third-party content or paid asset.

## 0.4.9 — анатомические варианты основного мира
- MakeHuman Community, pinned commit `a8bc2d54ff0ac92e78ff71431b1023eda42bf482`:
  https://github.com/makehumancommunity/makehuman/tree/a8bc2d54ff0ac92e78ff71431b1023eda42bf482 .
  `base.obj`, `high-poly.obj`, `high-poly.mhclo`, 18 macro targets: CC0 по LICENSE.ASSETS.md указанного коммита; модификация и распространение разрешены. Авторы согласно исходным заголовкам: Manuel Bastioni, Data Collection AB, Joel Palmius, Jonas Hauquier и соавторы. Исходные данные и текст лицензии сохраняются отдельно от APK.
- Производные модели, волосы, геометрия гардероба, карты оттенков и анимационная адаптация созданы для CityChronicle; одобренная 483 база сохранена. Хеши исходных данных: docs/evidence/original-character/makehuman-source-manifest.json.

## 0.4.9 — коммерческие здания, панорама и уличные модули
- `commercial_market/bakery/bank/clinic.glb`, `skyline_3..8.glb`, `street_lamp/shelter/sign/bench/outerroad/outerpaving.glb`: оригинальная авторская работа CityChronicle, Blender, адаптация проверенных 483 методов построения фасадов, окон, поручней, мебели и модулей улицы. Материалы и карты ранее утвержденной лаборатории, не извлечены из игр или сторонних магазинов. Генераторы `tools/make_city_commercial_049.py` и `tools/make_city_street_modules_049.py`. Модификация и распространение на условиях проекта. Логотипы существующих реальных компаний не использованы; названия локаций исходной игры сохранены.

## 0.4.9 — расширение мебели и сада
- `src/assets/city_original_049/furniture`: точные исходные заявления generation483 (исходное мягкое кресло, ТВ, остров, прикроватный шкаф и кофейная техника) и оригинальные новые адаптации CityChronicle методом исходного моделирования 483. 41 базовый SKU, 39 отдельных GLB; мат и дорожка повторно используют ковёр. Отдельный оригинальный luxury canopy, не чужой ресурс. Генераторы tools/make_city_furniture_extended_049.py, tools/make_city_furniture_styles_049.py. Модификация/распространение на условиях проекта.
- `garden_shrub.glb`, `garden_flower.glb`: оригинальная геометрия листьев/лепестков CityChronicle из метода 483, tools/make_city_garden_049.py; три дерева повторно используют утвержденные исходные модули. Ни одной внешней коммерческой модели или нового лицензионного ограничения.

## 0.4.9 — оплаченные формы мебели и исходные места ландшафта
- 91 новых самостоятельных файлов `style{1..4}_*.glb` в furniture (95 путей SKU с 4 переиспользованиями матом). Оригинальная работа CityChronicle через Blender 4.3.2, методы 483: скульптурные обивки, швы, профильные чаши, корпусная мебель с фасадами, остекление. Исходный файл tools/make_city_paid_styles_049.py, реестр style-geometry.json. Базовые модели и отдельный балдахин сохранены. Модификация и распространение на условиях проекта.
- `residential_4.glb`, `atelier_049.glb`, `pine_near_049.glb`, `pine_far_049.glb`: авторские модули в исходном художественном направлении 483, tools/make_city_landscape_049.py. Материалы и текстуры исходной лаборатории, криволинейные ветви/игольчатые веера, без заимствованных коммерческих ассетов. Восемь северных фонарей переиспользуют точную форму street_lamp.glb.

## 0.4.9 — дальние варианты skyline и объединение профессиональной геометрии
- skyline_far_3..8.glb — оригинальные производные авторской CityChronicle skyline-функции, все фактические пропорции и элементы сохранены, изменена сегментация фасок/труб. Генератор tools/make_city_skyline_lod_049.py. skyline_cells_far_049.scn — производная точная предсборка геометрии с прежними координатами, создана Godot 4.8 из данных исходного города; регенерировать целевой 4.7.2 через tests/bake_original_skyline_049.gd. Модификация/распространение на условиях проекта.
- professional_crowd_pack_049.gd/.gdshader объединяют оригинальные уже лицензированные skinned meshes без изменения их геометрии, весов или новых сторонних текстур.

## 0.4.9 — северное мощение
- `src/assets/city_original_049/paving/{color,normal}_{512,1024,2048}.jpg`: оригинальная процедурная работа CityChronicle; генератор `tools/make_north_paving_049.py`, периодические физические швы, синтетический шум, без внешних изображений. Модификация и распространение на условиях проекта. Карты импортируются с mipmaps и s3tc/ETC2. Северный асфальт, скамейки и фонари переиспользуют уже учтённые проектные ассеты.

## 0.4.9 — адресные клумбы, офисные кресла и PC
- `garden_planter_rect_049.glb`, `garden_planter_round_049.glb` и `furniture/style{1,2,3,4}_{office,pc}.glb`: оригинальная авторская геометрия CityChronicle из Blender 4.3.2, генератор `tools/make_city_final_details_049.py`. Внешние модели/текстуры не использованы; право модификации и распространения в рамках проекта. Существующие карты и авторские `garden_shrub`, `garden_flower` переиспользованы.

## 0.4.9 — GameOptimizer (инструмент разработки, не игровой ресурс)
- `tools/vendor/godotwright-gameoptimizer/`: MIT, copyright 2026 laaielichter; pinned commit 4c1479989aea76c8068ef7c5a3e9a9fe3e00e4f0. Содержит оригинальную LICENSE, upstream CLI, MCP и runtime kit. Использование/распространение при сохранении лицензии. Не входит в `src` и Android APK. Runtime kit установлен только в изолированном инструментальном тесте; публичный проект не получает его autoload.
