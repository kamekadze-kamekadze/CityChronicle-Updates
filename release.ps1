<#
  CityChronicle release (variant B): publish a prebuilt APK.

  The source must already contain the target version in src/updates.gd
  (const CODE and const VERSION). Build the APK separately, then run this
  script to publish it.

  Example:
    powershell -File release.ps1 -Apk "C:\path\CityChronicle-0.3.8.apk" -Ver 0.3.8 -Code 51 -Title "New feature"
#>
param(
  [Parameter(Mandatory=$true)][string]$Apk,
  [Parameter(Mandatory=$true)][string]$Ver,
  [Parameter(Mandatory=$true)][int]$Code,
  [string]$Title = "",
  [switch]$SkipCheck,
  [switch]$NoPush
)
$Version = $Ver

$Repo    = $PSScriptRoot
$Src     = Join-Path $Repo 'src'
$Secrets = Join-Path $Repo 'release-secrets.json'
$Godot   = Join-Path $env:LOCALAPPDATA 'Programs\Godot\Godot_v4.7.2-stable_win64.exe'

function Fail([string]$m) { Write-Host "ERROR: $m" -ForegroundColor Red; exit 1 }
function Step([string]$m) { Write-Host ""; Write-Host $m -ForegroundColor Cyan }

if ($Code -ge 79) { Fail "Use GitHub Releases delivery workflow in RELEASE.md for code >=79." }

if (-not (Test-Path $Apk))     { Fail "APK not found: $Apk" }
if (-not (Test-Path $Secrets)) { Fail "missing $Secrets (see release-secrets.example.json)" }

$sec = Get-Content -Raw $Secrets | ConvertFrom-Json
$p12 = [string]$sec.p12Path
$pw  = [string]$sec.password
if (-not (Test-Path $p12)) { Fail "p12 not found: $p12" }

# 0. verify version in source
Step "[0/6] Verify version in src/updates.gd"
$ug = Join-Path $Src 'updates.gd'
$ugTxt = [System.IO.File]::ReadAllText($ug)
if ($ugTxt -notmatch ('const CODE\s*=\s*' + $Code + '\b')) {
  Fail "updates.gd CODE is not $Code - bump version and rebuild APK first"
}
if ($ugTxt -notmatch ('const VERSION\s*=\s*"' + [regex]::Escape($Version) + '"')) {
  Fail "updates.gd VERSION is not $Version"
}
Write-Host "  source version OK: $Version (code $Code)"

# 1. error check
if ($SkipCheck) {
  Step "[1/6] Godot check skipped (--SkipCheck)"
} else {
  Step "[1/6] Check sources (Godot headless)"
  if (-not (Test-Path $Godot)) { Fail "Godot not found: $Godot" }
  $import = & $Godot --headless --path $Src --editor --quit 2>&1 | Out-String
  if ($LASTEXITCODE -ne 0) { Fail "Godot import exit=$LASTEXITCODE" }
  if ($import -match 'SCRIPT ERROR|Parse Error|ERROR:') { Fail "import error: $($Matches[0])" }
  $smoke = & $Godot --headless --path $Src --quit-after 10 2>&1 | Out-String
  if ($LASTEXITCODE -ne 0) { Fail "Godot smoke exit=$LASTEXITCODE" }
  if ($smoke -match 'SCRIPT ERROR|Parse Error|ERROR:') { Fail "run error: $($Matches[0])" }
  Write-Host "  OK - no errors"
}

# 2. sha256 + size
Step "[2/6] APK checksum"
$size = (Get-Item $Apk).Length
$sha = [System.Security.Cryptography.SHA256]::Create()
$hash = $sha.ComputeHash([System.IO.File]::ReadAllBytes($Apk))
$shaHex = -join ($hash | ForEach-Object { $_.ToString('x2') })
Write-Host "  size=$size"
Write-Host "  sha256=$shaHex"

# 3. sign update.json
Step "[3/6] Sign update.json"
$message = '{"code":' + $Code + ',"version":"' + $Version + '","sha256":"' + $shaHex + '","size":' + $size + '}'
$c = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($p12, $pw, 'DefaultKeySet')
$rsa = [System.Security.Cryptography.X509Certificates.RSACertificateExtensions]::GetRSAPrivateKey($c)
$sig = $rsa.SignData([System.Text.Encoding]::UTF8.GetBytes($message), [System.Security.Cryptography.HashAlgorithmName]::SHA256, [System.Security.Cryptography.RSASignaturePadding]::Pkcs1)
$pub = [System.Security.Cryptography.X509Certificates.RSACertificateExtensions]::GetRSAPublicKey($c)
if (-not $pub.VerifyData([System.Text.Encoding]::UTF8.GetBytes($message), $sig, [System.Security.Cryptography.HashAlgorithmName]::SHA256, [System.Security.Cryptography.RSASignaturePadding]::Pkcs1)) {
  Fail "signature self-check failed"
}
$sigB64 = [Convert]::ToBase64String($sig)
$escaped = $message.Replace('\','\\').Replace('"','\"')
$updateJson = '{"message": "' + $escaped + '", "signature": "' + $sigB64 + '"}'
Write-Host "  signed and verified"

# 4. write files
Step "[4/6] Write update.json and APK"
[System.IO.File]::WriteAllText((Join-Path $Repo 'update.json'), $updateJson, (New-Object System.Text.UTF8Encoding($false)))
$destApk = Join-Path $Repo 'CityChronicle.apk'
if ([System.IO.Path]::GetFullPath($Apk) -ne [System.IO.Path]::GetFullPath($destApk)) {
  try {
    Copy-Item -Path $Apk -Destination $destApk -Force -ErrorAction Stop
  } catch {
    Fail "copy APK failed: $($_.Exception.Message)"
  }
  if ((Get-Item $destApk).Length -ne $size) { Fail "copy APK failed (size mismatch)" }
} else {
  Write-Host "  APK already at repo root; skip copy"
}
Write-Host "  written"

# 5. commit
Step "[5/6] Commit"
git -C $Repo add -A 2>$null
$cm = $Version + $(if ($Title) { " - $Title" } else { "" })
git -C $Repo -c user.name="kamekadze-kamekadze" -c user.email="kamekadze-kamekadze@users.noreply.github.com" commit -m $cm 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) { Fail "git commit failed" }

# 6. push
if ($NoPush) { Step "[6/6] Push skipped (--NoPush)" }
else {
  Step "[6/6] Push to GitHub"
  git -C $Repo push 2>&1 | Out-String
  if ($LASTEXITCODE -ne 0) { Fail "git push failed" }
  Write-Host "  published"
}

Write-Host ""
Write-Host "Done: $Version (code $Code)" -ForegroundColor Green
