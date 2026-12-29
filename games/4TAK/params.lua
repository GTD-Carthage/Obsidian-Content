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

  -- 4TAK players collide; keep passages at least two players wide
  min_passage_width = 64,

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
