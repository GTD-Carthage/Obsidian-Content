--
-- 4TAK elevator with call buttons
--
-- __AUTO__ targetnames are made unique per fab instance by the loader.
--

PREFABS.TAK4_Button_Lift =
{
  file   = "stairs/4TAK_button_lift.map",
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
