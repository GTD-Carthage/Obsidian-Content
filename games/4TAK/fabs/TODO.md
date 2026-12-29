# 4TAK fab library - notes

Fabs are a `.lua` manifest plus a Valve 220 `.map`. Geometry stays editable in
Trenchbroom (`4TAK (Valve)` format).

## Conventions

- Build on a 128 unit seed grid; openings must be at least 64 units wide so
  two players can pass (4TAK players collide, Doom players do not).
- Doors use `wait -1` so they stay open in coop.
- Use real baseq2 texture names (`e1u1/metal1_1`, not made-up names).
- Brush entities (`func_door`, `func_plat`, `func_train`, triggers) belong in
  the `.map`; the manifest can configure them (e.g. `door_key`).
- `__AUTO__` in a key value is replaced with a unique targetname per fab
  instance, so self-contained mechanisms never cross-link.
- Obsidian markers are point entities: `obsidian_spot` (`kind`, `radius`,
  `height`, `rank`, `angle`), `obsidian_light`, `obsidian_secret`.
- Fitted fabs (`x_fit`/`y_fit`) must have their lowest X/Y coordinate at 0.
- Passable fabs are checked for a 64 unit clearance at startup; narrow ones
  are disabled automatically.

## Done

- start, exit (with changelevel trigger), door (plain + keyed), arch, window,
  stairs, lift (`func_plat`)
- curved stairs (64 rise) and spiral stairs (128 rise), 64 unit tread
- L-shaped stairs, button elevator, switch + door, teleporter bridge and pad,
  trap closet, river, underwater cave, waterfall
- joiner (plain + keyed door variants), hall, terminator, cage,
  item closet/pedestal, switch panel, picture, pillar, decor, light, depot,
  fence post, console, crates, hanging light
- loft/mezzanine and atrium (multi-level rooms-over-rooms)
- rotating door (`func_door_rotating` with an origin brush) and areaportal
  wired to a door
- themed wall variants (`BASE`, `INDUSTRIAL`, `CITY` wall groups)
- skin-driven themed wall variants (`BASE_TECH`, `BASE_HANGAR`, `IND_PIPE`,
  `IND_STORAGE`, `CITY_BRICK`, `CITY_OFFICE`): the wall texture comes from
  the room theme palette via `tex_WALL = "?wall"`, fixed accents keep each
  group recognizable
- themed windows (`barred`, `tall`, `grate`, `city`), seven light fixtures
  (one per light colour), decor (pipe cluster, terminal, city lamp post) and
  floor slabs (grate, tech)

## TODO - next structures

- [ ] Trains: `func_train` + `path_corner` chains for trams, moving walkways
      and multi-stop elevators.
- [ ] Double doors and airlocks with `func_water`.
- [ ] Full keyed-door network: door + matching key pedestal + return path,
      and quest-lock assignment.
- [ ] Shootable switches and hidden `func_door_secret` walls.
- [ ] Boss arenas: entry lock, wave triggers, exit unlock on boss death.
- [ ] Crushers, laser fields and spawn-wave traps.
- [ ] Coop-specific fabs: extra ammo caches, wide respawn pads, shared-key
      mechanisms.
- [ ] `func_areaportal` at chokepoints for vis/sound.
- [ ] Skybox / outdoor fabs using `sky1` textures.- [ ] More wall groups and theme-specific fab sets (jail / mine / palace /
      space material units are still unused).
- [ ] Ceiling fabs: 4TAK has no ceiling kind yet, so ceiling identity comes
      only from room-theme materials.
- [ ] Dedicated vista fabs and a placement rule for height-mismatched edges.
