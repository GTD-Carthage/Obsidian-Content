--------------------------------------------------------------------
--  4TAK MONSTERS
--------------------------------------------------------------------
--
--  id          : classname used by the game
--  level       : how far along the game it should appear (1..9)
--  health      : approximate hit points
--  damage      : abstract threat value
--  attack      : hitscan / missile / melee / support
--  float       : flyer
--  room_size   : minimum room size hint
--
--------------------------------------------------------------------

TAK4.MONSTERS =
{
  replace_all = true,

  ------------------------------------------------------------------
  -- tier 1
  ------------------------------------------------------------------

  light_soldier =
  {
    id = "monster_soldier_light",
    r = 20, h = 56,
    level = 1,
    prob = 90,
    health = 20,
    damage = 1.0,
    attack = "hitscan",
    density = 1.5,
    room_size = "any",
    give = { {ammo="bullet",count=5} },
    weap_prefs = { shotty=1.2, chain=1.5 },
    species = "soldier",
    infight_damage = 1.5,
    trap_factor = 0.7,
  },

  soldier =
  {
    id = "monster_soldier",
    r = 20, h = 56,
    level = 1,
    prob = 100,
    health = 30,
    damage = 1.6,
    attack = "hitscan",
    density = 1.3,
    room_size = "any",
    give = { {ammo="bullet",count=6} },
    weap_prefs = { shotty=1.2, chain=1.5 },
    species = "soldier",
    infight_damage = 2.5,
    trap_factor = 0.8,
  },

  shotgun_soldier =
  {
    id = "monster_soldier_ss",
    r = 20, h = 56,
    level = 2,
    prob = 70,
    health = 40,
    damage = 3.0,
    attack = "hitscan",
    density = 1.0,
    room_size = "any",
    give = { {ammo="shell",count=4} },
    weap_prefs = { shotty=1.3, chain=1.4 },
    species = "soldier",
    weap_needed = { shotty=true },
    infight_damage = 4.0,
    trap_factor = 1.0,
  },

  infantry =
  {
    id = "monster_infantry",
    r = 20, h = 56,
    level = 2,
    prob = 85,
    health = 60,
    damage = 3.2,
    attack = "hitscan",
    density = 1.0,
    room_size = "any",
    give = { {ammo="bullet",count=10} },
    weap_prefs = { shotty=1.2, chain=1.2, super=1.2 },
    species = "soldier",
    weap_needed = { shotty=true },
    infight_damage = 5.0,
    trap_factor = 1.1,
  },

  flyer =
  {
    id = "monster_flyer",
    r = 16, h = 32,
    float = true,
    level = 1.5,
    prob = 55,
    health = 40,
    damage = 1.8,
    attack = "missile",
    density = 0.8,
    room_size = "large",
    species = "flyer",
    infight_damage = 2.0,
    trap_factor = 0.8,
  },

  parasite =
  {
    id = "monster_parasite",
    r = 16, h = 32,
    float = true,
    level = 2,
    prob = 45,
    health = 80,
    damage = 2.5,
    attack = "melee",
    density = 0.7,
    room_size = "large",
    species = "parasite",
    infight_damage = 3.0,
    trap_factor = 1.0,
  },

  gekk =
  {
    id = "monster_gekk",
    r = 24, h = 24,
    level = 2.5,
    prob = 40,
    health = 100,
    damage = 2.2,
    attack = "missile",
    density = 0.8,
    room_size = "large",
    species = "gekk",
    infight_damage = 3.0,
    trap_factor = 1.0,
  },

  ------------------------------------------------------------------
  -- tier 2
  ------------------------------------------------------------------

  gunner =
  {
    id = "monster_gunner",
    r = 24, h = 56,
    level = 3,
    prob = 80,
    health = 100,
    damage = 4.5,
    attack = "missile",
    density = 0.8,
    room_size = "large",
    give = { {ammo="grenade",count=2} },
    weap_prefs = { chain=1.2, super=1.3 },
    species = "gunner",
    weap_needed = { chain=true },
    infight_damage = 6.0,
    trap_factor = 1.2,
  },

  berserker =
  {
    id = "monster_berserk",
    r = 20, h = 56,
    level = 2,
    prob = 70,
    health = 120,
    damage = 4.0,
    attack = "melee",
    density = 0.9,
    room_size = "any",
    species = "berserker",
    weap_needed = { shotty=true },
    infight_damage = 5.0,
    trap_factor = 1.1,
  },

  medic =
  {
    id = "monster_medic",
    r = 24, h = 56,
    level = 4,
    prob = 45,
    health = 100,
    damage = 2.0,
    attack = "support",
    density = 0.5,
    room_size = "any",
    give = { {health=15} },
    species = "medic",
    weap_needed = { chain=true },
    infight_damage = 2.0,
    trap_factor = 0.6,
  },

  technician =
  {
    id = "monster_floater",
    r = 24, h = 48,
    float = true,
    level = 3.5,
    prob = 55,
    health = 90,
    damage = 3.2,
    attack = "hitscan",
    density = 0.7,
    room_size = "large",
    weap_prefs = { chain=1.2, super=1.2 },
    species = "technician",
    infight_damage = 3.5,
    trap_factor = 1.1,
  },

  stalker =
  {
    id = "monster_stalker",
    r = 28, h = 36,
    level = 4,
    prob = 50,
    health = 90,
    damage = 3.0,
    attack = "melee",
    density = 0.7,
    room_size = "any",
    species = "stalker",
    weap_needed = { chain=true },
    infight_damage = 3.0,
    trap_factor = 1.0,
  },

  icarus =
  {
    id = "monster_hover",
    r = 24, h = 48,
    float = true,
    level = 4.5,
    prob = 40,
    health = 250,
    damage = 5.0,
    attack = "missile",
    density = 0.5,
    room_size = "large",
    species = "icarus",
    weap_needed = { rocket=true },
    infight_damage = 5.0,
    trap_factor = 1.3,
  },

  ------------------------------------------------------------------
  -- tier 3
  ------------------------------------------------------------------

  tank =
  {
    id = "monster_tank",
    r = 32, h = 88,
    level = 5,
    prob = 40,
    health = 240,
    damage = 6.0,
    attack = "missile",
    density = 0.35,
    room_size = "large",
    give = { {ammo="rocket",count=3} },
    weap_prefs = { rocket=1.4, bfg=1.5 },
    species = "tank",
    weap_needed = { rocket=true },
    infight_damage = 8.0,
    trap_factor = 1.3,
  },

  gladiator =
  {
    id = "monster_gladiator",
    r = 32, h = 88,
    level = 5,
    prob = 35,
    health = 250,
    damage = 5.5,
    attack = "hitscan",
    density = 0.35,
    room_size = "large",
    weap_prefs = { rocket=1.3, bfg=1.4 },
    species = "gladiator",
    weap_needed = { rocket=true },
    infight_damage = 7.0,
    trap_factor = 1.2,
  },

  iron_maiden =
  {
    id = "monster_chick",
    r = 16, h = 56,
    level = 5,
    prob = 30,
    health = 150,
    damage = 4.5,
    attack = "missile",
    density = 0.4,
    room_size = "any",
    species = "iron_maiden",
    weap_needed = { rocket=true },
    infight_damage = 5.0,
    trap_factor = 1.2,
  },

  turret =
  {
    id = "monster_turret",
    r = 12, h = 24,
    level = 4,
    prob = 30,
    health = 100,
    damage = 3.0,
    attack = "hitscan",
    density = 0.4,
    room_size = "any",
    species = "turret",
    infight_damage = 0,
    trap_factor = 0.8,
    stationary = true,
  },

  gunner_commander =
  {
    id = "monster_guncmdr",
    r = 24, h = 56,
    level = 6,
    prob = 25,
    health = 300,
    damage = 6.0,
    attack = "missile",
    density = 0.25,
    room_size = "large",
    give = { {ammo="grenade",count=4} },
    species = "gunner",
    weap_needed = { rocket=true },
    infight_damage = 7.0,
    trap_factor = 1.3,
    boss_type = "minor",
  },

  medic_commander =
  {
    id = "monster_medic_commander",
    r = 24, h = 56,
    level = 6,
    prob = 20,
    health = 250,
    damage = 3.5,
    attack = "support",
    density = 0.25,
    room_size = "large",
    give = { {health=25} },
    species = "medic",
    weap_needed = { rocket=true },
    infight_damage = 3.0,
    trap_factor = 0.8,
    boss_type = "minor",
  },

  mutant =
  {
    id = "monster_mutant",
    r = 24, h = 56,
    level = 5.5,
    prob = 45,
    health = 300,
    damage = 5.0,
    attack = "melee",
    density = 0.5,
    room_size = "large",
    species = "mutant",
    weap_needed = { rocket=true },
    infight_damage = 5.0,
    trap_factor = 1.2,
  },

  brain =
  {
    id = "monster_brain",
    r = 32, h = 64,
    float = true,
    level = 6,
    prob = 25,
    health = 300,
    damage = 5.0,
    attack = "support",
    density = 0.3,
    room_size = "large",
    species = "brain",
    weap_needed = { rocket=true },
    infight_damage = 4.0,
    trap_factor = 1.0,
  },

  shambler =
  {
    id = "monster_shambler",
    r = 32, h = 88,
    level = 7,
    prob = 20,
    health = 600,
    damage = 8.0,
    attack = "missile",
    density = 0.2,
    room_size = "large",
    weap_prefs = { bfg=1.3, rocket=1.2 },
    species = "shambler",
    weap_needed = { rocket=true },
    infight_damage = 8.0,
    trap_factor = 1.4,
    boss_type = "nasty",
  },

  widow =
  {
    id = "monster_widow",
    r = 40, h = 144,
    level = 8,
    prob = 12,
    health = 1000,
    damage = 8.0,
    attack = "missile",
    density = 0.15,
    room_size = "large",
    species = "widow",
    weap_needed = { bfg=true },
    infight_damage = 9.0,
    trap_factor = 1.5,
    boss_type = "nasty",
  },

  ------------------------------------------------------------------
  -- bosses
  ------------------------------------------------------------------

  supertank =
  {
    id = "monster_supertank",
    r = 64, h = 72,
    level = 8,
    prob = 12,
    health = 1500,
    damage = 9.0,
    attack = "missile",
    density = 0.1,
    room_size = "large",
    species = "tank",
    weap_needed = { bfg=true },
    infight_damage = 10.0,
    boss = true,
    boss_type = "tough",
  },

  guardian =
  {
    id = "monster_guardian",
    r = 96, h = 128,
    level = 9,
    prob = 8,
    health = 2500,
    damage = 10.0,
    attack = "missile",
    density = 0.08,
    room_size = "large",
    species = "guardian",
    weap_needed = { bfg=true },
    infight_damage = 10.0,
    boss = true,
    boss_type = "tough",
  },

  carrier =
  {
    id = "monster_carrier",
    r = 56, h = 88,
    float = true,
    level = 9,
    prob = 8,
    health = 3000,
    damage = 10.0,
    attack = "missile",
    density = 0.08,
    room_size = "large",
    species = "carrier",
    weap_needed = { bfg=true },
    infight_damage = 10.0,
    boss = true,
    boss_type = "tough",
  },

  makron =
  {
    id = "monster_makron",
    r = 32, h = 80,
    level = 9,
    prob = 6,
    health = 4000,
    damage = 11.0,
    attack = "hitscan",
    density = 0.06,
    room_size = "large",
    species = "makron",
    weap_needed = { bfg=true },
    infight_damage = 10.0,
    boss = true,
    boss_type = "tough",
  },

  jorg =
  {
    id = "monster_jorg",
    r = 90, h = 140,
    level = 9,
    prob = 6,
    health = 5000,
    damage = 12.0,
    attack = "missile",
    density = 0.06,
    room_size = "large",
    species = "jorg",
    weap_needed = { bfg=true },
    infight_damage = 10.0,
    boss = true,
    boss_type = "tough",
  },
}

