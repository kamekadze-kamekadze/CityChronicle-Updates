# Проверки стабильности

Тест пишет синтетический мир и намеренно повреждает quarter.json. Он запускается только в копии с отдельным именем. Никогда не меняйте имя рабочего проекта для запуска теста.

В PowerShell из корня репозитория задайте $exe как полный путь к консольному Godot. Для проверки 13a2ea8 использован Godot 4.8 stable 6b1d9928d.

~~~powershell
$d = Join-Path $env:TEMP ([guid]::NewGuid().ToString())
Copy-Item src $d -Recurse
Copy-Item tests/stability.gd $d
$project = Join-Path $d 'project.godot'
(Get-Content $project -Raw -Encoding UTF8).Replace('Городская хроника','CityChronicle-QA-038') | Set-Content $project -Encoding UTF8
$env:APPDATA = $d
$env:LOCALAPPDATA = $d
& $exe --headless --path $d --import
& $exe --headless --path $d --script res://stability.gd
& $exe --headless --path $d --quit-after 60
~~~

Используйте отдельную сессию PowerShell и закройте её после проверки. Требуются PASS, нулевые коды выхода и просмотр ошибок в журнале. В песочнице Godot сообщил Failed to read the root certificate store. Проверка HTTPS и подписи обновления в этот прогон не входила.

Тест покрывает синтетические сохранения, отказ записи, наследование, локальный запрос владельца, повтор seq, аренду без собственника, осмотр, сообщения, короткий стиль, портрет и очередь двух окон с имитацией клиента. Для приёмки нужны ручные проверки из ROADMAP.md. Тест не измеряет FPS.
