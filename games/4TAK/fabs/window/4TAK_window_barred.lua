--
-- 4TAK themed window : barred pane
--

PREFABS.TAK4_Window_Barred =
{
  file   = "window/4TAK_window_barred.map",

  prob   = 500,

  where  = "edge",
  kind   = "window",

  shape  = "any",
  group  = "barred",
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
