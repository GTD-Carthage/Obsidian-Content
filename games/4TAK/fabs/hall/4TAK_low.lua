--
-- 4TAK low hall (generated component)
--

PREFABS.TAK4_Hall_Low =
{
  file   = "hall/4TAK_low.map",
  
  prob   = 400,
  
  where  = "seeds",
  
  shape  = "I",
  map_axis = "x",
  group  = "any",
  key    = "any",
  
  seed_w = 1,
  seed_h = 1,
  
  x_fit  = "stretch",
  y_fit  = "stretch",
  
  bound_z1 = 0,
  bound_z2 = 96,
  -- 96u low ceiling: secrets / secondary paths only
  allow_low = true,
}
