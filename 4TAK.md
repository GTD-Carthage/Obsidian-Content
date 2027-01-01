# 4TAK target

This fork adds a 4TAK output path to Obsidian, targeting the 4TAK engine
and the q2tools-220 compiler.

For texture, lighting, archive, and prefab authoring guidance, see
[4TAK Prefab Design Reference](docs/4TAK-prefab-design.md).
The static all-prefab walkthrough and its numbered index are under
[games/4TAK/showcase](games/4TAK/showcase/README.md).
The texture category backlog and generic theme proposal are in
[games/4TAK/textures/TODO.md](games/4TAK/textures/TODO.md).
The vertical-layout stages and geometry contract are in
[docs/4TAK-vertical-design.md](docs/4TAK-vertical-design.md).
Prefab-clearance curation and follow-up checks are tracked in
[`docs/4TAK-prefab-curation.md`](docs/4TAK-prefab-curation.md).

## Status

### Room functions and moving machinery

`scripts/facility_4TAK.lua` assigns one of 16 room profiles before door selection.
Existing stairs, environment, progression and liquid areas provide fixed roles.
Other rooms score related functions using neighboring rooms, size, connection
count and previous assignments. This stage works with the existing room graph.
It does not build new routes or resize rooms. The `4TAK facility:` log reports
role, wall detail brushes used versus available, and the preferred feature
actually placed. The wall budget includes ribs; structural backing, separate
ceiling fixtures and machinery are outside it. Natural profiles omit kit relief.

Use `transport="freight"` or `transport="transit"` on a stair prefab to
identify a lift or transit room. `TAK4_FACILITY.record` tracks transformed
brush models before export. Ceiling machinery avoids door travel, platform
columns, rotating door sweeps and train routes defined by `path_corner`
entities **in the same prefab**. The checks use conservative XY bounds.
Cross-prefab routes and automatic train/elevator network generation are
still future work. `func_plat` and button lifts use the existing stair system.
Brush entity pivots and `path_corner` origins bypass the player Z offset.

At most one eligible industrial room receives a ceiling fan. The two rigid
96×96 prefabs use a five-brush `func_rotating` with an authored hub origin,
120 degrees/second and start-on flag. A guarded fan has a slatted underside.
The service version requires clear approaches on opposite sides and at least
160 units of room height. Players pass through the lower chase below the
rotor. The fan is independent of critical progression; there is no shutdown
puzzle or route through the blades. A room without clearance gets no fan.

All `func_rotating` brushes are checked automatically during generation
(see the generic rotor check in `source/4TAK_checks.h`: origin inside the
rotor brushes, unambiguous axis flags, swept cylinder clear of world
brushes; axis follows the DLL spawnflag mapping). This is a geometry
check, not an engine collision simulation.

### 4TAK architecture kit

The generator plans room footprints, heights, openings and wall runs.
`games/4TAK/fabs/architecture/kit.lua` registers ten native Valve 220
`.map` files. The slab fits wall backings, stair bases and mezzanine parts.
For floors, ceilings, sky boundaries and corners, `TAK4_GEOMETRY.surface`
fits the slab to the planner's exact polygon and uses its exposed materials
and height planes. `pool.map` supplies the bed and liquid layers.
Keep those structural templates as a single slab or two full-footprint
layers respectively. The cell fitter replaces the XY outline of each layer.
Entity triggers, placement probes and the procedural planner remain scripted.

The kit borrows the template, fitting and environment conventions of the
Doom beamed inset, fan and computer wall sets. The assets here are native
4TAK maps. To add a wall insert:

1. Open `architecture/strip.map` or `console.map` in TrenchBroom and
   save a new Valve 220 `.map` in the same directory. Place the minimum
   brush corner at `(0,0,0)` with +Y facing into the room. Geometry must
   fit within 8 units of depth. Lights may sit in front of the brushwork.
2. Add a definition to `kit.lua`, e.g.:

   ```lua
   PREFABS.TAK4_Kit_Service =
   {
     template = "TAK4_Kit_Strip", file = "architecture/service.map",
     prob = 30, height = 112, mount = 24, env = "building",
     preferred_theme = "q2industrial",
   }
   ```

