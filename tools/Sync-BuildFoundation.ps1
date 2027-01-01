param(
    [Parameter(Mandatory=$true)][ValidatePattern('^[a-fA-F0-9]{40}$')][string]$Revision,
    [string]$ProjectPath = "$env:USERPROFILE\EverLife",
    [switch]$RunTests,
    [switch]$Build,
    [switch]$Install,
    [switch]$Qualification,
    [switch]$Residential,
    [switch]$ResumeInstall
)
$ErrorActionPreference = 'Stop'
if ($ResumeInstall -and (-not $Residential -or -not $Qualification)) {
    throw "ResumeInstall requires -Residential -Qualification."
}
if ($Qualification) {
    $RunTests = $true; $Build = $true; $Install = $true
    $python = Get-Command python.exe -ErrorAction SilentlyContinue
    if (-not $python) { throw "Python 3.10+ required for automated qualification." }
    & $python.Source -c "import sys; sys.exit(0 if sys.version_info >= (3,10) else 1)"
    if ($LASTEXITCODE -ne 0) { throw "Python 3.10+ required for automated qualification." }
}
if ($Install -and -not $Build) { throw "Install requires -Build." }
$project = (Resolve-Path $ProjectPath).Path
$editor = "C:\Program Files\Unity\Hub\Editor\6000.3.31f1\Editor\Unity.exe"
$versionFile = Join-Path $project "ProjectSettings\ProjectVersion.txt"
if (-not (Test-Path $versionFile) -or -not (Select-String $versionFile -Pattern '^m_EditorVersion: 6000\.3\.31f1$' -Quiet)) {
    throw "Expected a Unity 6000.3.31f1 project at $project"
}
if (-not (Test-Path $editor)) { throw "Unity Editor not found: $editor" }
if (Get-Process Unity -ErrorAction SilentlyContinue) { throw "Close Unity Editor first; save your open scene." }

$id = [Guid]::NewGuid().ToString("N")
$temp = Join-Path $env:TEMP "EverLifeFoundation-$id"
$backup = Join-Path $env:USERPROFILE "Downloads\EverLife-Foundation-Backup-$id"
New-Item -ItemType Directory -Path $temp | Out-Null

function Show-EverLifeTestFailure([string]$resultPath, [string]$logPath) {
    $shown = $false
    if ($resultPath -and (Test-Path -LiteralPath $resultPath)) {
        Write-Host "Test XML: $resultPath" -ForegroundColor Yellow
        try {
            [xml]$report = Get-Content -LiteralPath $resultPath -Raw -Encoding UTF8
            foreach ($case in ($report.SelectNodes("//test-case[failure]") | Select-Object -First 4)) {
                Write-Host "FAILED: $($case.GetAttribute('fullname'))" -ForegroundColor Yellow
                Write-Host ($case.SelectSingleNode('failure').InnerText)
                $shown = $true
            }
        } catch { Write-Warning "Unable to read test XML: $($_.Exception.Message)" }
    }
    if (-not $shown -and (Test-Path -LiteralPath $logPath)) {
        $errorsFound = @(Select-String -LiteralPath $logPath -Pattern 'AssertionException|Exception:|error CS[0-9]+|Expected:|But was:|Failed test|error building' | Select-Object -Last 12)
        if ($errorsFound.Count -gt 0) {
            foreach ($hit in $errorsFound) { Write-Host $hit.Line }
        } else {
            Get-Content -LiteralPath $logPath -Tail 45
        }
    }
}

function Invoke-Unity([string]$arguments, [string]$log, [string]$resultPath = '') {
    $proc = Start-Process -FilePath $editor -ArgumentList $arguments -Wait -PassThru
    if ($proc.ExitCode -ne 0) {
        Show-EverLifeTestFailure -resultPath $resultPath -logPath $log
        throw "Unity exited with code $($proc.ExitCode). Log: $log"
    }
}

