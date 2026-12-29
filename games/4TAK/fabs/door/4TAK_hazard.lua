--
-- 4TAK hazard door (generated component)
--

PREFABS.TAK4_Door_Hazard =
{
  file   = "door/4TAK_hazard.map",
  
  prob   = 400,
  
  where  = "edge",
  kind   = "door",
  
  door_action = "S1_OpenDoor",
  
  seed_w = 1,
  
  deep = 16,
  over = 16,
  x_fit  = "stretch",
  
  bound_z1 = 0,
  bound_z2 = 128,
}

PREFABS.TAK4_Door_Hazard_keyed =
{
  template = "TAK4_Door_Hazard",
  key =
  {
    barred = 1, secret = 1,
    sw_metal = 1, sw_red = 1, sw_blue = 1,
  },
}

PREFABS.TAK4_Door_Hazard_Red =
{
  template = "TAK4_Door_Hazard",
  key = "k_red",
  door_key = "key_red_key",
}

PREFABS.TAK4_Door_Hazard_Blue =
{
  template = "TAK4_Door_Hazard",
  key = "k_blue",
  door_key = "key_blue_key",
}

PREFABS.TAK4_Door_Hazard_Yellow =
{
  template = "TAK4_Door_Hazard",
  key = "k_yellow",
  door_key = "key_yellow_key",
}