3. Set `height` to minimum clearance and `mount` to the offset above
   the floor. For full-height modules, use `z_fit` with a stretchable
   interval like `TAK4_Kit_Beamed`. The loader measures width. `prob`
   is a relative weight; the preferred theme doubles it. A repeated
   selection has one fifth the weight. The catalog accepts static solids
   and point lights. Bay solids automatically receive `CONTENTS_DETAIL`.
4. Use one brush for distant scenery and small returns, or up to three
   for larger features. The backing always seals the wall independently.
   The kit's texture substitutions map editor textures to theme materials.

### Final world merge

`MapWriter::WorldBrushes` runs after prefab fitting and entity placement
and before BSP compilation. It repeatedly combines touching or overlapping
axis-aligned world boxes with identical transverse spans and matching
textures, UVs, contents, surface flags and values on all six faces.

After snapping and capping, the writer partitions visible world solids
(including fixed machine parts, slopes and irregular prisms) into disjoint
convex brushes. Structural solids take precedence over detail. Rectangular
walls precede irregular terrain; the local roof fill comes last among
structural brushes. Within detail the thicker pieces take priority;
ties favor larger bounding boxes. Surviving faces retain their material
and UVs. After subtraction, adjacent boxes can rejoin when they share a
complete face and their four continuing surfaces match. The partition
does not modify the original CSG geometry used for navigation.
Liquids, clips, triggers, entirely nodraw brushes and moving models are
outside this pass. The final map check also includes static `func_wall`
models with no spawn flags or `movewith` parent. These models are checked
without modifying their brushes. Touching edges and opposing shared faces
are valid. Same-facing coplanar overlap implies intersecting interiors and
fails the fixed-solid check.

On `Deanship`, paired exports yielded 1,069 → 1,050 world brushes and
4,950 → 4,939 compiled faces. The compiled map includes two additional
entity brushes. BSP and fast VIS passed without warnings. The comparison
tool is documented in `tools/4TAKbrush/README.md`.

### Reproducible geometry review

4TAK generation uses seed-, map-, retry- and stage-keyed random streams, so
changes in a later stage do not shift unrelated earlier choices. The normal
host RNG remains in use outside those streams and for other game formats.
Generated world brushes carry source labels through compatible merges; the
export writes those labels as comments, so they do not affect collision or
compiled geometry.

For a map-4 review bundle, run:

```powershell
node tools/4TAKbrush/review.js path\to\4TAK_04.map
```

This writes `4TAK_04.review.html`, `.json` and `.png` next to the map. The
sheet shows roof, underside and front views; the table lists brush sources,
bounds, textures and thin/tall/high-aspect-ratio candidates. Highlighting is
triage only: it is not an automatic defect verdict, and supports, trims,
liquid depths and sealing geometry must be judged in context. To build and
preserve a map-4 artifact per passing seed in a multi-map sweep, use
`tools/seed_sweep.ps1 -VisualReview` (with the other runner/seed options as
needed); bundles are saved under the runner's `visual-review\<seed>` folder.
Pair each artifact with the usual fixed-solid, BSP/VIS, navigation, and
in-engine player-view checks.

### Structural geometry

The exterior follows occupied seeds. `Render_void_area` fits local
16-unit roof fills to the planned ceiling heights, closes the steps
between ceilings, and seals immediately adjoining voids. Outdoor areas
retain their sky surfaces. The rectangular batcher and writer limit
merged spans to 1024 units. Deep liquid beds and tall authored surfaces
can require longer individual brushes. Isolated trap depots are grouped
just past the occupied grid. Edge beams and fences use the 16-unit-deep
`wall/4TAK_edge_panel.map` to keep the backing 8 units thick.

The planner retains its seed grid for placement and navigation. For 4TAK,
`scripts/geometry_4TAK.lua` combines flat cells within each area before brush
emission. It joins complete matching edges along X and then Y, preserving
material, height, flags and offsets. Liquid beds follow the merged footprints.
Irregular cells, slopes, custom UVs, sinks and individually lit caves bypass
this pass. Fitted prefabs and moving entities remain separate.

Portal doors extend the lintel to the adjoining ceilings. A window between
the same rooms connects their BSP areas, so that instance retains its door
without the portal brush or its target. This check covers direct windows;
it does not infer all possible alternate routes.

