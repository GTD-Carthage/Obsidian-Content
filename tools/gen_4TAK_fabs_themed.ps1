# Generates the themed 4TAK fab variants (walls, windows, lights,
# decor, floors).
#
# Run from the repository root:  pwsh -File tools/gen_tak4_fabs_themed.ps1
#
# The wall / window maps use placeholder texture names (WALL, TRIM, ...)
# which the manifests resolve through the room skin, so the same fab
# inherits each room theme's palette.  Fixed accent textures give each
# group its own character.

. "$PSScriptRoot/4TAKmap_lib.ps1"

$root = Join-Path $PSScriptRoot '..\games\4TAK\fabs'

function Write-Manifest([string]$path, [string]$text) {
  New-Item -ItemType Directory -Force (Split-Path $path) | Out-Null
  Set-Content -Path $path -Value $text -Encoding utf8
  Write-Output "wrote $path"
}

function New-WorldMap {
  $map = New-TAK4Map
  $world = New-TAK4Entity 'worldspawn' @{ mapversion = '220' }
  Add-TAK4Entity $map $world
  return @{ map = $map; world = $world }
}

#----------------------------------------------------------------
# wall fabs : 128 wide, 16 thick, 128 tall
#
# WALL is skinned from the room theme, TRIM from the same palette.
#----------------------------------------------------------------

function New-Wall {
  $m = New-WorldMap
  Add-TAK4Box $m.world 0 0 0 128 16 128 'WALL'
  return $m
}

# --- BASE_TECH : ribbed wall with a computer bank and light strip ---

$m = New-Wall
Add-TAK4Box $m.world 0 0 0 12 24 128 'TRIM'
Add-TAK4Box $m.world 116 0 0 128 24 128 'TRIM'
Add-TAK4Box $m.world 20 16 32 108 20 96 'e1u1/comp1_1'
Add-TAK4Box $m.world 20 16 104 108 20 112 'e1u1/baselt_2'
Add-TAK4Box $m.world 20 16 16 108 20 24 'e1u1/support1_1'
Save-TAK4Map $m.map (Join-Path $root 'wall\4TAK_wall_tech.map')

Write-Manifest (Join-Path $root 'wall\4TAK_wall_tech.lua') @'
--
-- 4TAK BASE_TECH wall : ribs, computer bank, light strip
--

PREFABS.TAK4_Wall_Tech =
{
  file   = "wall/4TAK_wall_tech.map",

  prob   = 500,

  where  = "seeds",
  shape  = "any",
  key    = "any",

  group  = "BASE_TECH",

  x_fit  = "stretch",

  bound_z1 = 0,

  tex_WALL = "?wall",
  tex_TRIM = "?wall",
}
'@

# --- BASE_HANGAR : heavy buttresses and an overhead beam ---

$m = New-Wall
Add-TAK4Box $m.world 0 0 0 20 32 128 'TRIM'
Add-TAK4Box $m.world 108 0 0 128 32 128 'TRIM'
Add-TAK4Box $m.world 20 16 112 108 24 128 'e1u1/ceil1_1'
Add-TAK4Box $m.world 20 16 0 108 20 8 'e1u1/floor3_3'
Add-TAK4Box $m.world 20 16 96 108 20 104 'e1u1/support1_1'
Save-TAK4Map $m.map (Join-Path $root 'wall\4TAK_wall_hangar.map')

Write-Manifest (Join-Path $root 'wall\4TAK_wall_hangar.lua') @'
--
-- 4TAK BASE_HANGAR wall : heavy buttresses, overhead beam
--

PREFABS.TAK4_Wall_Hangar =
{
  file   = "wall/4TAK_wall_hangar.map",

  prob   = 500,

  where  = "seeds",
  shape  = "any",
  key    = "any",

  group  = "BASE_HANGAR",

  x_fit  = "stretch",

  bound_z1 = 0,

  tex_WALL = "?wall",
  tex_TRIM = "?wall",
}
'@

# --- IND_PIPE : three horizontal pipe runs ---

$m = New-Wall
foreach ($z in @(20, 52, 84)) {
  Add-TAK4Box $m.world 8 16 $z 120 28 ($z + 16) 'e2u1/metal6_1'
}
Add-TAK4Box $m.world 8 16 8 24 32 112 'e2u1/support1_1'
Add-TAK4Box $m.world 104 16 8 120 32 112 'e2u1/support1_1'
Save-TAK4Map $m.map (Join-Path $root 'wall\4TAK_wall_pipe.map')

