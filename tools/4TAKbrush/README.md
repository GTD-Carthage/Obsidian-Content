# 4TAK Brush Analysis Toolkit (Node.js)

Static analysis scripts for 4TAK Valve 220 `.map` files, used to diagnose the
prefab/map geometry problems tracked in `HANDOFF.md` (overlapping/embedded brushes,
leaks, mixed-face contents, unsealed geometry).

These scripts are read-only analyzers: they never modify map files. They exist to
find **root causes** in the generator/ prefab pipeline, so fixes can be made in
`source\tak4_map.cc`, `scripts\prefab_4TAK.lua`, or the fab generators instead of
patching outputs.

## Requirements

- Node.js (no npm packages; all scripts are plain CommonJS).
- A `.map` file in Valve 220 format.

### Verify a final brush merge

Run `node tools/4TAKbrush/check_merge.js before.map after.map` on two exports
of the same generated scene. Compare a build before the writer merge with
the current writer, keeping scripts, assets and the **logged** seed identical.
The check subtracts box volumes in both directions, grouped by per-face
material, UV and flags. It requires unchanged non-box brushes and non-world
entities. It exits with an assertion error on a mismatch. This checks the
exported geometry; still run BSP and VIS for leak and portal validation.
- `parse.js` must be in the same directory as the script (all analyzers
  `require('./parse.js')`).

## Running

All analyzers take the map path as the first argument (consumed by `parse.js`):

```powershell
cd "C:\Users\PC\Documents\4TAK Obsidian\tools\4TAKbrush"
node overlap.js "C:\path\to\map.map"
```

Output goes to stdout. Redirect to a file for large maps:

```powershell
node overlap.js map.map > overlap_report.txt
```

## Scripts

### `parse.js` — map parser (library, not a CLI tool)

The shared foundation. Parses a Valve 220 `.map` file into:

- `ents` — array of `{ keys, brushes }` entities; `keys` are the entity
  key/value pairs (quotes stripped), `brushes` is an array of brush side-groups.
- Each brush side: `{ pts: [[x,y,z],[x,y,z],[x,y,z]], tex, uv, flags }`
  where `flags` is `[contents, surfaces, value]` or `null`.

Exports: `{ ents, plane, bbox, cross, sub, dot }`.

`bbox(sides)` computes the true axis-aligned bounding box of a brush by
intersecting its side planes (falls back to point-box for degenerate brushes).
`plane(pts)` returns `{ n, d }` (unit normal + distance).

Every other script in this folder starts with:

```js
const {ents, bbox} = require('./parse.js');
const W = ents.find(e => e.keys.classname === 'worldspawn');
```

Brush indices used by all scripts are **worldspawn brush order** (0-based,
sequential in the file), which matches the `// brush` comments and q2tool log
brush numbers.

### `bounds.js` — global bounds & grid seeding

`node bounds.js <map>`

Reports total brush count, world min/max bounds, span, and the number of
128-unit "seeds" per axis (map grid cell counts). Quick sanity check that a
map's scale is plausible.

### `overlap.js` — overlapping brush pairs

`node overlap.js <map>`

Counts pairs of worldspawn brushes whose axis-aligned bounding boxes overlap by
more than `EPS = 0.01` on all three axes, plus a depth histogram
(`<1`, `1-2`, `2-4`, `4-8`, `8-16`, `16-32`, `32-64`, `>=64`) and 12 examples.
Overlapping bbox pairs are the primary symptom of brushes that do not join cleanly
at coplanar faces.

### `overlap_cat.js` — overlaps by texture pair

`node overlap_cat.js <map>`

Same overlap test, but reports which texture combinations produce the overlaps
(sorted by frequency) and lists pairs with penetration depth > 8 units. This
identifies which prefab families / texture groups are producing the overlaps.

### `embedded.js` — fully contained (embedded) brushes

`node embedded.js <map>`

Counts brushes whose bbox is fully contained inside another brush's bbox
(tolerance `EPS = 0.5`), with 10 examples. Embedded brushes are invisible
wasted geometry that inflates BSP surface count.

### `embed_cat.js` — embeds by texture pair & z-relationship

`node embed_cat.js <map>`

Categorizes contained brushes by (inner texture → outer texture) pair and by
how the inner brush sits in z relative to the outer (hanging below / embedded
at bottom / fully inside). Shows which prefab pieces are being buried inside
others.

### `exterior.js` — full-height columns & edge brushes

`node exterior.js <map>`

Reports:
1. Full-height columns (z-span > 400 units) — often "void filler" brushes
   spanning the whole map height, which hurt BSP and can cause leaks.
