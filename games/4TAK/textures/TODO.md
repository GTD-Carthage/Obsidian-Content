# 4TAK texture backlog

This list uses generic palette labels until the visual direction is agreed.
The Doom library is a useful scale reference: it has **three core themes**
(`tech`, `urban`, `hell`) with many room/subtheme palettes underneath, rather
than a separate complete texture set for every prefab type. In 4TAK, start
with **three broad themes** to match the three current base-game texture
families. Keep room moods as sub-palettes that reuse the same theme textures.
Add new top-level themes only when there is a genuinely distinct visual family
and enough art to support a whole map.

The Doom prefab tree currently contains 879 Lua files with about 322 distinct
texture override values and 136 flat override values. These counts include
shared, third-party and inherited source names; they are evidence of variety,
not a 1:1 target for newly authored textures. The useful lesson is coverage:
fabs draw on a broad shared library and themes select coherent subsets.

## Folder plan

- `common/` — mapper-only utility textures (existing WALs: caulk, clip,
  clip_mon, hint, nodraw, origin, skip, sky01/02, trans, trigger). Keep
  visual/runtime art out of this folder.
- `warp/` — shared non-theme effects: fluids, teleporters and energy barriers.
- `theme_a/`, `theme_b/`, `theme_c/` — final folder names TBD; each is a full
  environment family with distinct wall, floor, trim and detail palettes.
- Optional later: `shared/` for generic stone, metal, concrete, glass and wood
  assets that are intentionally reused across themes.

## `warp/` — first shared set

- [ ] `fluid_blue` — calm water / shallow water.
- [ ] `fluid_green` — toxic liquid.
- [ ] `fluid_red` — hot liquid / lava.
- [ ] `fluid_dark` — deep or contaminated fluid.
- [ ] `teleporter_ring` — segmented ring face, distinct from its metal frame.
- [ ] `teleporter_core` — bright central energy disk.
- [ ] `teleporter_pad` — restrained floor/ring pattern for the pad surface.
- [ ] `field_blue` — solid-looking blue energy barrier.
- [ ] `field_red` — warning / lethal energy barrier.
- [ ] `field_arc` — narrow electrical arc strip for wall emitters.
- [ ] `warp_distortion` — animated-looking swirl for portals and windows.
- [ ] Define frame naming and validate engine/compiler animation handling
  before making animated WAL sequences. A single WAL is static art, not an
  animation.

## Per-theme starter palette

Build these core roles for each of the three generic themes, using the
suggested role names under each theme folder (for example
`theme_a/wall_field.wal`). Use separate textures where the material or light
response differs; use variants for texture composition, not arbitrary
recolors.

- [ ] `wall_field`, `wall_structural`, `wall_repeat` — three primary panels:
  plain field, large structural panel, small-scale repeating panel.
- [ ] `trim_support`, `bulkhead_corner` — support trim and heavy corner.
- [ ] `floor_main`, `floor_inset` — main walkable floor and alternate
  inset/grate floor.
- [ ] `ceiling_panel` — reads differently from the floor at map scale.
- [ ] `door_plain`, `door_locked` — plain door face and machinery/locked-door
  face.
- [ ] `grate_closed`, `fence_open` — closed grate and open cage/fence pattern.
- [ ] `hazard_stripe`, `hazard_panel` — stripe/tape and warning panel.
- [ ] `light_panel`, `light_strip` — broad and narrow light surfaces, authored
  for legible RAD emission and not just bright color.
- [ ] `console_screen`, `console_controls` — screen bank and button/control
  panel.
- [ ] `pipe_conduit`, `vent_fan` — common wall details.
- [ ] `sign_direction`, `sign_caution` — directional/number panel and caution
  label.
- [ ] `scenic_rough`, `scenic_landmark` — rough/natural surface and distinctive
  landmark material.

Initial target: **24 role textures per theme** (72 across the
three families), plus `warp/`, `common/`, and reusable shared materials. Treat
that as a prioritized starter palette, not a hard cap; decals and authored
variants can grow as fabs need them.

## Cross-theme material coverage

- [ ] Stone/brick/concrete families for exterior walls, foundations and
  masonry inserts.
- [ ] Metal families: smooth plate, ribbed plate, corroded metal, vents,
  grilles, bolts and machinery faces.
- [ ] Floor families: clean panel, worn panel, checker/stripe, grate, stair
  tread and outdoor paving.
- [ ] Trim: narrow bands, corners, door frames, support caps and transition
  pieces that tile without visible seams.
- [ ] Glass: opaque/dark window, lit window, reinforced glass and optional
  translucent glass after runtime behavior is verified.
- [ ] Wood/organic surfaces only if a chosen theme needs them.
- [ ] Decals/signage: arrows, numbers, hazard symbols, switches, access
  indicators and small readable labels.
- [ ] Surface-light variants with documented WAL `light` value and compile
  preview; include matching non-emissive variants.
- [ ] Sky surface art for each theme; skybox faces remain separate assets and
  should be listed independently if used.

## Authoring and validation

- [ ] Choose a consistent palette source and classic Quake II pixel scale;
  prefer clean 64/128 square or rectangular tiles where the material warrants
  it. Keep larger feature panels at deliberate, documented map scale.
- [ ] Create source art and export native Quake II WALs with four valid mip
  levels. Keep source images beside or under a documented source-art folder.
- [ ] Name textures by material/role, not by a prefab instance.
- [ ] Check seamless tiling, mip readability, face scale, WAL flags/contents,
  palette behavior and compiler `-rad` response.
- [ ] Create a small texture test map with wall, floor, ceiling, sloped face,
  emissive face, transparent/fence sample and all `warp/` surfaces.
- [ ] Confirm custom WALs are discoverable by q2tool and stage runtime WALs
  under the build's `textures/` path so they are included in the output PAK
  when the map needs them.
- [ ] Maintain a manifest with path, dimensions, WAL flags, contents, light
  value, theme/role, source-art path and validation status.
- [ ] Avoid cloning copyrighted commercial textures; use them only as
  technical references, not as output/source art.
