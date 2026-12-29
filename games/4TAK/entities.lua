--------------------------------------------------------------------
--  4TAK ENTITIES
--------------------------------------------------------------------
--
--  These override the Doom defaults inherited from games/doom.
--  The abstract key names (player1, k_red, ...) are what the
--  generator scripts use; the ids are 4TAK classnames.
--
--------------------------------------------------------------------

TAK4.ENTITIES =
{
  --- PLAYERS ---

  player1 = { id = "info_player_start", r = 16, h = 56 },
  player2 = { id = "info_player_coop",  r = 16, h = 56 },
  player3 = { id = "info_player_coop",  r = 16, h = 56 },
  player4 = { id = "info_player_coop",  r = 16, h = 56 },

  dm_player     = { id = "info_player_deathmatch" },
  teleport_spot = { id = "misc_teleporter_dest" },

  --- KEYS ---

  k_red    = { id = "key_red_key" },
  k_yellow = { id = "key_yellow_key" },
  k_blue   = { id = "key_blue_key" },

  ks_red    = { id = "key_red_key" },
  ks_yellow = { id = "key_yellow_key" },
  ks_blue   = { id = "key_blue_key" },

  --- LIGHT AND MARKERS ---

  light  = { id = "light", r = 1, h = 1, pass = true },
  secret = { id = "target_secret", r = 1, h = 1, pass = true },
  depot_ref = { id = "oblige_depot", r = 1, h = 1, pass = true },

  -- AI waypoint used by the 4TAK monster navigation
  point_combat = { id = "point_combat", r = 8, h = 8, pass = true },
  path_corner  = { id = "path_corner", r = 8, h = 8, pass = true },

  -- ambience / music sources (4TAK supports both)
  target_speaker = { id = "target_speaker", r = 8, h = 8, pass = true },
  target_music   = { id = "target_music", r = 8, h = 8, pass = true },

  --- SCENERY ---

  lamp         = { id = "light", r = 16, h = 48 },
  candle       = { id = "light", r = 8,  h = 16 },
  burning_barrel = { id = "light", r = 16, h = 44 },
  barrel       = { id = "misc_explobox", r = 16, h = 40 },

  dead_player  = { id = "misc_deadsoldier", r = 16, h = 16, pass = true },
  gibs         = { id = "misc_gib_arm", r = 8, h = 8, pass = true },
}

gui.import("legacy_entities")

table.merge_missing(TAK4.ENTITIES, TAK4_LEGACY_ENTITIES)

--------------------------------------------------------------------

TAK4.PLAYER_MODEL =
{
  marine =
  {
    stats   = { health = 0 },
    weapons = { pistol = 1, fist = 1 }
  }
}
