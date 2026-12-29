# Create a q2tool copy with a larger stack reserve.
#
#   pwsh -File tools/patch_q2tool_stack.ps1 -TAK4Tool C:\Users\PC\4TAK\q2tool.exe -Out build\q2tool_bigstack.exe
#
# q2tools creates its worker threads with the executable's default stack
# size, which overflows on very large maps.  editbin can raise it without
# rebuilding the compiler.

param(
  [Parameter(Mandatory = $true)][string]$TAK4Tool,
  [Parameter(Mandatory = $true)][string]$Out,
  [int]$StackMB = 64
)

$ErrorActionPreference = 'Stop'

$editbin = Get-ChildItem 'C:\Program Files\Microsoft Visual Studio' -Recurse -Filter editbin.exe -ErrorAction SilentlyContinue |
  Where-Object { $_.FullName -match 'Hostx64\\x64' } |
  Select-Object -First 1 -ExpandProperty FullName

if (-not $editbin) {
  throw "editbin.exe not found (install the MSVC C++ tools)"
}

New-Item -ItemType Directory -Force (Split-Path $Out) | Out-Null
Copy-Item $TAK4Tool $Out -Force

$stack = $StackMB * 1024 * 1024

& $editbin "/STACK:$stack" $Out | Out-Null

if ($LASTEXITCODE -ne 0) {
  throw "editbin failed"
}

Write-Output "patched $Out with a $StackMB MB stack"
