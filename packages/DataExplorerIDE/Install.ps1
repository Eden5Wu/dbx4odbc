param(
  [string]$BdsPath = '',
  [string]$Configuration = 'Release',
  [switch]$Uninstall
)

$ErrorActionPreference = 'Stop'

$pkgDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$packagesDir = Split-Path -Parent $pkgDir
$packageDesc = 'DBX4ODBC Data Explorer Integration by Eden Wu'

# BDS version -> LIBSUFFIX table (per Embarcadero Compiler Versions Table)
$suffixMap = @{
  '17.0' = '230' # D10 Seattle
  '18.0' = '240' # D10.1 Berlin
  '19.0' = '250' # D10.2 Tokyo
  '20.0' = '260' # D10.3 Rio
  '21.0' = '270' # D10.4 Sydney
  '22.0' = '280' # D11 Alexandria
  '23.0' = '290' # D12 Athens
  '37.0' = '370' # D13 Florence
}

function Resolve-BdsInfo {
  param([string]$RequestedPath)
  $bdsRootKey = 'HKCU:\Software\Embarcadero\BDS'
  if (-not (Test-Path -LiteralPath $bdsRootKey)) {
    throw "RAD Studio registry key not found: $bdsRootKey"
  }

  $versions = Get-ChildItem -LiteralPath $bdsRootKey |
    Where-Object { $suffixMap.ContainsKey($_.PSChildName) } |
    Sort-Object { [version]$_.PSChildName } -Descending

  foreach ($v in $versions) {
    $props = Get-ItemProperty -LiteralPath $v.PSPath -ErrorAction SilentlyContinue
    $rootDir = if ($props) { $props.RootDir } else { $null }
    if ([string]::IsNullOrWhiteSpace($rootDir)) { continue }
    $rootDir = $rootDir.TrimEnd('\')

    if ($RequestedPath -ne '') {
      if ($rootDir -ieq $RequestedPath.TrimEnd('\')) {
        return [pscustomobject]@{
          Version = $v.PSChildName
          Suffix  = $suffixMap[$v.PSChildName]
          RootDir = $rootDir
        }
      }
    } elseif (Test-Path -LiteralPath (Join-Path $rootDir 'bin\rsvars.bat')) {
      return [pscustomobject]@{
        Version = $v.PSChildName
        Suffix  = $suffixMap[$v.PSChildName]
        RootDir = $rootDir
      }
    }
  }

  if ($RequestedPath -ne '') {
    throw "Could not match BDS path '$RequestedPath' in registry."
  }
  throw "No supported RAD Studio installation found."
}

$info = Resolve-BdsInfo -RequestedPath $BdsPath
$destBplDir = "C:\Users\Public\Documents\Embarcadero\Studio\$($info.Version)\Bpl"
$ideBplName = "DbxOpenOdbcExplorerIDE$($info.Suffix).bpl"
$drvBplName = "DbxOpenOdbcDataExplorer$($info.Suffix).bpl"
$ideBplDst = Join-Path $destBplDir $ideBplName
$drvBplDst = Join-Path $destBplDir $drvBplName
$knownKey = "HKCU:\Software\Embarcadero\BDS\$($info.Version)\Known Packages"
$disabledKey = "HKCU:\Software\Embarcadero\BDS\$($info.Version)\Disabled Packages"

Write-Host "Detected RAD Studio $($info.Version) (Suffix $($info.Suffix)) at $($info.RootDir)" -ForegroundColor Cyan

$bdsProc = Get-Process -Name 'bds' -ErrorAction SilentlyContinue
if ($bdsProc) {
  throw "RAD Studio IDE (bds.exe, PID: $($bdsProc.Id)) is running. Please close the IDE first."
}

if ($Uninstall) {
  if ((Get-ItemProperty -LiteralPath $knownKey -ErrorAction SilentlyContinue).PSObject.Properties.Name -contains $ideBplDst) {
    Remove-ItemProperty -LiteralPath $knownKey -Name $ideBplDst -ErrorAction SilentlyContinue
    Write-Host "Removed from Known Packages: $ideBplDst" -ForegroundColor Green
  }
  if ((Get-ItemProperty -LiteralPath $disabledKey -ErrorAction SilentlyContinue).PSObject.Properties.Name -contains $ideBplDst) {
    Remove-ItemProperty -LiteralPath $disabledKey -Name $ideBplDst -ErrorAction SilentlyContinue
  }
  if (Test-Path -LiteralPath $ideBplDst) {
    Remove-Item -LiteralPath $ideBplDst -Force
    Write-Host "Deleted: $ideBplDst" -ForegroundColor Green
  }
  Write-Host "Uninstall complete." -ForegroundColor Green
  exit 0
}

# Build IDE package
$buildScript = Join-Path $pkgDir 'Build.ps1'
& $buildScript -BdsPath $info.RootDir -Configuration $Configuration

$ideBplSrc = Join-Path $pkgDir "bin\Win32\$Configuration\$ideBplName"
if (-not (Test-Path -LiteralPath $ideBplSrc)) {
  throw "Built IDE BPL not found: $ideBplSrc (check LIBSUFFIX in DbxOpenOdbcExplorerIDE.dpk matches $($info.Suffix))"
}

# Locate companion driver BPL
$drvCandidates = @(
  (Join-Path $packagesDir "DataExplorer\bin\Win32\$Configuration\$drvBplName"),
  (Join-Path $packagesDir "DataExplorer\$drvBplName")
)
$drvBplSrc = $drvCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if (-not $drvBplSrc) {
  throw "Companion driver BPL '$drvBplName' not found. Build packages\DataExplorer first."
}

New-Item -ItemType Directory -Force -Path $destBplDir | Out-Null
Copy-Item -LiteralPath $ideBplSrc -Destination $ideBplDst -Force
Copy-Item -LiteralPath $drvBplSrc -Destination $drvBplDst -Force

Set-ItemProperty -LiteralPath $knownKey -Name $ideBplDst -Value $packageDesc
if ((Get-ItemProperty -LiteralPath $disabledKey -ErrorAction SilentlyContinue).PSObject.Properties.Name -contains $ideBplDst) {
  Remove-ItemProperty -LiteralPath $disabledKey -Name $ideBplDst -ErrorAction SilentlyContinue
}

Write-Host "Installed successfully:" -ForegroundColor Green
Write-Host "  IDE BPL   : $ideBplDst"
Write-Host "  Driver BPL: $drvBplDst"
Write-Host "  Registry  : $packageDesc"
