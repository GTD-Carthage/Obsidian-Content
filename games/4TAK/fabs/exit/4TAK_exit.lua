--
-- 4TAK starter exit
--

PREFABS.TAK4_Exit =
{
  file   = "exit/4TAK_exit.map",

  prob   = 500,

  where  = "seeds",

  shape  = "any",
  group  = "any",
  key    = "any",

  seed_w = 1,
  seed_h = 1,

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = 0,
}

PREFABS.TAK4_Exit_Secret =
{
  template = "TAK4_Exit",
  kind = "secret_exit",
}
