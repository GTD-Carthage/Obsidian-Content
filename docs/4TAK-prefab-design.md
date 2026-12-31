# 4TAK Prefab Design Reference

Status: design guidance for the current 4TAK + q2tools-220 pipeline. Runtime
details specific to Quake II Remastered are identified where they matter.

## Design intent

Build atmospheric, readable spaces with the material weight and silhouette of
Quake II, polished toward the presentation of Quake II: Remastered, without
discarding the original game's pixelated surfaces. Prefer memorable machinery,
layered architecture, purposeful light and shadow, and routes players can
understand and explore. Do not turn the level into a linear shooting gallery:
combat should support navigation and discovery, not replace them.

Keep gameplay geometry and visual dressing legible at the original game's
scale. High-resolution replacement art and glow masks may add detail, but
should not be required to read a door, hazard, route, or objective.

## Scope and evidence

This is an authoring guide. The examples below are grounded in the checked-in
Valve 220 maps, generated 4TAK FGD
catalog, map checks, and q2tools-220 source. A classname appearing in the
catalog is not by itself proof that every field or spawnflag works in every
engine build. The examples marked **checked** match project maps that pass
final-map checks; the freight elevator's special `movewith` behavior also has
the in-engine evidence called out below.

Useful source locations: `4TAK.md`, `source/4TAK_checks.h`,
`source/4TAK_map.h`, `source/4TAK_map.cc`, `source/g_4TAK.cc`,
`scripts/prefab_4TAK.lua`, `games/4TAK/entity_catalog.lua`,
`scripts/machinery_4TAK.lua`, and the sibling q2tools-220 checkout's
`README.md`, `src/images.c`, and `src/rad.c`.

## Texture and material pipeline

### WAL textures

WAL is Quake II's native brush-texture format: an 8-bit indexed image with
four mip levels. Its 100-byte header also stores the texture name, animation
link, surface flags, contents flags, and an integer value. The value is used
by q2tools for the brightness of `SURF_LIGHT` texels. It is not a general
material script.

Use the game's actual texture paths and names in maps (the prefab notes use
examples such as `e1u1/metal1_1`). Confirm the chosen texture exists in the
target game data before committing a prefab. Avoid inventing convenient-looking
names: missing materials can silently become missing or error textures.

### Wally