Write-Manifest (Join-Path $root 'wall\4TAK_wall_pipe.lua') @'
--
-- 4TAK IND_PIPE wall : pipe runs and brackets
--

PREFABS.TAK4_Wall_Pipe =
{
  file   = "wall/4TAK_wall_pipe.map",

  prob   = 500,

  where  = "seeds",
  shape  = "any",
  key    = "any",

  group  = "IND_PIPE",

  x_fit  = "stretch",

  bound_z1 = 0,

  tex_WALL = "?wall",
}
'@

# --- IND_STORAGE : shelving recesses ---

$m = New-Wall
foreach ($z in @(16, 64)) {
  Add-TAK4Box $m.world 16 16 $z 112 20 ($z + 32) 'e2u1/plate5_2'
  Add-TAK4Box $m.world 16 16 ($z + 32) 112 24 ($z + 36) 'e2u1/support1_1'
}
Add-TAK4Box $m.world 16 16 48 24 24 64 'e2u1/support1_1'
Add-TAK4Box $m.world 104 16 48 112 24 64 'e2u1/support1_1'
Save-TAK4Map $m.map (Join-Path $root 'wall\4TAK_wall_storage.map')

Write-Manifest (Join-Path $root 'wall\4TAK_wall_storage.lua') @'
--
-- 4TAK IND_STORAGE wall : shelves and supports
--

PREFABS.TAK4_Wall_Storage =
{
  file   = "wall/4TAK_wall_storage.map",

  prob   = 500,

  where  = "seeds",
  shape  = "any",
  key    = "any",

  group  = "IND_STORAGE",

  x_fit  = "stretch",

  bound_z1 = 0,

  tex_WALL = "?wall",
}
'@

# --- CITY_BRICK : arched brick inset ---

$m = New-Wall
Add-TAK4Box $m.world 0 16 0 24 24 96 'e3u1/brick1_1'
Add-TAK4Box $m.world 104 16 0 128 24 96 'e3u1/brick1_1'
Add-TAK4Box $m.world 0 16 96 128 24 112 'e3u1/brick1_1'
Add-TAK4Box $m.world 24 16 0 104 20 96 'e3u1/geowal_02'
Add-TAK4Box $m.world 24 16 88 104 24 96 'e3u1/support1_1'
Save-TAK4Map $m.map (Join-Path $root 'wall\4TAK_wall_brick.map')

Write-Manifest (Join-Path $root 'wall\4TAK_wall_brick.lua') @'
--
-- 4TAK CITY_BRICK wall : brick arch and inset
--

PREFABS.TAK4_Wall_Brick =
{
  file   = "wall/4TAK_wall_brick.map",

  prob   = 500,

  where  = "seeds",
  shape  = "any",
  key    = "any",

  group  = "CITY_BRICK",

  x_fit  = "stretch",

  bound_z1 = 0,

  tex_WALL = "?wall",
}
'@

# --- CITY_OFFICE : window band with mullions ---

$m = New-Wall
Add-TAK4Box $m.world 16 16 48 112 20 96 'e3u1/window4_1'
Add-TAK4Box $m.world 12 16 44 116 24 48 'e3u1/support1_1'
Add-TAK4Box $m.world 12 16 96 116 24 100 'e3u1/support1_1'
Add-TAK4Box $m.world 48 16 48 52 22 96 'e3u1/support1_1'
Add-TAK4Box $m.world 76 16 48 80 22 96 'e3u1/support1_1'
Save-TAK4Map $m.map (Join-Path $root 'wall\4TAK_wall_office.map')

Write-Manifest (Join-Path $root 'wall\4TAK_wall_office.lua') @'
--
-- 4TAK CITY_OFFICE wall : window band and mullions
--

PREFABS.TAK4_Wall_Office =
{
  file   = "wall/4TAK_wall_office.map",

  prob   = 500,

  where  = "seeds",
  shape  = "any",
  key    = "any",

  group  = "CITY_OFFICE",

  x_fit  = "stretch",

  bound_z1 = 0,

  tex_WALL = "?wall",
}
'@

#----------------------------------------------------------------
# window fabs : 128 wide edge window, 32 deep
#----------------------------------------------------------------

