PREFABS.Item_gtd_secret_version_of_armaetus_waterfountain =
{
  file = "item/gtd_secret_armaetus_waterfountain.wad",
  map = "MAP01",
  where = "seeds",

  liquid = true,

  prob  = 50,

  theme = "!tech",

  key = "secret",

  seed_w = 2,
  seed_h = 2,

  height = 128,

  deep = 16,

  x_fit = "frame",
  y_fit = "top",

  sound = "Water_Streaming",
}

PREFABS.Item_gtd_secret_version_of_armaetus_impaled_guys =
{
  file = "item/gtd_secret_armaetus_waterfountain.wad",
  map = "MAP02",
  where = "seeds",

  theme = "hell",
  prob = 400,

  key = "secret",

  seed_w = 3,
  seed_h = 1,

  height = 136,

  deep = 16,

  bound_z1 = 0,
  bound_z2 = 136,

  x_fit = "frame",
  y_fit = "top"
}

PREFABS.Item_gtd_secret_version_of_hell_lavafalls =
{
  template = "Item_gtd_secret_version_of_armaetus_impaled_guys",
  map = "MAP03",

  prob = 175,

  seed_w = 2,

  height = 128,

  bound_z2 = 128
}

PREFABS.Item_gtd_secret_version_of_hell_alcove_furnace =
{
  template = "Item_gtd_secret_version_of_armaetus_impaled_guys",
  map = "MAP04",

  prob = 50,

  seed_w = 2,
  seed_h = 2,

  height = 128,

  bound_z2 = 128
}
