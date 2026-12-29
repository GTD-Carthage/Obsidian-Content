--
-- 4TAK wide door (generated component)
--

PREFABS.TAK4_Door_Wide =
{
  file   = "door/4TAK_wide.map",
  
  prob   = 400,
  
  where  = "edge",
  kind   = "door",
  
  door_action = "S1_OpenDoor",
  
  seed_w = 2,
  
  deep = 16,
  over = 16,
  x_fit  = "stretch",
  
  bound_z1 = 0,
  bound_z2 = 144,
}

PREFABS.TAK4_Door_Wide_keyed =
{
  template = "TAK4_Door_Wide",
  key =
  {
    barred = 1, secret = 1,
    sw_metal = 1, sw_red = 1, sw_blue = 1,
  },
}

PREFABS.TAK4_Door_Wide_Red =
{
  template = "TAK4_Door_Wide",
  key = "k_red",
  door_key = "key_red_key",
}

PREFABS.TAK4_Door_Wide_Blue =
{
  template = "TAK4_Door_Wide",
  key = "k_blue",
  door_key = "key_blue_key",
}

PREFABS.TAK4_Door_Wide_Yellow =
{
  template = "TAK4_Door_Wide",
  key = "k_yellow",
  door_key = "key_yellow_key",
}
