--
-- 4TAK rotating door
--

PREFABS.TAK4_Rot_Door =
{
  file   = "door/4TAK_rot_door.map",

  prob   = 400,

  where  = "edge",
  kind   = "door",

  door_action = "S1_OpenDoor",

  seed_w = 1,
  deep = 16,
  over = 16,

  x_fit  = "stretch",

  bound_z1 = 0,
  bound_z2 = 128,
}
