# 4TAK vertical level design

## Goal

Generate maps that read and play as connected multi-storey places: towers with
distinct floor plates, open atria and overlooks, bridges and balconies at
different elevations, and routes that make those spaces useful rather than
decorative.

## Existing foundation and constraint

4TAK exports true 3D brush geometry. The generator already has:

- A layout seed grid and rooms with floor/ceiling heights.
- A procedural mezzanine that can place a second walkable surface, opening,
  railing and stair inside a tall room.
- Per-seed `z_spans` used by mezzanine/elevator reservations.
- Specialized mezzanine navigation, plus a parametrically built multi-stop
  freight elevator.

Most layout, room growth and render code still treats each XY seed as having
one `S.area`. The storey planner adds a local room graph within that layout.

## First connected storeys

`scripts/storeys_4TAK.lua` searches eligible indoor floors before the legacy
platform pass. A building uses its own ground elevation as Z origin. The
128×128×192 cells have a 48-unit intermediate slab and 144 units clear below.
The top cell uses the existing ceiling, with at least 144 units of clearance.
`S:storey_at(z)` returns the cell containing a clear-space elevation. The
slab and staircase have separate reservations without walkable room cells.

The planner tests all four orientations for a 2×2 entry room, a 2×4 stair
and apron, and an optional adjoining 2×2 room. The stair climbs 12 steps
of 16 units over 288 units, leaving 224 for the approach. Both the stair
and internal doorway are 192 wide. `LEVEL.storeys` records upper rooms and
links. Navigation counts upper room nodes separately from stair nodes.
Rewards and encounters use the upper floor and respect the divider jambs.

The first pass chooses at most one stack per level. It requires an existing
tall, level floor and shares `bool_tak4_mezzanine` and the two-platform
budget. It does not raise roofs, place required quest objectives upstairs,
span host boundaries or grow a third floor.

For a single-map run that generated a stack, keep the matching generation
log and run `node tools/4TAKbrush/check_storeys.js <map> <LOGS.txt>`.
This samples exported world solids on both floors, across the stair and
through the doorway, and checks per-room navigation counts. Use q2tool BSP
for leaks and the engine for actual collision and co-op traversal.

## Design model

Keep three related but distinct structures:

1. **Plan topology** — the current horizontal room and corridor graph.
2. **Vertical spaces** — walkable floor regions with XY footprint, floor
   elevation, ceiling/headroom, owning room/building, and floor identity.
3. **Traversal graph** — stairs, lifts, ramps, bridges and balcony links
   between vertical spaces, with explicit entry/exit footprints.

Do not treat a seed's occupied volume as a walkable surface, or a visual bridge
as a route until its endpoints connect to floor regions. Preserve the current
2D `S.area` behavior while introducing the vertical model; migrate call sites
to z-aware queries incrementally instead of changing hundreds of assumptions
in one pass.

### Occupancy contract

- A seed may contain multiple non-overlapping occupied ranges, sorted by
  elevation.
- Ranges use `[z1,z2)` semantics: touching boundaries are permitted, but
  queries at a shared boundary resolve consistently.
- A range may name a `floor_h` walk surface inside its volume. Machinery and
  solid-only reservations need not have one.
- Every range has an owner and kind for diagnostics. A failed overlap reports
  the seed and both owners/ranges.
- Reserved shafts exclude unrelated floors, props and encounters without
  suppressing valid spaces elsewhere in the same XY column.

Stage 1 currently applies and validates this contract for registered
mezzanine and machinery spans. The base room graph is still the legacy
single-area representation; this is a guardrail, not the completed 3D index.

## Stages

### 1. Vertical occupancy guardrails — foundation landed

- Centralize span validation and ordering on the seed API.
- Record walk-surface elevations for the existing lower room and mezzanine.
- Validate all registered spans after vertical construction, with one summary
  line in the generation log.
- Preserve the existing geometry and horizontal topology.

### 2. Variable-pitch upper plates — first increment landed

- Upper-room candidates now consider 192/256/320-unit floor pitches when the
  measured ceiling clearance allows them, retaining the adaptive fallback for
  shorter rooms.
