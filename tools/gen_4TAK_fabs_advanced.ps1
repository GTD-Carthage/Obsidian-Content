# Advanced 4TAK fabs.
# Run from the repository root:  pwsh -File tools/gen_tak4_fabs_advanced.ps1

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
# curved stairs, 64 rise, half turn
#----------------------------------------------------------------

$m = New-WorldMap
$map = $m.map; $world = $m.world

$cx = 96; $cy = 0; $r1 = 32; $r2 = 96

for ($i = 0; $i -lt 8; $i++) {
  $a1 = [math]::PI * (1 - $i / 8)
  $a2 = [math]::PI * (1 - ($i + 1) / 8)
  $zt = ($i + 1) * 8

  $pts = @(
    ($cx + $r1 * [math]::Cos($a1)), ($cy + $r1 * [math]::Sin($a1)),
    ($cx + $r2 * [math]::Cos($a1)), ($cy + $r2 * [math]::Sin($a1)),
    ($cx + $r2 * [math]::Cos($a2)), ($cy + $r2 * [math]::Sin($a2)),
    ($cx + $r1 * [math]::Cos($a2)), ($cy + $r1 * [math]::Sin($a2))
  )

  Add-TAK4Prism $world $pts ($zt - 16) $zt 'e1u1/floor3_1'
}

Add-TAK4Box $world 64 64 0 128 128 64 'e1u1/metal1_1'
Add-TAK4Point $map 'light' 96 96 80 @{ light = '180' }

Save-TAK4Map $map (Join-Path $root 'stairs\4TAK_curve_stair.map')

Write-Manifest (Join-Path $root 'stairs\4TAK_curve_stair.lua') @'
--
-- 4TAK curved stair, 64 unit rise
--

PREFABS.TAK4_Curve_Stair =
{
  file   = "stairs/4TAK_curve_stair.map",

  prob   = 400,

  where  = "seeds",
  shape  = "U",

  seed_w = 2,
  seed_h = 2,

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = 0,
  bound_z2 = 128,

  delta_h = 64,
}
'@

#----------------------------------------------------------------
# spiral stairs, 128 rise, full turn
#----------------------------------------------------------------

$m = New-WorldMap
$map = $m.map; $world = $m.world

$cx = 96; $cy = 96; $r1 = 32; $r2 = 96

for ($i = 0; $i -lt 16; $i++) {
  $a1 = 2 * [math]::PI * ($i / 16)
  $a2 = 2 * [math]::PI * (($i + 1) / 16)
  $zt = ($i + 1) * 8

  $pts = @(
    ($cx + $r1 * [math]::Cos($a1)), ($cy + $r1 * [math]::Sin($a1)),
    ($cx + $r2 * [math]::Cos($a1)), ($cy + $r2 * [math]::Sin($a1)),
    ($cx + $r2 * [math]::Cos($a2)), ($cy + $r2 * [math]::Sin($a2)),
    ($cx + $r1 * [math]::Cos($a2)), ($cy + $r1 * [math]::Sin($a2))
  )

  Add-TAK4Prism $world $pts ($zt - 16) $zt 'e1u1/floor3_1'
}

Add-TAK4Box $world 64 64 0 128 128 128 'e1u1/metal1_1'
Add-TAK4Point $map 'light' 96 96 96 @{ light = '180' }

Save-TAK4Map $map (Join-Path $root 'stairs\4TAK_spiral_stair.map')

Write-Manifest (Join-Path $root 'stairs\4TAK_spiral_stair.lua') @'
--
-- 4TAK spiral stair, 128 unit rise
--

PREFABS.TAK4_Spiral_Stair =
{
  file   = "stairs/4TAK_spiral_stair.map",

  prob   = 250,

  where  = "seeds",
  shape  = "U",

  seed_w = 2,
  seed_h = 2,

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = 0,
  bound_z2 = 192,

  delta_h = 128,
}
'@

#----------------------------------------------------------------
# elevator with call buttons
#----------------------------------------------------------------

$m = New-WorldMap
$map = $m.map; $world = $m.world

