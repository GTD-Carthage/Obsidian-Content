PREFABS.Wall_gtd_caution_straight =
{
  file = "wall/gtd_wall_industrial_caution_EPIC.wad",
  map = "MAP01",

  prob = 50,

  group = "gtd_wall_caution_frame_set",

  where = "edge",
  deep = 16,
  height = 96,

  bound_z1 = 0,
  bound_z2 = 96,

  z_fit = {79,80 , 88,90}
}

PREFABS.Wall_gtd_caution_diagonal =
{
  template = "Wall_gtd_caution_straight",
  map = "MAP02",

  where = "diagonal"
}
