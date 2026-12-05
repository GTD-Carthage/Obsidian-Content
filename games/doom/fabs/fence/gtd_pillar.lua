-- pillar do a pretty good job

PREFABS.Fence_pillar_hell =
{
  file = "fence/gtd_pillar.wad",
  map = "MAP01",

  kind = "pillar",
  where  = "point",
  theme = "!tech",

  prob = 50,
  size = 16,

  height = 2,

  bound_z1 = 0
}

PREFABS.Fence_pillar_tech =
{
  template = "Fence_pillar_hell",
  map = "MAP02",

  theme = "tech"
}

PREFABS.Fence_pillar_all =
{
  template = "Fence_pillar_hell",
  map = "MAP03",

  theme = "any"
}
