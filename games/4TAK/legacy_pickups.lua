-- Converted from Oblige 4.28 games/4TAK.lua
TAK4_LEGACY_PICKUPS = {
  -- HEALTH --

  heal_2 =
  {
    id = "item_health_small",
    prob = 10,
    cluster = { 3,9 },
    give = { {health=2} },
  },

  heal_10 =
  {
    id = "item_health",
    prob = 20,
    give = { {health=10} },
  },

  heal_25 =
  {
    id = "item_health_large",
    prob = 50,
    give = { {health=25} },
  },

  heal_100 =
  {
    id = "item_health_mega",
    prob = 5,
    give = { {health=70} },
  },

  -- ARMOR --

  armor_2 =
  {
    id = "item_armor_shard",
    prob = 7,
    cluster = { 3,9 },
    give = { {health=1} },
  },

  armor_25 =
  {
    id = "item_armor_jacket",
    prob = 7,
    give = { {health=8} },
  },

  armor_50 =
  {
    id = "item_armor_combat",
    prob = 15,
    give = { {health=25} },
  },

  armor_100 =
  {
    id = "item_armor_body",
    prob = 15,
    give = { {health=80} },
  },

  -- AMMO --

  am_bullet =
  {
    id = "ammo_bullets",
    prob = 20,
    give = { {ammo="bullet",count=50} },
  },

  am_shell =
  {
    id = "ammo_shells",
    prob = 20,
    give = { {ammo="shell",count=10} },
  },

  am_grenade =
  {
    id = "ammo_grenades",
    prob = 20,
    give = { {ammo="grenade",count=5} },
  },

  am_rocket =
  {
    id = "ammo_rockets",
    prob = 20,
    give = { {ammo="rocket",count=5} },
  },

  am_slug = 
  {
    id = "ammo_slugs",
    prob = 20,
    give = { {ammo="slug",count=10} },
  },

  am_cell =
  {
    id = "ammo_cells",
    prob = 20,
    give = { {ammo="cell",count=50} },
  },

  -- Notes:
  --
  -- Megahealth only gives 70 instead of 100, since excess
  -- health rots away over time.
  --
  -- Each kind of Armor in 4TAK has two protection values, one
  -- for normal attacks (bullets or missiles) and one for energy
  -- attacks (blaster or bfg).  Since very few monsters use an
  -- energy attack (Technician only one??) we only use the normal
  -- protection value.
}

