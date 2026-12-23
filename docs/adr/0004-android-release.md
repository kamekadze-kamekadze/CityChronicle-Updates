# ADR-0004: подписанный Android update v2
**Статус:** принято ранее, зафиксировано P0. База f26bf72.

**Контекст.** Обновление устанавливается поверх прошлого APK с тем же package и оригинальным сертификатом.

**Решение.** APK в GitHub Release, подписанный update-v2.json через основной raw и резервный Contents; проверка размера, SHA-256, подписи и штатного Android Installer. Legacy code-78 update.json не меняется. Проверка CI кандидата предшествует публикации.

**Последствия.** APK нельзя публиковать без подтверждённой оригинальной подписи и рабочего канала; CI/эмулятор не подтверждают аппаратные FPS. Этот P0 версию и манифесты не меняет.

**Источники:** src/updates.gd, src/update_key.gd, src/perf/android_apk_installer.gd, .github/workflows/citychronicle-android-release.yml, docs/AUTOMATED-ANDROID-RELEASE.md, tests/release_delivery_049.gd.