For construction changes, compare the same logged seed before and after.
Record BSP faces and portal clusters alongside brush counts: coplanar
brushes can already share a compiled face. On `Deanship` (small, fast VIS),
brushes fell from 3,568 to 1,784, faces from 5,479 to 5,192, and clusters
from 1,257 to 1,166. BSP and VIS completed without warnings.

### Wall construction

`Render_area` collects straight default 4TAK wall edges per area.
`TAK4_GEOMETRY.build_walls` joins consecutive spans with matching orientation,
material, heights, footing and detail settings. The 8-unit backing is
structural. Supports, lights and console panels occupy the remaining 8 units
of reserved depth and carry `CONTENTS_DETAIL`. Diagonals, custom prefabs,
doors and windows continue through the prefab renderer. The wall pattern
uses the area ID and orientation without consuming gameplay random numbers.

On the same `Deanship` layout, wall construction reduced compiled brushes
from 1,784 to 1,066, faces from 5,192 to 5,050, and portal clusters from
1,166 to 735. Plane count increased from 1,904 to 2,150. This is a fast
VIS comparison; lighting and appearance still need an in-engine review.

Working end to end:

- 4TAK game target (`game = 4TAK`) and `4TAK` port.
- 4TAK 220 `.map` writer (`source/tak4_map.cc`, `source/g_4TAK.cc`).
- Structural prefab floors and ceilings meet adjacent sectors using the
  map writer's height caps. Outdoor sky edges have vertical sky faces.
- Bottomless generated liquid floors get solid beds. **Liquid Depth**
  (`tak4_liquid_depth`) defaults to 256 units. Explicit pool depths are preserved.
- q2tool invocation with the extended QBSP limits.
- 4TAK monster / weapon / pickup / entity tables (`games/4TAK/`).
- Entity catalog generated from the 4TAK-dll FGD (`games/4TAK/entity_catalog.lua`).
- 4TAK 220 map-fab loader (`scripts/prefab_4TAK.lua`) and a starter fab library.
- Native 4TAK level planner and three 4TAK themes: Base, Industrial, City
  (`games/4TAK/levels.lua`, `themes.lua`, `materials.lua`).
- Coop population: extra monsters carry `SPAWNFLAG_COOP_ONLY` (0x4000), plus
  four coop starts and built-in 4TAK coop health scaling.
- Keyed doors (`door_key` on `func_door`) and a basic `func_plat` lift.
- Basic rooms-over-rooms: the `TAK4_Loft` mezzanine and `TAK4_Atrium` ring over a
  lower pit, plus curved/spiral stairs.
- Layout-level mezzanine stacking: the grower builds a real second floor
  (slab ring with a vista opening, railing and staircase) inside suitable
  4TAK rooms, and records two z intervals per shared seed in the new
  per-seed vertical occupancy list (`scripts/mezzanine.lua`).
- Advanced fabs: button elevator, switch+door, teleporter bridge, trap closet,
  themed wall variants.
- Automated width validation for passable fabs (64 unit minimum).
- Automatic progression checks run on every 4TAK build. See `4TAK CHECK:`
  in the log or `<output>.status.txt` beside the PAK (`seed`, `check_errors`,
  `check_warnings`, then one `check=` line per finding or summary).
  `<output>.status.txt` also summarizes warnings emitted during generation:
  `generation_warnings` is the total and each `generation_warning=<type>: <n>`
  line counts one category (for example `low_ammo`, `low_health`,
  `layout_metrics`, `nav_exit_unreachable`, `unplaced_boss`). Validation
  warnings remain separate under `check_warnings`/`check=WARNING`.
  Check `phase=done` before using the output: a failed validation leaves any
  previous PAK in place and keeps the new build directory for diagnosis.
  No PowerShell or Node installation is needed for these checks.
- Before packaging, `source/tak4_checks.h` checks exported starts, pickups,
  generated key chains, known brush models, targets, hub flags, planned
  forward exits and reachability across the pack. Structural errors block
  packaging. Fewer than three co-op starts, repeated consuming locks,
  unresolved ordinary targets and access pad repairs produce warnings.
  Map-only exports still work when `TAK4_BASEDIR` is unset.
