--
-- Waterfall for caves
--

PREFABS.Picture_wolf_1 =
{
  file   = "decor/craneo_pic_wolf_stuff.wad",
  map    = "MAP01",

  prob   = 5000,
  env    = "building",

 secret_level_only = true,

  where  = "seeds",

  seed_w = 2,
  seed_h = 1,

  over = 16,

  x_fit = "frame",
  y_fit = "top",
}

PREFABS.Picture_wolf_2 =
{
  template = "Picture_wolf_1",
  map = "MAP02"
}

PREFABS.Picture_wolf_3 =
{
  template = "Picture_wolf_1",
  map = "MAP03"
}

PREFABS.Picture_wolf_4 =
{
  template = "Picture_wolf_1",
  map = "MAP04"
}