Add-TAK4Box $world 0 0 -80 128 128 -64  'e1u1/floor3_1'
Add-TAK4Box $world 0 0 128 128 128 144  'e1u1/ceil1_1'
Add-TAK4Box $world 0 0 -80 16 128 128   'e1u1/metal1_1'
Add-TAK4Box $world 112 0 -80 128 128 128 'e1u1/metal1_1'
Add-TAK4Box $world 16 0 -80 112 16 128  'e1u1/metal1_1'
Add-TAK4Box $world 16 112 -80 112 128 128 'e1u1/metal1_1'

$plat = New-TAK4Entity 'func_plat' @{ targetname = '__AUTO__'; height = '64'; speed = '200'; wait = '3'; lip = '0' }
Add-TAK4Box $plat 16 0 0 112 128 8 'e1u1/floor3_1'
Add-TAK4Entity $map $plat

$btn = New-TAK4Entity 'func_button' @{ target = '__AUTO__'; speed = '100'; wait = '1' }
Add-TAK4Box $btn 16 16 -64 32 32 -48 'e1u1/baselt_2'
Add-TAK4Entity $map $btn

$btn = New-TAK4Entity 'func_button' @{ target = '__AUTO__'; speed = '100'; wait = '1' }
Add-TAK4Box $btn 16 16 0 32 32 16 'e1u1/baselt_2'
Add-TAK4Entity $map $btn

Add-TAK4Point $map 'light' 64 64 96 @{ light = '200' }

Save-TAK4Map $map (Join-Path $root 'stairs\4TAK_button_lift.map')

Write-Manifest (Join-Path $root 'stairs\4TAK_button_lift.lua') @'
--
-- 4TAK elevator with call buttons
--
-- __AUTO__ targetnames are made unique per fab instance by the loader.
--

PREFABS.TAK4_Button_Lift =
{
  file   = "stairs/4TAK_button_lift.map",

  prob   = 0, -- sealed shaft: unavailable until it has a usable doorway

  where  = "seeds",
  shape  = "I",

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = -80,
  bound_z2 = 144,

  delta_h = 64,
}
'@

#----------------------------------------------------------------
# switch and door
#----------------------------------------------------------------

$m = New-WorldMap
$map = $m.map; $world = $m.world

Add-TAK4Box $world 0 0 -16 128 128 0    'e1u1/floor3_1'
Add-TAK4Box $world 0 0 128 128 128 144  'e1u1/ceil1_1'
Add-TAK4Box $world 0 0 0 16 128 128     'e1u1/metal1_1'
Add-TAK4Box $world 112 0 0 128 128 128  'e1u1/metal1_1'
Add-TAK4Box $world 16 0 0 112 16 128    'e1u1/metal1_1'
Add-TAK4Box $world 16 112 0 112 128 128 'e1u1/metal1_1'

$door = New-TAK4Entity 'func_door' @{ targetname = '__AUTO__'; angle = '90'; speed = '200'; wait = '-1' }
Add-TAK4Box $door 16 56 0 112 72 96 'e1u1/metal2_1'
Add-TAK4Entity $map $door

$btn = New-TAK4Entity 'func_button' @{ target = '__AUTO__'; speed = '100'; wait = '1' }
Add-TAK4Box $btn 16 64 32 32 80 48 'e1u1/baselt_2'
Add-TAK4Entity $map $btn

Add-TAK4Point $map 'light' 64 64 110 @{ light = '180' }

Save-TAK4Map $map (Join-Path $root 'switch\4TAK_switch_door.map')

Write-Manifest (Join-Path $root 'switch\4TAK_switch_door.lua') @'
--
-- 4TAK switch and door
--

PREFABS.TAK4_Switch_Door =
{
  file   = "switch/4TAK_switch_door.map",

  prob   = 800,

  where  = "point",
  kind   = "switch",

  key    = "any",

  size   = 128,
}
'@

#----------------------------------------------------------------
# teleporter bridge
#----------------------------------------------------------------

$m = New-WorldMap
$map = $m.map; $world = $m.world

Add-TAK4Box $world 0 0 -80 256 128 -64  'e1u1/floor3_1'
Add-TAK4Box $world 0 0 128 256 128 144  'e1u1/ceil1_1'
Add-TAK4Box $world 0 0 -80 16 128 128   'e1u1/metal1_1'
Add-TAK4Box $world 240 0 -80 256 128 128 'e1u1/metal1_1'
Add-TAK4Box $world 16 0 -80 240 16 128  'e1u1/metal1_1'
Add-TAK4Box $world 16 112 -80 240 128 128 'e1u1/metal1_1'

