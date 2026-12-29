--
-- 4TAK narrow door (generated component)
--

PREFABS.TAK4_Door_Narrow =
{
  file   = "door/4TAK_narrow.map",
  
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

PREFABS.TAK4_Door_Narrow_keyed =
{
  template = "TAK4_Door_Narrow",
  key =
  {
    barred = 1, secret = 1,
    sw_metal = 1, sw_red = 1, sw_blue = 1,
  },
}
