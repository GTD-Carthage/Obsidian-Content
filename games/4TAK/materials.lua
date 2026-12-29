--------------------------------------------------------------------
--  4TAK MATERIALS
--------------------------------------------------------------------
--
--  4TAK has no separate flats: a material is a texture name for
--  both walls and planes.  The 'f' field is kept because the generator
--  uses it for floor/ceiling faces.
--
--  Limited starter set for three themes (Base, Industrial, City).
--  TODO: add the remaining units and the mission-pack / rerelease
--  texture sets (jail, mine, waste, palace, security, space, biggun).
--
--------------------------------------------------------------------

gui.import("legacy_materials")
gui.import("legacy_liquids")

TAK4.LIQUIDS =
{
  water = { mat = "tak4_water" },
  slime = { mat = "tak4_slime", light_add = 8 },
  lava  = { mat = "tak4_lava", light_add = 32 },
}

TAK4.MATERIALS =
{
  replace_all = true,

  -- special materials --
  _ERROR      = { t = "e1u1/metal1_1", f = "e1u1/floor3_1" },
  _DEFAULT    = { t = "e1u1/metal1_1", f = "e1u1/floor3_1" },
  _SKY        = { t = "e1u1/sky1",     f = "e1u1/sky1" },

  -- shared --
  METAL       = { t = "e1u1/metal1_1", f = "e1u1/floor3_1" },
  SUPPORT2    = { t = "e1u1/support1_1", f = "e1u1/ceil1_1" },
  SUPPORT3    = { t = "e2u1/support1_1", f = "e2u1/ceil1_3" },

  -- liquids --
  tak4_water    = { t = "e1u1/brwater", f = "e1u1/brwater" },
  tak4_slime    = { t = "e2u1/brlava",  f = "e2u1/brlava" },
  tak4_lava     = { t = "e2u1/brlava",  f = "e2u1/brlava" },

  -- railings / fences --
  tak4_fence_rail = { t = "e1u1/grate1_1", f = "e1u1/floor3_1", rail_h = 64 },

  -- base palette (e1u1 / e1u2) --
  tak4_base_wall1 = { t = "e1u1/metal1_1",  f = "e1u1/floor3_1" },
  tak4_base_wall2 = { t = "e1u1/metal2_1",  f = "e1u1/floor3_2" },
  tak4_base_wall3 = { t = "e1u1/metal3_1",  f = "e1u1/floor3_3" },
  tak4_base_comp  = { t = "e1u1/comp1_1",   f = "e1u1/ceil1_1" },
  tak4_base_trim  = { t = "e1u1/support1_1", f = "e1u1/ceil1_1" },
  tak4_base_light = { t = "e1u1/baselt_2",  f = "e1u1/ceil1_1" },
  tak4_base_floor = { t = "e1u1/floor3_1",  f = "e1u1/floor3_1" },
  tak4_base_ceil  = { t = "e1u1/ceil1_1",   f = "e1u1/ceil1_1" },
  tak4_base_grate = { t = "e1u1/grate1_1",  f = "e1u1/floor3_1" },
  tak4_base_door  = { t = "e1u1/doorswt1",  f = "e1u1/floor3_1" },
  tak4_base_sky   = { t = "e1u1/sky1",      f = "e1u1/sky1" },

  -- industrial palette (e2u1 / e2u2) --
  tak4_ind_wall1  = { t = "e2u1/basic1_1",  f = "e2u1/floor3_7" },
  tak4_ind_wall2  = { t = "e2u1/bigmet1_1", f = "e2u1/floor3_7" },
  tak4_ind_wall3  = { t = "e2u1/comp7_1",   f = "e2u1/ceil1_3" },
  tak4_ind_comp   = { t = "e2u1/compu1_2",  f = "e2u1/ceil1_3" },
  tak4_ind_trim   = { t = "e2u1/support1_1", f = "e2u1/ceil1_3" },
  tak4_ind_light  = { t = "e2u1/baselt_b",  f = "e2u1/ceil1_3" },
  tak4_ind_floor  = { t = "e2u1/floor3_7",  f = "e2u1/floor3_7" },
  tak4_ind_ceil   = { t = "e2u1/ceil1_3",   f = "e2u1/ceil1_3" },
  tak4_ind_grate  = { t = "e2u1/crush1_1",  f = "e2u1/floor3_7" },
  tak4_ind_door   = { t = "e2u1/doorbot",   f = "e2u1/floor3_7" },
  tak4_ind_sky    = { t = "e2u1/sky1",      f = "e2u1/sky1" },

  -- city palette (e3u1 / e3u2) --
  tak4_city_wall1 = { t = "e3u1/brick1_1",  f = "e3u1/floor2_2" },
  tak4_city_wall2 = { t = "e3u1/c_met5_1",  f = "e3u1/floor2_2" },
  tak4_city_wall3 = { t = "e3u1/patwall0_2", f = "e3u1/floor2_2" },
  tak4_city_comp  = { t = "e3u1/citycomp1", f = "e3u1/ceil1_13" },
  tak4_city_trim  = { t = "e3u1/support1_1", f = "e3u1/ceil1_13" },
  tak4_city_light = { t = "e3u1/citlit1_1", f = "e3u1/ceil1_13" },
  tak4_city_floor = { t = "e3u1/floor2_2",  f = "e3u1/floor2_2" },
  tak4_city_ceil  = { t = "e3u1/ceil1_13",  f = "e3u1/ceil1_13" },
  tak4_city_grate = { t = "e3u1/grate1_4",  f = "e3u1/floor2_2" },
  tak4_city_door  = { t = "e3u1/door2_2",   f = "e3u1/floor2_2" },
  tak4_city_sky   = { t = "e3u1/sky1",      f = "e3u1/sky1" },
}

