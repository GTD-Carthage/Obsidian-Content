# 4TAK Prefab Gallery

`4TAK_prefab_gallery.map` is a fixed, walkable showcase of the prefab library.
The numbered plaques correspond to `catalog.csv`, which lists the prefab
definition, manifest (or machinery source), resolved source map, and gallery
bay for all **332** selectable definitions plus the current generated freight
elevator reference.

## Layout

- One bay per `PREFABS.*` definition found under `games/4TAK/fabs/`, plus one
  bay for the freight elevator assembled by `scripts/machinery_4TAK.lua`.
- 20 bays per row, arranged in a sealed warehouse with a continuous floor and
  open sight lines. The first bay row starts just beyond the four player starts.
- Each sample is translated into a 512-unit bay without changing its horizontal
  or vertical scale. A three-digit, seven-segment plaque makes it identifiable
  in the map; use `catalog.csv` to look up its prefab name and category.
- Source brush entities and local target links are retained and namespaced per
  bay. Source player starts and monsters are omitted; `obsidian_light` markers
  become ordinary point lights, while placement/secret markers are omitted.

## What this gallery does—and does not—show

The 332 manifest definitions resolve to 257 checked-in source maps. The
additional freight bay uses `architecture/freight.map`, the source reference
for the parametrically assembled elevator. Manifest aliases that inherit a
map receive their own numbered bay, but show the same underlying source
geometry. This is a fixed-map visual catalog, not an export of each manifest's
fit, theme, key, or other procedural settings. Those settings remain visible
in the listed Lua manifest or machinery script.

Three coplanar six-face source brushes are given 8 units of thickness so the
gallery can be compiled as a valid BSP. The catalog identifies the affected
source maps. This repair changes only the gallery copy; it does not edit the
prefab source.

Unresolved theme placeholders `WALL` and `TRIM` are mapped to
`e1u1/metal1_1` and `e1u1/support1_1` respectively for this baseq2 gallery.

The compiler reports one areaportal warning for the door sample: in this open
gallery it does not divide two visibility areas. It is retained as a visual
example, not as a tested areaportal setup.

## Regenerate

Run from the repository root:

```powershell
node tools/gen_4TAK_showcase.cjs
```

The script rewrites the gallery `.map` and its `catalog.csv` from the current
prefab manifests and source maps.

## Validation

The standalone 4TAK map check reports one start and three co-op starts, with no
errors. The map compiled with BSP, QBSP, fast VIS, and RAD. The practical baked
pass used `-bounce 0 -subdiv 128 -gridsize 128 128 128`; it writes direct
lightmaps while keeping the gallery's light grid and compile time manageable.
The compiler emits one non-fatal areaportal warning described above.

Copy the resulting `4TAK_prefab_gallery.bsp` into the target mod's `maps/`
directory to load it. The map has not been inspected in the target game, so
runtime movement, mover behavior, and visual acceptance remain unverified.
The Remastered-only glowmap and `.mat` examples in the design reference require
separate Remastered runtime testing.
