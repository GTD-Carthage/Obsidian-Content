# Load every BSP in a generated 4TAK pack in 4TAK and report errors.
#
#   pwsh -File tools/test_tak4_pack.ps1 -PackDir build\q2pack_build\maps

param(
  [string]$PackDir = 'build\q2pack_build\maps',
  [string]$Baseq2 = 'C:\Users\PC\4TAK\baseq2',
  [string]$GameDir = 'C:\Users\PC\4TAK',
  [string]$Engine  = 'C:\Users\PC\4TAK\4TAKded.exe',
  [int]$Seconds = 10
)

$ErrorActionPreference = 'Stop'

$modName = 'obsidian_packtest'
$modDir  = Join-Path $GameDir $modName
$mapsDir = Join-Path $modDir 'maps'

New-Item -ItemType Directory -Force $mapsDir | Out-Null

$dll = Join-Path $Baseq2 'game_x64.dll'
if (Test-Path $dll) {
  Copy-Item $dll (Join-Path $modDir 'game_x64.dll') -Force
}

$results = @()

foreach ($bsp in Get-ChildItem $PackDir -Filter *.bsp | Sort-Object Name) {
  $mapName = $bsp.BaseName
  Copy-Item $bsp.FullName (Join-Path $mapsDir "$mapName.bsp") -Force

  $log = Join-Path $env:TEMP "q2pack_$mapName.log"
  $err = Join-Path $env:TEMP "q2pack_$mapName.err"

  $p = Start-Process -FilePath $Engine `
    -ArgumentList '+set', 'game', $modName, '+map', $mapName `
    -WorkingDirectory $GameDir `
    -RedirectStandardOutput $log -RedirectStandardError $err -PassThru

  Start-Sleep -Seconds $Seconds

  if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force }

  $text = Get-Content $log -Raw -ErrorAction SilentlyContinue

  $spawned = $text -match "SpawnServer: $mapName"
  $errorLine = ($text -split "`r?`n" | Where-Object { $_ -match '^ERROR|^\s*ERROR' } | Select-Object -First 1)

  $status = if ($spawned -and -not $errorLine) { 'OK' } else { 'FAIL' }

  $results += [pscustomobject]@{ Map = $mapName; Status = $status; Error = $errorLine }
}

$results | Format-Table -AutoSize

if ($results.Status -contains 'FAIL') { exit 1 }
exit 0