- `scripts/nav_4TAK.lua` repeats the final walk graph search with each lock
  key withheld separately. Unmapped goals, unreachable keys or exit,
  possible bypasses, quest failures and unreachable upper nodes warn by
  default. Set `$env:TAK4_STRICT_NAV='1'` before launching to make those
  findings fatal. Optional locks can legitimately allow an alternate route.
  Navigation approximates pickup positions and does not model consumption,
  moving machinery timing or players blocking each other.
- Keep `tools/check_tak4_map.ps1` for independent checks and co-op monster
  counts, `tools/check_tak4_pack.ps1` for existing compiled packs and the
  `tools/4TAKbrush` utilities for specialized geometry and texture checks.
- 4TAK data ported from Oblige 4.28 (`games/4TAK/legacy_*.lua`): the full
  base-game material set, monsters, weapons, pickups, entities and parameters.
  `tools/import_oblige_4TAK.ps1` regenerates the converted tables.
- Raw 4TAK texture paths in fabs are preserved verbatim (Doom's texture-name
  sanitizer only runs for Doom-format games).
- Quest-graph reachability validation: simulates collecting keys and pressing
  switches, then checks the exit is reachable (catches keys behind their own
  door).
- Stuck-entity pass: monsters and items that spawn inside solid are lifted or
  moved, and dropped if no valid space exists.
- Balance report and auto-fill: tracks monster HP versus placed ammo/health,
  warns on deficits, and spends leftover item spots on supplies.
- Player starts are snapped to a valid floor with headroom.
- Multi-map packs: `length = game` builds `tak4_pack_size` maps (default 7) as a
  loop; every map is marked `hub_map` so inventory persists, and each exit
  targets the next map via `target_changelevel` (`__NEXTMAP__`).
- `point_combat` waypoints are placed once per room with monsters for the
  4TAK AI navigation.
- Immersive content fabs: river, underwater cave, waterfall, console, crates,
  hanging light.
- Navigation: `scripts/nav_4TAK.lua` builds a node/link graph from the walkable
  floor grid, writes `bots/navigation/<map>.nav` (NAV3 v6) into the PAK, and
  runs a key-aware reachability simulation from the start to the exit.
- Floor patching: `TAK4_patch_floors` checks seed centers and adds a slab
  only where both the near and deep floor probes miss.
- Fitted fabs now transform their texture axes with the geometry, keeping
  textures 1:1 instead of stretching.
- 4TAK skill filtering: high-rank monsters are excluded on Easy, low-rank
  ones on Hard, bosses never on Easy.
- Encounter arc (`scripts/arc_4TAK.lua`): critical-path rooms are classified
  intro / build / ambush / arena / climax / exit, and monster tier, mix,
  density, cage/trap use and nearby ammo are biased by role while keeping the
  weapon gating intact. `bool_tak4_arc=0` disables the budget (the arc report
  still prints).
- Map interest report: a deterministic per-map score from verticality, room
  variety, monster role variety, secrets, landmarks and goal complexity, with
  a `WARNING: DULL MAP` when the score is below 45.
- Theme skies and skyboxes: outdoor `_SKY` surfaces use the theme's real baseq2
  sky texture (`e1u1/sky1`, `e2u1/sky1`, `e3u1/sky1`), are written with
  `SURF_SKY`, and the worldspawn `sky` key selects the matching `env/unitN_`
  skybox (read by the 4TAK DLL into `CS_SKY`).
- Ambience: looping `target_speaker` entities with stock baseq2 sounds are
  placed from the non-solid monster spots, with a per-room-type probability
  and ambient attenuation (one outdoor loop plays unattenuated). The 4TAK DLL
  reads `noise`, `volume`, `attenuation` and spawnflags 1 = looped-on.
- Music: the worldspawn `music` key carries a rerelease `music/trackNN.ogg`
  path from the theme's track list (the 4TAK DLL sets `CS_CDTRACK`).
- Automatic baseq2 asset extraction: when `TAK4_BASEDIR` has no loose assets but
  contains id PAK files, the textures and `pics/colormap.pcx` are extracted
  into `<output>_build/_tak4assets` and used as the compiler basedir. Loose
  assets are used directly; if neither exists the `.map` is kept with a
  warning.

## Output, sizing and UI

