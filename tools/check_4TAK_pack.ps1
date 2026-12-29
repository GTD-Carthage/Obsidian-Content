# Validate a generated 4TAK multi-map pack.
#
#   pwsh -File tools/check_tak4_pack.ps1 -PackDir build\q2pack_build\maps

param(
  [string]$PackDir = 'build\q2pack_build\maps'
)

$ErrorActionPreference = 'Stop'

$maps = Get-ChildItem $PackDir -Filter *.map | Sort-Object Name
$bsps = Get-ChildItem $PackDir -Filter *.bsp | Sort-Object Name

$mapNames = @{}
foreach ($m in $maps) { $mapNames[$m.BaseName] = $true }

$bspNames = @{}
foreach ($b in $bsps) { $bspNames[$b.BaseName] = $true }

$errors = @()

Write-Output "pack: $PackDir"
Write-Output ("maps: {0} (.bsp: {1})" -f $maps.Count, $bsps.Count)

foreach ($m in $maps) {
  if (-not $bspNames.ContainsKey($m.BaseName)) {
    $errors += "$($m.BaseName): no compiled BSP"
  }

  $targets = @()
  $hub = 0

  foreach ($line in [IO.File]::ReadLines($m.FullName)) {
    if ($line -eq '"hub_map" "1"') { $hub = 1 }
    if ($line -match '^"map" "([^"]+)"$') { $targets += $Matches[1] }
  }

  if ($hub -eq 0) { $errors += "$($m.BaseName): missing hub_map" }

  $shown = ($targets | Sort-Object -Unique) -join ','
  Write-Output ("{0}: hub={1} changelevels=[{2}]" -f $m.BaseName, $hub, $shown)

  foreach ($t in $targets) {
    if (-not $mapNames.ContainsKey($t)) {
      $errors += "$($m.BaseName): changelevel to unknown map '$t'"
    }
  }
}

foreach ($e in $errors) { Write-Output "ERROR: $e" }

if ($errors.Count -gt 0) { exit 1 }
Write-Output 'pack OK'
exit 0