Add-TAK4Box $world 16 16 -80 240 112 -64 'e1u1/brlava'

Add-TAK4Box $world 16 16 0 64 112 0 'e1u1/floor3_1'
Add-TAK4Box $world 192 16 0 240 112 0 'e1u1/floor3_1'

$tp = New-TAK4Entity 'trigger_teleport' @{ target = '__AUTO__' }
Add-TAK4Box $tp 24 40 0 48 88 64 'e1u1/metal1_1'
Add-TAK4Entity $map $tp

$dest = New-TAK4Entity 'misc_teleporter_dest' @{}
Add-TAK4Entity $map $dest
$dest.keys['targetname'] = '__AUTO__'
$dest.keys['origin'] = '216 64 8'

Add-TAK4Point $map 'misc_teleporter' 32 64 8
Add-TAK4Point $map 'light' 128 64 96 @{ light = '180' }

Save-TAK4Map $map (Join-Path $root 'teleporter\4TAK_tele_bridge.map')

Write-Manifest (Join-Path $root 'teleporter\4TAK_tele_bridge.lua') @'
--
-- 4TAK teleporter bridge across a lava pit
--

PREFABS.TAK4_Tele_Bridge =
{
  file   = "teleporter/4TAK_tele_bridge.map",

  prob   = 500,

  where  = "point",
  kind   = "teleporter",

  key    = "any",

  size   = 256,
}
'@

#----------------------------------------------------------------
# trap closet
#----------------------------------------------------------------

$m = New-WorldMap
$map = $m.map; $world = $m.world

Add-TAK4Box $world 0 0 -16 128 128 0    'e1u1/floor3_1'
Add-TAK4Box $world 0 0 128 128 128 144  'e1u1/ceil1_1'
Add-TAK4Box $world 0 0 0 16 128 128     'e1u1/metal1_1'
Add-TAK4Box $world 112 0 0 128 128 128  'e1u1/metal1_1'
Add-TAK4Box $world 16 0 0 112 16 128    'e1u1/metal1_1'
Add-TAK4Box $world 16 112 0 112 128 128 'e1u1/metal1_1'

$trig = New-TAK4Entity 'trigger_once' @{ target = '__AUTO__' }
Add-TAK4Box $trig 16 16 0 112 32 96 'e1u1/metal1_1'
Add-TAK4Entity $map $trig

$cage = New-TAK4Entity 'func_door' @{ targetname = '__AUTO__'; angle = '180'; speed = '200'; wait = '-1' }
Add-TAK4Box $cage 16 96 0 112 112 96 'e1u1/metal2_1'
Add-TAK4Entity $map $cage

foreach ($mx in @(40, 64, 88)) {
  $mon = New-TAK4Entity 'monster_soldier' @{ targetname = '__AUTO__'; spawnflags = '2'; angle = '270' }
  $mon.keys['origin'] = "$mx 104 0"
  Add-TAK4Entity $map $mon
}

Add-TAK4Point $map 'light' 64 64 110 @{ light = '160' }

Save-TAK4Map $map (Join-Path $root 'trap\4TAK_trap_closet.map')

Write-Manifest (Join-Path $root 'trap\4TAK_trap_closet.lua') @'
--
-- 4TAK trap closet: entering opens the cage and wakes the monsters
--

PREFABS.TAK4_Trap_Closet =
{
  file   = "trap/4TAK_trap_closet.map",

  prob   = 500,

  where  = "seeds",
  shape  = "any",

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = 0,
}
'@

#----------------------------------------------------------------
# themed wall fabs
#----------------------------------------------------------------

$walls = @(
  @{ key = 'TAK4_Wall_Base';        file = 'tak4_wall_base';        group = 'BASE';        tex = 'e1u1/metal2_1' },
  @{ key = 'TAK4_Wall_Industrial';  file = 'tak4_wall_industrial';  group = 'INDUSTRIAL';  tex = 'e2u1/bigmet1_1' },
  @{ key = 'TAK4_Wall_City';        file = 'tak4_wall_city';        group = 'CITY';        tex = 'e3u1/brick1_1' }
)

