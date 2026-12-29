--------------------------------------------------------------------
--  4TAK PARAMETERS
--------------------------------------------------------------------

-- Map sizes in 4TAK units (a cube).  The layout grid is 128 units.
-- 6114 rounds to 6144 for a clean 48x48 seed grid.
TAK4.LEVEL_SIZES =
{
  tiny     = 1024,
  small    = 2048,
  standard = 4096,
  large    = 6144,
  xlarge   = 8192,
  xxlarge  = 12288,
  xxxl     = 16384,
  huge     = 32768,
}

TAK4.PARAMETERS =
{  teleporters = true,

  jump_height = 32,

  -- q2tools -qbsp supports +/- 32768
  map_limit = 32768,

  -- 4TAK players collide; passages must admit co-op players passing
  -- each other and large monsters: 192 wide x 128 high everywhere
  -- passable (doors, corridors, obstructions).  Shallow secret
  -- alcoves (closet chunks: reach in, do not enter) are exempt.
  -- A 192-wide opening needs a 2-seed (256u) wall run / corridor.
  min_passage_width = 192,
  min_clear_height  = 128,

  -- typical floor-to-floor pitch: 144 clear + 48 slab.  The slab may
  -- be carved upward (coffers/recesses) by up to 32, leaving >= 16.
  floor_pitch       = 192,
  slab_thickness    = 48,
  slab_recess_max   = 32,
  slab_min_thickness = 16,

  max_name_length = 32,
  max_screen_lines = 16,

  skip_monsters = { 20, 30, 45 },

  monster_factor = 1.0,
  health_factor  = 1.0,
  ammo_factor    = 1.0,
  time_factor    = 1.0,

  mon_along_factor = 8.4,

  -- percentage chance that a placed monster also gets a coop-only twin
  float_coop_extra = 50,
}

gui.import("legacy_params")

table.merge_missing(TAK4.PARAMETERS, TAK4_LEGACY_PARAMETERS)
