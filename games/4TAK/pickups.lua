--------------------------------------------------------------------
--  4TAK PICKUPS
--------------------------------------------------------------------
--
--  Base data from Oblige 4.28, using the current script vocabulary.
--
--------------------------------------------------------------------

gui.import("legacy_pickups")

local rename =
{
  heal_2   = "potion",
  heal_10  = "stimpack",
  heal_25  = "medikit",
  heal_100 = "mega",

  armor_2   = "helmet",
  armor_25  = "green_armor",
  armor_50  = "blue_armor",
  armor_100 = "body_armor",

  am_bullet  = "bullets",
  am_shell   = "shells",
  am_rocket  = "rocket",
  am_cell    = "cells",
  am_slug    = "slugs",
  am_grenade = "grenades",
}

TAK4.PICKUPS =
{
  replace_all = true,
}

for old, new in pairs(rename) do
  TAK4.PICKUPS[new] = TAK4_LEGACY_PICKUPS[old]
end

for name, info in pairs(TAK4.PICKUPS) do
  if type(info) == "table" then
    if info.prob and not info.add_prob then info.add_prob = info.prob end

    if not info.kind then
      if name == "potion" or name == "stimpack" or name == "medikit" or name == "mega" then
        info.kind = "health"
      elseif name == "helmet" or name == "green_armor" or name == "blue_armor" or name == "body_armor" then
        info.kind = "armor"
      else
        info.kind = "ammo"
      end
    end
  end
end

-- Extras that the 4.28 data did not include.

TAK4.PICKUPS.soul =
{
  id = "item_adrenaline", kind = "powerup",
  add_prob = 12, give = { {health=1} },
}

TAK4.PICKUPS.invis =
{
  id = "item_power_screen", kind = "powerup",
  add_prob = 12, time_limit = 30,
}

TAK4.PICKUPS.invul =
{
  id = "item_invulnerability", kind = "powerup",
  add_prob = 10, secret_prob = 15, time_limit = 30,
}

TAK4.PICKUPS.quad =
{
  id = "item_quad", kind = "powerup",
  add_prob = 10, secret_prob = 20, time_limit = 30,
}

TAK4.PICKUPS.power_shield =
{
  id = "item_power_shield", kind = "powerup",
  add_prob = 8, time_limit = 30,
}

TAK4.PICKUPS.backpack =
{
  id = "item_pack", kind = "other", rank = 3,
  add_prob = 20, secret_prob = 10,
  give = { {ammo="bullet",count=50}, {ammo="shell",count=10}, {ammo="rocket",count=5}, {ammo="cell",count=25} },
}

TAK4.PICKUPS.goggles =
{
  id = "item_ir_goggles", kind = "powerup",
  add_prob = 5, time_limit = 60,
}

TAK4.PICKUPS.breather =
{
  id = "item_breather", kind = "powerup",
  add_prob = 8, time_limit = 0,
}

TAK4.PICKUPS.enviro =
{
  id = "item_enviro", kind = "powerup",
  add_prob = 8, time_limit = 30,
}

-- box variants map to the same entities with bigger gifts

TAK4.PICKUPS.bullet_box = { id = "ammo_bullets", kind = "ammo", add_prob = 60, give = { {ammo="bullet",count=100} }, storage_prob = 40, storage_qty = 2 }
TAK4.PICKUPS.shell_box  = { id = "ammo_shells",  kind = "ammo", add_prob = 60, give = { {ammo="shell",count=20} },  storage_prob = 40, storage_qty = 2 }
TAK4.PICKUPS.rocket_box = { id = "ammo_rockets", kind = "ammo", add_prob = 40, give = { {ammo="rocket",count=10} }, storage_prob = 30, storage_qty = 1 }
TAK4.PICKUPS.cell_pack  = { id = "ammo_cells",   kind = "ammo", add_prob = 40, give = { {ammo="cell",count=100} },  storage_prob = 30, storage_qty = 1 }
