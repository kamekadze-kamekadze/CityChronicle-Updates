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
