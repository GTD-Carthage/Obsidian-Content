--
-- 4TAK areaportal wired to a door
--

PREFABS.TAK4_Areaportal =
{
  file   = "door/4TAK_areaportal.map",

  prob   = 400,

  where  = "edge",
  kind   = "door",
  area_portal = true,

  door_action = "S1_OpenDoor",

  seed_w = 1,
  deep = 16,
  over = 16,

  x_fit  = "stretch",

  bound_z1 = 0,
  bound_z2 = 128,
}