foreach ($w in $walls) {
  $m = New-WorldMap
  $map = $m.map; $world = $m.world

  Add-TAK4Box $world 0 0 0 128 16 128 $w.tex
  Add-TAK4Box $world 16 16 16 112 20 112 'e1u1/ceil1_1'

  Save-TAK4Map $map (Join-Path $root "wall\$($w.file).map")

  Write-Manifest (Join-Path $root "wall\$($w.file).lua") @"
--
-- 4TAK $($w.group) wall
--

PREFABS.$($w.key) =
{
  file   = "wall/$($w.file).map",

  prob   = 500,

  where  = "seeds",
  shape  = "any",
  key    = "any",

  group  = "$($w.group)",

  x_fit  = "stretch",

  bound_z1 = 0,
}
"@
}

#----------------------------------------------------------------
# atrium: mezzanine ring over a lower pit
#----------------------------------------------------------------

$m = New-WorldMap
$map = $m.map; $world = $m.world

# ground floor ring around the pit
Add-TAK4Box $world 0 0 -16 256 64 0   'e1u1/floor3_1'
Add-TAK4Box $world 0 192 -16 256 256 0 'e1u1/floor3_1'
Add-TAK4Box $world 0 64 -16 64 192 0  'e1u1/floor3_1'
Add-TAK4Box $world 192 64 -16 256 192 0 'e1u1/floor3_1'

# sunken pit floor
Add-TAK4Box $world 64 64 -80 192 192 -64 'e1u1/floor3_1'

# outer walls and ceiling
Add-TAK4Box $world 0 0 0 16 256 256    'e1u1/metal1_1'
Add-TAK4Box $world 240 0 0 256 256 256 'e1u1/metal1_1'
Add-TAK4Box $world 16 0 0 240 16 256   'e1u1/metal1_1'
Add-TAK4Box $world 16 240 0 240 256 256 'e1u1/metal1_1'
Add-TAK4Box $world 0 0 256 256 256 272 'e1u1/ceil1_1'

# mezzanine ring
Add-TAK4Box $world 16 16 96 240 48 112   'e1u1/floor3_1'
Add-TAK4Box $world 16 208 96 240 240 112 'e1u1/floor3_1'
Add-TAK4Box $world 16 48 96 48 208 112   'e1u1/floor3_1'
Add-TAK4Box $world 208 48 96 240 208 112 'e1u1/floor3_1'

# mezzanine railings
Add-TAK4Box $world 16 48 112 240 56 144   'e1u1/grate1_1'
Add-TAK4Box $world 16 200 112 240 208 144 'e1u1/grate1_1'
Add-TAK4Box $world 48 56 112 56 200 144   'e1u1/grate1_1'
Add-TAK4Box $world 200 56 112 208 200 144 'e1u1/grate1_1'

# stairs up to the mezzanine (south side, six steps)
for ($i = 0; $i -lt 6; $i++) {
  $y1 = 48 + $i * 32
  $y2 = $y1 + 32
  $z  = ($i + 1) * 16
  Add-TAK4Box $world 48 $y1 0 80 $y2 $z 'e1u1/floor3_1'
}

# bridge across the pit at ground level
Add-TAK4Box $world 64 112 0 192 144 8 'e1u1/floor3_1'

# important item on the mezzanine
Add-TAK4Point $map 'obsidian_spot' 128 224 112 @{ kind = 'important'; radius = '16'; height = '32' }

Add-TAK4Point $map 'light' 128 128 200 @{ light = '260' }

Save-TAK4Map $map (Join-Path $root 'decor\4TAK_atrium.map')

Write-Manifest (Join-Path $root 'decor\4TAK_atrium.lua') @'
--
-- 4TAK atrium: mezzanine ring, lower pit, bridge and vista item
--
-- TODO: multiple connected levels, balconies into neighbouring rooms,
-- controlled sight lines, and true stacked room volumes in the layout.
--

