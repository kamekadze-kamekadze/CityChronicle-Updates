param([Parameter(Mandatory)][string]$Editor,[Parameter(Mandatory)][string]$Inputs)
$ErrorActionPreference='Stop'
Push-Location (Join-Path $PSScriptRoot '..')
try {
    if (!(Test-Path $Editor -PathType Leaf)) {throw 'Existing licensed Unity Editor required'}
    python -m unittest discover -s tools; if ($LASTEXITCODE -ne 0) {throw 'Source tests failed'}
    python tools/gate.py $Inputs --stage; if ($LASTEXITCODE -ne 0) {throw 'Input parity gate blocked'}
    $env:CITY050_STAGE_SHA256 = (Get-FileHash Assets/LabInputs/stage-receipt.json -Algorithm SHA256).Hash.ToLowerInvariant()
    $env:CITY050_LAB_REVISION = (git rev-parse HEAD).Trim()
    if ($LASTEXITCODE -ne 0 -or (git status --porcelain --untracked-files=normal -- .)) {throw 'Clean versioned project required'}
    $prepLog=Join-Path (Get-Location) 'private-prepare.log'
    $prepareArgs = '-batchmode -nographics -quit -buildTarget Android -projectPath "{0}" -executeMethod City050.Lab.Editor.LabBuild.PrepareReviewedAndroid -logFile "{1}"' -f (Get-Location),$prepLog
    $prep=Start-Process -FilePath $Editor -ArgumentList $prepareArgs -Wait -PassThru -WindowStyle Hidden
    if ($prep.ExitCode -ne 0) {throw "Reviewed Android preparation failed; inspect $prepLog"}
    $log=Join-Path (Get-Location) 'private-build.log'
    $argsLine = '-batchmode -nographics -quit -buildTarget Android -projectPath "{0}" -executeMethod City050.Lab.Editor.LabBuild.Build -logFile "{1}"' -f (Get-Location),$log
    $p = Start-Process -FilePath $Editor -ArgumentList $argsLine -Wait -PassThru -WindowStyle Hidden
    if ($p.ExitCode -ne 0 -or !(Test-Path 'Builds/CityChronicle-050-UnityLab.apk')) {throw "No verified successful build; inspect $log"}
    Get-FileHash 'Builds/CityChronicle-050-UnityLab.apk' -Algorithm SHA256
} finally { Pop-Location }
