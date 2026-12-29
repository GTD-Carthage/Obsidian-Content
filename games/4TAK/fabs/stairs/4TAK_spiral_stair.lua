--
-- 4TAK spiral stair, 128 unit rise
--

PREFABS.TAK4_Spiral_Stair =
{
  file   = "stairs/4TAK_spiral_stair.map",

  prob   = 250,

  where  = "seeds",
  shape  = "any",

  seed_w = 2,
  seed_h = 2,

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = 0,
  bound_z2 = 192,

  delta_h = 128,
  needs_floor = true,
}
