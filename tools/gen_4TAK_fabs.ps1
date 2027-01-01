# Generates the starter 4TAK fab library.
# Run from the repository root:  pwsh -File tools/gen_tak4_fabs.ps1

. "$PSScriptRoot/4TAKmap_lib.ps1"

$root = Join-Path $PSScriptRoot '..\games\4TAK\fabs'

function Write-Manifest([string]$path, [string]$text) {
  New-Item -ItemType Directory -Force (Split-Path $path) | Out-Null
  Set-Content -Path $path -Value $text -Encoding utf8
  Write-Output "wrote $path"
}

#----------------------------------------------------------------
# stairs: 32 unit rise, 4 x 8 unit steps, 128 wide
#----------------------------------------------------------------

$map = New-TAK4Map
$world = New-TAK4Entity 'worldspawn' @{ mapversion = '220' }
Add-TAK4Entity $map $world

for ($i = 0; $i -lt 4; $i++) {
  Add-TAK4Box $world 16 ($i * 32) -16 112 (($i + 1) * 32) (($i + 1) * 8) 'e1u1/floor3_1'
}

Add-TAK4Box $world 0 0 -16 16 128 128 'e1u1/metal1_1'
Add-TAK4Box $world 112 0 -16 128 128 128 'e1u1/metal1_1'
Add-TAK4Box $world 0 0 128 128 128 144 'e1u1/ceil1_1'

Add-TAK4Point $map 'light' 64 64 100 @{ light = '220' }

Save-TAK4Map $map (Join-Path $root 'stairs\4TAK_stair_32.map')

Write-Manifest (Join-Path $root 'stairs\4TAK_stair_32.lua') @'
--
-- 4TAK starter stair, 32 unit rise
--

PREFABS.TAK4_Stair_32 =
{
  file   = "stairs/4TAK_stair_32.map",

  prob   = 500,

  where  = "seeds",
  shape  = "I",

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = 0,
  bound_z2 = 128,

  delta_h = 32,
}
'@

#----------------------------------------------------------------
# stairs: 64 unit lift, flagged as plain ceiling
#----------------------------------------------------------------

$map = New-TAK4Map
$world = New-TAK4Entity 'worldspawn' @{ mapversion = '220' }
Add-TAK4Entity $map $world

Add-TAK4Box $world 0 0 -16 128 128 8 'e1u1/floor3_1'
Add-TAK4Box $world 0 0 -16 16 128 128 'e1u1/metal1_1'
Add-TAK4Box $world 112 0 -16 128 128 128 'e1u1/metal1_1'
Add-TAK4Box $world 0 0 128 128 128 144 'e1u1/ceil1_1'

Add-TAK4Point $map 'light' 64 64 100 @{ light = '220' }

Save-TAK4Map $map (Join-Path $root 'stairs\4TAK_lift_64.map')

Write-Manifest (Join-Path $root 'stairs\4TAK_lift_64.lua') @'
--
-- 4TAK starter lift, 64 unit rise
--

PREFABS.TAK4_Lift_64 =
{
  file   = "stairs/4TAK_lift_64.map",

  prob   = 0, -- placeholder shaft has no moving platform: unavailable

  where  = "seeds",
  shape  = "I",

  seed_w = 2,

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = 0,

  delta_h = 64,
  plain_ceiling = true,
}
'@

#----------------------------------------------------------------
# joiner: 1x1 corridor segment
#----------------------------------------------------------------

$map = New-TAK4Map
$world = New-TAK4Entity 'worldspawn' @{ mapversion = '220' }
Add-TAK4Entity $map $world

Add-TAK4Box $world 0 0 -16 128 128 0    'e1u1/floor3_1'
Add-TAK4Box $world 0 0 128 128 128 144  'e1u1/ceil1_1'
Add-TAK4Box $world 0 0 0 16 128 128     'e1u1/metal1_1'
Add-TAK4Box $world 112 0 0 128 128 128  'e1u1/metal1_1'

Add-TAK4Point $map 'light' 64 64 96 @{ light = '180' }

Save-TAK4Map $map (Join-Path $root 'joiner\4TAK_joiner_1x1.map')

Write-Manifest (Join-Path $root 'joiner\4TAK_joiner_1x1.lua') @'
--
-- 4TAK starter joiner, 1x1 corridor
--

PREFABS.TAK4_Joiner_1x1 =
{
  file   = "joiner/4TAK_joiner_1x1.map",

  prob   = 500,

  where  = "seeds",
  shape  = "any",

  seed_w = 1,
  seed_h = 1,

  deep = 16,
  over = 16,

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = 0,

  can_flip = true,
}

