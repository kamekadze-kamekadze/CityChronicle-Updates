# Understand Anything — EverLife

Инструмент анализа архитектуры и зависимостей, не часть Unity, APK или runtime.
Источник: https://github.com/KnowifyLab/Understand-Anything
Закреплённая ревизия: `c52a8315e7e6df3c56cac6313a3d3dd9cbd7900a` (MIT).

## Установка и запуск

В корне актуального Git-worktree EverLife, с доступом к GitHub и npm, Git,
Python 3.11+, Node.js 22+ и pnpm 10+:

```sh
python tools/understand-anything/bootstrap.py --install
python tools/understand-anything/bootstrap.py
```

Скрипт скачивает закреплённый исходный код, устанавливает зависимости по lockfile,
собирает core, запускает официальный `check-core-build.mjs` и только после
успешной проверки создаёт ссылку на skill в локальной `.agents/skills/understand`.
В Windows создание символьной ссылки может потребовать разрешения ОС; при ошибке
не обходить ограничения. Глобальные настройки Codex не изменяются.
Перезапустить Codex в этом рабочем дереве и вызвать:

```text
$understand --language ru --no-auto-update
```

Граф: `.ua/knowledge-graph.json` (или прежняя папка `.understand-anything/`).
Для последующих изменений пользоваться актуальным графом, обновляя его перед
архитектурным анализом. Не запускать hooks, Cloud или автоматические обновления.
Граф может содержать внутренние сведения проекта: хранить локально; не публиковать.
Запускать анализ только в разрешённой среде, с пользовательским доступом к исходникам.
Не сканировать архив CityChronicle, секреты, APK, кэш Unity и пользовательские данные.
Не считать граф доказательством компиляции или Android-производительности.
Если preflight не проходит, явно остановить инструмент и обозначить ручной анализ как ручной.

## Известная проблема закреплённой версии (ERR_PNPM_OUTDATED_LOCKFILE)

В исходном коммите upstream зависимости core и lockfile расходятся.
Если установка с `--frozen-lockfile` остановилась именно по этой причине,
разрешён отдельный явный локальный ремонт. Из каталога плагина выполнить:

```powershell
pnpm.cmd install --no-frozen-lockfile
pnpm.cmd --filter "@understand-anything/core" build
node scripts/check-core-build.mjs
```

После успешного preflight изучить изменения lockfile и вернуться в корень
EverLife. Зафиксировать согласованный локальный ремонт:

```powershell
python tools/understand-anything/bootstrap.py --approve-lockfile-repair
```

Проверка допускает только изменённый unstaged lockfile закреплённого коммита
и записывает его SHA-256 в локальный игнорируемый receipt после официальной
проверки ядра. Другие tracked-изменения, staged-изменения и дальнейшее
изменение digest запрещены. Junction на Windows (Python 3.12+) поддерживается.
Это не воспроизводимый upstream lockfile, а явно одобренный локальный ремонт.
Не публиковать его в репозитории EverLife. После успешного анализа можно
открыть dashboard через `$understand-dashboard`, если соответствующий skill
подключён.

## Первичная проверка

GitHub-метаданные и исходный skill доступны через подключённый GitHub-инструмент.
В рабочей среде прямой Git HTTPS завершился ошибкой проверки сертификата.
TLS не отключался. Сборка core и официальный граф пока не выполнены.
Ручной первичный аудит: [отчёт](../../docs/UNDERSTAND-ANYTHING-INITIAL-AUDIT.md).
