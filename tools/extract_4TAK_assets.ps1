# Extract the loose assets q2tool needs from a 4TAK baseq2 install.
#
#   pwsh -File tools/extract_tak4_assets.ps1 -Baseq2 C:\Users\PC\4TAK\baseq2 -OutDir build\q2assets
#
# q2tool does not read assets from .pak files, so textures and the
# lighting colormap must exist as loose files in the basedir.

param(
  [Parameter(Mandatory = $true)][string]$Baseq2,
  [Parameter(Mandatory = $true)][string]$OutDir
)

$ErrorActionPreference = 'Stop'

function Extract-Pak([string]$Pak, [string]$OutDir, [string[]]$Include) {
  $bytes = [IO.File]::ReadAllBytes($Pak)
  if ([Text.Encoding]::ASCII.GetString($bytes, 0, 4) -ne 'PACK') { return 0 }

  $dirofs = [BitConverter]::ToInt32($bytes, 4)
  $dirlen = [BitConverter]::ToInt32($bytes, 8)
  $count  = [int]($dirlen / 64)
  $n = 0

  for ($i = 0; $i -lt $count; $i++) {
    $base = $dirofs + $i * 64
    $name = [Text.Encoding]::ASCII.GetString($bytes, $base, 56).TrimEnd([char]0)
    $ofs  = [BitConverter]::ToInt32($bytes, $base + 56)
    $len  = [BitConverter]::ToInt32($bytes, $base + 60)

    $match = $false
    foreach ($pattern in $Include) { if ($name -like $pattern) { $match = $true; break } }
    if (-not $match) { continue }

    $rel   = $name -replace '[\\/]', [IO.Path]::DirectorySeparatorChar
    $dest  = Join-Path $OutDir $rel

    New-Item -ItemType Directory -Force (Split-Path $dest) | Out-Null

    $buf = New-Object byte[] $len
    [Array]::Copy($bytes, $ofs, $buf, 0, $len)
    [IO.File]::WriteAllBytes($dest, $buf)
    $n++
  }

  return $n
}

$include = @('textures*', 'pics/colormap.pcx')
$total = 0

foreach ($pak in Get-ChildItem $Baseq2 -Filter *.pak | Sort-Object Name) {
  $count = Extract-Pak $pak.FullName $OutDir $include
  if ($count -gt 0) { Write-Output "$($pak.Name): $count files" }
  $total += $count
}

Write-Output "extracted $total files to $OutDir"
