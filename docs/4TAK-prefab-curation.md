# 4TAK prefab curation

Prefab curation restores valid library entries, prevents invalid geometry from
reaching production maps, and makes authored dimensions/clearance assumptions
explicit.

## Clearance false-positive: liquid brushes

`TAK4_River` (`games/4TAK/fabs/hall/4TAK_river.map`) was disabled during prefab
loading as `NARROW map-fab ... max width 0, need 192`. Its water volume is
compiled as a brush with `m = "liquid"`. `Fab_check_clearance` was counting
that traversable volume as a solid blocker both when measuring headroom and
when measuring free width.

`scripts/prefab_4TAK.lua` now excludes liquid brushes from those two
obstruction scans while retaining them in the prefab's overall bounds. Solid
brushes, player/monster clips, mover-owned geometry, and the existing detail
handling are unchanged. This allows liquid-filled routes to be judged by their
actual solid geometry instead of the volume the player can swim through.

### Verification

- The fresh headless loader no longer reports `TAK4_River` as narrow.
- A standard-size BSP/VIS/RAD compile smoke test passed for `Deanship` (1/1).
- The same 12-seed standard-map sweep still passed 9/12 (two nav failures, one
  leak); the sweep had six total rerolls. Per-seed results are in
  the local validation output. This small sample does not show a pass-rate
  change from the previous 9/12 result; the newly enabled prefab changes
  generation choices.

## Remaining startup clearance warnings

The current loader still reports two map prefabs as narrow:

- `TAK4_Bridge_point` is a point-placed version of the 128-unit bridge map
  (`games/4TAK/fabs/bridge/4TAK_bridge.lua`). Its intended crossing width and
  whether it should satisfy the 192-unit shared-route rule need review.
- `TAK4_Arch_Postarch` is an edge-placed arch/post component
  (`games/4TAK/fabs/door/4TAK_postarch.lua`), not a seed room tile. Confirm
  whether this is truly a traversable passage or should use a different
  validation policy.

Do not silence these warnings or relax the shared 192-unit requirement without
reviewing placement context and compiled geometry. Further curation should
start from loader diagnostics, inspect the actual source map and transform/fits,
then verify the change with generated-map compilation and clearance checks.

Runtime clearance and actual fitted openings remain authoritative; review
loader diagnostics, source maps and fitted geometry before changing curation
rules.