try {
    $zip = Join-Path $temp "source.zip"
    $url = "https://github.com/kamekadze-kamekadze/CityChronicle-Updates/archive/$Revision.zip"
    Write-Host "Downloading source revision $Revision"
    Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $zip
    Expand-Archive -Path $zip -DestinationPath (Join-Path $temp "source")
    $root = @(Get-ChildItem (Join-Path $temp "source") -Directory)
    if ($root.Count -ne 1) { throw "Invalid source archive." }
    $root = $root[0].FullName
    $manifest = Get-Content (Join-Path $root "tools\foundation-sync.json") -Raw | ConvertFrom-Json
    if ($Qualification) {
        Write-Host "Checking PlayMode message arguments before sync..."
        & $python.Source (Join-Path $root "tools\test_playmode_calls.py")
        if ($LASTEXITCODE -ne 0) { throw "PlayMode preflight failed. No project files copied." }
    }
    $apk = Join-Path $project $(if ($Residential) { "Builds\EverLife-0.0.10-Relationships.apk" } elseif ($Qualification) { "Builds\EverLife-0.0.2-Automation.apk" } else { "Builds\EverLife-0.0.1-Technical.apk" })
    $receipt = "$apk.verified.txt"
    if ($ResumeInstall) {
        if (-not (Test-Path -LiteralPath $apk) -or -not (Test-Path -LiteralPath $receipt)) {
            throw "Verified relationships APK unavailable. Run without -ResumeInstall."
        }
        $sha = (Get-FileHash -LiteralPath $apk -Algorithm SHA256).Hash.ToLowerInvariant()
        if ((Get-Content -LiteralPath $receipt -Raw).Trim() -ne "$Revision $sha") {
            throw "APK or revision changed. Run without -ResumeInstall."
        }
        Write-Host "Resuming installation of verified APK."
    } else {
        $pending = @()
        foreach ($item in $manifest.files) {
            $relative = [string]$item.path
            if ($relative -notmatch '^(Assets/|ProjectSettings/)' -or $relative -match '(^|/)\.\.(/|$)|[:\\]') {
                throw "Unsafe path: $relative"
            }
            $source = Join-Path $root $relative
            $dest = Join-Path $project $relative
            if ((Get-FileHash $source -Algorithm SHA256).Hash -ne $item.sha256) {
                throw "Source hash mismatch: $relative"
            }
            if (Test-Path $dest) {
                $current = (Get-FileHash $dest -Algorithm SHA256).Hash
                if ($current -eq $item.sha256) { continue }
                # Preserve only explicitly reviewed, source-equivalent Unity serialization variants.
                if (@($item.equivalent_sha256) -contains $current) {
                    Write-Host "EVERLIFE_SYNC_EQUIVALENT: $relative (preserved)" -ForegroundColor Green
                    continue
                }
                # A hotfix may replace either the last stable file or an earlier candidate.
                # Both follow the normal backup + copy path. Unknown edits stay protected.
                if (($current -ne $item.baseline_sha256) -and (@($item.previous_sha256) -notcontains $current)) {
                    throw "Local file differs from tested template: $relative. No files have been copied."
                }
            } elseif ($item.baseline_sha256) {
                throw "Expected template file missing: $relative"
            }
            $pending += [pscustomobject]@{ Source=$source; Dest=$dest; Relative=$relative; Existing=(Test-Path $dest); Hash=$item.sha256 }
        }

        foreach ($item in $pending) {
            if ($item.Existing) {
                $save = Join-Path $backup $item.Relative
                New-Item -ItemType Directory -Path (Split-Path $save) -Force | Out-Null
                Copy-Item -LiteralPath $item.Dest -Destination $save
            }
        }
        foreach ($item in $pending) {
            New-Item -ItemType Directory -Path (Split-Path $item.Dest) -Force | Out-Null
            Copy-Item -LiteralPath $item.Source -Destination $item.Dest -Force
            if ((Get-FileHash $item.Dest -Algorithm SHA256).Hash -ne $item.Hash) { throw "Copy failed: $($item.Relative)" }
        }
        Write-Host "EVERLIFE_SYNC_OK: $($pending.Count) files copied. Existing files backed up to $backup" -ForegroundColor Green
        if (-not $Build -and -not $RunTests) { return }

        $logs = Join-Path $project "Builds\FoundationLogs"
        New-Item -ItemType Directory -Path $logs -Force | Out-Null
        $common = "-batchmode -nographics -buildTarget Android -projectPath `"$project`""
        if ($RunTests) {
            foreach ($platform in @("EditMode","PlayMode")) {
                $log = Join-Path $logs "$platform-$id.log"
                $xml = Join-Path $logs "$platform-$id.xml"
                Write-Host "Unity Test Framework: $platform"
                Invoke-Unity "$common -runTests -testPlatform $platform -testResults `"$xml`" -logFile `"$log`"" $log -resultPath $xml
                if (-not (Test-Path $xml)) { throw "No test XML: $xml" }
                [xml]$results = Get-Content $xml -Raw -Encoding UTF8
                $run = $results.'test-run'
                if (-not $run -or [int]$run.total -lt 1 -or [int]$run.failed -ne 0 -or $run.result -ne "Passed") {
                    Show-EverLifeTestFailure -resultPath $xml -logPath $log
                    throw "Test results not passed: $xml"
                }
                Write-Host "$platform passed: $($run.passed) tests" -ForegroundColor Green
            }
        }
        if ($Build) {
            $log = Join-Path $logs "Build-$id.log"
            $env:EVERLIFE_BUILD_REVISION = $Revision
            $env:EVERLIFE_AUTOMATION_BUILD = if ($Qualification) { "1" } else { "0" }
            $env:EVERLIFE_RESIDENTIAL_BUILD = if ($Residential) { "1" } else { "0" }
            Write-Host "Building EverLife APK. Please wait."
            Invoke-Unity "$common -quit -executeMethod EverLife.EditorTools.BuildFoundation.Build -logFile `"$log`"" $log
            if (-not (Test-Path $apk) -or -not (Select-String -Path $log -Pattern "EVERLIFE_BUILD_OK" -Quiet)) {
                throw "Build success marker or APK missing. Log: $log"
            }
            $sha = (Get-FileHash $apk -Algorithm SHA256).Hash.ToLowerInvariant()
            if (-not (Select-String -Path $log -SimpleMatch "sha256=$sha" -Quiet)) { throw "APK hash mismatch." }
            if ($Residential -and $Qualification) {
                Set-Content -LiteralPath $receipt -Value "$Revision $sha" -Encoding ASCII
            }
        }
        if (-not $Build) { return }
    }
    Write-Host "EVERLIFE_BUILD_OK: $apk"
    Write-Host "SHA-256: $sha"
    if ($Install) {
        $adb = Join-Path (Split-Path $editor) "Data\PlaybackEngines\AndroidPlayer\SDK\platform-tools\adb.exe"
        if (-not (Test-Path $adb)) { throw "ADB not found." }
        $devices = @(& $adb devices | Where-Object { $_ -match '^\S+\s+device\s*$' })
        if ($Residential -and $Qualification) { Write-Host "If USB fails, reconnect and rerun with -ResumeInstall." }
        if ($devices.Count -ne 1) { throw "Connect and unlock exactly one authorized Android device." }
        $serial = ($devices[0] -split '\s+')[0]
        & $adb -s $serial install --no-streaming -r $apk
        if ($LASTEXITCODE -ne 0) { throw "ADB install failed. APK retained at $apk." }
        if ($Qualification) {
            $profile = if ($Residential) { "relationships" } else { "technical" }
            & $python.Source (Join-Path $root "tools\run_qualification.py") --adb $adb --revision $Revision --profile $profile
            if ($LASTEXITCODE -ne 0) { throw "Qualification requires review. ZIP retained in Downloads." }
            return
        }
        & $adb -s $serial shell monkey -p org.everlife.game -c android.intent.category.LAUNCHER 1
        if ($LASTEXITCODE -ne 0) { throw "Launch request failed. APK installed; open EverLife manually." }
        Write-Host "EVERLIFE_INSTALL_OK: launch requested on connected Android device" -ForegroundColor Green
    }
}
finally {
    Remove-Item Env:EVERLIFE_AUTOMATION_BUILD -ErrorAction SilentlyContinue
    Remove-Item Env:EVERLIFE_RESIDENTIAL_BUILD -ErrorAction SilentlyContinue
    # Only the directory created for this invocation is removed.
    if (Test-Path $temp) { Remove-Item -LiteralPath $temp -Recurse -Force }
}