2. Brushes at/near the global bbox edge (within a 2% margin of the world
   bounds) — brushes poking past the intended sealed shell.

### `liq.js` — liquid brushes

`node liq.js <map>`

Lists brushes whose side contents flags include liquid bits
(`0x8 | 0x10 | 0x20`), with bbox, raw flags, and texture. Water brushes must be
fully enclosed by solid geometry or the map leaks.

### `leak.js` — leak point probe

`node leak.js <map>`

Probes a hardcoded list of world-space points (the ones reported by q2tool's
`FloodEntities` leak output) for brushes whose bbox contains the point, and
separately lists brushes in a region near `x < -900, y ∈ (-100, 80)`.
**Note:** the probe points and region box are hardcoded from the 2026-12-27
`4TAK_01` failure — edit `pts` / the region filter in the script when probing a
different leak location.

### `mixed.js` — mixed-face-content brushes

`node mixed.js <map> <asset-root>`

Finds brushes whose sides resolve to different effective contents (the
"mixed face contents" warning from `map.c:BrushContents`). Takes the map path
and the base directory containing `textures/**/*.wal` files (e.g.
`C:\Users\PC\4TAK\baseq2`). Reports count, content-set breakdown, and the
top texture combinations.

Content resolution mirrors q2tool's logic: per-side `flags` override the WAL;
surface flags `0x10|0x20|0x100000` (sky/water-ish) force contents to
`0x8000000` (special); contents bits `0x10000|0x20000|0x40000` do the same;
a brush with no content bits defaults to solid (`0x1`).

### `wal.js` — WAL texture flag dump

`node wal.js <asset-root>`

Walks `<asset-root>/textures` (recursively) and dumps every `.wal` file's
`flags`, `contents`, and `value` fields (read at byte offsets 88/92/96) for
files where any of the three are nonzero. Useful for auditing texture flags
before deciding whether a mixed-content warning is a real problem.

### `flags.js` — per-brush flag patterns (pretty-printed maps)

`node flags.js <map>`

Line-based analysis (requires the map to have `// brush` comments and pretty
-printed sides, one per line). Counts brushes by flag pattern (`single` vs
`MIXED ...`) and prints the first 20 mixed-flag brushes with line numbers.
Generated maps are usually minified, so this only works on editor-formatted maps.

## Known findings (2026-12-27, `4TAK_01.map`, 17,473 brushes)

Run against the generated failing map at
`C:\Users\PC\AppData\Local\Temp\opencode\4TAKbrush\step3b_build_build\maps\4TAK_01.map`:

| Check | Result |
|---|---|
| Liquid brushes (`liq.js`) | **0** — leaks are not from water |
| Overlapping bbox pairs (`overlap.js`) | 14,949 |
| Fully embedded brushes (`embedded.js`) | 2,002 |
| Brushes at global bbox edge (`exterior.js`) | 8,742 |
| Full-height columns (z-span > 400) | 7,159 |
| Mixed-face-content brushes (`mixed2.js`) | 72 (warnings only) |
| q2tool outcome | exit 9 — "leaked" (`bsp.c:FloodEntities`) |

Conclusion so far: the map is not sealed — massive bbox overlap and thousands of
edge/full-height brushes indicate the natural floor/wall/ceiling "shell" claimed
in `source\tak4_map.cc` (~line 506–510) is not actually closing the world. The
leak investigation should start from `exterior.js` output and the brush
regions reported by `leak.js`.

## Workflow for a new failing map

1. `node bounds.js <map>` — sanity check scale.
2. `node liq.js <map>` — rule out water.
3. `node leak.js <map>` (edit probe points from the q2tool log) — find the
   leak region; list brushes there.
4. `node exterior.js <map>` — check whether the shell brushes exist at the
   boundary or whether geometry runs past them.
5. `node overlap_cat.js <map>` / `node embed_cat.js <map>` — trace overlaps and
   embeds back to specific texture families, then to the fab/generator that
   produces them.
6. Fix at the root (fab geometry, `scripts\prefab_4TAK.lua`, or `source\tak4_map.cc`),
   rebuild, and re-run these scripts to confirm.

## Non-consolidated scripts (left in temp folder)

One-off/region-specific scripts were intentionally not moved: `an*.js`,
`stats*.js`, `mixed.js` (superseded by `mixed2.js`), `mixedbrush.js`,
`inspectbrush.js`, `near.js`, `region.js`, `full.js`, `linebrush.js`,
`dbg.js`, `edit*.js` (one-shot map edits), `an.py`.
