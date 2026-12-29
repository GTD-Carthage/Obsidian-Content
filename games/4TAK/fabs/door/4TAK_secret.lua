--
-- 4TAK secret door (generated component)
--

PREFABS.TAK4_Door_Secret =
{
  file   = "door/4TAK_secret.map",
  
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

PREFABS.TAK4_Door_Secret_keyed =
{
  template = "TAK4_Door_Secret",
  key =
  {
    barred = 1, secret = 1,
    sw_metal = 1, sw_red = 1, sw_blue = 1,
  },
}