PREFABS.TAK4_Atrium =
{
  file   = "decor/4TAK_atrium.map",

  prob   = 1200,

  where  = "point",
  kind   = "decor",

  size   = 256,

  bound_z1 = -80,
  bound_z2 = 272,
}
'@

#----------------------------------------------------------------
# L-shaped stairs (two flights and a landing)
#----------------------------------------------------------------

$m = New-WorldMap
$map = $m.map; $world = $m.world

for ($i = 0; $i -lt 4; $i++) {
  $y1 = $i * 32
  $y2 = $y1 + 32
  Add-TAK4Box $world 0 $y1 -16 64 $y2 (($i + 1) * 8) 'e1u1/floor3_1'
}

Add-TAK4Box $world 0 128 -16 64 192 32 'e1u1/floor3_1'

for ($i = 0; $i -lt 4; $i++) {
  $x1 = 64 + $i * 32
  $x2 = $x1 + 32
  Add-TAK4Box $world $x1 128 -16 $x2 192 (32 + ($i + 1) * 8) 'e1u1/floor3_1'
}

Add-TAK4Point $map 'light' 96 96 96 @{ light = '200' }

Save-TAK4Map $map (Join-Path $root 'stairs\4TAK_l_stair.map')

Write-Manifest (Join-Path $root 'stairs\4TAK_l_stair.lua') @'
--
-- 4TAK L-shaped stair, 64 unit rise
--

PREFABS.TAK4_L_Stair =
{
  file   = "stairs/4TAK_l_stair.map",

  prob   = 400,

  where  = "seeds",
  shape  = "L",
  mirror_dest = "right",

  seed_w = 2,
  seed_h = 2,

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = 0,
  bound_z2 = 128,

  delta_h = 64,
}
'@

#----------------------------------------------------------------
# bridge with railings
#----------------------------------------------------------------

$m = New-WorldMap
$map = $m.map; $world = $m.world

Add-TAK4Box $world 0 0 0 128 128 8 'e1u1/floor3_1'
Add-TAK4Box $world 0 0 8 128 8 40 'e1u1/grate1_1'
Add-TAK4Box $world 0 120 8 128 128 40 'e1u1/grate1_1'
Add-TAK4Box $world 0 0 -64 16 16 0 'e1u1/metal1_1'
Add-TAK4Box $world 112 0 -64 128 16 0 'e1u1/metal1_1'
Add-TAK4Box $world 0 112 -64 16 128 0 'e1u1/metal1_1'
Add-TAK4Box $world 112 112 -64 128 128 0 'e1u1/metal1_1'

Add-TAK4Point $map 'light' 64 64 32 @{ light = '160' }

Save-TAK4Map $map (Join-Path $root 'bridge\4TAK_bridge.map')

Write-Manifest (Join-Path $root 'bridge\4TAK_bridge.lua') @'
--
-- 4TAK bridge with railings
--

PREFABS.TAK4_Bridge =
{
  file   = "bridge/4TAK_bridge.map",

  prob   = 600,

  where  = "seeds",
  shape  = "any",

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = -64,
  bound_z2 = 64,
}
'@

#----------------------------------------------------------------
# key pedestal
#----------------------------------------------------------------

$m = New-WorldMap
$map = $m.map; $world = $m.world

Add-TAK4Box $world 0 0 0 32 32 16 'e1u1/support1_1'
Add-TAK4Box $world 4 4 16 28 28 24 'e1u1/comp1_1'

Add-TAK4Point $map 'obsidian_spot' 16 16 24 @{ kind = 'important'; radius = '16'; height = '32' }
Add-TAK4Point $map 'light' 16 16 48 @{ light = '160' }

Save-TAK4Map $map (Join-Path $root 'item\4TAK_key_pedestal.map')

Write-Manifest (Join-Path $root 'item\4TAK_key_pedestal.lua') @'
--
-- 4TAK key / important item pedestal
--

PREFABS.TAK4_Key_Pedestal =
{
  file   = "item/4TAK_key_pedestal.map",

  prob   = 1500,

  where  = "point",
  kind   = "item",

  key    = "any",

  size   = 32,
}
'@

#----------------------------------------------------------------
# reactor set piece
#----------------------------------------------------------------

$m = New-WorldMap
$map = $m.map; $world = $m.world