[Wally](https://github.com/Ty-Matthews-VisualStudio/Wally) can create and edit
Quake II WALs, import common image formats, batch-convert, preview, and edit
WAL properties. Its current source also documents custom engine flags and
contents via JSON definitions. It is a useful legacy-WAL authoring tool, not a
Remastered glowmap or `.mat` editor.

Recommended workflow:

1. Make or edit the source art in an image editor; preserve the intended
   palette and strong pixel clusters when targeting the classic look.
2. Export a WAL with mipmaps and correct dimensions. Review the mip levels and
   palette transparency in Wally.
3. Set only flags/contents that the selected compiler and engine both support.
   Record custom values in source or a texture manifest; don't rely on a
   personal Wally JSON profile being present on another mapper's machine.
4. Compile and inspect the texture in-game at close and distance. Mipmaps,
   palette conversion, face scale, and lighting all affect readability.

### PNG/TGA replacements and glowmaps

Quake II Remastered adds glowmaps: masks that make selected areas of a texture
appear to glow in the dark. Use them for small emissive details—status lamps,
screens, weapon indicators, and signage—not as a substitute for lighting the
surrounding room. A visible glow mask and a baked light source are separate
things; add a compiler light or a `SURF_LIGHT` face when the room needs actual
illumination.

Keep glow masks aligned pixel-for-pixel with their base texture and mostly
black outside the intended luminous regions. Make a restrained mask first,
then verify brightness and whether the effect casts or only displays light in
the exact Remastered build being targeted. Community source-support notes
describe texture replacement images and `*_glow.png` conventions, but those
details must not be treated as a guarantee for every KEX build or mod loader.
Use the game's own asset layout and a small runtime test to confirm paths,
priority, alpha handling, and replacement scale before producing a full pack.

### `.mat` material metadata

The Remastered technical overview describes attaching a material name to each
texture. The named surface material can be returned from traces for
surface-specific footsteps; the engine also estimates room size/materials to
choose a reverb preset. The corresponding `.mat` data is therefore relevant to
physical/audio surface identity, not merely to the visible texture.

Do not confuse this with a universal Quake material-script format. q2tools-220
does not parse `.mat` files or write Remastered material IDs. The engine reads
the texture's `.mat` metadata at runtime; check the target build and its
installed material data before authoring a new assignment.

The Remastered footstep sound-set identifiers found in its texture metadata
include:

| `.mat` sound-set name | Typical role (choose by sound, not by texture color) |
|---|---|
| `clank`, `mech`, `boot` | Heavy metal, machinery, or hard boot-like surfaces |
| `glass` | Glass |
| `wood` | Wood |
| `step`, `tile`, `carpet` | Generic hard step, tile, or carpet |
| `splash` | Wet/sloshy surfaces |
| `grass`, `snow` | Outdoor soft surfaces |
| `energy` | Force/energy surfaces |
| `junk` | Loose debris |
| `meat`, `flesh` | Organic surfaces |

These are sound-family tokens, not a guaranteed one-to-one mapping from every
Quake II WAL name. The `.mat` shipped with the targeted Remastered install is
the authority for which texture selects which token. Room reverb is estimated
from room size and its contributing materials; there is not a single per-room
“reverb material” key to assign. Use the Remastered audio debug facilities
where available and listen in the intended room.

For Remastered texture replacements, pair a base image such as
`textures/e1u1/metal1_1.png` with its corresponding glow mask, conventionally
`textures/e1u1/metal1_1_glow.png` (some pipelines also recognize `_luma`).
Keep the mask in the same texture namespace and aligned to the base image;
black means no emission and bright pixels mark emissive detail. Naming and
lookup priority are engine/build conventions: verify them with a minimal test
map instead of assuming another Quake engine's external-map rules apply.
`.mat` sound metadata and glow images are runtime asset features; neither is a
q2tools RAD option.

## Face and contents flags

The following are q2tools-220's recognized WAL property names. Hex values are
from its `src/qfiles.h`; WALs store these as integer bit fields. The editor
and compiler may accept a flag even when the game runtime does not implement
its behavior.

### Surface flags

Bits are the Quake II/q2tools values. “Compiler” describes what qbsp/RAD does
with the flag; “runtime” describes what the BSP consumer must implement.

| Name | Bit | Compiler handling | Runtime behavior / caveat |
|---|---:|---|---|
| `light` | `0x00000001` | RAD treats the WAL `value` as surface-light brightness and bakes emitted light. | No dynamic emission is implied; the face still needs visible texture art. |
| `slick` | `0x00000002` | Preserved as a surface flag; not a RAD setting. | Changes movement/friction only in DLLs that implement it. |
| `sky` | `0x00000004` | Marks sky faces; RAD uses sky/sun settings when compiling. | Draws the configured sky in the engine. |
| `warping` | `0x00000008` | Marks turbulent surfaces; compiler expects the conventional 64×64 liquid texture. | Water-like warp animation; engine-specific details apply. |
| `trans33` | `0x00000010` | Marks translucent faces; q2tools notes these textures should also be fullbright. | Approx. 33% transparency; blending is engine-dependent. |
| `trans66` | `0x00000020` | Marks translucent faces. | Approx. 66% transparency; blending is engine-dependent. |
| `flowing` | `0x00000040` | Preserved; does not create texture animation in the compiler. | Scrolls in the engine's conventional flow direction. |
| `nodraw` | `0x00000080` | qbsp omits the face from rendering; useful on utility/trigger brushes. | No visible face; collision/contents remain a separate concern. |
| `hint` | `0x00000100` | BSP partitioning hint; compile-time only. | No visual effect. |
| `skip` | `0x00000200` | q2tools skip-face/brush-construction hint; use only with a deliberately tested brush workflow. | No visual effect should be relied on. |
| `alphatest` | `0x02000000` | Preserved in the BSP; q2tools does not turn it into classic blended transparency. | Cutout/coverage behavior for fences or grates requires a supporting engine; the Quake II Remastered source documents support. |
| `N64tex` | `0x10000000` | Preserved by q2tools. | N64-specific UV scaling behavior; not a general detail flag. |
| `scrollx` | `0x20000000` | Preserved by q2tools. | N64/fork-specific horizontal texture scroll. |
| `scrolly` | `0x40000000` | Preserved by q2tools. | N64/fork-specific vertical texture scroll. |
| `scrollflip` | `0x80000000` | Preserved by q2tools. | N64/fork-specific scroll-axis/direction behavior. |

The compiler source also defines `SURF_NODRAW`, `SURF_HINT`, `SURF_SKIP`,
`SURF_LIGHT`, standard transparency, sky, warp and flow flags. TrenchBroom
Valve 220 face data can store raw flag bits. The 4TAK writer's currently
declared set is narrower: `LIGHT`, `SKY`, `WARP`, `TRANS33`, `TRANS66`, and
`NODRAW`. Other values need an explicit end-to-end test before they are used
by procedural output.

### Contents values

Contents classify the volume/brush; they are not interchangeable with surface
flags. The table covers the contents bits defined by q2tools-220. Its WAL
metadata parser accepts only the corresponding listed names such as `water`,
`origin`, `playerclip`, and `projectileclip`; other entries are format/compiler
bits, not all nameable WAL properties.

| Name | Bit | Compiler handling | Runtime behavior / caveat |
|---|---:|---|---|
| `solid` | `0x00000001` | Ordinary BSP blocking contents. | Blocks players and world collision. |
| `window` | `0x00000002` | Special solid contents; compiler avoids treating internal faces like ordinary solids. | Window collision/render behavior depends on surface flags and engine. |
| `aux` | `0x00000004` | Auxiliary contents classification. | Fork/engine-specific. |
| `lava`, `slime`, `water`, `mist` | `0x8`, `0x10`, `0x20`, `0x40` | Liquid/mist volume classification for BSP and visibility. | Damage, swimming, rendering, and sound depend on target DLL/engine. |
| `areaportal` | `0x00008000` | Creates an area portal for BSP visibility/area processing. | Must be tied to the appropriate door/controller to open and close correctly. |
| `projectileclip` | `0x00004000` | q2tools extension; filters projectile collision. | Blocks projectile entities, not hitscan, and requires matching engine/DLL support. |
| `playerclip`, `monsterclip` | `0x00010000`, `0x00020000` | Collision-only brush contents. | Blocks only the corresponding actor class when the game honors the bit. |
| `origin` | `0x01000000` | Defines a moving-brush pivot; compiler removes the origin brush from the final moving model. | Entity `origin` and origin brush must agree with the intended pivot. |
| `detail` | `0x08000000` | Excludes detail brushes from structural visibility splitting. | Still solid/visible according to the other brush properties. |
| `translucent` | `0x10000000` | Commonly derived by qbsp from translucent surface flags. | Engine transparency behavior applies. |
| `ladder` | `0x20000000` | Preserved as a contents bit. | Requires runtime movement support; do not assume stock 4TAK behavior. |
| `current_0`, `current_90`, `current_180`, `current_270` | `0x00040000`–`0x00200000` | May be combined with other contents to encode a horizontal current direction. | Flow force requires runtime support. |
| `current_up`, `current_down` | `0x00400000`, `0x00800000` | May be combined with other contents to encode vertical current. | Flow force requires runtime support. |

`CONTENTS_MONSTER` and `CONTENTS_DEADMONSTER` are runtime actor contents, not
brush authoring flags. The 4TAK writer's named constants are narrower than
q2tools': its generated-brush path explicitly handles solid, window, liquids,
clip, detail, sky, warp, trans33/trans66, nodraw, and light. Raw Valve 220 face
metadata may pass through prefab maps, but that is not a blanket promise that
procedural output or the DLL implements every flag.

## Lighting and emissive design

### Baked lights

q2tools-220's RAD pass calculates lightmaps from `light` entities, texture
lights, and sun sources. Relevant controls in the checked-out compiler include
`-bounce`, `-ambient`, `-direct`, `-entity`, `-extra`, `-blend`,
`-blendangle`, `-dirt`, `-sundiffuse`, `-sunradscale`, `-scale`,
`-saturate`, `-smooth`, `-subdiv`, and `-choplight`. Read the sibling
`q2tools/README.md` for ranges/defaults. Increased QBSP limits require a
supporting engine and do not by themselves guarantee a valid runtime map.

Use a small number of motivated sources. Give the player a readable path
through contrast: local pools of warm/cool light, darker transitions, and
distinct landmarks. Avoid brightening every shadow with ambient light or
stacking many colored lights until materials lose their identity.

Point lights use the familiar `light` entity with brightness, target, color
and compiler-specific optional properties. A targeted light plus `info_null`
can form a spotlight; q2tools-220 advertises soft spotlights. The fork also
supports `_falloff` values `0` (linear/default), `1` (inverse distance), and
`2` (inverse-square); non-linear falloff needs much higher brightness. Test
actual values in the target room rather than copying numbers between
compilers.

The facility generator currently places a targeted world sun in suitable
outdoor areas using `_sun`, `_sun_color`, `_sun_light`, and `_sun_ambient`.
Its fixtures are authored as light entities/markers and compiled into static
light. These settings are compiler-specific; the map must retain sky surfaces
and the target game must support the resulting BSP/light data.

### Practical lighting recipes

These are starting points, not universal brightness presets. `-ambient` adds a
constant floor to every lightmap texel, so leave it at `0` unless a deliberately
dark map still loses required navigation detail. The 4TAK options UI defaults
to fast VIS and RAD off; enable RAD for every recipe below. The documented
q2tools starting values are `-chop 240 -choplight 240 -blend 1.0
-sundiffuse 30 -blendangle 61 -dirt 0 -maxlight 255 -smooth 61 -subdiv 64`.

| Use case | Light source | Sensible RAD starting point | Tune by |
|---|---|---|---|
| Local fixture, door control, or small landmark | Point `light` entity with a moderate `light` value. Add a target/`info_null` only when a directed cone is intended. | `-rad -ambient 0 -bounce 0`; keep `-extra` off for iteration. | Start around the local fixture and preserve dark space beyond its pool. Increase the entity brightness before raising global ambient. |
| Large luminous panel, lava face, or ceiling strip | `SURF_LIGHT`; set the WAL/Valve 220 face `value` to its emitted-light strength. | `-rad -ambient 0 -bounce 0` for direct emission; try `-bounce 1` if nearby surfaces should receive indirect color. | Use a modest face value across a large area. Reduce the face value if the source texture becomes flat or nearby surfaces clip white. |
| Exterior daylight or a sun shaft | Worldspawn `_sun`, `_sun_color`, `_sun_light`, optional `_sun_ambient`, and a targeted `light` to an `info_null`. | `-rad -ambient 0 -bounce 1 -sundiffuse 30`; keep a sky face in the visible opening. | Adjust sun direction and color first; widen soft shadows by increasing `-sundiffuse` gradually. Check that indoor spaces remain darker. |
| Tight machinery, vents, or contact shadows | Ordinary lights plus localized occlusion; glowmap only for the visibly emissive pixels. | `-rad -bounce 1 -dirt 0.1` as a restrained test; compare against `-dirt 0`. Avoid `-extra` until the coarse light reads well. | Dirt can make corners muddy. Back it down before increasing ambient. |
| Final soft/static pass | Keep source entities and material flags unchanged from the approved lighting layout. | `-rad -bounce 2` (or more only where indirect bounce matters), optionally `-extra`; retain defaults for blend, smooth, and subdiv unless inspection identifies a problem. | Rebuild and compare the same viewpoints; extra samples and more bounces cost compile time. |

Use the q2tools README's exact accepted spelling and numeric ranges. Avoid
changing several RAD controls at once: render a baseline, change one setting,
and compare the same light pool, shadow edge, texture, and adjacent room.

### Inspect the result

1. Read the q2tool log and confirm BSP, VIS, and RAD completed; keep the map,
   `.prt`, and log for iteration.
2. Load the compiled map in the exact target executable/mod. Check the source
   face, the illuminated floor/wall, the room transition, and a distant view.
3. Check texture detail at close range and at gameplay distance; confirm bright
   faces do not erase pixel clusters and dark passages remain navigable.
4. Revisit the same views with the glow replacement enabled/disabled where
   applicable. The mask is visible emission, not proof that the BSP lightmap
   received spill.
5. Test point lights, surface lights, and sun independently in a small test
   map before attributing a visual change to a complex generated level.

The checked-in generator has map checks and compile logs, but those are not
visual acceptance. Only claim the target runtime was verified after loading
and inspecting it there.

### Texture lights versus glow masks

`SURF_LIGHT` is a compile-time surface emitter whose WAL value controls
brightness. It is useful for broad light panels, lava, or a luminous ceiling
strip. Keep it localized and verify that the texture and value are recognized
by the compiler. It does not create an animated or dynamic light.

A Remastered glowmap marks pixels that should render as luminous at runtime.
Use the two in combination only when needed: glow for the visible fixture
element, a subtle baked light source for environmental spill. A glowing texture
alone may leave nearby geometry dark; a very bright baked texlight can wash out
the texture. Compare with and without the glowmap in the target engine.

## Prefab and machinery guidance

### Prefab authoring contract

A 4TAK prefab is an editable Valve 220 `.map` plus a Lua manifest. The `.map`
contains local geometry, brush entities, marker entities, and their target
links. The manifest declares placement class, fit behavior, bounds, height
delta, and optional per-instance settings.

- **Coordinates/orientation:** author in ordinary TrenchBroom Quake II
  coordinates: X and Y are horizontal, Z is up. Keep authored geometry in the
  positive local X/Y quadrant with its intended entry/forward direction
  documented in the manifest or file header. Entity `angle` is yaw in degrees
  (0 toward +X, 90 toward +Y); do not hand-adjust the angle for a placement
  rotation. The prefab placement pipeline rotates/translates the geometry and
  its entities together.
- **Grid/scale:** use the 128-unit seed grid for structural footprints and
  align common seams to 16-unit increments. Keep rigid detail at authored size;
  prefer repeated modules over scaling doors, controls, or machinery.
- **Fit/stretch:** only set `x_fit`/`y_fit = "stretch"` on an axis whose design
  intentionally stretches. Fitted prefabs must start at local minimum X=0 and
  Y=0 so the fit bounds agree with the placement bounds. Set explicit
  `bound_z1`/`bound_z2`, then test minimum, nominal, and maximum fit sizes.
  Stretch may distort brush proportions; use repeat/trim geometry for parts
  that must retain a fixed width. Check transformed mover origins, clearances,
  texture flow, and all joins after fitting.
- **Gameplay clearance:** the current 4TAK route target is at least 192 units
  wide by 128 units high where co-op players and large monsters must pass.
  Treat an older 64-unit prefab opening check as a narrow-fab/placement check,
  not as proof that a shared route is co-op clear. Keep moving-brush gaps and
  landings at least as generous as the route they connect.
- **Names/links:** replace every mechanism-local `targetname` and matching
  `target`/`pathtarget` reference with a shared `__AUTO__` token in the source
  map. The loader substitutes one unique token per instance, preserving
  suffixes such as `__AUTO___freight_0`. Never reuse a literal targetname
  across independent instances. Do not mix multiple unrelated mechanisms
  under one automatic token unless they are meant to be linked.
- **Markers:** `obsidian_spot` (`kind`, `radius`, `height`, `rank`, `angle`)
  becomes a generation placement volume; `obsidian_light` becomes a point
  `light`; `obsidian_secret` becomes the generator's secret marker. They are
  authoring instructions, not ordinary visible runtime props. Keep the marker
  point at the intended floor/fixture height and verify the resulting entity
  after generation.
- **Origins/movers:** for a rotating brush, place an origin brush with
  `origin` contents at the intended pivot. In a prefab source map, the loader
  infers the pivot from this brush; in the exported final map, the mover needs
  a matching `origin` key. Keep the pivot inside the mover bounds. Test the
  full swept volume; the map checks catch some invalid pivots/sweeps but cannot
  predict every player interaction.
- **Writer treatment:** world brushes are eligible for compatible-box merging;
  brush entities keep their linked model brushes and are not ordinary world
  merge candidates. Origin brushes are pivot markers, not visible door
  geometry. The writer emits Valve 220 face data, preserves relevant prefab
  face flags/values, and normalizes generated texture axes to the project's
  one-texel-per-unit density. Do not rely on authored stretch of UV axes
  surviving generation.
- **Visual/gameplay contract:** make controls visible, telegraph direction and
  destination, protect the player from being trapped, and leave safe standing
  space on both sides of a door or lift. A decorative machine must not block
  the route or hide a gameplay-critical silhouette.

### Validated entity patterns

The snippets show the relevant keys only; each brush entity also needs its
actual Valve 220 brush model in the `.map`. `__AUTO__` stands for the prefab
loader's instance-local name. “Checked” means the structure is covered by the
final-map checker or a checked-in prefab; runtime claims are stated separately.

#### Sliding door and push button — checked prefab pattern

```text
{
  "classname" "func_door"
  "targetname" "__AUTO___door"
  "angle" "90"
  "speed" "200"
  "wait" "-1"
  // door panel brushes
}
{
  "classname" "func_button"
  "target" "__AUTO___door"
  "speed" "100"
  "wait" "1"
  // button brushes
}
```

The door's `angle` selects its travel direction; choose it so the open leaf
clears the doorway. `wait -1` keeps it open after activation, which avoids
closing on co-op players. For a plain touch door, omit the button and use the
door's tested touch behavior. The `func_door key` field is rejected by current
4TAK map checks; use the key-trigger wiring below instead.

#### Rotating door — checked prefab pattern

```text
{
  "classname" "func_door_rotating"
  "targetname" "__AUTO___rotor"
  "angle" "0"
  "speed" "120"
  "distance" "90"
  "wait" "-1"
  "origin" "x y z" // emitted final-map pivot
  // door leaf brushes
  // one origin-content brush centered on the hinge pivot
}
```

In the prefab `.map`, include a small `origin`-contents brush inside the
`func_door_rotating` brush entity at the hinge; the prefab loader computes the
pivot from that brush and the export writes the `origin` key. For hand-authored
final maps, write the key explicitly. The current final-map check requires a
usable origin inside the mover bounds, positive `distance`, and no conflicting
rotation-axis flags. Check the door's full arc against world geometry and
players.

#### Keyed door — checked generated wiring

Use one key pickup classname, one repeatable approach volume, one point
`trigger_key`, and exactly one named door:

```text
{
  "classname" "trigger_multiple"
  "target" "__AUTO___keycheck"
  "wait" "0.5"
  // trigger brushes cover the door approach
}
{
  "classname" "trigger_key"
  "targetname" "__AUTO___keycheck"
  "item" "key_red_key"
  "target" "__AUTO___gate"
  "origin" "x y z"
}
{
  "classname" "func_door"
  "targetname" "__AUTO___gate"
  "wait" "-1"
  // door brushes
}
```

The matching `key_red_key` pickup must exist in the map. The player touches the
volume, it fires the point `trigger_key`, the key check consumes/accepts the
item, and the trigger targets the door. The project checks this chain and
warns/errors on unresolved target links; give each lock its own key because
4TAK consumes keys.

#### Push button and platform — checked prefab pattern

```text
{
  "classname" "func_plat"
  "targetname" "__AUTO___platform"
  "speed" "200"
  "height" "64"
  "lip" "0"
  "wait" "3"
  // platform brush model
}
{
  "classname" "func_button"
  "target" "__AUTO___platform"
  "speed" "100"
  "wait" "1"
  // button brush model
}
```

`func_plat` is the stock touch/call lift pattern; height and lip determine its
travel/stopping position. A separate button may target its name. Check both
end positions and the surrounding shaft; do not make a decorative trim brush
into an unintended blocker.

#### Train path and elevator controller — checked structure; DLL caveat below

```text
{
  "classname" "func_train"
  "targetname" "__AUTO___car"
  "target" "__AUTO___car_0"
  "speed" "96"
  "dmg" "10"
  // train brush model
}
{
  "classname" "path_corner"
  "targetname" "__AUTO___car_0"
  "target" "__AUTO___car_1"
  "origin" "x0 y0 z0"
  "wait" "-1"
}
{
  "classname" "path_corner"
  "targetname" "__AUTO___car_1"
  "target" "__AUTO___car_0"
  "origin" "x1 y1 z1"
  "wait" "-1"
}
{
  "classname" "trigger_elevator"
  "targetname" "__AUTO___controller"
  "target" "__AUTO___car"
}
{
  "classname" "func_button"
  "target" "__AUTO___controller"
  "pathtarget" "__AUTO___car_1"
  "wait" "1"
  // landing call button; omit movewith
}
```

The train's `target` names its first `path_corner`; each corner's `target`
names the next corner. A loop is permitted for a route train. For a callable
elevator, exactly one `trigger_elevator` targets the train; call buttons target
that controller and set `pathtarget` to a stop name. The current freight car
uses named stops `_0`, `_1`, `_2`; each stop has a landing call and one
pushable selector riding with the car. Such a riding selector uses
`"movewith" "__AUTO___car"` and must have no `health` and no `targetname`, or
it will not be touch-pushable.

The riding-panel and queued-in-motion call behavior requires the patched
4TAK-DLL: register `FIELD_AUTO(movewith)` in
`entity_fields`, fix the `movewith_init` search-start loop, and retry/queue
`trigger_elevator` calls received while the car is moving. Without this DLL,
`movewith` is rejected and the panel remains behind; do not call this behavior
stock 4TAK. Verify crush damage and obstruction recovery with two clients.

#### Touch trigger — checked exit/switch patterns

```text
{
  "classname" "trigger_once"
  "target" "__AUTO___exit"
  // trigger brushes
}
{
  "classname" "target_changelevel"
  "targetname" "__AUTO___exit"
  "map" "next_map_name"
  "origin" "x y z"
}
```

For a reusable switch, use a `func_button` whose `target` is the named door or
relay. Use `trigger_multiple` instead of `trigger_once` when players need to
retry; its `wait` controls the retrigger delay. A trigger's `target` must
resolve to the target entity's `targetname`; keep the trigger volume clear of
unintended approaches.

#### Teleport pad — checked prefab pattern

```text
{
  "classname" "trigger_teleport"
  "target" "__AUTO___destination"
  // trigger volume brushes, slightly larger than the visible pad
}
{
  "classname" "misc_teleporter_dest"
  "targetname" "__AUTO___destination"
  "origin" "x y z"
  "angle" "90"
}
{
  "classname" "misc_teleporter"
  "origin" "x y z"
}
```

The trigger targets the destination's `targetname`; destination `origin` is
the arrival point and `angle` is the arrival yaw. `misc_teleporter` is the
visible pad/effect, not the link. Put the destination above a clear landing
floor with headroom, and keep the exit trigger from immediately teleporting
players back. The stock 4TAK catalog also lists `info_teleport_destination`;
the examples in this prefab library use `misc_teleporter_dest`. Use only the
destination classname supported by the exact target DLL.

### Machines and room composition

Use machines as landmarks and spatial organizers: a reactor can anchor a
multi-level room; pipes and conduits can direct the eye toward a door; a
generator can distinguish a service area from a transit space. Allow negative
space around major machinery and do not block the silhouette of moving parts
with decorative clutter. Keep both machine geometry and light pools readable
from the routes players actually use.

Choose a restrained material palette per room. Repeat a few base materials
and reserve contrast colors for controls, danger, and navigation. Current 4TAK
material tables cover Base, Industrial, and City; the remaining unit and
mission-pack sets are not yet complete.

## Visual style guide

- **Scale and silhouettes:** keep doors, stairs, handrails, consoles, and
  machinery readable against the 128-unit construction rhythm. Use a few
  oversized silhouettes—reactor, lift car, gantry, open shaft—as orientation
  landmarks, not as clutter in the player's path.
- **Pixel character:** retain the source textures' indexed/pixel-cluster look.
  Prefer authored WAL detail and deliberate 1 texel/unit mapping to arbitrary
  high-resolution overlays. Inspect mip levels and distant reads; a crisp
  close-up that turns into noise at 300 units is not a successful landmark.
- **Palette:** pick a small dominant base (steel/concrete/stone), one secondary
  material, and one or two accent colors. Reserve saturated yellow/red for
  warning, controls, or danger; use cold/warm light as a cue, not as a blanket
  tint. Repeat color meaning consistently between rooms and prefab variants.
- **Light and contrast:** compose a visible pool/source, a readable transition,
  and a darker pocket. Let light reveal depth, edges, and useful routes.
  Preserve black silhouettes around bright openings and do not fill all
  shadows with ambient or dirt settings.
- **Landmarks and exploration:** build an exploratory loop with optional
  overlooks, return routes, and glimpses of later spaces. Reveal recognizable
  machines through openings before the player reaches them; use material,
  color, sound, and repeated trim as orientation hints. Avoid visually
  identical corridors that differ only by a turn.
- **Readability:** every route-critical door, control, hazard, and teleport
  needs an obvious visual language. A player should infer what can be used,
  what is dangerous, and where a path leads without reading developer labels.
  Labels in a prefab showcase should identify examples without replacing the
  in-world visual cues.
- **Negative space:** leave room around moving assemblies and major props.
  Frame a landmark with simple architecture rather than layering pipes, rails,
  lights, and decals over its defining outline.

## Build and playtest checklist

### Before compile

- [ ] Check the Valve 220 map opens cleanly in TrenchBroom and uses real
  target-game texture names.
- [ ] Verify every mover has brushes linked to the intended entity; check all
  `origin` points, automatic target links, `target`/`pathtarget` references,
  key pickups, teleporter destinations, and exit destinations.
- [ ] Inspect fitted prefabs at minimum/nominal/maximum bounds; check all seams,
  transformed entity angles, Z bounds, and 192×128 passable co-op clearances.
- [ ] Confirm no marker point is buried, no marker was mistaken for a visible
  prop, and no spawned/brush entity lacks its required model or target.
- [ ] Keep a reproducible seed/config and record compiler/DLL build identifiers
  when testing procedural output.

### Compile and inspect compiler checks

- [ ] Compile BSP with q2tools-220 and **always include `-qbsp`**; retain the
  `.map`, `.prt`, and q2tool log.
- [ ] Run VIS (`-vis -fast` for quick iteration; full VIS for final delivery
  when compile time permits). Confirm it completed and inspect leak/portal
  diagnostics.
- [ ] Enable RAD for a final lit build; compare against the RAD-off map when
  diagnosing geometry or texture issues. Use ambient 0 as the initial setting;
  introduce bounce, dirt, and extra samples one at a time.
- [ ] Make the Quake II palette/colormap available to RAD (`pics/colormap.pcx`
  in a compiler-searchable asset path); a RAD error loading it is an asset-path
  setup failure, not evidence that the map's lights are invalid.
- [ ] Review the generated status/check report. Resolve errors and unresolved
  targets; explain any intentional warnings instead of ignoring the report.
- [ ] Check texture density, surface flags, moving-brush bounds, navigation
  reachability, and map sealing. A successful BSP exit code does not establish
  that a mover is safe or a route is traversable.

### In-engine playtest

- [ ] Load the compiled map in the intended 4TAK runtime and DLL. Walk every
  route; test starts, exits, switches, keys, doors, platforms, trains,
  triggers, teleports, hazards, and return paths.
- [ ] Test at least two players in co-op: pass each other in required routes,
  wait at door thresholds, ride together where intended, and verify both
  landing and control access. Do not infer multiplayer clearance from a
  single-player flythrough.
- [ ] Test moving-brush swept volumes, crush damage, rider dismounts,
  simultaneous/repeated calls, and recovery after a player obstructs a mover.
  For `movewith`, use the required patched DLL and verify the feature is really
  loaded.
- [ ] Inspect the same light pools and landmarks at gameplay distance and
  close range. Check texture detail, baked shadows, glow masks, and material
  audio separately. Verify `.mat`/glow behavior in Quake II Remastered, not
  merely in the classic 4TAK runtime.
- [ ] Record issues with map name, seed, compiler flags, engine/DLL version,
  reproduction steps, and screenshots. Rebuild after fixes and rerun the full
  route rather than only the changed room.

## Archives and asset editors

| Format/tool | Role | Recommendation |
|---|---|---|
| Quake II `.pak` | Classic, uncompressed Quake PAK archive with a directory of named files; 4TAK output uses this format. | Do not alter the installed game's base archives. Use a copy for inspection or extraction. Keep archive paths within the classic 55-character name limit. |
| `.pkz` | ZIP-based package used by some Quake II Remastered mod workflows. | Confirm acceptance and load priority with the specific Remastered build; do not assume classic `.pak` and `.pkz` are interchangeable by extension alone. |
| SLADE | GUI archive editor with Quake PAK/WAD support and broad image/audio preview and conversion tools. | Convenient for browsing/extracting classic assets. Confirm that edited archive names and paths remain valid for the game. |
| PakScape | Quake PAK browser/editor. | A focused alternative for classic PAK inspection. |
| 7-Zip / ZIP tools | General ZIP-compatible archive handling. | Useful for `.pkz` only when the target runtime expects ZIP containers; not a Quake PAK directory editor. |

For distribution, include only licensed/mod-authored assets and the files the
target game needs. Keep source maps, manifests, and any WAL/PNG/glowmap/`.mat`
source files in an editable project tree even if the runtime package uses a
different layout.

## Static prefab showcase

The fixed gallery is checked in at
[`games/4TAK/showcase/4TAK_prefab_gallery.map`](../games/4TAK/showcase/4TAK_prefab_gallery.map).
Its [README](../games/4TAK/showcase/README.md) explains the layout and
limitations; [`catalog.csv`](../games/4TAK/showcase/catalog.csv) maps all
numbered bays to 332 selectable prefab definitions plus the generated
freight-elevator reference. The gallery copies 257 source maps and the
elevator reference; manifest-only variants receive their own numbered bays
but share inherited source geometry.

This is a fixed, walkable showcase rather than a full procedural export: fit,
theme, key, and other manifest settings are not applied to each display copy.
The map generator removes source player starts and monsters, namespaces local
target links, and thickens three zero-thickness source brushes in the gallery
copy so the map can be compiled. Those edits do not change the prefab sources.
See the README for the current compiler and runtime validation state.

## References

- [4TAK repository capability notes](../4TAK.md)
- [4TAK prefab library notes](../games/4TAK/fabs/TODO.md)
- [q2tools-220 README](https://github.com/qbism/q2tools-220)
- [Quake II Remastered technical overview](https://bethesda.net/en-US/news/enhancing-quake-ii)
- [Quake II Remastered texture/material notes](https://github.com/mstewart248/Q2RTX-MOD)
- [Wally source and release links](https://github.com/Ty-Matthews-VisualStudio/Wally)
- [SLADE supported formats and features](https://github.com/sirjuddington/SLADE)
- [Quake II rerelease game source](https://github.com/id-Software/quake2-rerelease-dll)
