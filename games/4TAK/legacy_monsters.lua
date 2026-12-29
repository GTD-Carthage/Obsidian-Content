-- Converted from Oblige 4.28 games/4TAK.lua
TAK4_LEGACY_MONSTERS = {
  guard =
  {
    id = "monster_soldier_light",
    r = 16,
    h = 56,
    level = 1,
    prob = 20,
    health = 20,
    damage = 4,
    attack = "missile",
  },

  guard_sg =
  {
    id = "monster_soldier",
    r = 16,
    h = 56,
    level = 1,
    prob = 70,
    health = 30,
    damage = 10,
    attack = "hitscan",
  },

  guard_mg =
  {
    id = "monster_soldier_ss",
    r = 16,
    h = 56,
    replaces = "guard_sg",
    replace_prob = 50,
    health = 30,
    damage = 10,
    attack = "hitscan",
  },

  enforcer =
  {
    id = "monster_infantry",
    r = 16,
    h = 56,
    level = 3,
    prob = 50,
    health = 100,
    damage = 10,
    attack = "hitscan",
  },

  flyer =
  {
    id = "monster_flyer",
    r = 16,
    h = 56,
    level = 1,
    prob = 70,
    health = 50,
    damage = 5,
    attack = "missile",
    float = true,
    weap_prefs = { grenade=0.2 },
  },

  shark =
  {
    id = "monster_flipper",
    r = 16,
    h = 56,
    -- only appears in water
    health = 50,
    damage = 5,
    attack = "melee",
    weap_prefs = { grenade=0.2 },
  },

  parasite =
  {
    id = "monster_parasite",
    r = 16,
    h = 56,
    level = 2,
    prob = 5,
    health = 175,
    damage = 10,
    attack = "missile",
    density = 0.25,
  },

  maiden =
  {
    id = "monster_chick",
    r = 16,
    h = 56,
    level = 7,
    prob = 50,
    health = 175,
    damage = 30,
    attack = "missile",
  },

  technician =
  {
    id = "monster_floater",
    r = 16,
    h = 56,
    level = 5,
    prob = 50,
    health = 200,
    damage = 8,
    attack = "missile",
    float = true,
    weap_prefs = { grenade=0.2 },
  },

  beserker =
  {
    id = "monster_beserk",
    r = 16,
    h = 56,
    level = 5,
    prob = 50,
    health = 240,
    damage = 18,
    attack = "melee",
  },

  icarus =
  {
    id = "monster_hover",
    r = 16,
    h = 56,
    level = 4,
    prob = 70,
    health = 240,
    damage = 5,
    attack = "missile",
    float = true,
    weap_prefs = { grenade=0.2 },
  },

  medic =
  {
    id = "monster_medic",
    r = 16,
    h = 56,
    level = 5,
    prob = 30,
    health = 300,
    damage = 21,
    attack = "missile",
  },

  mutant =
  {
    id = "monster_mutant",
    r = 32,
    h = 56,
    level = 3,
    prob = 30,
    health = 300,
    damage = 24,
    attack = "melee",
  },

  brain =
  {
    id = "monster_brain",
    r = 16,
    h = 56,
    level = 5,
    prob = 20,
    health = 300,
    damage = 17,
    attack = "melee",
  },

  grenader =
  {
    id = "monster_gunner",
    r = 16,
    h = 56,
    level = 5,
    prob = 10,
    health = 400,
    damage = 30,
    attack = "missile",
  },

  gladiator =
  {
    id = "monster_gladiator",
    r = 32,
    h = 88,
    level = 7,
    prob = 10,
    health = 400,
    damage = 40,
    attack = "missile",
  },

  tank =
  {
    id = "monster_tank",
    r = 16,
    h = 56,
    level = 8,
    prob = 2,
    health = 750,
    damage = 160,
    attack = "missile",
  },

  tank_cmdr =
  {
    id = "monster_tank_commander",
    r = 32,
    h = 88,
    level = 9,
    health = 1000,
    damage = 160,
    attack = "missile",
  },

  ---| BOSSES |---

  -- FIXME: damage values and attack kinds?

  Super_tank =
  {
    id = "monster_supertank",
    r = 64,
    h = 112,
    health = 1500,
    damage = 200,
  },

  Huge_flyer =
  {
    id = "monster_boss2",
    r = 56,
    h = 80,
    health = 2000,
    damage = 200,
  },

  Jorg =
  {
    id = "monster_jorg",
    r = 80,
    h = 140,
    health = 3000,
    damage = 200,
  },

  Makron =
  {
    id = "monster_makron",
    r = 30,
    h = 90,
    health = 3000,
    damage = 200,
  },

  -- NOTES:
  --
  -- Dropped items are not endemic to types of monsters, but can
  -- be specified for each monster entity with the "item" keyword.
  -- This could be used for lots of cool stuff (e.g. kill a boss
  -- monster to get a needed key) -- another TODO feature.
  --
  -- Huge_flyer seems to be immune to the BFG spray, but not
  -- to the actualy BFG missile.  Since the ball does much more
  -- damage, we don't worry about the splash immunity.
  --
}

