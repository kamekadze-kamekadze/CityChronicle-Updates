# CityChronicle: работа через GitHub с разных устройств

Репозиторий: https://github.com/kamekadze-kamekadze/CityChronicle-Updates

- `main` обслуживает публичный канал обновлений. Обычные изменения, отчёты и тестовые сборки не меняют `main` и `update.json`.
- Актуальная исходная ветка для 0.4.6: `codex/046-real-estate-construction`. Для новой задачи создавайте от неё отдельную ветку и отправляйте её в этот же репозиторий.
- Исходники Godot: `src/`. История предыдущих версий остаётся в отдельных ветках и тегах. APK и Windows ZIP храните в GitHub Releases как вложения, а не в Git-коммитах.

## Другой компьютер

Войдите в свой GitHub на этом устройстве. Для Windows можно использовать GitHub Desktop или Git и GitHub CLI. В GitHub CLI вход подтверждается в браузере; отдельный токен пересылать не нужно.

```powershell
gh auth login --hostname github.com --git-protocol https --web
gh auth setup-git --hostname github.com
git clone --branch codex/046-real-estate-construction https://github.com/kamekadze-kamekadze/CityChronicle-Updates.git
cd CityChronicle-Updates
git switch -c work/korotkoe-nazvanie-zadachi
```

После изменений просмотрите `git status` и `git diff`, добавьте **только нужные файлы**, сделайте коммит и выполните `git push -u origin HEAD`. На другом компьютере выполните `git fetch origin`, переключитесь на ту же ветку и используйте `git pull --ff-only` перед новой работой. Если Git сообщает о расхождении, не используйте force push: сначала сравните изменения.

## Телефон или браузер

После входа в тот же GitHub откройте репозиторий, выберите рабочую ветку, затем **Add file → Upload files**. В мобильном браузере может понадобиться «Версия для ПК». Для небольших правок можно редактировать файл прямо в браузере. Веб-загрузка обычных файлов ограничена 25 MiB на файл. Для APK и ZIP откройте **Releases** и прикрепите файл к черновику: не нажимайте Publish, если нужен только архив или сборка для приёмки.

Не добавляйте ключи подписи, пароли, токены, личные сохранения и локальные настройки. Не копируйте GitHub-учётные данные между устройствами: каждое устройство проходит обычный вход отдельно. GitHub синхронизирует коммиты, но не переносит локальные несохранённые правки Godot.
