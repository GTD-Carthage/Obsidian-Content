param(
  [Parameter(Mandatory = $true)][string]$Fgd,
  [Parameter(Mandatory = $true)][string]$Out
)

$ErrorActionPreference = 'Stop'

$entries = [ordered]@{}

$text = Get-Content $Fgd -Raw

# Definitions can span several lines.  Split on the @Class marker at the
# start of a line, then parse each block as a whole.
$blocks = [regex]::Split($text, '(?m)^@')

foreach ($block in $blocks) {
  if ($block -notmatch '^\s*(Point|Solid|Base|Group|World)Class') { continue }

  $m = [regex]::Match($block, '=\s*([A-Za-z0-9_]+)\s*:\s*"([^"]*)"')
  if (-not $m.Success) { continue }

  $name = $m.Groups[1].Value
  $desc = $m.Groups[2].Value -replace '\\', '\\' -replace '"', '\"'

  $size = $null
  $sm = [regex]::Match($block, 'size\(\s*(-?[\d.]+)\s+(-?[\d.]+)\s+(-?[\d.]+)\s*,\s*(-?[\d.]+)\s+(-?[\d.]+)\s+(-?[\d.]+)\s*\)')
  if ($sm.Success) {
    $size = ($sm.Groups | Select-Object -Skip 1 | ForEach-Object { $_.Value }) -join ' '
  }

  $entries[$name] = [pscustomobject]@{ Desc = $desc; Size = $size }
}

$sb = [System.Text.StringBuilder]::new()
[void]$sb.Append("-- Generated from the 4TAK 4TAK FGD. Do not edit by hand.`n")
[void]$sb.Append("-- Source: https://github.com/qbism/4TAK-dll (fgd/4TAK.fgd)`n`n")
[void]$sb.Append("TAK4_FGD =`n{`n")

foreach ($key in $entries.Keys) {
  $e = $entries[$key]
  [void]$sb.AppendFormat("  {0} = {{ classname = `"{1}`", desc = `"{2}`"{3} }},`n",
    $key, $key, $e.Desc,
    $(if ($e.Size) { ", size = `"$($e.Size)`"" } else { '' }))
}

[void]$sb.Append("}`n")

New-Item -ItemType Directory -Force (Split-Path $Out) | Out-Null
Set-Content -Path $Out -Value $sb.ToString() -Encoding utf8

Write-Output "wrote $Out ($($entries.Count) entities)"