Add-TAK4Box $world 0 0 0 128 128 16 'e1u1/metal1_1'
Add-TAK4Box $world 32 32 16 96 96 96 'e1u1/metal2_1'
Add-TAK4Box $world 40 40 96 88 88 112 'e1u1/comp1_1'
Add-TAK4Box $world 48 48 112 80 80 160 'e1u1/support1_1'
Add-TAK4Box $world 24 24 40 32 104 48 'e1u1/baselt_2'
Add-TAK4Box $world 96 24 40 104 104 48 'e1u1/baselt_2'

Add-TAK4Point $map 'obsidian_spot' 64 112 0 @{ kind = 'important'; radius = '16'; height = '32' }
Add-TAK4Point $map 'light' 64 64 120 @{ light = '260' }

Save-TAK4Map $map (Join-Path $root 'decor\4TAK_reactor.map')

Write-Manifest (Join-Path $root 'decor\4TAK_reactor.lua') @'
--
-- 4TAK reactor set piece
--

PREFABS.TAK4_Reactor =
{
  file   = "decor/4TAK_reactor.map",

  prob   = 1200,

  where  = "point",
  kind   = "decor",

  size   = 128,

  bound_z1 = 0,
  bound_z2 = 192,
}
'@

#----------------------------------------------------------------
# river: water channel between two banks
#----------------------------------------------------------------

$m = New-WorldMap
$map = $m.map; $world = $m.world

Add-TAK4Box $world 0 0 -32 64 256 8      'e1u1/metal1_1'
Add-TAK4Box $world 192 0 -32 256 256 8   'e1u1/metal1_1'
Add-TAK4Box $world 64 0 -48 192 256 -32  'e1u1/floor3_1'
Add-TAK4Box $world 64 0 -32 192 256 0    'e1u1/brwater' '32 0 0'

Add-TAK4Point $map 'light' 128 128 96 @{ light = '200' }

Save-TAK4Map $map (Join-Path $root 'hall\4TAK_river.map')

Write-Manifest (Join-Path $root 'hall\4TAK_river.lua') @'
--
-- 4TAK river hall
--

PREFABS.TAK4_River =
{
  file   = "hall/4TAK_river.map",

  prob   = 500,

  where  = "seeds",
  shape  = "any",

  seed_w = 2,
  seed_h = 2,

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = -48,
  bound_z2 = 128,
}
'@

#----------------------------------------------------------------
# underwater cave
#----------------------------------------------------------------

$m = New-WorldMap
$map = $m.map; $world = $m.world

Add-TAK4Box $world 0 0 -64 256 256 -48  'e2u1/basic1_1'
Add-TAK4Box $world 0 0 192 256 256 208  'e2u1/basic1_1'
Add-TAK4Box $world 0 0 -48 16 256 192   'e2u1/basic1_1'
Add-TAK4Box $world 240 0 -48 256 256 192 'e2u1/basic1_1'
Add-TAK4Box $world 16 0 -48 240 16 192   'e2u1/basic1_1'
Add-TAK4Box $world 16 240 -48 240 256 192 'e2u1/basic1_1'

# water fills the lower cave, leaving an air pocket near the ceiling
Add-TAK4Box $world 16 16 -48 240 240 64 'e1u1/brwater' '32 0 0'

Add-TAK4Point $map 'light' 128 128 120 @{ light = '220' }

Save-TAK4Map $map (Join-Path $root 'cave\4TAK_underwater_cave.map')

Write-Manifest (Join-Path $root 'cave\4TAK_underwater_cave.lua') @'
--
-- 4TAK underwater cave
--

PREFABS.TAK4_Underwater_Cave =
{
  file   = "cave/4TAK_underwater_cave.map",

  prob   = 400,

  where  = "seeds",
  shape  = "any",

  seed_w = 2,
  seed_h = 2,

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = -64,
  bound_z2 = 208,
}
'@

#----------------------------------------------------------------
# waterfall
#----------------------------------------------------------------

$m = New-WorldMap
$map = $m.map; $world = $m.world

