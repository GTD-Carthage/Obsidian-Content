--
-- 4TAK starter window
--

PREFABS.TAK4_Window_1 =
{
  file   = "window/4TAK_window_1.map",

  prob   = 500,

  where  = "edge",
  kind   = "window",

  shape  = "any",
  group  = "any",
  key    = "any",

  seed_w = 1,

  deep = 16,
  over = 16,

  x_fit  = "stretch",

  bound_z1 = 0,
  bound_z2 = 128,
}

PREFABS.TAK4_Window_1_Diagonal =
{
  template = "TAK4_Window_1",
  where = "diagonal",
}
