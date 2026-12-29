-- Converted from Oblige 4.28 games/4TAK.lua
TAK4_LEGACY_WEAPONS = {
  blaster =
  {
    rate = 1.7,
    damage = 10,
    attack = "missile",
  },

  shotty =
  {
    id = "weapon_shotgun",
    level = 1,
    pref = 20,
    add_prob = 10,
    start_prob = 40,
    attack = "hitscan",
    rate = 0.6,
    damage = 40,
    ammo = "shell",
    per = 1,
    give = { {ammo="shell",count=10} },
  },

  ssg =
  {
    id = "weapon_supershotgun",
    level = 3,
    pref = 70,
    add_prob = 50,
    attack = "hitscan",
    rate = 0.8,
    damage = 88,
    splash = {0,8},
    ammo = "shell",
    per = 2,
    give = { {ammo="shell",count=10} },
  },

  machine =
  {
    id = "weapon_machinegun",
    level = 1,
    pref = 20,
    add_prob = 30,
    attack = "hitscan",
    rate = 6.0,
    damage = 8,
    ammo = "bullet",
    per = 1,
    give = { {ammo="bullet",count=50} },
  },

  chain =
  {
    id = "weapon_chaingun",
    level = 4,
    pref = 90,
    add_prob = 15,
    attack = "hitscan",
    rate = 14,
    damage = 8,
    ammo = "bullet",
    per = 1,
    give = { {ammo="bullet",count=50} },
  },

  grenade =
  {
    id = "weapon_grenadelauncher",
    level = 3,
    pref = 15,
    add_prob = 25,
    attack = "missile",
    rate = 0.7,
    damage = 5,
    splash = {60,15,3},
    ammo = "grenade",
    per = 1,
    give = { {ammo="grenade",count=5} },
  },

  launcher =
  {
    id = "weapon_rocketlauncher",
    level = 5,
    pref = 30,
    add_prob = 20,
    attack = "missile",
    rate = 1.1,
    damage = 90,
    splash = {0,20,6,2},
    ammo = "rocket",
    per = 1,
    give = { {ammo="rocket",count=5} },
  },

  rail =
  {
    id = "weapon_railgun",
    level = 5,
    pref = 50,
    add_prob = 25,
    attack = "hitscan",
    rate = 0.6,
    damage = 140,
    ammo = "slug",
    per = 1,
    splash = {0,25,5},
    give = { {ammo="slug",count=10} },
  },

  hyper =
  {
    id = "weapon_hyperblaster",
    level = 4,
    pref = 60,
    add_prob = 30,
    attack = "missile",
    rate = 5.0,
    damage = 20,
    ammo = "cell",
    per = 1,
    give = { {ammo="cell",count=50} },
  },

  bfg =
  {
    id = "weapon_bfg",
    level = 7,
    pref = 20,
    add_prob = 25,
    attack = "missile",
    rate = 0.3,
    damage = 200,
    splash = {0,50,40,30,20,10,10},
    ammo = "cell",
    per = 50,
    give = { {ammo="cell",count=50} },
  },


  -- Notes:
  --
  -- The BFG can damage lots of 'in view' monsters at once.
  -- This is modelled with a splash damage table.
  --
  -- Railgun can pass through multiple enemies.  We assume
  -- the player doesn't manage to do it very often :-)
  --
  -- Grenades don't do any direct damage when they hit a
  -- monster, it's all in the splash baby.
}