- Output is always a Quake II `.pak` (an **uncompressed** PACK archive
  containing compiled maps, generated navigation data, and staged runtime
  assets). Intermediate `.map`/`.prt` files and compiler logs stay in the
  sibling `_build` directory rather than inflating the game archive.
- Level size is a cube in 4TAK units: tiny 1024, small 2048, standard 4096,
  large 6144, xlarge 8192, xxlarge 12288, xxxl 16384, huge 32768. The layout
  grid is 128 units. `6114` is rounded to `6144` for a clean 48x48 grid.
- The default size is **Auto: Standard to X-Large**, ramping from 4096 to 8192
  across the unit. Every size remains manually selectable.
- A 4TAK options panel controls the compiler: VIS mode, lighting on/off,
  lighting quality, compiler threads, BSP chop, keeping build files, and the
  coop extra monster percentage (`tak4_*` config keys).
- Doom-only menu options are hidden for 4TAK with a per-option `game`
  filter (jump/crouch fabs, pistol starts, quiet start, passable
  windows/railings, ZDoom vistas/skyboxes).
- The live growth minimap defaults to room-level updates.
- Player starts are validated against CSG solid space over the full player
  hull and snapped to a nearby floor with headroom before the map is written.

`games/4TAK/base.lua` still extends `doom2` to inherit the shared generation
scripts, but the level planner, themes and materials are now 4TAK native.

The fab bootstrap is still in use: `games/4TAK/base.lua` currently points
`game_dir` at `doom`, so the layout generator uses the existing Doom fab
library while the 4TAK backend writes the output. Switching it to
`4TAK` exercises the 220 fab library, which still needs more content
before it can replace the Doom fabs completely.

## Building

Windows / MSVC:

```
cmake -B build -G "Visual Studio 17 2022" -A x64
cmake --build build --config Release
```

Headless build (no GUI):

```
cmake -B build-console -G "Visual Studio 17 2022" -A x64 -DOBSIDIAN_CONSOLE_ONLY=ON
cmake --build build-console --config Release
```

The headless executable expects the Obsidian data folders (`scripts/`,
`games/`, `modules/`, ...) next to it.

## Running

Set the tool paths (or leave `TAK4_BASEDIR` unset to keep only the `.map`):

```
TAK4TOOL     = path to q2tool.exe
TAK4_BASEDIR = path to baseq2 (loose assets, or an install with PAK files)
TAK4_GAMEDIR = path to the 4TAK install
TAK4TOOL_FLAGS = optional, e.g. "-bsp -qbsp -vis -fast -rad -extra"
TAK4TOOL_TIMEOUT = optional compile timeout in seconds (default 1800)
```

q2tool wants loose assets, so when `TAK4_BASEDIR` points at a retail install
(or any directory containing `.pak` files) Obsidian reads the PAK directory
and extracts just the textures and `pics/colormap.pcx` into
`<output>_build/_tak4assets`, then uses that as the compiler basedir. A
directory that already contains loose assets (`pics/colormap.pcx`) is used
as-is. If neither is found, the `.map` is kept and compilation is skipped
with a warning.

The manual helper still works for extracting somewhere else:

```
pwsh -File tools/extract_tak4_assets.ps1 -Baseq2 C:\Users\PC\4TAK\baseq2 -OutDir build\q2assets
$env:TAK4_BASEDIR = "$PWD\build\q2assets"
```

Very large maps can overflow q2tool's default thread stack. Patch a copy of
the compiler with a larger stack reserve:

```
pwsh -File tools/patch_q2tool_stack.ps1 -TAK4Tool C:\Users\PC\4TAK\q2tool.exe -Out build\q2tool_bigstack.exe
$env:TAK4TOOL = "$PWD\build\q2tool_bigstack.exe"
```

Then run a batch build:

```
obsidian.exe -b output.pak
```

Output is written to an uncompressed Quake II `.pak` containing compiled maps,
generated navigation data and staged runtime assets. Intermediate
`maps/*.map` files stay in the sibling `_build` directory and open directly in
Trenchbroom (`4TAK (Valve)` format).

## 4TAK fabs

A 4TAK fab is a `.lua` manifest plus a 220 `.map`:

```lua
PREFABS.TAK4_Door_1 =
{
  file   = "door/4TAK_door_1.map",
  prob   = 500,
  where  = "edge",
  kind   = "door",
  seed_w = 1,
  deep = 16, over = 16,
  x_fit  = "stretch",
  bound_z1 = 0, bound_z2 = 128,
}
```

