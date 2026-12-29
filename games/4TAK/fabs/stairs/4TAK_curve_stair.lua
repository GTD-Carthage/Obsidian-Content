--
-- 4TAK curved stair, 64 unit rise
--

PREFABS.TAK4_Curve_Stair =
{
  file   = "stairs/4TAK_curve_stair.map",

  prob   = 400,

  where  = "seeds",
  shape  = "any",

  seed_w = 2,
  seed_h = 2,

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = 0,
  bound_z2 = 128,

  delta_h = 64,
  needs_floor = true,
}