PREFABS.TAK4_Joiner_1x1_keyed =
{
  template = "TAK4_Joiner_1x1",
  key =
  {
    sw_metal = 1, sw_red = 1, sw_blue = 1,
    barred = 1, secret = 1,
  },
}
'@

#----------------------------------------------------------------
# door: 128 wide framed sliding door with a func_door
#----------------------------------------------------------------

$map = New-TAK4Map
$world = New-TAK4Entity 'worldspawn' @{ mapversion = '220' }
Add-TAK4Entity $map $world

Add-TAK4Box $world 0 0 -16 128 32 0     'e1u1/floor3_1'
Add-TAK4Box $world 0 0 128 128 32 144   'e1u1/ceil1_1'
Add-TAK4Box $world 0 0 0 16 32 128      'e1u1/metal1_1'
Add-TAK4Box $world 112 0 0 128 32 128   'e1u1/metal1_1'
Add-TAK4Box $world 16 0 96 112 32 128   'e1u1/metal1_1'

$door = New-TAK4Entity 'func_door' @{ angle = '0'; speed = '200'; wait = '-1' }
Add-TAK4Box $door 16 8 0 112 24 96 'e1u1/metal1_1'
Add-TAK4Entity $map $door

Add-TAK4Point $map 'light' 64 16 110 @{ light = '160' }

Save-TAK4Map $map (Join-Path $root 'door\4TAK_door_1.map')

Write-Manifest (Join-Path $root 'door\4TAK_door_1.lua') @'
--
-- 4TAK starter door
--

