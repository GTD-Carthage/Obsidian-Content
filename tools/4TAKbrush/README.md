# 4TAK Brush Analysis Toolkit (Node.js)

Static analysis scripts for 4TAK Valve 220 `.map` files, used to diagnose
prefab/map geometry problems (leaks, mixed-face contents, unsealed geometry).
They are read-only: they never modify map files. Fixes belong in the
generator (`source/4TAK_map.cc`, `scripts/prefab_4TAK.lua`, fab geometry),
not in outputs.

Two checks now run automatically during generation (in
`source/4TAK_checks.h`, reported in `<output>.status.txt`): texture-density
1× and the generic rotating-brush sweep check. The Node versions below
remain as standalone cross-checks for arbitrary `.map` files.

## Requirements

- Node.js (no npm packages; all scripts are plain CommonJS).
- A `.map` file in Valve 220 format (except `check_lighting.js`, which
  audits compiled `.bsp` files).

## Retained scripts

### `parse.js` — map parser (library, not a CLI tool)

Shared parser used by the analyzers below: tokenizes a Valve 220 map into
entities with keys and brushes (per-side points, texture, UV axes, flags),
and derives true brush corners from plane intersections (`bbox`).

### `check_sky.js` — outdoor ceiling seams

`node tools/4TAKbrush/check_sky.js <map>` checks 16-unit sky slabs and
compares both heights along shared footprint edges. It exits nonzero on
mismatches. Review flagged pairs in the editor: projected edges can also
meet across a separating wall or at a scenic sky floor.

### `check_overlap.js` — fixed solid geometry

`node tools/4TAKbrush/check_overlap.js <map> [...]` independently clips
face polygons against the other brush's planes. Reports intersecting
world and static `func_wall` pairs, estimated intersection volume, and
duplicate, contained or partial same-facing coplanar areas. References
are `class:entity-index:brush-index` (zero-based). Set `OVERLAP_LIMIT`
to change the default five examples per map. Exit code 1 means overlaps.
Moving models, triggers, clips, liquids and fully nodraw brushes are excluded.

`test_solids.cpp` exercises the generator's subtraction routine directly.
Compile in a VS developer shell with `cl /std:c++17 /EHsc test_solids.cpp`
and run `test_solids.exe` with assertions enabled.

### `exterior.js` — exterior inspection (Node 22+)

Set `$env:SHEET = "exterior.png"` in PowerShell and run
`node tools/4TAKbrush/exterior.js <map> [...]`. Each row shows the roof,
underside and front elevation of one export. Blue indicates sky and orange
indicates non-sky brushes taller than 512 units, including deep pool walls.
Each panel fits its own bounds. Set `PANEL_WIDTH` for larger images or
`HIDE_SKY=1` to look below the sky surfaces. Without `SHEET`, the PNG goes
to binary stdout.

### `check_density.js` — texture density 1×

`node tools/4TAKbrush/check_density.js <map> [...]`

Asserts every face's UV axes are unit length, orthogonal to each other and
to the face plane, with scale fields exactly 1. The generator enforces the
same invariant on its own output; this remains for external/hand-authored
maps.

### `probe_region.js` / `probe_class.js` — leak-trace probes

`node tools/4TAKbrush/probe_region.js <map> <x1> <y1> <x2> <y2>`
`node tools/4TAKbrush/probe_class.js <map> <x1> <y1> <x2> <y2> [classname]`

Region brush/entity listing (worldspawn brushes by true bbox, sorted
by bottom z) and per-classname brush listing (`func_wall` by default).
Start from a q2tool `.pts` leak path: probe the world brushes around
each path point, then the entity brushes — a gap in either explains
the leak route. Built during the 4TAK_01 pocket-leak hunt.

### `topdown.js` — ASCII occupancy render

`node tools/4TAKbrush/topdown.js <map> [cell] [z0] [z1]`

Top-down grid of solid columns (optional z slice), with entities
overlaid (`S` start, `E` exit, `K` key, `M` monster, `T` teleporter).
Useful for eyeballing layout connectivity against a `.pts` leak path
or a nav reachability failure.

### Rotating-brush checks (in the generator, no standalone script)

`source/4TAK_checks.h` verifies every `func_rotating`: origin inside the
rotor brushes, unambiguous axis flags, and the swept cylinder around the
rotation axis clear of world brushes. (The former fan-specific
`check_fan.js` was abstracted into this generic check and removed.)

### `check_merge.js` — writer merge regression

`node tools/4TAKbrush/check_merge.js before.map after.map`

Compares two exports of the same generated layout, with and without the
final world-brush merge, by subtracting box volumes in both directions
grouped by per-face material, UV and flags. Requires unchanged non-box
brushes and non-world entities, and identical scripts/assets/logged seed.
Exits with an assertion error on mismatch. Still run BSP/VIS afterwards for
leak and portal validation.

### `check_lighting.js` — compiled light audit

`node tools/4TAKbrush/check_lighting.js <map.bsp> [...]`

Reports static light origins and baked RGB samples from q2tool QBSPs (use
`--verbose` for per-light detail).

### `inspect_textures.js` — surface-mapping inspection maps

`node inspect_textures.js <build>/maps/4TAK_01.map <inspection-mod>`

Writes an independent inspection `.map` plus generated WAL textures that
label material roles, grid scale and orientation on every face, for visual
QA in the engine. See "Inspecting surface mapping" in `4TAK.md`.

### `mixed.js` / `wal.js` — effective face contents

`node mixed.js <map> <asset-root>` and `node wal.js <asset-root>`

`mixed.js` finds brushes whose sides resolve to different effective
contents (q2tool's mixed-face-content warning), mirroring `map.c`'s
`BrushContents`: per-side flags override the WAL; sky/water-ish surface
flags or system contents force special contents; no content bits defaults
to solid. `wal.js` dumps nonzero flags/contents/value fields (byte offsets
88/92/96) for every `.wal` under the asset root, for auditing texture flags
before deciding whether a warning is real.

### `fixtures.js` — lighting fixture recipe

Authoring recipe that regenerates the three native point-fixture fabs
(ceiling twin, sconce, yard post) under `games/4TAK/fabs/architecture/`.
Run explicitly; the generator only reads the finished `.map` files.

## Removed scripts (2026-12-29 slimming)

The one-off leak-hunt diagnostics from 2026-12-27 (`bounds.js`,
`overlap.js`, `overlap_cat.js`, `embedded.js`, `embed_cat.js`,
`exterior.js`, `liq.js`, `flags.js`, `leak.js`) were deleted: their findings
are recorded in git history, overlap/embedded hits are mostly by design
(detail backing, trim), and the underlying failures (sealing, leaks) are now
covered by q2tool plus the generator's navigation checks. `freight.js` was
also deleted: the fixed 128-unit freight recipe was superseded by the
parametric `TAK4_MACHINERY.elevator` assembly in
`scripts/machinery_4TAK.lua` (the authored `freight.map` remains as a
reference).

## Workflow for a new failing map

1. Reproduce with the generator and keep the logged seed.
2. For leaks, start from q2tool's `.pts` trace coordinates; probe brushes
   containing them with a short inline script over `parse.js` (or
   `bounds.js`-style bbox math), and fix sealing at the source — never patch
   the exported map.
3. For mixed-contents warnings, run `mixed.js` against the extracted baseq2
   assets and check the implicated WAL flags with `wal.js`.
4. After touching the writer merge in `source/4TAK_map.cc`, re-run
   `check_merge.js` on before/after exports of the same layout.
5. Rebuild and re-run the full generation checks (`<output>.status.txt`)
   plus BSP/VIS to confirm.
