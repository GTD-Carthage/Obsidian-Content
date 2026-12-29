--
-- 4TAK themed window : city window with sill
--

PREFABS.TAK4_Window_City =
{
  file   = "window/4TAK_window_city.map",

  prob   = 500,

  where  = "edge",
  kind   = "window",

  shape  = "any",
  group  = "city",
  key    = "any",

  seed_w = 1,

  deep = 16,
  over = 16,

  x_fit  = "stretch",

  bound_z1 = 0,
  bound_z2 = 128,

  tex_WALL = "?wall",
  tex_TRIM = "?wall",
}
