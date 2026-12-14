PREFABS.Wall_hell_engraving_plain_1 =
{
  file = "wall/gtd_wall_hell_engraving_set.wad",
  map = "MAP01",

  prob = 50,
  theme = "hell",

  group = "gtd_wall_hell_engraving_1",

  where = "edge",
  deep = 16,
  height = 96,

  bound_z1 = 0,
  bound_z2 = 96,

  z_fit = "top",
}

PREFABS.Wall_hell_engraving_arched_1 =
{
  template = "Wall_hell_engraving_plain_1",
  map = "MAP02",

  prob = 15,
  theme = "hell",

  height = 128,

  tex_ENGRAV1 =
  {
    DECO1GRY = 1,
    ENGRAV1 = 1,
    ENGRAV2 = 1,
    ENGRAV3 = 1,
    ENGRAV4 = 1,
  },

  bound_z2 = 128
}

PREFABS.Wall_hell_engraving_1_plain_diag =
{
  template = "Wall_hell_engraving_plain_1",
  map = "MAP20",

  where = "diagonal"
}

PREFABS.Wall_hell_engraving_1_industrial =
{
  template = "Wall_hell_engraving_plain_1",
  map = "MAP01",

  prob = 15,
  theme = "!hell",

  height = 128,

  tex_ENGRAV1 =
  {
    DECO1GRY = 1,
    ENGRAV1 = 1,
    ENGRAV2 = 1,
    ENGRAV3 = 1,
    ENGRAV4 = 1,
  },
  tex_ENGRAV6 = "GO_GTHW8",
  tex_SUPPORT3 = "SHAWN01E"
}

PREFABS.Wall_hell_engraving_arched_1_industrial =
{
  template = "Wall_hell_engraving_plain_1",
  map = "MAP02",

  prob = 15,
  theme = "!hell",

  height = 128,

  tex_ENGRAV6 = "GO_GTHW8",
  tex_SUPPORT3 = "SHAWN01E",

  bound_z2 = 128
}

--

PREFABS.Wall_hell_engraving_plain_2 =
{
  template = "Wall_hell_engraving_plain_1",

  group = "gtd_wall_hell_engraving_2",

  tex_ENGRAV6 = "ENGRAV7"
}

PREFABS.Wall_hell_engraving_arched_2 =
{
  template = "Wall_hell_engraving_plain_1",
  map = "MAP02",

  prob = 15,
  theme = "hell",

  group = "gtd_wall_hell_engraving_2",

  height = 128,

  tex_ENGRAV6 = "ENGRAV7",
  tex_ENGRAV1 =
  {
    DECO1GRY = 1,
    ENGRAV1 = 1,
    ENGRAV2 = 1,
    ENGRAV3 = 1,
    ENGRAV4 = 1
  },

  bound_z2 = 128
}

PREFABS.Wall_hell_engraving_plain_2_diag =
{
  template = "Wall_hell_engraving_plain_1",
  map = "MAP20",

  group = "gtd_wall_hell_engraving_2",

  where = "diagonal",

  tex_ENGRAV6 = "ENGRAV7"
}

PREFABS.Wall_hell_engraving_arched_2_industrial =
{
  template = "Wall_hell_engraving_plain_1",
  map = "MAP02",

  prob = 15,
  theme = "!hell",

  group = "gtd_wall_hell_engraving_2",

  height = 128,

  tex_ENGRAV6 = "ENGRAV7",
  tex_ENGRAV1 =
  {
    DECO1GRY = 1,
    ENGRAV1 = 1,
    ENGRAV2 = 1,
    ENGRAV3 = 1,
    ENGRAV4 = 1
  },
  tex_SUPPORT3 = "SHAWN01E",

  bound_z2 = 128
}

--

PREFABS.Wall_hell_engraving_plain_3 =
{
  template = "Wall_hell_engraving_plain_1",

  group = "gtd_wall_hell_engraving_3",

  tex_ENGRAV6 = "ENGRAV8"
}

PREFABS.Wall_hell_engraving_arched_3 =
{
  template = "Wall_hell_engraving_plain_1",
  map = "MAP02",

  prob = 15,
  theme = "hell",

  group = "gtd_wall_hell_engraving_3",

  height = 128,

  tex_ENGRAV6 = "ENGRAV8",
  tex_ENGRAV1 =
  {
    DECO1GRY = 1,
    ENGRAV1 = 1,
    ENGRAV2 = 1,
    ENGRAV3 = 1,
    ENGRAV4 = 1
  },

  bound_z2 = 128
}