function New-Window {
  param([string]$pane)

  $m = New-WorldMap
  Add-TAK4Box $m.world 0 0 -16 128 32 0   'WALL'
  Add-TAK4Box $m.world 0 0 128 128 32 144 'WALL'
  Add-TAK4Box $m.world 0 0 0 16 32 128   'TRIM'
  Add-TAK4Box $m.world 112 0 0 128 32 128 'TRIM'
  Add-TAK4Box $m.world 16 0 0 112 32 32  'TRIM'
  Add-TAK4Box $m.world 16 0 96 112 32 128 'TRIM'
  Add-TAK4Box $m.world 16 12 32 112 20 96 $pane
  Add-TAK4Point $m.map 'light' 64 16 110 @{ light = '160' }
  return $m
}

$window_manifest = @'
--
-- 4TAK themed window : {DESC}
--

PREFABS.{NAME} =
{
  file   = "window/{FILE}.map",

  prob   = 500,

  where  = "edge",
  kind   = "window",

  shape  = "any",
  group  = "{GROUP}",
  key    = "any",

  seed_w = 1,

  deep = 16,
  over = 16,

  x_fit  = "stretch",

  bound_z1 = 0,
  bound_z2 = 128,

  tex_WALL = "?wall",
  tex_TRIM = "?wall",
}
'@

function Write-Window([string]$file, [string]$name, [string]$group, [string]$desc, [string]$pane, [scriptblock]$extra) {
  $m = New-Window $pane
  if ($extra) { & $extra $m }
  Save-TAK4Map $m.map (Join-Path $root "window\$file.map")

  $text = $window_manifest.Replace('{DESC}', $desc).Replace('{NAME}', $name).Replace('{GROUP}', $group).Replace('{FILE}', $file)
  Write-Manifest (Join-Path $root "window\$file.lua") $text
}

# --- barred : metal bars across the pane ---

Write-Window 'tak4_window_barred' 'TAK4_Window_Barred' 'barred' 'barred pane' 'e1u1/window1' {
  param($m)
  Add-TAK4Box $m.world 24 8 32 28 12 96 'e1u1/metal1_1'
  Add-TAK4Box $m.world 48 8 32 52 12 96 'e1u1/metal1_1'
  Add-TAK4Box $m.world 76 8 32 80 12 96 'e1u1/metal1_1'
  Add-TAK4Box $m.world 100 8 32 104 12 96 'e1u1/metal1_1'
}

# --- tall : narrow tall opening ---

$m = New-WorldMap
Add-TAK4Box $m.world 0 0 -16 128 32 0 'WALL'
Add-TAK4Box $m.world 0 0 128 128 32 144 'WALL'
Add-TAK4Box $m.world 0 0 0 32 32 128   'TRIM'
Add-TAK4Box $m.world 96 0 0 128 32 128 'TRIM'
Add-TAK4Box $m.world 32 0 0 96 32 16  'TRIM'
Add-TAK4Box $m.world 32 0 112 96 32 128 'TRIM'
Add-TAK4Box $m.world 32 12 16 96 20 112 'e1u1/window1'
Add-TAK4Box $m.world 56 12 16 60 16 112 'e1u1/metal1_1'
Add-TAK4Point $m.map 'light' 64 16 110 @{ light = '160' }
Save-TAK4Map $m.map (Join-Path $root 'window\4TAK_window_tall.map')

Write-Manifest (Join-Path $root 'window\4TAK_window_tall.lua') @'
--
-- 4TAK themed window : tall opening
--

PREFABS.TAK4_Window_Tall =
{
  file   = "window/4TAK_window_tall.map",

  prob   = 500,

  where  = "edge",
  kind   = "window",

  shape  = "any",
  group  = "tall",
  key    = "any",

  seed_w = 1,

  deep = 16,
  over = 16,

  x_fit  = "stretch",

  bound_z1 = 0,
  bound_z2 = 128,

  tex_WALL = "?wall",
  tex_TRIM = "?wall",
}
'@

# --- grate : industrial grate pane ---

Write-Window 'tak4_window_grate' 'TAK4_Window_Grate' 'grate' 'grate pane' 'e2u1/crush1_1' {
  param($m)
  Add-TAK4Box $m.world 16 8 32 24 12 96 'e2u1/support1_1'
  Add-TAK4Box $m.world 104 8 32 112 12 96 'e2u1/support1_1'
}

