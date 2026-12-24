PREFABS.Wall_mining_dirt_fenced =
{
  file = "wall/gtd_wall_industrial_mine.wad",
  map = "MAP01",

  prob = 50,
  group = "gtd_mining_set",

  where = "edge",
  deep = 16,
  height = 96,

  bound_z1 = 0,
  bound_z2 = 96,

  z_fit = { 24,26 },

  tex_STONE7 =
  {
    BSTONE1 = 1,
    STONE6 = 3,
    STONE7 = 3,
    ZIMMER5 = 1
  }
}

PREFABS.Wall_mining_dirt_fenced_diag =
{
  template = "Wall_mining_dirt_fenced",
  map = "MAP02",

  where = "diagonal"
}

--

PREFABS.Wall_natural_enclosure =
{
  file = "wall/gtd_wall_industrial_mine.wad",
  map = "MAP05",

  theme = "!hell",
  prob = 50,
  group = "gtd_natural_enclosure",

  where = "edge",
  deep = 16,
  height = 96,

  bound_z1 = 0,
  bound_z2 = 96,

  z_fit = { 77,78 }
}

PREFABS.Wall_natural_enclosure_pillar =
{
  template = "Wall_natural_enclosure",
  map = "MAP06",

  prob = 8,
}

PREFABS.Wall_natural_enclosure_diag =
{
  template = "Wall_natural_enclosure",
  map = "MAP07",

  where = "diagonal"
}

PREFABS.Wall_natural_enclosure_hell =
{
  template = "Wall_natural_enclosure",

  theme = "hell",

  tex_SP_ROCK1 = "ROCKRED1"
}

PREFABS.Wall_natural_enclosure_pillar_hell =
{
  template = "Wall_natural_enclosure",
  map = "MAP06",

  theme = "hell",
  prob = 8,

  tex_SP_ROCK1 = "ROCKRED1"
}

PREFABS.Wall_natural_enclosure_diag_hell =
{
  template = "Wall_natural_enclosure",
  map = "MAP07",

  theme = "hell",

  where = "diagonal",

  tex_SP_ROCK1 = "ROCKRED1"
}