-- The Oblige 4.28 4TAK material set gives us the full base-game
-- texture vocabulary.  Our tak4_* keys above stay available for the
-- hand-written themes.
table.merge(TAK4.MATERIALS, TAK4_LEGACY_MATERIALS)

-- Full paths avoid collisions between similarly named military, factory
-- and city textures in the legacy set. These surfaces do not emit light.
TAK4.FINISHES = {}
local function finishes(theme, unit, walls, decks, soffits, consoles)
  local palette = {}
  TAK4.FINISHES[theme] = palette
  for group,list in ipairs({walls,decks,soffits,consoles}) do
    palette[group] = {}
    for i,stem in ipairs(list) do
      local path = unit.."/"..stem
      local key = "tak4_finish_"..unit.."_"..stem
      TAK4.MATERIALS[key] = {t=path, f=path}
      palette[group][i] = key
    end
  end
end
finishes("q2base","e1u1",
  {"metal1_1","metal2_3","metal1_4","metal3_2","c_met5_2","metal2_2"},
  {"floor3_1","floor3_2","florr1_5","flat1_2"},
  {"metal1_8","grate1_4","grey1_3","grnx2_5"},
  {"comp1_1","comp3_2","comp5_1","comp2_3"})
finishes("q2industrial","e2u1",
  {"basic1_1","bigmet1_2","metal36_2","metal37_4","metal6_1","basic1_4"},
  {"floor3_7","florr1_1","plate5_2","flr1_3"},
  {"basic1_8","metal37_1","grnx2_5","metal3_2"},
  {"comp7_1","comp8_1","comp9_2","compu1_2"})
finishes("q2city","e3u1",
  {"brick1_1","c_met5_2","brick1_2","c_met7_2","metal4_1","patwall0_2"},
  {"floor2_2","floor2_6","florr2_5","floor2_8"},
  {"metal3_3","grate1_4","grnx2_5","metal1_2"},
  {"c_met51a","c_met51b","c_met51c","c_met5_1"})

TAK4.LIQUIDS = TAK4_LEGACY_LIQUIDS

for _, L in pairs(TAK4.LIQUIDS) do
  if L.light and not L.light_add then L.light_add = L.light end
end