- Mezzanine plates now consider larger 4x3, 3x4, 4x4 and 2x5/5x2 footprints.
- Taller, broad plates receive sparse perimeter support posts, helping the
  raised geometry read as a structure instead of a floating slab.
- The storey graph now gives upper rooms distinct identities. General tower
  growth, setbacks and atrium openings remain future work.

### 3. Vertical circulation and elevated connections — existing integration, next increment

- The current mezzanine stair geometry and nav-node chain share the selected
  rise and step count; the 320-unit case is included in the compiled smoke
  check below.
- Generalize this into stair/elevator cores linking named storeys, rather than
  relying on the single mezzanine-specialized path.
- Attach bridge and balcony endpoints to actual floor regions at their own
  elevations. Support aligned links first, then deliberate changes in height.
- Reserve landings, headroom and co-op widths before room decoration.
- Use the traversal graph to require a valid route to every gameplay-bearing
  upper space and to prevent bridges from terminating over void.

### 4. Navigation, gameplay and quality validation

- Project every walkable floor and connector into the 4TAK nav graph.
- Place starts, items, monsters and encounters on the correct floor identity.
- Check route reachability, vertical bypasses, falls/void edges, ceiling
  clearance, elevator access, and two-player landing/bridge widths.
- Test repeated seeds, compile BSP/VIS/RAD, then inspect representative maps
  with the target DLL and multiple clients. Keep visual variation subordinate
  to readable circulation and landmarks.

## Initial geometry targets

- Use a **64-unit module-dimension quantum**, while retaining 16-unit internal
  geometry alignment for slab thickness, stair details and centered openings.
  The quantum is a composition/alignment rule, not a requirement that every
  brush vertex sit on a 64-unit grid.
- Preserve the current 128-unit XY planning grid and 16-unit internal
  alignment while introducing vertical occupancy. Larger 256/384-unit
  footprints can compose from existing planner cells; changing legacy seed
  dimensions requires separate map-quality validation.
- Use **192 units floor-to-floor as the starting pitch**: it accommodates the
  current 48-unit slab with roughly 144 units clear below it. Lower pitches
  require a separate headroom/slab study rather than silently shrinking
  clearance.
- Retain at least 128 units of clear walkable headroom as the first-pass
  generator minimum; treat the target runtime's collision hull as authoritative.
- Use 192 units as the initial clear width for shared player routes. A railing,
  stair, door frame or lift opening must not reduce the actual clear width
  below that target.
- Expose one readable vertical landmark (atrium, exterior tower face, shaft or
  framed vista) for each major multi-storey cluster; avoid repeating identical
  floor plates as an unbroken stack.

These are generator starting constraints, not proof of runtime fit. BSP
compilation and in-engine two-player traversal remain required.

## Storey regression results

The initial five-seed q2tool BSP sweep passed with zero errors and no
rerolls. Each map generated two upper rooms, passed 61 exported geometry
probes and reached all 96 stack nodes (84 room nodes and 12 stair nodes)
after access repairs. The sweep covered all four stair orientations.

| Seed | Host | Stair direction | Upper rooms reachable before access repairs |
| --- | --- | --- | --- |
| Dandruff Foxhole rEmS | ROOM_20 | 6 | 2/2 |
| Dandruff Foxhole | ROOM_25 | 4 | 0/2 |
| Foundry | ROOM_58 | 4 | 2/2 |
| Deanship | ROOM_40 | 8 | 2/2 |
| VerticalStageOne | ROOM_25 | 2 | 0/2 |

The two indirect routes used access pads to ROOM_10 and ROOM_54,
respectively. Both stair endpoints connected in each case. These checks
do not establish in-engine traversal.

## Earlier mezzanine verification

The four-seed compile sweep completed 4/4 with zero final check errors (one
seed used one reroll). The targeted 320-unit upper-floor case compiled with
zero warnings, validated 12 spans on 6 seeds, and had 48/48 upper nav nodes
reachable. The exported map check found 1 single-player and 4 co-op starts.
This confirms generator/compiler behavior only; it is not an in-game movement
or visual acceptance test.