The `.map` is a normal Trenchbroom-editable 4TAK (Valve) map. Obsidian
marker entities are ordinary point entities:

| classname            | meaning                                      |
|----------------------|----------------------------------------------|
| `obsidian_spot`      | monster/item/trap/cage spot (`kind`, `radius`, `height`, `rank`, `angle`) |
| `obsidian_light`     | light source (`light`)                       |
| `obsidian_secret`    | secret marker                               |

Brush entities (`func_door`, `func_plat`, `func_train`, ...) are preserved:
their brushes are linked back to the entity when the map is written.

Starter fabs are generated by `tools/gen_tak4_fabs.ps1` (220 map authoring
helpers live in `tools/4TAKmap_lib.ps1`).

## Data sources

- 4TAK-dll FGD and game code: https://github.com/qbism/4TAK-dll
- Protocol abstraction: https://github.com/qbism/4TAKproto
- 4TAK compiler: https://github.com/qbism/q2tools-220

The 4TAK game DLL provides `SPAWNFLAG_COOP_ONLY` (`0x4000`) and
`SPAWNFLAG_NOT_COOP` (`0x1000`), so single-player and coop populations can
share one map. It also provides built-in coop monster health scaling and
`hub_map` support.

## Known gaps

- The 220 fab library is still basic; more structural and vista fabs are
  needed (see `games/4TAK/fabs/TODO.md`).
- Materials cover three themes only; the remaining units and mission-pack
  texture sets are TODO.
- Keyed doors are wired at the fab level; full quest-lock assignment and
  return paths still need verification.
- Trains, rotating/complex doors, crushers and boss arenas are TODO.
- Vertical occupancy: the mezzanine (`scripts/mezzanine.lua`) stacks a real
  second floor inside a room. Registered vertical spans are now sorted,
  overlap-checked and summarized after construction; the mezzanine also has
  specialized navigation. Upper-floor candidates now support 192/256/320-unit
  pitches, larger floor plates and sparse supports under taller platforms.
  The main seed map remains single-valued in XY (`S.area`), so independently
  stacked rooms and a general floor/connector graph remain future work (see
  `docs/4TAK-vertical-design.md`).
- Hub support is a single loop (4TAK_01 -> ... -> 4TAK_07 -> 4TAK_01). Branching
  hubs with cross-level triggers are not built yet.
- Monster navigation uses engine-side 4TAK nav plus `point_combat` hints; the
  nav system itself is not generated by Obsidian.
- Coop uses `SPAWNFLAG_COOP_ONLY` extras and 4TAK health scaling. Passage
  widths are validated at 64+ units for fabs, but not yet for every layout
  corridor.
- Playthrough validation is static (map/entity graph checks) plus a headless
  4TAK load test. A dynamic bot-based playthrough is possible later since
  4TAK has bot and nav support.

## Multi-map packs

With `length = game`, the 4TAK target builds `tak4_pack_size` maps (default 7,
here 5). Every map is marked `hub_map` so inventory persists, and each exit
targets the next map, looping from the last map back to the first.

In packs of three or more, `games/4TAK/levels.lua` weights earlier maps as
return destinations and later maps as starting points for optional trips back.
At a split exit, walk through to advance or shoot the computer beside the
opening to return. Both destinations are shown on approach. The main exits
are repeatable so returning players can continue around the circuit. No return
control points forward past an unvisited map. This does not implement a
cross-level quest that requires persistent switches.

## Progression and stacked routes

`TAK4_FACILITY` samples room roles with an adjacency preference and reduces
repeated sibling roles. Quest leaves are weighted by distance from the gate,
junctions and usable space. After quest placement, actual backtracks, branching
and level progress affect the odds of a second approach. Shortcut candidates
must already have an unlocked path within the same quest. The original layout
can also win the draw.

`scripts/mezzanine.lua` tests space and headroom before drawing among
balconies, two-ended bridges, open galleries and windowed upper rooms.
Repeated forms receive less weight. The rooms share a parent room and quest
with the floor below. Registered occupancy uses sorted per-seed ranges with
overlap checks; the specialized nav builder models the mezzanine floors and
stairs. The planner still uses a single XY seed map. Look for `4TAK vertical
occupancy:`, `4TAK flow:`, `4TAK hub:`, `4TAK bypass:`, `MEZZANINE: built` and
`NAV progression:` in the log.

