# 4TAK prefab library notes

Fabs are Lua manifest definitions backed by editable Valve 220 `.map` source
geometry. The current library has **332 selectable definitions** resolving to
**257 source maps**. The static gallery and exact manifest-to-map index are in
[`../showcase/README.md`](../showcase/README.md) and `../showcase/catalog.csv`.
For current generator/machinery status, see [`../../../4TAK.md`](../../../4TAK.md).
This file is a concise authoring and status note.

## Authoring conventions

- Use the 128-unit seed grid for structural footprints and align shared seams
  to 16-unit increments. Use real target-game texture names.
- A 64-unit opening is only the prefab loader's general narrow-clearance
  threshold. Do not treat it as co-op passability: the current shared-route
  target is at least 192 units wide by 128 units high.
- Doors that should remain open in co-op use `wait "-1"`.
- Keep brush entities, their brushes, origins, and target wiring in the source
  `.map`; manifests configure placement, fit, theme, and prefab-specific
  options.
- Use `__AUTO__` for mechanism-local names and references that must be unique
  per placement. The loader replaces it with one name for that instance.
- Marker point entities are authoring instructions: `obsidian_spot`
  (`kind`, `radius`, `height`, `rank`, `angle`), `obsidian_light`, and
  `obsidian_secret`. The generator converts/removes them as appropriate.
- For `x_fit`/`y_fit`, author the fitted prefab from local X=0 and Y=0, set
  explicit bounds, and inspect min/nominal/max placements. Rigid mechanisms
  should not be stretched.
- Rotating brush entities need an `origin`-contents brush inside the mover.
  The prefab loader infers its pivot; the exported final entity must have a
  matching `origin` key. Check positive `distance`, rotation-axis flags, and
  swept clearance.
- A source map existing in the catalog does not prove that every manifest
  setting or entity field is runtime-supported. Verify in the target DLL.

## Implemented library and machinery

Current definitions cover architecture and room parts; beams, bridges, cages,
fences, walls, windows, floors, halls, stairs, doors, exits, starts, switches,
items, pictures, lights, decoration, teleports, and traps. The manifests
include themed wall/window variants, keyed-door variants, rotating doors,
stairs and platforms, button lifts, a teleporter bridge/pad, an underwater
cave, river/waterfall pieces, machinery, and static decor.

Trains and elevators are no longer blanket TODOs:

- The prefab set includes train/path-corner examples. `architecture/freight.map`
  is a source reference; the current freight elevator is assembled
  parametrically by `scripts/machinery_4TAK.lua`.
- The current freight car has three stops, landing calls, and a touch-pushable
  selector that rides on the car. This `movewith`/queued-call behavior requires
  the patched 4TAK DLL; verify behavior in the target runtime.
- Same-prefab route and machinery clearance checks exist. Cross-prefab train
  and elevator network generation remains future work; the bent route-train
  ride is not yet verified in-engine.

The generated entity catalog is a reference to known class definitions, not a
claim that every possible field or spawnflag combination is validated. Run the
4TAK final-map checks and q2tools-220, then test movers, co-op clearance, and
runtime-only features in the exact engine/DLL build.
