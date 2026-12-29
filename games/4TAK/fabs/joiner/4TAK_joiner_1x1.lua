--
-- 4TAK starter joiner, 1x1 corridor
--

PREFABS.TAK4_Joiner_1x1 =
{
  file   = "joiner/4TAK_joiner_1x1.map",

  prob   = 500,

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
}

PREFABS.TAK4_Joiner_1x1_keyed =
{
  template = "TAK4_Joiner_1x1",
  key =
  {
    sw_metal = 1, sw_red = 1, sw_blue = 1,
    barred = 1, secret = 1,
  },
}