# --- city : warm window with sill ---

$m = New-WorldMap
Add-TAK4Box $m.world 0 0 -16 128 32 0 'WALL'
Add-TAK4Box $m.world 0 0 128 128 32 144 'WALL'
Add-TAK4Box $m.world 0 0 0 16 32 128   'TRIM'
Add-TAK4Box $m.world 112 0 0 128 32 128 'TRIM'
Add-TAK4Box $m.world 16 0 0 112 32 32  'TRIM'
Add-TAK4Box $m.world 16 0 96 112 32 128 'TRIM'
Add-TAK4Box $m.world 16 12 32 112 20 96 'e3u1/window4_1'
Add-TAK4Box $m.world 16 20 28 112 28 32 'e3u1/support1_1'
Add-TAK4Box $m.world 48 12 32 52 18 96 'e3u1/support1_1'
Add-TAK4Box $m.world 76 12 32 80 18 96 'e3u1/support1_1'
Add-TAK4Point $m.map 'light' 64 16 110 @{ light = '160' }
Save-TAK4Map $m.map (Join-Path $root 'window\4TAK_window_city.map')

Write-Manifest (Join-Path $root 'window\4TAK_window_city.lua') @'
--
-- 4TAK themed window : city window with sill
--

PREFABS.TAK4_Window_City =
{
  file   = "window/4TAK_window_city.map",

  prob   = 500,

  where  = "edge",
  kind   = "window",

  shape  = "any",
  group  = "city",
  key    = "any",

  seed_w = 1,

  deep = 16,
  over = 16,

  x_fit  = "stretch",

  bound_z1 = 0,
  bound_z2 = 128,

  tex_WALL = "?wall",
  tex_TRIM = "?wall",
}
'@

#----------------------------------------------------------------
# light fabs : one per light colour
#----------------------------------------------------------------

$light_fabs = @(
  @{ name = 'TAK4_Light_White';  color = 'white';  tex = 'e1u1/metal1_1';  light = 200; rgb = $null },
  @{ name = 'TAK4_Light_Blue';   color = 'blue';   tex = 'e1u1/comp1_1';   light = 180; rgb = '0.4 0.6 1' },
  @{ name = 'TAK4_Light_Orange'; color = 'orange'; tex = 'e2u1/metal6_1';  light = 200; rgb = '1 0.55 0.2' },
  @{ name = 'TAK4_Light_Yellow'; color = 'yellow'; tex = 'e1u1/baselt_2';  light = 220; rgb = '1 1 0.5' },
  @{ name = 'TAK4_Light_Red';    color = 'red';    tex = 'e1u1/alarm1';    light = 180; rgb = '1 0.2 0.2' },
  @{ name = 'TAK4_Light_Green';  color = 'green';  tex = 'e2u1/compu1_2';  light = 180; rgb = '0.4 1 0.4' },
  @{ name = 'TAK4_Light_Beige';  color = 'beige';  tex = 'e3u1/citlit1_1'; light = 200; rgb = '1 0.9 0.7' }
)