Add-TAK4Box $world 0 0 0 32 32 192   'e2u1/basic1_1'
Add-TAK4Box $world 96 0 0 128 32 192 'e2u1/basic1_1'
Add-TAK4Box $world 32 0 128 96 32 192 'e2u1/basic1_1'
Add-TAK4Box $world 32 0 -16 96 32 0  'e1u1/floor3_1'
Add-TAK4Box $world 48 8 0 80 24 128 'e1u1/brwater' '32 0 0'
Add-TAK4Box $world 32 0 -16 96 32 0  'e1u1/brwater' '32 0 0'

Add-TAK4Point $map 'light' 64 16 150 @{ light = '180' }

Save-TAK4Map $map (Join-Path $root 'decor\4TAK_waterfall.map')

Write-Manifest (Join-Path $root 'decor\4TAK_waterfall.lua') @'
--
-- 4TAK waterfall
--

PREFABS.TAK4_Waterfall =
{
  file   = "decor/4TAK_waterfall.map",

  prob   = 800,

  where  = "point",
  kind   = "decor",

  size   = 128,

  bound_z1 = -16,
  bound_z2 = 192,
}
'@

#----------------------------------------------------------------
# extra lights and decorations
#----------------------------------------------------------------

$m = New-WorldMap
$map = $m.map; $world = $m.world

Add-TAK4Box $world 0 0 0 64 32 48 'e2u1/comp7_1'
Add-TAK4Box $world 8 32 8 56 36 40 'e1u1/comp1_1'
Add-TAK4Point $map 'light' 32 16 64 @{ light = '180'; _color = '0.8 0.9 1.0' }

Save-TAK4Map $map (Join-Path $root 'decor\4TAK_console.map')

Write-Manifest (Join-Path $root 'decor\4TAK_console.lua') @'
PREFABS.TAK4_Console =
{
  file   = "decor/4TAK_console.map",
  prob   = 2500,
  where  = "point",
  kind   = "decor",
  size   = 64,
}
'@

$m = New-WorldMap
$map = $m.map; $world = $m.world

Add-TAK4Box $world 0 0 0 32 32 32 'e1u1/box1_1'
Add-TAK4Box $world 32 0 0 64 32 32 'e1u1/box1_3'
Add-TAK4Box $world 0 0 32 32 32 64 'e1u1/box3_1'

Save-TAK4Map $map (Join-Path $root 'decor\4TAK_crates.map')

Write-Manifest (Join-Path $root 'decor\4TAK_crates.lua') @'
PREFABS.TAK4_Crates =
{
  file   = "decor/4TAK_crates.map",
  prob   = 3000,
  where  = "point",
  kind   = "decor",
  size   = 64,
}
'@

$m = New-WorldMap
$map = $m.map; $world = $m.world

Add-TAK4Box $world 0 0 96 8 8 128 'e1u1/metal1_1'
Add-TAK4Box $world 0 0 112 64 64 120 'e1u1/baselt_2'
Add-TAK4Point $map 'light' 32 32 104 @{ light = '220' }

Save-TAK4Map $map (Join-Path $root 'decor\4TAK_hanging_light.map')

Write-Manifest (Join-Path $root 'decor\4TAK_hanging_light.lua') @'
PREFABS.TAK4_Hanging_Light =
{
  file   = "decor/4TAK_hanging_light.map",
  prob   = 4000,
  where  = "point",
  kind   = "light",
  size   = 64,
}
'@

#----------------------------------------------------------------
# compact teleporter pad
#----------------------------------------------------------------

$m = New-WorldMap
$map = $m.map; $world = $m.world

Add-TAK4Box $world 0 0 0 64 64 16 'e2u1/comp7_1'
Add-TAK4Box $world 8 8 16 56 56 20 'e1u1/comp1_1'

Add-TAK4Point $map 'light' 32 32 40 @{ light = '180' }

Save-TAK4Map $map (Join-Path $root 'teleporter\4TAK_tele_pad.map')

Write-Manifest (Join-Path $root 'teleporter\4TAK_tele_pad.lua') @'
PREFABS.TAK4_Tele_Pad =
{
  file   = "teleporter/4TAK_tele_pad.map",
  prob   = 1500,
  where  = "point",
  kind   = "teleporter",
  key    = "any",
  size   = 64,
}
'@

