--------------------------------------------------------------------
--  4TAK WEAPONS
--------------------------------------------------------------------
--
--  Base data from Oblige 4.28, using the current script vocabulary.
--
--------------------------------------------------------------------

gui.import("legacy_weapons")

local rename =
{
  blaster  = "pistol",
  ssg      = "super",
  machine  = "mg",
  grenade  = "launch",
  launcher = "rocket",
  hyper    = "plasma",
}

for old, new in pairs(rename) do
  TAK4_LEGACY_WEAPONS[new] = TAK4_LEGACY_WEAPONS[old]
  TAK4_LEGACY_WEAPONS[old] = nil
end

TAK4_LEGACY_WEAPONS.fist =
{
  attack = "melee",
  rate   = 1.5,
  damage = 15,
}

TAK4.WEAPONS =
{
  replace_all = true,
}

table.merge(TAK4.WEAPONS, TAK4_LEGACY_WEAPONS)
