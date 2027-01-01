--
-- 4TAK starter lift (func_plat)
--
-- TODO: call buttons at both ends, func_train elevators,
-- multi-stop platforms.
--

PREFABS.TAK4_Plat =
{
  file   = "stairs/4TAK_plat.map",
  transport = "freight",

  prob   = 0, -- sealed shaft: unavailable until it has a usable doorway

  where  = "seeds",
  shape  = "I",

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = -80,
  bound_z2 = 144,

  delta_h = 64,
}
