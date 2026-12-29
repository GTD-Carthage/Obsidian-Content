--
-- 4TAK starter item closet
--

PREFABS.TAK4_Item_Closet =
{
  file   = "item/4TAK_item_closet.map",

  prob   = 500,

  where  = "seeds",
  shape  = "any",
  key    = "any",

  seed_w = 1,
  seed_h = 1,

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = 0,
}

PREFABS.TAK4_Item_Point =
{
  template = "TAK4_Item_Closet",
  where = "point",
  size = 64,
  x_fit = false,
  y_fit = false,
}
