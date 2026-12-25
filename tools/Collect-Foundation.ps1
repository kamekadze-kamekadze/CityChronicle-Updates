param(
    [ValidateRange(10,3600)][int]$Seconds=90,
    [ValidateRange(5,60)][int]$Interval=10,
    [string]$OutputPath="$env:USERPROFILE\Downloads\EverLife-Device-Reports"
)
$ErrorActionPreference='Stop'
$adb="C:\Program Files\Unity\Hub\Editor\6000.3.31f1\Editor\Data\PlaybackEngines\AndroidPlayer\SDK\platform-tools\adb.exe"
$devices=@(& $adb devices | Where-Object { $_ -match '^\S+\s+device\s*$' })
if ($devices.Count -ne 1) { throw "Connect exactly one authorized Android device." }
$serial=($devices[0] -split '\s+')[0]
$dir=Join-Path $OutputPath ("device-"+(Get-Date -Format "yyyyMMdd-HHmmss"))
New-Item -ItemType Directory -Path $dir -Force | Out-Null
$log=Join-Path $dir "device-samples.txt"
$timer=[Diagnostics.Stopwatch]::StartNew()
do {
    "=== elapsed=$($timer.Elapsed.TotalSeconds) UTC=$([DateTime]::UtcNow.ToString('o')) ===" | Add-Content $log
    & $adb -s $serial shell dumpsys battery | Add-Content $log
    & $adb -s $serial shell dumpsys meminfo org.everlife.game | Add-Content $log
    & $adb -s $serial shell dumpsys thermalservice | Add-Content $log
    if ($timer.Elapsed.TotalSeconds -ge $Seconds) { break }
    $remaining=[Math]::Max(1,[Math]::Min($Interval,$Seconds-$timer.Elapsed.TotalSeconds))
    Start-Sleep -Seconds ([int][Math]::Ceiling($remaining))
} while ($true)
Write-Host "External samples: $log. Match timestamps with the app JSON; not a continuous PSS peak."