# tiny teleporter marker for small requested sizes
$m = New-WorldMap
$map = $m.map; $world = $m.world

Add-TAK4Box $world 0 0 0 16 16 8 'e2u1/comp7_1'

Add-TAK4Point $map 'light' 8 8 24 @{ light = '120' }

Save-TAK4Map $map (Join-Path $root 'teleporter\4TAK_tele_marker.map')

Write-Manifest (Join-Path $root 'teleporter\4TAK_tele_marker.lua') @'
PREFABS.TAK4_Tele_Marker =
{
  file   = "teleporter/4TAK_tele_marker.map",
  prob   = 3000,
  where  = "point",
  kind   = "teleporter",
  key    = "any",
  size   = 16,
}
'@

#----------------------------------------------------------------
# rotating door
#----------------------------------------------------------------

$m = New-WorldMap
$map = $m.map; $world = $m.world

Add-TAK4Box $world 0 0 -16 128 64 0    'e1u1/floor3_1'
Add-TAK4Box $world 0 0 128 128 64 144  'e1u1/ceil1_1'
Add-TAK4Box $world 0 0 0 16 64 128     'e1u1/metal1_1'
Add-TAK4Box $world 112 0 0 128 64 128  'e1u1/metal1_1'
Add-TAK4Box $world 16 0 96 112 64 128  'e1u1/metal1_1'

$door = New-TAK4Entity 'func_door_rotating' @{ angle = '0'; speed = '120'; distance = '90'; wait = '-1' }

# origin brush at the hinge (CONTENTS_ORIGIN)
Add-TAK4Box $door 8 24 40 24 40 56 'e1u1/ceil1_1' '16777216 0 0'
Add-TAK4Box $door 16 28 0 112 36 96 'e1u1/metal2_1'

Add-TAK4Entity $map $door

Add-TAK4Point $map 'light' 64 32 110 @{ light = '180' }

Save-TAK4Map $map (Join-Path $root 'door/4TAK_rot_door.map')

Write-Manifest (Join-Path $root 'door\4TAK_rot_door.lua') @'
--
-- 4TAK rotating door
--

PREFABS.TAK4_Rot_Door =
{
  file   = "door/4TAK_rot_door.map",

  prob   = 400,

  where  = "edge",
  kind   = "door",

  door_action = "S1_OpenDoor",

  seed_w = 1,
  deep = 16,
  over = 16,

  x_fit  = "stretch",

  bound_z1 = 0,
  bound_z2 = 128,
}
'@

#----------------------------------------------------------------
# areaportal + door
#----------------------------------------------------------------

$m = New-WorldMap
$map = $m.map; $world = $m.world

Add-TAK4Box $world 0 0 -16 128 128 0    'e1u1/floor3_1'
Add-TAK4Box $world 0 0 128 128 128 144  'e1u1/ceil1_1'
Add-TAK4Box $world 0 0 0 16 128 128     'e1u1/metal1_1'
Add-TAK4Box $world 112 0 0 128 128 128  'e1u1/metal1_1'

$portal = New-TAK4Entity 'func_areaportal' @{ targetname = '__AUTO__' }
Add-TAK4Box $portal 16 60 -16 112 68 128 'e1u1/ceil1_1' '32768 0 0'
Add-TAK4Entity $map $portal

$door = New-TAK4Entity 'func_door' @{ target = '__AUTO__'; angle = '0'; speed = '200'; wait = '-1' }
Add-TAK4Box $door 16 72 0 112 80 96 'e1u1/metal2_1'
Add-TAK4Entity $map $door

Add-TAK4Point $map 'light' 64 32 110 @{ light = '180' }

Save-TAK4Map $map (Join-Path $root 'door/4TAK_areaportal.map')

Write-Manifest (Join-Path $root 'door\4TAK_areaportal.lua') @'
--
-- 4TAK areaportal wired to a door
--

PREFABS.TAK4_Areaportal =
{
  file   = "door/4TAK_areaportal.map",

  prob   = 400,

  where  = "edge",
  kind   = "door",

  door_action = "S1_OpenDoor",

  seed_w = 1,
  deep = 16,
  over = 16,

  x_fit  = "stretch",

  bound_z1 = 0,
  bound_z2 = 128,
}
'@