## Texture density

The 4TAK exporter tiles at one texel per world unit. Fitting changes the size
of geometry while preserving the texture frame's rotation, reflection and
origin. The writer projects the axes onto the final plane and makes them
perpendicular and unit length, including on slopes. This overrides authored
stretch. This is checked automatically on every generated map
(`texture density 1x checked` in `<output>.status.txt`, from
`source/4TAK_checks.h`); `node tools/4TAKbrush/check_density.js
path/to/file.map` remains as a standalone cross-check of both axes, their
angles to the face and the Valve 220 scale fields.

## Inspecting surface mapping

After generation, run `node tools/4TAKbrush/inspect_textures.js <build>/maps/4TAK_01.map <inspection-mod>`. The optional third argument points to an extracted `baseq2` directory containing `pics/colormap.pcx` and `textures/`; by default the script uses `<build>/_tak4assets`.

This writes `maps/tak4_01_intent.map` and four-mip `textures/intent/*.wal` files. Compile that map with the inspection mod as `-moddir` and the extracted assets as `-basedir`, then load `map tak4_01_intent` with the same mod. Keep the textures alongside the BSP. The ordinary export and themed prefabs are unchanged.

Each 128×128 tile has a 16-texel grid, 64-texel divisions, a dark origin corner and an arrow pointing toward decreasing V. Check for inverted labels, discontinuities and unexpected scale. Blue, yellow and red key doors have distinct labels. Floor, ceiling, slope and wall labels use face orientation; material and mover labels override those defaults. These are inferred roles, not designer annotations. Numbered variants carry different WAL flags, contents or light values. The tool leaves sky, liquids, animated materials and utility surfaces alone. Texture substitution can change face merging and lighting; use the normal build for final performance and lighting checks.

The primary grid has a bright double line and a dark edge every 64 units.
The secondary grid is a thinner line every 16. Small freight controls use
repeating 32-unit symbols instead: `C` for contact recall and `1`, `2`, `3`
for pushable destinations. The generic set also includes freight, tread and
hazard materials. Keep the button UV centers at (16,16) modulo 32.

## Freight elevator

The elevator is assembled parametrically in Lua by
`TAK4_MACHINERY.elevator` (`scripts/machinery_4TAK.lua`), not from a fixed
prefab: `freight_site` in `scripts/mezzanine.lua` supplies the reserved
shaft footprint (1–2 seeds wide), the mezzanine rise, and the floor list
(ground step-up deck, the mezzanine level, plus extra builder decks at
each additional rise the ceiling headroom allows, up to 6 floors). The
car and its destination panel are rigid — buttons stay 24×24 on a 32
pitch in a single row (the shaft widens to 2 seeds above 3 floors) —
while shaft posts, wall panels and the top cap stretch to the reserved
size/height. The panel rides inside the car via `movewith` set to the
train, like a real elevator, with floor-indicator pips mounted above
each button as part of its brush entity. Each stop also has a fixed
landing call.
All freight buttons are pushable (`func_button` with no `health` and no
`targetname`, so they fire on touch, animate, and cannot be shot). Use
the lower side entrance or walk onto the car from the balcony. Push the
desired stop. The open side of the top deck drops back to the balcony.
(`games/4TAK/fabs/architecture/freight.map` remains as the original
fixed-size authoring reference only.)

The riding panel requires a game DLL that registers the `movewith` spawn
field (`FIELD_AUTO(movewith)` in `entity_fields` in 4TAK-dll
`g_spawn.cpp`); without it the engine logs "`movewith` is not a valid
field" and the panel stays at the lowest stop. The patched DLL also
queues elevator calls made while the car is moving (`trigger_elevator`
retry in `g_func.cpp`) instead of dropping them.
Do not stand under the descending platform: it inflicts crush damage.

