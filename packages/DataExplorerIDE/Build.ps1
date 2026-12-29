param(
  [string]$BdsPath = 'D:\RADStudio\22.0',
  [string]$Configuration = 'Release'
)

$ErrorActionPreference = 'Stop'

$pkgDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$dpk = Join-Path $pkgDir 'DbxOpenOdbcExplorerIDE.dpk'
$binDir = Join-Path $pkgDir "bin\Win32\$Configuration"
$buildDir = Join-Path $pkgDir "build\Win32\$Configuration"
$rsvars = Join-Path $BdsPath 'bin\rsvars.bat'
$toolsApiSrc = Join-Path $BdsPath 'source\ToolsAPI'

if (-not (Test-Path -LiteralPath $rsvars)) {
  throw "rsvars.bat not found: $rsvars"
}

New-Item -ItemType Directory -Force -Path $binDir, $buildDir | Out-Null

# Build with rsvars.bat + dcc32
$cmd = "call `"$rsvars`" >nul && dcc32 -B -Q `"-LE$binDir`" `"-LN$buildDir`" `"-N0$buildDir`" `"-U$toolsApiSrc`" `"$dpk`""

$out = cmd /c $cmd 2>&1
if ($LASTEXITCODE -ne 0) {
  Write-Host ($out -join "`n") -ForegroundColor Red
  exit $LASTEXITCODE
}

$bpl = Join-Path $binDir 'DbxOpenOdbcExplorerIDE280.bpl'
if (-not (Test-Path -LiteralPath $bpl)) {
  throw "Expected BPL not produced: $bpl"
}

Write-Host "Built successfully: $bpl" -ForegroundColor Green
