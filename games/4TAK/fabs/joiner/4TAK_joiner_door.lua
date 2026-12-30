--
-- 4TAK joiner with a keyed door
--
-- The base entry is disabled; the keyed variants are used for locks.
-- The k_ALL variant is a corridor of three keyed doors (one per key)
-- so a multi-key lock really gates progression.
-- TODO: skull-key variants with their own door textures.
--

PREFABS.TAK4_Joiner_Door =
{
  file   = "joiner/4TAK_joiner_door.map",

  prob   = 0,

  where  = "seeds",
  shape  = "any",

  seed_w = 1,
  seed_h = 1,

  deep = 16,
  over = 16,

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = 0,

  can_flip = true,

  door_action = "S1_OpenDoor",
}

PREFABS.TAK4_Joiner_Door_Red =
{
  template = "TAK4_Joiner_Door",
  prob = 500,
  key = "k_red",
  door_key = "key_red_key",
}

PREFABS.TAK4_Joiner_Door_Blue =
{
  template = "TAK4_Joiner_Door",
  prob = 500,
  key = "k_blue",
  door_key = "key_blue_key",
}

PREFABS.TAK4_Joiner_Door_Yellow =
{
  template = "TAK4_Joiner_Door",
  prob = 500,
  key = "k_yellow",
  door_key = "key_yellow_key",
}

PREFABS.TAK4_Joiner_Door_Skull_Red =
{
  template = "TAK4_Joiner_Door",
  prob = 500,
  key = "ks_red",
  door_key = "key_red_key",
}

PREFABS.TAK4_Joiner_Door_Skull_Blue =
{
  template = "TAK4_Joiner_Door",
  prob = 500,
  key = "ks_blue",
  door_key = "key_blue_key",
}

PREFABS.TAK4_Joiner_Door_Skull_Yellow =
{
  template = "TAK4_Joiner_Door",
  prob = 500,
  key = "ks_yellow",
  door_key = "key_yellow_key",
}

-- A func_door can only require one key, so a triple-key lock is a short
-- corridor with three keyed doors in series (red, blue, yellow).  Each
-- door has wait -1, so once opened it stays open for the whole coop team.
PREFABS.TAK4_Joiner_Door_AllKeys =
{
  template = "TAK4_Joiner_Door",
  file = "joiner/4TAK_triple_door.map",
  prob = 500,
  key = "k_ALL",
  -- The three func_doors in the map are ordered red, blue, yellow.
  door_keys = { "key_red_key", "key_blue_key", "key_yellow_key" },
  seed_w = 2,
  seed_h = 1,
}
