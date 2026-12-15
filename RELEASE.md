# Релиз CityChronicle (вариант Б)

Сборка APK выполняется отдельно (на вашей машине), а публикацию делает этот репозиторий.

## Полный цикл релиза

1. Поднимите версию в `src/updates.gd`:
   - `const CODE = <число>` (увеличьте);
   - `const VERSION = "<x.y.z>"` (увеличьте).
   Закоммитьте.
2. Пересоберите APK из этой версии (Godot 4.7.2, Android ARM64), подпись — `CityChronicle-transfer _1_.p12` (alias `androiddebugkey`).
3. Запустите публикацию:

   ```powershell
   powershell -File release.ps1 -Apk "C:\путь\CityChronicle-0.3.8.apk" -Ver 0.3.8 -Code 51 -Title "Новая механика"
   ```

   Скрипт:
   - сверит версию в `src/updates.gd` с `-Version`/`-Code`;
   - прогонит проект в Godot headless (ошибки остановят релиз);
   - посчитает `sha256` и `size` APK;
   - подпишет `update.json` ключом `.p12`;
   - положит APK в корень как `CityChronicle.apk`;
   - закоммитит и запушит в `main`.

## Параметры release.ps1

- `-Apk` — путь к новому подписанному APK (обязательно).
- `-Ver` — версия, например `0.3.8` (обязательно).
- `-Code` — числовой код, например `51` (обязательно).
- `-Title` — заголовок коммита после версии.
- `-SkipCheck` — пропустить проверку Godot.
- `-NoPush` — не пушить (сухой прогон).

## Секреты

- `release-secrets.json` — **не коммитится** (в `.gitignore`): путь к `.p12` и пароль.
- Образец — `release-secrets.example.json`.
