--
-- 4TAK themed window : grate pane
--

PREFABS.TAK4_Window_Grate =
{
  file   = "window/4TAK_window_grate.map",

  prob   = 500,

  where  = "edge",
  kind   = "window",

  shape  = "any",
  group  = "grate",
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
