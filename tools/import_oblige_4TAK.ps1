# Extract 4TAK data tables from Oblige 4.28 and convert them to
# comma-separated Lua. Run from the repository root:
#   pwsh -File tools/import_oblige_4TAK.ps1

param(
  [string]$Source = 'C:\Users\PC\Oblige-4.28b-source\games\4TAK.lua',
  [string]$OutDir = 'games\4TAK'
)

$ErrorActionPreference = 'Stop'

$raw = Get-Content $Source -Raw

function Extract-Table([string]$raw, [string]$name) {
  $start = $raw.IndexOf("TAK4.$name")
  if ($start -lt 0) { throw "table not found: $name" }

  $open = $raw.IndexOf('{', $start)
  if ($open -lt 0) { throw "no { for $name" }

  $depth = 0
  $end = -1

  for ($i = $open; $i -lt $raw.Length; $i++) {
    $c = $raw[$i]
    if ($c -eq '{') { $depth++ }
    elseif ($c -eq '}') {
      $depth--
      if ($depth -eq 0) { $end = $i; break }
    }
  }

  if ($end -lt 0) { throw "unbalanced braces for $name" }

  return $raw.Substring($open, $end - $open + 1)
}

function Add-Commas([string]$block) {
  $lines = $block -split "`r?`n"
  $out = @()
  $depth = 0

  foreach ($line in $lines) {
    $t = $line.Trim()

    if ($t -eq '' -or $t.StartsWith('--')) {
      $out += $line
      continue
    }

    if ($t -match '\{\s*$') {
      $depth++
      $out += $line
      continue
    }

    if ($t -eq '}') {
      $depth--
      if ($depth -gt 0) { $out += ($line + ',') } else { $out += $line }
      continue
    }

    if ($depth -gt 0) {
      if ($t -match '=\s*$') {
        # a field whose value is a table on the following lines
        $out += $line
      } else {
        $out += ($line + ',')
      }
    } else {
      $out += $line
    }
  }

  return ($out -join "`n")
}

$tables = @(
  @{ name = 'ENTITIES';   file = 'legacy_entities' },
  @{ name = 'PARAMETERS'; file = 'legacy_params' },
  @{ name = 'MATERIALS';  file = 'legacy_materials' },
  @{ name = 'LIQUIDS';    file = 'legacy_liquids' },
  @{ name = 'MONSTERS';   file = 'legacy_monsters' },
  @{ name = 'WEAPONS';    file = 'legacy_weapons' },
  @{ name = 'PICKUPS';    file = 'legacy_pickups' }
)

foreach ($t in $tables) {
  $block = Extract-Table $raw $t.name
  $block = Add-Commas $block

  $text = "-- Converted from Oblige 4.28 games/4TAK.lua`n" +
          "TAK4_LEGACY_$($t.name) = $block`n"

  $path = Join-Path $OutDir "$($t.file).lua"
  Set-Content -Path $path -Value $text -Encoding utf8
  Write-Output "wrote $path"
}