foreach ($L in $light_fabs) {
  $m = New-WorldMap
  Add-TAK4Box $m.world 0 0 0 32 32 8 $L.tex

  $ent_keys = @{ light = "$($L.light)" }
  if ($L.rgb) { $ent_keys['color'] = $L.rgb }
  Add-TAK4Point $m.map 'light' 16 16 16 $ent_keys

  $slug = ($L.name.ToLower() -replace '^tak4_light_', '')
  Save-TAK4Map $m.map (Join-Path $root "light\4TAK_light_$slug.map")

  $color_line = ''
  if ($L.color) { $color_line = "  light_color = `"$($L.color)`",`n" }

  Write-Manifest (Join-Path $root "light\4TAK_light_$slug.lua") @"
--
-- 4TAK light fixture : $($L.color)
--

PREFABS.$($L.name) =
{
  file   = "light/4TAK_light_$slug.map",

  prob   = 2000,

  where  = "point",
  kind   = "light",

$color_line
  size   = 32,
}
"@
}

#----------------------------------------------------------------
# decor fabs
#----------------------------------------------------------------

# --- industrial pipe cluster ---

$m = New-WorldMap
Add-TAK4Box $m.world 0 0 0 32 32 8 'e2u1/support1_1'
Add-TAK4Box $m.world 4 4 8 12 28 64 'e2u1/metal6_1'
Add-TAK4Box $m.world 20 4 8 28 28 48 'e2u1/metal6_1'
Add-TAK4Box $m.world 4 4 64 28 28 72 'e2u1/metal6_1'
Save-TAK4Map $m.map (Join-Path $root 'decor\4TAK_decor_pipes.map')

Write-Manifest (Join-Path $root 'decor\4TAK_decor_pipes.lua') @'
--
-- 4TAK decor : industrial pipe cluster
--

PREFABS.TAK4_Decor_Pipes =
{
  file   = "decor/4TAK_decor_pipes.map",

  prob   = 2500,

  where  = "point",
  kind   = "decor",

  size   = 32,
}
'@

# --- base terminal ---

$m = New-WorldMap
Add-TAK4Box $m.world 0 0 0 32 24 8 'e1u1/support1_1'
Add-TAK4Box $m.world 4 4 8 28 20 40 'e1u1/comp1_1'
Add-TAK4Box $m.world 4 4 40 28 20 44 'e1u1/metal1_1'
Save-TAK4Map $m.map (Join-Path $root 'decor\4TAK_decor_terminal.map')

Write-Manifest (Join-Path $root 'decor\4TAK_decor_terminal.lua') @'
--
-- 4TAK decor : computer terminal
--

PREFABS.TAK4_Decor_Terminal =
{
  file   = "decor/4TAK_decor_terminal.map",

  prob   = 2500,

  where  = "point",
  kind   = "decor",

  size   = 32,
}
'@

# --- city lamp post ---

$m = New-WorldMap
Add-TAK4Box $m.world 12 12 0 20 20 96 'e3u1/support1_1'
Add-TAK4Box $m.world 4 4 96 28 28 104 'e3u1/citlit1_1'
Add-TAK4Point $m.map 'light' 16 16 104 @{ light = '140' }
Save-TAK4Map $m.map (Join-Path $root 'decor\4TAK_decor_lamp.map')

Write-Manifest (Join-Path $root 'decor\4TAK_decor_lamp.lua') @'
--
-- 4TAK decor : city lamp post
--

PREFABS.TAK4_Decor_Lamp =
{
  file   = "decor/4TAK_decor_lamp.map",

  prob   = 2000,

  where  = "point",
  kind   = "decor",

  size   = 32,
}
'@

#----------------------------------------------------------------
# floor fabs
#----------------------------------------------------------------

# --- grate floor slab ---

$m = New-WorldMap
Add-TAK4Box $m.world 0 0 -16 128 128 0 'e1u1/grate1_1'
Add-TAK4Box $m.world 0 0 -8 8 128 0 'e1u1/metal1_1'
Add-TAK4Box $m.world 120 0 -8 128 128 0 'e1u1/metal1_1'
Save-TAK4Map $m.map (Join-Path $root 'floor\4TAK_floor_grate.map')

Write-Manifest (Join-Path $root 'floor\4TAK_floor_grate.lua') @'
--
-- 4TAK themed floor : grate slab
--

PREFABS.TAK4_Floor_Grate =
{
  file   = "floor/4TAK_floor_grate.map",

  prob   = 400,

  where  = "seeds",

  shape  = "any",
  group  = "any",
  key    = "any",

  seed_w = 1,
  seed_h = 1,

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = 0,
}
'@

# --- tech floor slab ---

$m = New-WorldMap
Add-TAK4Box $m.world 0 0 -16 128 128 0 'e2u1/floor3_7'
Add-TAK4Box $m.world 16 16 0 112 112 4 'e2u1/plate5_2'
Add-TAK4Box $m.world 16 16 4 112 112 8 'e2u1/support1_1'
Save-TAK4Map $m.map (Join-Path $root 'floor\4TAK_floor_tech.map')

Write-Manifest (Join-Path $root 'floor\4TAK_floor_tech.lua') @'
--
-- 4TAK themed floor : tech platform
--

PREFABS.TAK4_Floor_Tech =
{
  file   = "floor/4TAK_floor_tech.map",

  prob   = 400,

  where  = "seeds",

  shape  = "any",
  group  = "any",
  key    = "any",

  seed_w = 1,
  seed_h = 1,

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = 0,
}
'@