PREFABS.Wall_hell_engraving_plain_3_diag =
{
  template = "Wall_hell_engraving_plain_1",
  map = "MAP20",

  group = "gtd_wall_hell_engraving_3",

  tex_ENGRAV6 = "ENGRAV8",

  where = "diagonal"
}

PREFABS.Wall_hell_engraving_arched_3_industrial =
{
  template = "Wall_hell_engraving_plain_1",
  map = "MAP02",

  prob = 15,
  theme = "!hell",

  group = "gtd_wall_hell_engraving_3",

  height = 128,

  tex_ENGRAV6 = "ENGRAV8",
  tex_ENGRAV1 =
  {
    DECO1GRY = 1,
    ENGRAV1 = 1,
    ENGRAV2 = 1,
    ENGRAV3 = 1,
    ENGRAV4 = 1
  },
  tex_SUPPORT3 = "SHAWN01E",

  bound_z2 = 128
}

--

PREFABS.Wall_hell_engraving_dark =
{
  template = "Wall_hell_engraving_plain_1",
  map = "MAP03",

  height = 128,
  theme = "hell",

  bound_z2 = 128,

  group = "gtd_wall_hell_engraving_dark"
}

PREFABS.Wall_hell_engraving_dark_diag =
{
  template = "Wall_hell_engraving_plain_1",
  map = "MAP04",

  height = 128,
  theme = "hell",
  where = "diagonal",

  bound_z2 = 128,

  group = "gtd_wall_hell_engraving_dark"
}

PREFABS.Wall_hell_engraving_dark_industrial =
{
  template = "Wall_hell_engraving_plain_1",
  map = "MAP03",

  height = 128,
  theme = "!hell",

  bound_z2 = 128,

  tex_D64SUP03 =
  {
    LITE3 = 1,
    COMPRED = 4
  },

  group = "gtd_wall_hell_engraving_dark"
}

PREFABS.Wall_hell_engraving_dark_industrial_diag =
{
  template = "Wall_hell_engraving_plain_1",
  map = "MAP04",

  height = 128,
  theme = "!hell",
  where = "diagonal",

  bound_z2 = 128,

  tex_D64SUP03 =
  {
    LITE3 = 1,
    COMPRED = 4
  },

  group = "gtd_wall_hell_engraving_dark"
}

--

PREFABS.Wall_hell_engraving_arch =
{
  template = "Wall_hell_engraving_plain_1",
  map = "MAP05",

  height = 128,

  bound_z2 = 128,

  group = "gtd_wall_hell_engraving_arch"
}

PREFABS.Wall_hell_engraving_arch_triple =
{
  template = "Wall_hell_engraving_plain_1",
  map = "MAP06",

  prob = 25,

  height = 128,

  bound_z2 = 128,

  group = "gtd_wall_hell_engraving_arch"
}

PREFABS.Wall_hell_engraving_arch_diag =
{
  template = "Wall_hell_engraving_plain_1",
  map = "MAP07",

  height = 128,
  where = "diagonal",

  bound_z2 = 128,

  group = "gtd_wall_hell_engraving_arch"
}

--

PREFABS.Wall_hell_engraving_top_band =
{
  template = "Wall_hell_engraving_plain_1",
  map = "MAP10",

  height = 96,

  z_fit = {22,24 , 88,89},
  bound_z2 = 96,

  group = "gtd_wall_hell_engraving_top_band"
}

PREFABS.Wall_hell_engraving_top_band =
{
  template = "Wall_hell_engraving_plain_1",
  map = "MAP21",

  height = 96,
  where = "diagonal",

  z_fit = {22,24 , 88,89},
  bound_z2 = 96,

  group = "gtd_wall_hell_engraving_top_band"
}

--

PREFABS.Wall_cic_1 =
{
  file = "wall/gtd_wall_hell_engraving_set.wad",
  map = "MAP30",

  prob = 50,

  group = "gtd_wall_computers_in_catacombs",

  where = "edge",
  deep = 16,
  height = 96,

  bound_z1 = 0,
  bound_z2 = 96,

  z_fit = "top"
}

PREFABS.Wall_cic_2 =
{
  template = "Wall_cic_1",
  map = "MAP31"
}

PREFABS.Wall_cic_diag =
{
  template = "Wall_cic_1",
  map = "MAP32",

  where = "diagonal"
}
