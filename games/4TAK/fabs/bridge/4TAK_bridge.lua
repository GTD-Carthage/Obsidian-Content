--
-- 4TAK bridge with railings
--

PREFABS.TAK4_Bridge =
{
  file   = "bridge/4TAK_bridge.map",

  prob   = 600,

  where  = "seeds",
  shape  = "any",

  x_fit  = "stretch",
  y_fit  = "stretch",

  bound_z1 = -64,
  bound_z2 = 64,
}

-- same fab as a river-crossing point bridge (kind="bridge")
PREFABS.TAK4_Bridge_point =
{
  file   = "bridge/4TAK_bridge.map",

  prob   = 90,

  kind   = "bridge",
  where  = "point",
}