--------------------------------------------------------------------
--  merge the Oblige 4.28 4TAK roster
--------------------------------------------------------------------

gui.import("legacy_monsters")

local our_mon_names = {}

for name in pairs(TAK4.MONSTERS) do
  if name ~= "replace_all" then our_mon_names[name] = true end
end

local legacy_mon_ids = {}

for _, info in pairs(TAK4_LEGACY_MONSTERS) do
  if info.id then legacy_mon_ids[info.id] = true end
end

table.merge(TAK4.MONSTERS, TAK4_LEGACY_MONSTERS)

-- drop our duplicates of legacy monsters (legacy entries stay)
for name in pairs(our_mon_names) do
  local info = TAK4.MONSTERS[name]

  if info and info.id and legacy_mon_ids[info.id] then
    TAK4.MONSTERS[name] = nil
  end
end

-- annotate the bosses so the boss planner can use them
local boss_types =
{
  monster_supertank = "tough",
  monster_guardian  = "tough",
  monster_carrier   = "tough",
  monster_makron    = "tough",
  monster_jorg      = "tough",
  monster_shambler  = "nasty",
  monster_widow     = "nasty",
  monster_guncmdr   = "minor",
  monster_medic_commander = "minor",
}

for _, info in pairs(TAK4.MONSTERS) do
  if type(info) == "table" and info.id and boss_types[info.id] then
    info.boss_type = boss_types[info.id]
    info.boss = true
  end
end
