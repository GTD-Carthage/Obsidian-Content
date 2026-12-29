--
-- 4TAK 2x2 cage (generated component)
--

PREFABS.TAK4_Cage_2x2 =
{
  file   = "cage/4TAK_2x2.map",
  
  prob   = 400,
  
  where  = "seeds",
  shape  = "I",
  
  seed_w = 2,
  seed_h = 2,
  
  x_fit  = "stretch",
  y_fit  = "stretch",
  
  bound_z1 = 0,
  bound_z2 = 128,
}

PREFABS.TAK4_Cage_2x2_Point =
{
  template = "TAK4_Cage_2x2",

  where  = "point",
  size   = 256,

  key    = "any",

  x_fit  = false,
  y_fit  = false,
}