PREFABS.TAK4_Door_1 =
{
  file   = "door/4TAK_door_1.map",

  prob   = 500,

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

PREFABS.TAK4_Door_1_keyed =
{
  template = "TAK4_Door_1",
  key =
  {
    barred = 1, secret = 1,
    sw_metal = 1, sw_red = 1, sw_blue = 1,
  },
}

PREFABS.TAK4_Door_Red =
{
  template = "TAK4_Door_1",
  key = "k_red",
  door_key = "key_red_key",
}

PREFABS.TAK4_Door_Blue =
{
  template = "TAK4_Door_1",
  key = "k_blue",
  door_key = "key_blue_key",
}

PREFABS.TAK4_Door_Yellow =
{
  template = "TAK4_Door_1",
  key = "k_yellow",
  door_key = "key_yellow_key",
}
'@

#----------------------------------------------------------------
# decor: simple crate
#----------------------------------------------------------------

$map = New-TAK4Map
$world = New-TAK4Entity 'worldspawn' @{ mapversion = '220' }
Add-TAK4Entity $map $world

Add-TAK4Box $world 0 0 0 32 32 32 'e1u1/metal1_1'

Save-TAK4Map $map (Join-Path $root 'decor\4TAK_crate.map')

Write-Manifest (Join-Path $root 'decor\4TAK_crate.lua') @'
--
-- 4TAK starter decor crate
--

PREFABS.TAK4_Decor_Crate =
{
  file   = "decor/4TAK_crate.map",

  prob   = 5000,

  where  = "point",
  kind   = "decor",

  size   = 32,
}
'@

#----------------------------------------------------------------
# terminator: open hallway end piece
#----------------------------------------------------------------

$map = New-TAK4Map
$world = New-TAK4Entity 'worldspawn' @{ mapversion = '220' }
Add-TAK4Entity $map $world

Add-TAK4Box $world 0 0 -16 128 128 0    'e1u1/floor3_1'
Add-TAK4Box $world 0 0 128 128 128 144  'e1u1/ceil1_1'
Add-TAK4Box $world 0 0 0 16 128 128     'e1u1/metal1_1'
Add-TAK4Box $world 112 0 0 128 128 128  'e1u1/metal1_1'

Add-TAK4Point $map 'light' 64 64 96 @{ light = '180' }

Save-TAK4Map $map (Join-Path $root 'terminator\4TAK_dead_end.map')

Write-Manifest (Join-Path $root 'terminator\4TAK_dead_end.lua') @'
--
-- 4TAK hallway end piece (historical key: TAK4_Dead_End)
--

PREFABS.TAK4_Dead_End =
{
  file   = "terminator/4TAK_dead_end.map",

  prob   = 500,

  where  = "seeds",
  shape  = "I",

  group  = "any",
  key    = "any",

  seed_w = 1,
  seed_h = 1,

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = 0,
}
'@

#----------------------------------------------------------------
# light: small ceiling fixture
#----------------------------------------------------------------

$map = New-TAK4Map
$world = New-TAK4Entity 'worldspawn' @{ mapversion = '220' }
Add-TAK4Entity $map $world

Add-TAK4Box $world 0 0 0 32 32 8 'e1u1/metal1_1'

Add-TAK4Point $map 'light' 16 16 16 @{ light = '200' }

Save-TAK4Map $map (Join-Path $root 'light\4TAK_light.map')

Write-Manifest (Join-Path $root 'light\4TAK_light.lua') @'
--
-- 4TAK starter ceiling light
--

PREFABS.TAK4_Light =
{
  file   = "light/4TAK_light.map",

  prob   = 5000,

  where  = "point",
  kind   = "light",

  size   = 32,
}
'@

#----------------------------------------------------------------
# picture: wall inset
#----------------------------------------------------------------

$map = New-TAK4Map
$world = New-TAK4Entity 'worldspawn' @{ mapversion = '220' }
Add-TAK4Entity $map $world

Add-TAK4Box $world 0 0 0 128 8 64 'e1u1/metal1_1'
Add-TAK4Box $world 16 8 8 112 10 56 'e1u1/floor3_1'

Save-TAK4Map $map (Join-Path $root 'picture\4TAK_picture.map')

Write-Manifest (Join-Path $root 'picture\4TAK_picture.lua') @'
--
-- 4TAK starter wall inset
--

PREFABS.TAK4_Picture =
{
  file   = "picture/4TAK_picture.map",

  prob   = 2000,

  where  = "seeds",
  shape  = "I",

  x_fit  = "stretch",

  bound_z1 = 0,
}
'@

#----------------------------------------------------------------
# start: sealed start room with SP and coop starts
#----------------------------------------------------------------

$map = New-TAK4Map
$world = New-TAK4Entity 'worldspawn' @{ mapversion = '220' }
Add-TAK4Entity $map $world

Add-TAK4Box $world 0 0 -16 128 128 0    'e1u1/floor3_1'
Add-TAK4Box $world 0 0 128 128 128 144  'e1u1/ceil1_1'
Add-TAK4Box $world 0 0 0 16 128 128     'e1u1/metal1_1'
Add-TAK4Box $world 112 0 0 128 128 128  'e1u1/metal1_1'
Add-TAK4Box $world 0 112 0 128 128 128  'e1u1/metal1_1'

Add-TAK4Point $map 'info_player_start' 64 64 24
Add-TAK4Point $map 'info_player_coop' 48 64 24
Add-TAK4Point $map 'info_player_coop' 64 48 24
Add-TAK4Point $map 'info_player_coop' 80 64 24
Add-TAK4Point $map 'info_player_coop' 64 80 24
Add-TAK4Point $map 'light' 64 64 96 @{ light = '240' }

Save-TAK4Map $map (Join-Path $root 'start\4TAK_start.map')
Write-Manifest (Join-Path $root 'start\4TAK_start.lua') @'
--
-- 4TAK starter start room
--

PREFABS.TAK4_Start =
{
  file   = "start/4TAK_start.map",

  prob   = 500,

  where  = "seeds",

  seed_w = 1,
  seed_h = 1,

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = 0,
}
'@

#----------------------------------------------------------------
# arch: plain 128 wide opening
#----------------------------------------------------------------

$map = New-TAK4Map
$world = New-TAK4Entity 'worldspawn' @{ mapversion = '220' }
Add-TAK4Entity $map $world

Add-TAK4Box $world 0 0 -16 128 32 0     'e1u1/floor3_1'
Add-TAK4Box $world 0 0 128 128 32 144   'e1u1/ceil1_1'
Add-TAK4Box $world 0 0 0 16 32 128      'e1u1/metal1_1'
Add-TAK4Box $world 112 0 0 128 32 128   'e1u1/metal1_1'
Add-TAK4Box $world 16 0 96 112 32 128   'e1u1/metal1_1'

Add-TAK4Point $map 'light' 64 16 110 @{ light = '160' }

Save-TAK4Map $map (Join-Path $root 'door\4TAK_arch_1.map')

Write-Manifest (Join-Path $root 'door\4TAK_arch_1.lua') @'
--
-- 4TAK starter arch
--

PREFABS.TAK4_Arch_1 =
{
  file   = "door/4TAK_arch_1.map",

  prob   = 500,

  where  = "edge",
  kind   = "arch",

  seed_w = 1,

  deep = 16,
  over = 16,

  x_fit  = "stretch",

  bound_z1 = 0,
  bound_z2 = 128,
}
'@

#----------------------------------------------------------------
# cage: monster closet with a cage spot
#----------------------------------------------------------------

$map = New-TAK4Map
$world = New-TAK4Entity 'worldspawn' @{ mapversion = '220' }
Add-TAK4Entity $map $world

Add-TAK4Box $world 0 0 -16 128 128 0    'e1u1/floor3_1'
Add-TAK4Box $world 0 0 128 128 128 144  'e1u1/ceil1_1'
Add-TAK4Box $world 0 0 0 16 128 128     'e1u1/metal1_1'
Add-TAK4Box $world 112 0 0 128 128 128  'e1u1/metal1_1'
Add-TAK4Box $world 0 112 0 128 128 128  'e1u1/metal1_1'
Add-TAK4Box $world 16 0 0 112 8 128     'e1u1/metal1_1'

Add-TAK4Point $map 'obsidian_spot' 64 64 0 @{ kind = 'cage'; radius = '32'; height = '64' }
Add-TAK4Point $map 'light' 64 64 96 @{ light = '180' }

Save-TAK4Map $map (Join-Path $root 'cage\4TAK_cage.map')

Write-Manifest (Join-Path $root 'cage\4TAK_cage.lua') @'
--
-- 4TAK starter monster cage
--

PREFABS.TAK4_Cage =
{
  file   = "cage/4TAK_cage.map",

  prob   = 500,

  where  = "seeds",
  shape  = "I",

  seed_w = 1,
  seed_h = 1,

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = 0,
}
'@

#----------------------------------------------------------------
# item: item closet
#----------------------------------------------------------------

$map = New-TAK4Map
$world = New-TAK4Entity 'worldspawn' @{ mapversion = '220' }
Add-TAK4Entity $map $world

Add-TAK4Box $world 0 0 -16 128 128 0    'e1u1/floor3_1'
Add-TAK4Box $world 0 0 128 128 128 144  'e1u1/ceil1_1'
Add-TAK4Box $world 0 0 0 16 128 128     'e1u1/metal1_1'
Add-TAK4Box $world 112 0 0 128 128 128  'e1u1/metal1_1'
Add-TAK4Box $world 0 112 0 128 128 128  'e1u1/metal1_1'

Add-TAK4Point $map 'obsidian_spot' 64 64 0 @{ kind = 'big_item'; radius = '16'; height = '32' }
Add-TAK4Point $map 'light' 64 64 96 @{ light = '160' }

Save-TAK4Map $map (Join-Path $root 'item\4TAK_item_closet.map')

Write-Manifest (Join-Path $root 'item\4TAK_item_closet.lua') @'
--
-- 4TAK starter item closet
--

PREFABS.TAK4_Item_Closet =
{
  file   = "item/4TAK_item_closet.map",

  prob   = 500,

  where  = "seeds",
  shape  = "any",
  key    = "any",

  seed_w = 1,
  seed_h = 1,

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = 0,
}

PREFABS.TAK4_Item_Point =
{
  template = "TAK4_Item_Closet",
  where = "point",
  size = 64,
  x_fit = false,
  y_fit = false,
}
'@

#----------------------------------------------------------------
# generic starter fabs for the remaining seed buckets
#----------------------------------------------------------------

$generic_fabs = @(
  @{ key = 'TAK4_Hall';       kind = 'hall';       name = 'tak4_hall' },
  @{ key = 'TAK4_Exit';       kind = 'exit';       name = 'tak4_exit' },
  @{ key = 'TAK4_Switch';     kind = 'switch';     name = 'tak4_switch' },
  @{ key = 'TAK4_Teleporter'; kind = 'teleporter'; name = 'tak4_teleporter' },
  @{ key = 'TAK4_Trap';       kind = 'trap';       name = 'tak4_trap' },
  @{ key = 'TAK4_Window';     kind = 'window';     name = 'tak4_window' },
  @{ key = 'TAK4_Wall';       kind = 'wall';       name = 'tak4_wall' },
  @{ key = 'TAK4_Floor';      kind = 'floor';      name = 'tak4_floor' },
  @{ key = 'TAK4_Fence';      kind = 'fence';      name = 'tak4_fence' },
  @{ key = 'TAK4_Beam';       kind = 'beam';       name = 'tak4_beam' },
  @{ key = 'TAK4_Bridge';     kind = 'bridge';     name = 'tak4_bridge' },
  @{ key = 'TAK4_Misc';       kind = 'misc';       name = 'tak4_misc' }
)

foreach ($g in $generic_fabs) {
  $map = New-TAK4Map
  $world = New-TAK4Entity 'worldspawn' @{ mapversion = '220' }
  Add-TAK4Entity $map $world

  Add-TAK4Box $world 0 0 -16 128 128 0    'e1u1/floor3_1'
  Add-TAK4Box $world 0 0 128 128 128 144  'e1u1/ceil1_1'
  Add-TAK4Box $world 0 0 0 16 128 128     'e1u1/metal1_1'
  Add-TAK4Box $world 112 0 0 128 128 128  'e1u1/metal1_1'
  Add-TAK4Box $world 0 112 0 128 128 128  'e1u1/metal1_1'

  Add-TAK4Point $map 'light' 64 64 96 @{ light = '180' }

  if ($g.kind -eq 'exit') {
    $trig = New-TAK4Entity 'trigger_once' @{ target = '__AUTO__' }
    Add-TAK4Box $trig 16 16 0 112 32 96 'e1u1/metal1_1'
    Add-TAK4Entity $map $trig

    $cl = New-TAK4Entity 'target_changelevel' @{ targetname = '__AUTO__'; map = '__NEXTMAP__' }
    $cl.keys['origin'] = '64 64 48'
    Add-TAK4Entity $map $cl
  }

  Save-TAK4Map $map (Join-Path $root "$($g.kind)\$($g.name).map")

  $group_line = '  group  = "any",'
  if (@('wall', 'decor', 'picture', 'item', 'joiner') -contains $g.kind) { $group_line = '' }

  $manifest = @"
--
-- 4TAK starter $($g.kind)
--

PREFABS.$($g.key) =
{
  file   = "$($g.kind)/$($g.name).map",

  prob   = 500,

  where  = "seeds",

  shape  = "any",
$($group_line)
  key    = "any",

  seed_w = 1,
  seed_h = 1,

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = 0,
}
"@

  Write-Manifest (Join-Path $root "$($g.kind)\$($g.name).lua") $manifest
}

# point variants for the kinds that can be placed inside a room
$point_variants = @('cage', 'trap', 'switch', 'window', 'misc', 'beam')

foreach ($g in $generic_fabs) {
  if ($point_variants -contains $g.kind) {
    $manifest = @"
--
-- 4TAK starter $($g.kind) (point placement)
--

PREFABS.$($g.key)_Point =
{
  template = "$($g.key)",

  where  = "point",
  size   = 128,

  x_fit  = false,
  y_fit  = false,
}
"@

    Write-Manifest (Join-Path $root "$($g.kind)\$($g.name)_point.lua") $manifest
  }
}

# edge variants for the kinds that can be placed on a wall edge
$edge_variants = @('fence', 'beam', 'wall', 'teleporter', 'switch', 'trap', 'misc')

foreach ($g in $generic_fabs) {
  if ($edge_variants -contains $g.kind) {
    $manifest = @"
--
-- 4TAK starter $($g.kind) (edge placement)
--

PREFABS.$($g.key)_Edge =
{
  template = "$($g.key)",

  where  = "edge",
}
"@

    Write-Manifest (Join-Path $root "$($g.kind)\$($g.name)_edge.lua") $manifest
  }
}

# diagonal variants (1x1)
$diagonal_variants = @('wall', 'fence', 'beam')

foreach ($g in $generic_fabs) {
  if ($diagonal_variants -contains $g.kind) {
    $manifest = @"
--
-- 4TAK starter $($g.kind) (diagonal placement)
--

PREFABS.$($g.key)_Diagonal =
{
  template = "$($g.key)",

  where  = "diagonal",
}
"@

    Write-Manifest (Join-Path $root "$($g.kind)\$($g.name)_diagonal.lua") $manifest
  }
}

#----------------------------------------------------------------
# small switch panel (point)
#----------------------------------------------------------------

$map = New-TAK4Map
$world = New-TAK4Entity 'worldspawn' @{ mapversion = '220' }
Add-TAK4Entity $map $world

Add-TAK4Box $world 0 0 0 16 8 32 'e1u1/metal1_1'
Add-TAK4Box $world 4 8 8 12 10 24 'e1u1/floor3_1'

Save-TAK4Map $map (Join-Path $root 'switch\4TAK_switch_small.map')

Write-Manifest (Join-Path $root 'switch\4TAK_switch_small.lua') @'
--
-- 4TAK starter switch panel
--

PREFABS.TAK4_Switch_Small =
{
  file   = "switch/4TAK_switch_small.map",

  prob   = 2000,

  where  = "point",
  kind   = "switch",

  key    = "any",

  size   = 16,
}
'@

#----------------------------------------------------------------
# depot: used directly by Render_depot (PREFABS.Depot_raise)
#----------------------------------------------------------------

$map = New-TAK4Map
$world = New-TAK4Entity 'worldspawn' @{ mapversion = '220' }
Add-TAK4Entity $map $world

Add-TAK4Box $world 0 0 -16 128 128 0    'e1u1/floor3_1'
Add-TAK4Box $world 0 0 128 128 128 144  'e1u1/ceil1_1'
Add-TAK4Box $world 0 0 0 16 128 128     'e1u1/metal1_1'
Add-TAK4Box $world 112 0 0 128 128 128  'e1u1/metal1_1'
Add-TAK4Box $world 0 112 0 128 128 128  'e1u1/metal1_1'

Add-TAK4Point $map 'obsidian_spot' 64 64 0 @{ kind = 'trap'; radius = '32'; height = '64' }

Add-TAK4Point $map 'light' 64 64 96 @{ light = '160' }

Save-TAK4Map $map (Join-Path $root 'misc\4TAK_depot.map')

Write-Manifest (Join-Path $root 'misc\4TAK_depot.lua') @'
--
-- 4TAK starter depot
--

PREFABS.Depot_raise =
{
  file   = "misc/4TAK_depot.map",

  seed_w = 1,
  seed_h = 1,

  bound_z1 = 0,
}
'@

#----------------------------------------------------------------
# item pedestal: small point item fab
#----------------------------------------------------------------

$map = New-TAK4Map
$world = New-TAK4Entity 'worldspawn' @{ mapversion = '220' }
Add-TAK4Entity $map $world

Add-TAK4Box $world 0 0 0 16 16 8 'e1u1/metal1_1'

Add-TAK4Point $map 'obsidian_spot' 8 8 8 @{ kind = 'pickup'; radius = '8'; height = '24' }

Save-TAK4Map $map (Join-Path $root 'item\4TAK_item_pedestal.map')

Write-Manifest (Join-Path $root 'item\4TAK_item_pedestal.lua') @'
--
-- 4TAK starter item pedestal
--

PREFABS.TAK4_Item_Pedestal =
{
  file   = "item/4TAK_item_pedestal.map",

  prob   = 500,

  where  = "point",
  kind   = "item",

  key    = "any",

  size   = 16,
}
'@

#----------------------------------------------------------------
# point variants that do not live in $generic_fabs
#----------------------------------------------------------------

Write-Manifest (Join-Path $root 'cage\4TAK_cage_point.lua') @'
--
-- 4TAK starter monster cage (point placement)
--

PREFABS.TAK4_Cage_Point =
{
  template = "TAK4_Cage",

  where  = "point",
  size   = 128,

  key    = "any",

  x_fit  = false,
  y_fit  = false,
}
'@

#----------------------------------------------------------------
# window: 128 wide edge window
#----------------------------------------------------------------

$map = New-TAK4Map
$world = New-TAK4Entity 'worldspawn' @{ mapversion = '220' }
Add-TAK4Entity $map $world

Add-TAK4Box $world 0 0 -16 128 32 0     'e1u1/floor3_1'
Add-TAK4Box $world 0 0 128 128 32 144   'e1u1/ceil1_1'
Add-TAK4Box $world 0 0 0 16 32 128      'e1u1/metal1_1'
Add-TAK4Box $world 112 0 0 128 32 128   'e1u1/metal1_1'
Add-TAK4Box $world 16 0 0 112 32 32     'e1u1/metal1_1'
Add-TAK4Box $world 16 0 96 112 32 128   'e1u1/metal1_1'
Add-TAK4Box $world 16 12 32 112 20 96   'e1u1/window1'

Add-TAK4Point $map 'light' 64 16 110 @{ light = '160' }

Save-TAK4Map $map (Join-Path $root 'window\4TAK_window_1.map')

Write-Manifest (Join-Path $root 'window\4TAK_window_1.lua') @'
--
-- 4TAK starter window
--

PREFABS.TAK4_Window_1 =
{
  file   = "window/4TAK_window_1.map",

  prob   = 500,

  where  = "edge",
  kind   = "window",

  shape  = "any",
  group  = "any",
  key    = "any",

  seed_w = 1,

  deep = 16,
  over = 16,

  x_fit  = "stretch",

  bound_z1 = 0,
  bound_z2 = 128,
}

PREFABS.TAK4_Window_1_Diagonal =
{
  template = "TAK4_Window_1",
  where = "diagonal",
}
'@

#----------------------------------------------------------------
# lift: basic func_plat shaft (button elevator is a future fab)
#----------------------------------------------------------------

$map = New-TAK4Map
$world = New-TAK4Entity 'worldspawn' @{ mapversion = '220' }
Add-TAK4Entity $map $world

Add-TAK4Box $world 0 0 -80 128 128 -64  'e1u1/floor3_1'
Add-TAK4Box $world 0 0 128 128 128 144  'e1u1/ceil1_1'
Add-TAK4Box $world 0 0 -80 16 128 128   'e1u1/metal1_1'
Add-TAK4Box $world 112 0 -80 128 128 128 'e1u1/metal1_1'
Add-TAK4Box $world 16 0 -80 112 16 128  'e1u1/metal1_1'
Add-TAK4Box $world 16 112 -80 112 128 128 'e1u1/metal1_1'

$plat = New-TAK4Entity 'func_plat' @{ height = '64'; speed = '200'; wait = '3'; lip = '0' }
Add-TAK4Box $plat 16 0 0 112 128 8 'e1u1/floor3_1'
Add-TAK4Entity $map $plat

Add-TAK4Point $map 'light' 64 64 96 @{ light = '180' }

Save-TAK4Map $map (Join-Path $root 'stairs\4TAK_plat.map')

Write-Manifest (Join-Path $root 'stairs\4TAK_plat.lua') @'
--
-- 4TAK starter lift (func_plat)
--
-- TODO: call buttons at both ends, func_train elevators,
-- multi-stop platforms.
--

PREFABS.TAK4_Plat =
{
  file   = "stairs/4TAK_plat.map",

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
# loft: mezzanine over a walkable lower area (rooms-over-rooms)
#----------------------------------------------------------------

$map = New-TAK4Map
$world = New-TAK4Entity 'worldspawn' @{ mapversion = '220' }
Add-TAK4Entity $map $world

# raised platform: 192 x 192, top at 80
Add-TAK4Box $world -96 -96 64 96 96 80 'e1u1/floor3_1'

# support pillars
foreach ($px in @(-96, 80)) {
  foreach ($py in @(-96, 80)) {
    Add-TAK4Box $world $px $py 0 ($px + 16) ($py + 16) 64 'e1u1/metal1_1'
  }
}

# staircase from y=192 (floor) up to y=96 (platform)
for ($i = 0; $i -lt 4; $i++) {
  $y1 = 96 + (3 - $i) * 24
  $y2 = $y1 + 24
  $z  = ($i + 1) * 16
  Add-TAK4Box $world -32 $y1 0 32 $y2 $z 'e1u1/floor3_1'
}

# railings around the platform, leaving the stair landing open
Add-TAK4Box $world -96 -96 80 -88 96 112 'e1u1/grate1_1'
Add-TAK4Box $world 88 -96 80 96 96 112   'e1u1/grate1_1'
Add-TAK4Box $world -88 -96 80 88 -88 112 'e1u1/grate1_1'
Add-TAK4Box $world -88 88 80 -32 96 112  'e1u1/grate1_1'
Add-TAK4Box $world 32 88 80 88 96 112    'e1u1/grate1_1'

# important item on the mezzanine
Add-TAK4Point $map 'obsidian_spot' 0 0 80 @{ kind = 'important'; radius = '16'; height = '32' }

Add-TAK4Point $map 'light' 0 0 120 @{ light = '200' }

Save-TAK4Map $map (Join-Path $root 'decor\4TAK_loft.map')

Write-Manifest (Join-Path $root 'decor\4TAK_loft.lua') @'
--
-- 4TAK loft / mezzanine
--
-- The lower level stays walkable under the platform; the item on top is
-- visible from below but only reachable by the stairs.  This is the first
-- rooms-over-rooms structure.
--
-- TODO: multi-storey atriums, balconies overlooking adjacent rooms,
-- controlled vistas between rooms, stacked room volumes in the layout.
--

PREFABS.TAK4_Loft =
{
  file   = "decor/4TAK_loft.map",

  prob   = 1500,

  where  = "point",
  kind   = "decor",

  size   = 256,

  bound_z1 = 0,
  bound_z2 = 128,
}
'@

#----------------------------------------------------------------
# fence post
#----------------------------------------------------------------

$map = New-TAK4Map
$world = New-TAK4Entity 'worldspawn' @{ mapversion = '220' }
Add-TAK4Entity $map $world

Add-TAK4Box $world 0 0 0 16 16 64 'e1u1/metal1_1'

Save-TAK4Map $map (Join-Path $root 'fence\4TAK_fence_post.map')

Write-Manifest (Join-Path $root 'fence\4TAK_fence_post.lua') @'
--
-- 4TAK fence post
--

PREFABS.TAK4_Fence_Post =
{
  file   = "fence/4TAK_fence_post.map",

  prob   = 500,

  where  = "point",
  kind   = "fence",

  shape  = "any",
  key    = "any",

  size   = 16,
}
'@

#----------------------------------------------------------------
# joiner with a door, for locked connections
#----------------------------------------------------------------

$map = New-TAK4Map
$world = New-TAK4Entity 'worldspawn' @{ mapversion = '220' }
Add-TAK4Entity $map $world

Add-TAK4Box $world 0 0 -16 128 128 0    'e1u1/floor3_1'
Add-TAK4Box $world 0 0 128 128 128 144  'e1u1/ceil1_1'
Add-TAK4Box $world 0 0 0 16 128 128     'e1u1/metal1_1'
Add-TAK4Box $world 112 0 0 128 128 128  'e1u1/metal1_1'

$door = New-TAK4Entity 'func_door' @{ angle = '0'; speed = '200'; wait = '-1' }
Add-TAK4Box $door 16 60 0 112 68 96 'e1u1/metal2_1'
Add-TAK4Entity $map $door

Add-TAK4Point $map 'light' 64 64 96 @{ light = '180' }

Save-TAK4Map $map (Join-Path $root 'joiner\4TAK_joiner_door.map')

# triple-key corridor: a func_door can only require one key, so the
# k_ALL lock is three keyed doors in series (red, blue, yellow).
$map = New-TAK4Map
$world = New-TAK4Entity 'worldspawn' @{ mapversion = '220' }
Add-TAK4Entity $map $world

Add-TAK4Box $world 0 0 -16 128 128 0    'e1u1/floor3_1'
Add-TAK4Box $world 0 0 128 128 128 144  'e1u1/ceil1_1'
Add-TAK4Box $world 0 0 0 16 128 128     'e1u1/metal1_1'
Add-TAK4Box $world 112 0 0 128 128 128  'e1u1/metal1_1'
Add-TAK4Box $world 16 0 96 112 128 128  'e1u1/metal1_1'

foreach ($k in @(
  @{ y = 20; key = 'key_red_key' },
  @{ y = 60; key = 'key_blue_key' },
  @{ y = 100; key = 'key_yellow_key' }
)) {
  $door = New-TAK4Entity 'func_door' @{
    angle = '-1'; distance = '96'; speed = '200'; wait = '-1'; key = $k.key
  }
  Add-TAK4Box $door 16 $k.y 0 112 ($k.y + 8) 96 'e1u1/doorswt1'
  Add-TAK4Entity $map $door
}

Add-TAK4Point $map 'light' 64 32 80 @{ light = '180' }
Add-TAK4Point $map 'light' 64 96 80 @{ light = '180' }

Save-TAK4Map $map (Join-Path $root 'joiner\4TAK_triple_door.map')

Write-Manifest (Join-Path $root 'joiner\4TAK_joiner_door.lua') @'
--
-- 4TAK joiner with a keyed door
--
-- The base entry is disabled; the keyed variants are used for locks.
-- The k_ALL variant is a corridor of three keyed doors (one per key)
-- so a multi-key lock really gates progression.
-- TODO: skull-key variants with their own door textures.
--

PREFABS.TAK4_Joiner_Door =
{
  file   = "joiner/4TAK_joiner_door.map",

  prob   = 0,

  where  = "seeds",
  shape  = "any",

  seed_w = 1,
  seed_h = 1,

  deep = 16,
  over = 16,

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = 0,

  can_flip = true,

  door_action = "S1_OpenDoor",
}

PREFABS.TAK4_Joiner_Door_Red =
{
  template = "TAK4_Joiner_Door",
  prob = 500,
  key = "k_red",
  door_key = "key_red_key",
}

PREFABS.TAK4_Joiner_Door_Blue =
{
  template = "TAK4_Joiner_Door",
  prob = 500,
  key = "k_blue",
  door_key = "key_blue_key",
}

PREFABS.TAK4_Joiner_Door_Yellow =
{
  template = "TAK4_Joiner_Door",
  prob = 500,
  key = "k_yellow",
  door_key = "key_yellow_key",
}

PREFABS.TAK4_Joiner_Door_Skull_Red =
{
  template = "TAK4_Joiner_Door",
  prob = 500,
  key = "ks_red",
  door_key = "key_red_key",
}

PREFABS.TAK4_Joiner_Door_Skull_Blue =
{
  template = "TAK4_Joiner_Door",
  prob = 500,
  key = "ks_blue",
  door_key = "key_blue_key",
}

PREFABS.TAK4_Joiner_Door_Skull_Yellow =
{
  template = "TAK4_Joiner_Door",
  prob = 500,
  key = "ks_yellow",
  door_key = "key_yellow_key",
}

-- A func_door can only require one key, so a triple-key lock is a short
-- corridor with three keyed doors in series (red, blue, yellow).  Each
-- door has wait -1, so once opened it stays open for the whole coop team.
PREFABS.TAK4_Joiner_Door_AllKeys =
{
  template = "TAK4_Joiner_Door",
  file = "joiner/4TAK_triple_door.map",
  prob = 500,
  key = "k_ALL",
}
'@
