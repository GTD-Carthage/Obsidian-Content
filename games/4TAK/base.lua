------------------------------------------------------------------------
--  BASE FILE for 4TAK
------------------------------------------------------------------------
--
--  Obsidian Level Maker
--
--  This program is free software; you can redistribute it and/or
--  modify it under the terms of the GNU General Public License
--  as published by the Free Software Foundation; either version 2,
--  or (at your option) any later version.
--
------------------------------------------------------------------------

TAK4 = { }

gui.import("entity_catalog")
gui.import("entities")
gui.import("monsters")
gui.import("pickups")
gui.import("weapons")
gui.import("materials")
gui.import("themes")
gui.import("levels")
gui.import("params")

-- Bootstrap entity translation.  While the 4TAK fab library and data
-- tables are being brought up, the generator still runs on Doom content.
-- These mappings turn the Doom thing IDs into 4TAK classnames so the
-- generated map is playable.

TAK4.ENTITY_REMAP =
{
  ["1"]    = { classname = "info_player_start", delta_z = 24 },
  ["2"]    = { classname = "info_player_coop",  delta_z = 24 },
  ["3"]    = { classname = "info_player_coop",  delta_z = 24 },
  ["4"]    = { classname = "info_player_coop",  delta_z = 24 },

  ["9"]    = { classname = "monster_soldier_light" },
  ["3001"] = { classname = "monster_berserker" },
  ["3004"] = { classname = "monster_soldier" },
  ["3006"] = { classname = "monster_flyer" },

  ["2001"] = { classname = "weapon_shotgun" },
  ["2002"] = { classname = "weapon_chaingun" },
  ["2003"] = { classname = "weapon_grenadelauncher" },
  ["2004"] = { classname = "weapon_hyperblaster" },
  ["2005"] = { classname = "weapon_bfg" },
  ["2006"] = { classname = "weapon_machinegun" },

  ["2011"] = { classname = "item_health" },
  ["2012"] = { classname = "item_health" },
  ["2014"] = { classname = "item_health_large" },
  ["2015"] = { classname = "item_armor_shard" },
  ["2018"] = { classname = "item_armor_combat" },
  ["2019"] = { classname = "item_armor_body" },

  ["2007"] = { classname = "ammo_bullets" },
  ["2008"] = { classname = "ammo_shells" },
  ["2010"] = { classname = "ammo_rockets" },
  ["2047"] = { classname = "ammo_cells" },
  ["2048"] = { classname = "ammo_bullets" },
  ["2049"] = { classname = "ammo_shells" },

  ["5"]    = { classname = "key_blue_key" },
  ["6"]    = { classname = "key_blue_key" },
  ["13"]   = { classname = "key_red_key" },
  ["38"]   = { classname = "key_red_key" },
  ["39"]   = { classname = "key_yellow_key" },
  ["40"]   = { classname = "key_yellow_key" },
}

-- Bootstrap phase: reuse the Doom generation tables and fabs while the
-- 4TAK specific data set and fab library are being brought up.
-- The output format is 4TAK, so the 4TAK backend writes the map.

OB_GAMES["4TAK"] =
{
  label = _("4TAK"),

  priority = 98,

  engine = "idtech_2",
  format = "4TAK",
  game_dir = "4TAK",

  extends = "doom2",

  tables = { TAK4 },

  hooks =
  {
    get_levels = TAK4.get_levels,

    -- theme sky material, worldspawn sky/music keys and speaker ambience
    begin_level = function(mod, LEVEL) AmbienceTAK4_begin_level(mod, LEVEL) end,

    -- these Doom hooks write WAD lumps; 4TAK has no WAD
    end_level = function(mod, LEVEL) AmbienceTAK4_end_level(mod, LEVEL) end,
    all_done  = function() end,
  }
}