`freight_site` in `scripts/mezzanine.lua` reserves a shaft, lower apron and
deck before decoration, at most once per map. It needs a bridge or balcony
(384 units long for a 1-seed shaft, 512 for the preferred 2-seed-wide
shaft), a rise of at least 96, and enough clear height for the served
floors plus the shaft cap. Rotated corners track the car minimum. Detail
trim uses nonblocking mist contents. Only monsters are clipped out of
the shaft. The checks sample 15 vertical lines and verify train,
controller, corners and button counts for however many stops were built.
The completion test still uses the stairs. The optional service deck is
not a bot route.

Reusable machinery helpers live in `scripts/machinery_4TAK.lua`: a map
builder (`b:entity`/`b:box`/`b:world`) that emits Valve 220 text at
authored size for rigid parts, stretch/repeat sizing done by the caller
through parameters, and `fabricate` through the normal prefab pipeline
(`__AUTO__` link naming included). The elevator is its first assembly;
trains and conveyors are expected to reuse the same builder.

## Quality estimate v1

Read `quality v1` in `4TAK CHECK` or `<output>.status.txt`. This is an
uncalibrated design estimate. It never rerolls the seed or rejects a build.

| Points | Signals |
| ---: | --- |
| 30 | Reachable rooms and nodes, objectives, deductions for repairs and navigation issues |
| 20 | Verticality, room variety and landmarks |
| 15 | Secrets, branching rooms and optional upper spaces |
| 25 | Encounter roles, species, bosses, weapon count and supplies relative to estimated enemy HP |
| 10 | Compiled face count and average visible clusters from q2tool |

`ArcTAK4_quality` combines planner signals. `BuildChecks::Quality` deducts
one point per full 2,000 faces over 6,000 and per full 100 average visible
clusters over 200, up to five each. No VIS statistics means the other 90
points are rescaled to 100. A missing or blocked start-to-exit route caps
the estimate at 25; failed per-map checks leave the map unrated. Check pack
errors separately. Compare like settings and compiler flags. These proxies
cannot measure FPS, lighting, pacing, actual player opinions or co-op behavior.

## Key progression

Use `door_key` on a sliding door prefab. The exporter uses the final door bounds to place a repeatable `trigger_multiple` on both approaches. It activates a `trigger_key` point entity whose `item` is the pickup classname. Only that check targets the named `func_door`. The door stays open after use. Plan one independent lock per key pickup: 4TAK consumes keys. Look for `NAV progression:` in the log to see which goal nodes are reachable before and after each pickup stage. This simulation uses nearest planned nodes and does not test physical clearance or key consumption.

## Validation

- Fab width: every passable `.map` fab is rasterized at 8 unit resolution and
  must contain a 64 unit clearance. Edge fabs are measured by opening span.
- Map check:

```
tools/check_tak4_map.ps1 -Map build/q2out/maps/4TAK_01.map
```

- Engine smoke test: copy the BSP into a mod folder and run
  `4TAKded.exe +set game <mod> +map <map>`.

## VIS and lighting speed

Oblige 4.28 did not use prebaked lightmaps. 4TAK lightmaps are baked into
the BSP at build time, and 4.28 did the same in `q_light.cc`.

It was fast because it was simple:

- Direct lighting only: no radiosity/bounce, no extra sampling, no dirt/AO.
  `QCOM_ProcessLight` just samples each light against the face lightmap.
- A simple cluster-based VIS (`q_vis.cc` + `vis_buffer.cc`) rather than a
  heavily optimised portal-flow implementation.
- Primitive maps: few brushes, leaves and clusters, so both passes had far
  less work than a modern detailed map.

Most of that speed is available with the external compiler today:

```
-bsp -qbsp -vis -fast -rad -bounce 0 -subdiv 128 -dirt 0 -nopvs
```

`-fast` gives single-pass VIS, `-bounce 0` disables radiosity, `-subdiv 128`
makes larger light patches, `-dirt 0` disables ambient occlusion and `-nopvs`
skips the PVS check during lighting. A larger `-chop` also reduces face count.
The native compiler is only needed to remove the q2tool dependency or to
reproduce the 4.28 pipeline exactly - not for speed.

On a large generated map, q2tool reported ~1,000,000 light patches, 83,000
direct lights and 383,000 vertex connections. RAD with 2 bounces ran for over
two hours on that map, while BSP and VIS had already finished. The 4TAK lighting
quality now defaults to **Fast** for this reason; Normal/High remain available
for smaller maps.
