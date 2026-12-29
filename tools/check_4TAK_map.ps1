param(
  [Parameter(Mandatory = $true)][string]$Map,
  [int]$MinStart = 1,
  [int]$MinCoop = 3
)

$ErrorActionPreference = 'Stop'

$entities = [System.Collections.ArrayList]::new()
$depth = 0
$cur = $null

foreach ($line in [IO.File]::ReadLines((Resolve-Path $Map))) {
  if ($line -match '^\{') {
    $depth++
    if ($depth -eq 1) {
      $cur = @{ keys = @{}; brushes = 0 }
      [void]$entities.Add($cur)
    } elseif ($depth -eq 2) {
      $cur.brushes++
    }
  } elseif ($line -match '^\}') {
    $depth--
  } elseif ($depth -eq 1 -and $line -match '^"([^"]+)" "(.*)"$') {
    $cur.keys[$Matches[1]] = $Matches[2]
  }
}

$errors = [System.Collections.ArrayList]::new()
$warnings = [System.Collections.ArrayList]::new()

$classCounts = @{}
foreach ($e in $entities) {
  $c = $e.keys['classname']
  if (-not $c) { continue }
  if (-not $classCounts.ContainsKey($c)) { $classCounts[$c] = 0 }
  $classCounts[$c]++
}

$starts = $classCounts['info_player_start'] + 0
$coop = $classCounts['info_player_coop'] + 0

if ($starts -lt $MinStart) { [void]$errors.Add("no info_player_start") }
if ($coop -lt $MinCoop) { [void]$warnings.Add("only $coop info_player_coop starts (want $MinCoop)") }

# keyed doors need a matching key item
$keyItems = @{}
foreach ($k in $classCounts.Keys) {
  if ($k -match '^key_') { $keyItems[$k] = $true }
}

foreach ($e in $entities) {
  $k = $e.keys
  if ($k.classname -eq 'func_door' -and $k.key) {
    [void]$errors.Add("func_door has unsupported key field; use trigger_key")
  }
  if ($k.classname -eq 'trigger_key') {
    if (!$k.item -or !$keyItems.ContainsKey($k.item)) {
      [void]$errors.Add("trigger_key has no matching pickup '$($k.item)'")
    }
    if ($k.target -like 'tak4_gate_*') {
      $touch = @($entities | Where-Object { $_.keys.classname -eq 'trigger_multiple' -and $_.keys.target -eq $k.targetname -and $_.brushes })
      $doors = @($entities | Where-Object { $_.keys.classname -eq 'func_door' -and $_.keys.targetname -eq $k.target -and $_.keys.wait -eq '-1' })
      if (!$k.targetname -or !$touch.Count -or $doors.Count -ne 1) {
        [void]$errors.Add("incomplete touch/key/door chain for $($k.target)")
      }
    }
  }
  if ($k.classname -eq 'func_door' -and $k.targetname -like 'tak4_gate_*') {
    $sources = @($entities | Where-Object { $_.keys.target -eq $k.targetname })
    if ($sources.Count -ne 1 -or $sources[0].keys.classname -ne 'trigger_key') {
      [void]$errors.Add("missing or bypassed key check for $($k.targetname)")
    }
  }
}

# dangling targets
$targetnames = @{}
$targets = @{}
foreach ($e in $entities) {
  if ($e.keys['targetname']) { $targetnames[$e.keys['targetname']] = $true }
  if ($e.keys['target']) { $targets[$e.keys['target']] = $true }
}

foreach ($t in $targets.Keys) {
  if (-not $targetnames.ContainsKey($t)) {
    if ($t -like 'tak4_auto_*') {
      [void]$errors.Add("auto target '$t' has no matching targetname")
    } else {
      [void]$warnings.Add("target '$t' has no matching targetname")
    }
  }
}

# brush entities without brushes (PF_setmodel NULL)
foreach ($e in $entities) {
  $c = $e.keys['classname']
  if ($c -and ($c -match '^func_' -or $c -match '^trigger_') -and $c -ne 'trigger_key' -and $c -ne 'trigger_elevator' -and $e.brushes -eq 0) {
    [void]$errors.Add("brush entity '$c' has no brushes")
  }
}

# coop-only population
$coopOnly = 0
$coopCapable = 0
foreach ($e in $entities) {
  $c = $e.keys['classname']
  if ($c -and $c -match '^monster_') {
    $sf = 0
    if ($e.keys['spawnflags']) { $sf = [int]$e.keys['spawnflags'] }
    if (($sf -band 0x4000) -ne 0) { $coopOnly++ } else { $coopCapable++ }
  }
}

Write-Output "map: $Map"
Write-Output ("entities: {0}" -f $entities.Count)
Write-Output ("player starts: {0} sp / {1} coop" -f $starts, $coop)
Write-Output ("monsters: {0} shared / {1} coop-only" -f $coopCapable, $coopOnly)
Write-Output ("key items: {0}" -f (($keyItems.Keys | Sort-Object) -join ', '))

foreach ($w in $warnings) { Write-Output "WARNING: $w" }
foreach ($e in $errors) { Write-Output "ERROR: $e" }

if ($errors.Count -gt 0) { exit 1 }
exit 0
