--
-- 4TAK dispenser item (generated component)
--

PREFABS.TAK4_Item_Dispenser =
{
  file   = "item/4TAK_dispenser.map",
  
  prob   = 400,
  
  where  = "seeds",
  shape  = "any",
  key    = "any",
  
  seed_w = 1,
  seed_h = 1,
  
  x_fit  = "stretch",
  y_fit  = "stretch",
  
  bound_z1 = 0,
}

PREFABS.TAK4_Item_Dispenser_Point =
{
  template = "TAK4_Item_Dispenser",
  where  = "point",
  size   = 64,

  x_fit  = false,
  y_fit  = false,
}
