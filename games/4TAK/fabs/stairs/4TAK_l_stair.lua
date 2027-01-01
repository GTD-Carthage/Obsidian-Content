--
-- 4TAK L-shaped stair, 64 unit rise
--

PREFABS.TAK4_L_Stair =
{
  file   = "stairs/4TAK_l_stair.map",

  prob   = 400,

  where  = "seeds",
  shape  = "L",
  mirror_dest = "right",

  seed_w = 2,
  seed_h = 2,

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = 0,
  bound_z2 = 128,

  delta_h = 64,
  needs_floor = true, -- the inside corner is open below the tread run
}
