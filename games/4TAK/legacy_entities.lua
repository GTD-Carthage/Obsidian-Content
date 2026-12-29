-- Converted from Oblige 4.28 games/4TAK.lua
TAK4_LEGACY_ENTITIES = {
  -- players
  player1 = { id="info_player_start", r=16, h=56 },
  player2 = { id="info_player_coop",  r=16, h=56 },
  player3 = { id="info_player_coop",  r=16, h=56 },
  player4 = { id="info_player_coop",  r=16, h=56 },

  dm_player = { id="info_player_deathmatch" },

  teleport_spot = { id="info_notnull" },
  teleporter    = { id="misc_teleporter" },
  tele_pad      = { id="misc_teleporter_dest" },

  -- keys
  k_blue  = { id="key_blue_key" },
  k_red   = { id="key_red_key" },
  k_cd    = { id="key_data_cd" },
  k_pass  = { id="key_pass" },
  k_cube  = { id="key_power_cube" },
  k_pyr   = { id="key_pyramid" },

  -- powerups
  adrenaline = { id="item_adrenaline" },
  bandolier  = { id="item_bandolier" },
  breather   = { id="item_breather" },
  enviro     = { id="item_enviro" },
  invuln     = { id="item_invulnerability" },
  quad       = { id="item_quad" },

  -- scenery
  barrel      = { id="misc_explobox", r=20, h=40, pass=true },
  dead_dude   = { id="misc_deadsoldier", r=20, h=60, pass=true },
  insane_dude = { id="misc_insane",  r=20, h=60, pass=true },
  -- FIXME: varieties of insane_dude!

  -- special

  light = { id="light" },
  sun   = { id="oblige_sun" },

  door   = { id="func_door" },
  lift   = { id="func_plat" },
  wall   = { id="func_wall" },
  button = { id="func_button" },

  trigger  = { id="trigger_multiple" },
  trig_key = { id="trigger_key" },
   
  change_lev = { id="target_changelevel" },

  camera = { id="info_player_intermission" },

  -- TODO
}

