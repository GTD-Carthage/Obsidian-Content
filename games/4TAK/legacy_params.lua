-- Converted from Oblige 4.28 games/4TAK.lua
TAK4_LEGACY_PARAMETERS = {
  map_limit = 8000  -- verified (limit of C/S protocol),

  centre_map = true,

  use_spawnflags = true,
  entity_delta_z = 24,

  -- keys are lost when you open a locked door
  lose_keys = true,

  bridges = true,
  extra_floors = true,
  deep_liquids = true,

  jump_height = 58,

  -- the name buffer in 4TAK is huge, but this value
  -- reflects the on-screen space (in the computer panel)
  max_name_length = 24,

  skip_monsters = { 30,50 },

  time_factor   = 1.0,
  damage_factor = 1.0,
  ammo_factor   = 0.8,
  health_factor = 0.7,
  monster_factor = 0.6,
}

