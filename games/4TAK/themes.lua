--------------------------------------------------------------------
--  4TAK THEMES
--------------------------------------------------------------------
--
--  Three level themes: Base (q2base), Industrial (q2industrial),
--  City (q2city).
--
--  The material palettes are harvested from the original Oblige 4.28
--  4TAK theme set (Base_generic, Cave_generic, Outdoors_generic),
--  then extended with the full 4.28 material vocabulary.
--
--  Each level theme provides:
--    * a liquid mix, fence / cage / beam / stair materials and steps
--    * wall groups matching the themed wall fabs
--    * window / fence groups matching the themed window / fence fabs
--    * a lighting mood (light_group), height bias and style bias
--    * room themes for building / hallway / outdoor / cave / park
--
--------------------------------------------------------------------

TAK4_THEMES = {}

local function tak4_theme(palette)
  return
  {
    liquids = palette.liquids or
    {
      water = 60,
      mud   = 10,
      slime = 20,
      lava  = 10,
    },

    facades   = palette.walls,
    fences    = palette.fences,
    cage_mats = palette.cages,

    -- 4TAK uses sky textures on surfaces instead of skybox fabs
    skyboxes = {},

    -- real baseq2 sky texture, the matching env/<name>_ skybox and the
    -- rerelease music tracks (music/trackNN.ogg) used by this theme
    sky    = palette.sky,
    skybox = palette.skybox,
    music  = palette.music,

    wall_groups = palette.groups or
    {
      PLAIN = 100,
    },

    outdoor_wall_groups = palette.outdoor_groups or palette.groups,

    window_groups = palette.windows or
    {
      square = 100,
    },

    fence_groups = palette.fence_groups or
    {
      PLAIN = 100,
    },

    fence_posts = palette.fence_posts or
    {
      TAK4_Fence_Post = 100,
    },

    scenic_fences = palette.scenic_fences or
    {
      tak4_fence_rail = 100,
    },

    beam_groups = palette.beam_groups or
    {
      PLAIN = 100,
    },

    stair_wall_groups = palette.stair_walls or
    {
      wall_stair_1 = 1,
    },

    floor_sinks   = palette.floor_sinks or { PLAIN = 0.01 },
    ceiling_sinks = palette.ceiling_sinks or { PLAIN = 0.01 },

    narrow_halls =
    {
      vent      = 50,
      mineshaft = 50,
    },

    wide_halls =
    {
      deuce = 50,
      metro = 50,
    },

    keys =
    {
      k_red    = 50,
      k_blue   = 50,
      k_yellow = 50,
    },

    barrels =
    {
      barrel = 50,
    },

    steps_mat = palette.steps,

    ceil_light_prob = palette.ceil_light_prob or 50,

    -- fields supported by the core scripts (optional, nil is fine)
    light_group      = palette.light_group,
    max_room_themes  = palette.max_room_themes,
    room_height_bias = palette.height_bias,

    outdoor_chance = palette.outdoor_chance,
    park_chance    = palette.park_chance,
    cave_bias      = palette.cave_bias,

    park_decor    = palette.park_decor,
    cave_torches  = palette.cave_torches,

    monster_prefs = palette.monster_prefs,
    style_list    = palette.style_list,

    generic_connectors =
    {
      joiners = { "TAK4_Joiner_1x1" },
      doors   = { "TAK4_Door_1" },
    },
  }
end

TAK4.THEMES =
{
  ------------------------------------------------------------------
  -- BASE : Strogg military installation.  Cold metal, white panels,
  -- blue lighting, slime in the lower levels.
  ------------------------------------------------------------------

  q2base = tak4_theme(
  {
    liquids = { water = 65, mud = 5, slime = 20, lava = 10 },

    sky    = "e1u1/sky1",
    skybox = "unit1_",
    music  = { "music/track02.ogg", "music/track03.ogg", "music/track04.ogg" },

    walls  = { METAL1_1 = 70, METAL2_3 = 55, METAL14_1 = 35,
               WSLT1_1 = 35, SUPPORT1_3 = 25, COMP1_1 = 20 },
    fences = { GRATE1_1 = 60, GRATE1_2 = 30, METAL1_1 = 20 },
    cages  = { GRATE1_1 = 60, METAL2_3 = 40 },
    steps  = "SUPPORT1_3",

    groups  = { BASE = 100, BASE_TECH = 60, BASE_HANGAR = 30, PLAIN = 15 },
    windows = { square = 50, tall = 25, barred = 25 },

    light_group = { white = 1, blue = 1 },

    max_room_themes = 2,
    height_bias     = { tall = 2, normal = 1, short = 0.5 },

    -- guarantee some open-air courtyards and caverns in a base map
    outdoor_chance = 100,
    park_chance    = 25,

    park_decor = { light = 50 },

    ceil_light_prob = 55,

    style_list =
    {
      outdoors          = { few=80, some=20 },
      big_rooms         = { none=10, few=35, some=35, heaps=20 },
      big_outdoor_rooms = { none=5, few=25, some=50, heaps=20 },
      hallways          = { few=45, some=35, heaps=20 },
      windows           = { few=20, some=60, heaps=30 },
      liquids           = { none=10, few=30, some=35, heaps=25 },
      steepness         = { few=20, some=60, heaps=20 },
      cages             = { none=10, few=30, some=40, heaps=20 },
      teleporters       = { none=10, few=40, some=40, heaps=10 },
    },

    monster_prefs =
    {
      soldier         = 1.5,
      shotgun_soldier = 1.4,
      infantry        = 1.25,
      flyer           = 1.2,
      medic           = 0.8,
      mutant          = 0.75,
      tank            = 0.5,
      gladiator       = 0.5,
    },
  }),

  ------------------------------------------------------------------
  -- INDUSTRIAL : refineries, mines and warehouses.  Rust, grime,
  -- orange lighting, toxic liquids and lots of caverns.
  ------------------------------------------------------------------

  q2industrial = tak4_theme(
  {
    liquids = { water = 25, mud = 20, slime = 40, lava = 15 },

    sky    = "e2u1/sky1",
    skybox = "unit2_",
    music  = { "music/track05.ogg", "music/track06.ogg", "music/track07.ogg" },

    walls  = { BIGMET1_1 = 70, BMETAL11_1 = 50, METAL37_1 = 35,
               PLATE5_2 = 30, COMPU1_2 = 25, METAL36_1 = 20,
               CRUSH1_1 = 15 },
    fences = { GRATE1_4 = 50, CRUSH1_1 = 30, METAL37_1 = 20 },
    cages  = { GRATE1_4 = 60, BIGMET1_1 = 40 },
    steps  = "PLATE5_2",

    groups  = { INDUSTRIAL = 100, IND_PIPE = 60, IND_STORAGE = 30, PLAIN = 15 },
    windows = { square = 40, grate = 40, barred = 20 },

    light_group = { orange = 1, yellow = 1 },

    max_room_themes = 2,
    height_bias     = { tall = 1, normal = 1.5, short = 1 },

    -- exterior yards and mines below the refinery
    outdoor_chance = 70,
    cave_bias = 1.0,
    park_chance = 15,

    park_decor = { light = 40 },

    ceil_light_prob = 45,

    style_list =
    {
      outdoors          = { none=15, few=35, some=40, heaps=10 },
      caves             = { none=5, few=20, some=35, heaps=25 },
      parks             = { none=20, few=40, some=30, heaps=5 },
      big_rooms         = { none=10, few=30, some=40, heaps=20 },
      big_outdoor_rooms = { none=15, few=30, some=40, heaps=10 },
      hallways          = { few=35, some=40, heaps=25 },
      windows           = { few=25, some=55, heaps=20 },
      liquids           = { few=20, some=40, heaps=40 },
      steepness         = { few=25, some=55, heaps=15 },
      cages             = { none=5, few=25, some=45, heaps=25 },
      traps             = { few=25, some=50, heaps=20 },
    },

    monster_prefs =
    {
      gunner     = 1.4,
      berserker  = 1.3,
      technician = 1.25,
      mutant     = 1.2,
      tank       = 0.75,
      icarus     = 0.8,
      medic      = 0.9,
    },
  }),

  ------------------------------------------------------------------
  -- CITY : Strogg-occupied city.  Brick and concrete, warm street
  -- lighting, canals and parks, many outdoor rooms.
  ------------------------------------------------------------------

  q2city = tak4_theme(
  {
    liquids = { water = 80, mud = 10, slime = 5, lava = 5 },

    sky    = "e3u1/sky1",
    skybox = "unit3_",
    music  = { "music/track08.ogg", "music/track09.ogg", "music/track10.ogg" },

    walls  = { BRICK1_1 = 65, DARKMET1_1 = 45, GEOWAL_02 = 35,
               BIGRED1_1 = 25, CITYCOMP1 = 25, SUPPORT1_1 = 20,
               WINDOW4_1 = 15 },
    fences = { DARKMET1_1 = 50, DARKMET1_2 = 30, BRICK1_1 = 20 },
    cages  = { DARKMET2_1 = 60, CITYCOMP1 = 40 },
    steps  = "DARKMET1_1",

    groups  = { CITY = 100, CITY_BRICK = 60, CITY_OFFICE = 40, PLAIN = 10 },
    windows = { square = 40, tall = 30, city = 30 },

    light_group = { beige = 1, orange = 1, yellow = 1 },

    max_room_themes = 3,
    height_bias     = { tall = 1.5, normal = 1, short = 1 },

    -- streets and plazas, with the odd sewer
    outdoor_chance = 100,
    park_chance    = 100,
    cave_bias      = 0.4,

    park_decor = { light = 60 },

    ceil_light_prob = 40,

    style_list =
    {
      outdoors          = { few=10, some=50, heaps=35 },
      caves             = { none=25, few=35, some=25, heaps=5 },
      parks             = { few=20, some=50, heaps=30 },
      big_rooms         = { none=25, few=40, some=25, heaps=10 },
      big_outdoor_rooms = { none=5, few=20, some=50, heaps=25 },
      hallways          = { few=50, some=40, heaps=10 },
      windows           = { few=10, some=50, heaps=40 },
      liquids           = { none=20, few=40, some=30, heaps=10 },
      steepness         = { few=35, some=50, heaps=15 },
      fences            = { none=10, few=30, some=45, heaps=15 },
    },

    monster_prefs =
    {
      shotgun_soldier = 1.3,
      infantry        = 1.3,
      flyer           = 1.2,
      gunner          = 1.1,
      iron_maiden     = 1.1,
      brain           = 0.8,
      widow           = 0.5,
    },
  }),
}

--------------------------------------------------------------------
--  Room themes
--
--  Names must start with the level theme name (or "any_").
--
--  Building themes are limited per level by "max_room_themes"; the
--  keep_prob value controls how often neighbouring rooms switch to
--  another theme.  Hallway themes with a "group" match the hallway
--  kinds in narrow_halls / wide_halls.
--------------------------------------------------------------------

TAK4.ROOM_THEMES =
{
  ------------------------------------------------------------------
  -- BASE rooms
  ------------------------------------------------------------------

  q2base_building =
  {
    env   = "building",
    prob  = 70,
    keep_prob = 70,

    walls    = { METAL1_1 = 40, WSLT1_1 = 30, METAL2_3 = 25, COMP1_1 = 15 },
    floors   = { FLOOR3_1 = 40, METAL1_8 = 20, FLAT1_2 = 15 },
    ceilings = { CEIL1_1 = 40, GRATE1_4 = 20, GRNX2_5 = 10 },
  },

  q2base_labs =
  {
    env   = "building",
    prob  = 45,
    keep_prob = 50,

    -- WINCOMP3_7 has window contents; reserve it for complete glass brushes.
    walls    = { WSLT1_1 = 45, METAL1_1 = 25, METAL14_1 = 20, COMP1_1 = 15 },
    floors   = { FLAT1_2 = 35, FLOOR3_2 = 20, METAL1_8 = 15 },
    ceilings = { CEIL1_1 = 50, BASIC1_8 = 20 },

    light_adjusts = { 0, 16 },
  },

  q2base_hangar =
  {
    env   = "building",
    prob  = 35,
    keep_prob = 40,

    walls    = { METAL2_3 = 40, METAL14_1 = 30, SUPPORT1_3 = 25 },
    floors   = { METAL1_8 = 35, FLOOR3_1 = 25, WTROOF1_5 = 15 },
    ceilings = { GRNX2_5 = 35, WGRATE1_4 = 25, CEIL1_1 = 20 },

    light_adjusts = { -16, 0 },
  },

  q2base_hallway =
  {
    env   = "hallway",
    prob  = 60,

    walls    = { METAL1_1 = 50, SUPPORT1_3 = 30 },
    floors   = { FLOOR3_1 = 50 },
    ceilings = { CEIL1_1 = 50 },
  },

  q2base_hallway_vent =
  {
    env   = "hallway",
    group = "vent",
    prob  = 50,

    walls    = { SUPPORT1_3 = 50, METAL1_8 = 30 },
    floors   = { METAL1_8 = 50 },
    ceilings = { GRATE1_4 = 50 },
  },

  q2base_hallway_mineshaft =
  {
    env   = "hallway",
    group = "mineshaft",
    prob  = 50,

    walls    = { ROCKS22_1 = 50, METAL1_8 = 30 },
    floors   = { FLOOR3_2 = 50 },
    ceilings = { CEIL1_1 = 50 },
  },

  q2base_hallway_deuce =
  {
    env   = "hallway",
    group = "deuce",
    prob  = 50,

    walls    = { METAL2_3 = 50, COMP1_1 = 30 },
    floors   = { FLOOR3_1 = 50 },
    ceilings = { CEIL1_1 = 50 },
  },

  q2base_hallway_metro =
  {
    env   = "hallway",
    group = "metro",
    prob  = 50,

    walls    = { METAL14_1 = 50, WSLT1_1 = 30 },
    floors   = { METAL1_8 = 50 },
    ceilings = { BASIC1_8 = 50 },
  },

  q2base_outdoor =
  {
    env   = "outdoor",
    prob  = 55,

    walls    = { METAL2_3 = 40, METAL14_1 = 30, SUPPORT1_3 = 20 },
    floors   = { FLOOR3_1 = 40, FLOOR3_2 = 20 },
    ceilings = { _SKY = 50 },

    naturals = { ROCKS19_1 = 40, ROCKS22_1 = 25, GRASS1_4 = 15 },
  },

  q2base_outdoor_court =
  {
    env   = "outdoor",
    prob  = 35,

    walls    = { WSLT1_1 = 40, METAL1_1 = 30, METAL14_1 = 15 },
    floors   = { FLAT1_2 = 35, FLOOR3_1 = 25 },
    ceilings = { _SKY = 50 },

    naturals = { GRASS1_4 = 40, ROCKS19_1 = 25, ROCK1_1 = 15 },
  },

  q2base_cave =
  {
    env   = "cave",
    prob  = 40,

    walls    = { ROCK1_1 = 50, ROCK25_1 = 30, ROCKS24_2 = 20 },
    floors   = { ROCK0_1 = 50, ROCKS21_1 = 30 },
    ceilings = { ROCK1_1 = 50, ROCK25_1 = 25 },

    naturals = { ROCK1_1 = 50, ROCK0_1 = 20, ROCK25_1 = 30 },
  },

  q2base_cave_cavern =
  {
    env   = "cave",
    prob  = 25,

    walls    = { ROCK25_1 = 45, ROCKS24_2 = 30, ROCK1_1 = 20 },
    floors   = { ROCKS22_1 = 40, ROCK0_1 = 30 },
    ceilings = { ROCK25_1 = 45, ROCKS24_2 = 25 },

    naturals = { ROCK25_1 = 40, ROCKS24_2 = 30, ROCKS21_1 = 20 },
  },

  q2base_park =
  {
    env   = "park",
    prob  = 25,

    walls    = { METAL2_3 = 50, METAL14_1 = 30 },
    floors   = { GRASS1_4 = 50, FLOOR3_1 = 25 },
    ceilings = { _SKY = 50 },

    naturals = { GRASS1_4 = 50, ROCKS19_1 = 20, ROCK1_1 = 20 },
  },

  ------------------------------------------------------------------
  -- INDUSTRIAL rooms
  ------------------------------------------------------------------

  q2industrial_building =
  {
    env   = "building",
    prob  = 60,
    keep_prob = 65,

    walls    = { BIGMET1_1 = 40, BMETAL11_1 = 30, SUPPORT1_1 = 20 },
    floors   = { FLOOR3_7 = 40, FLORR1_1 = 20, METAL3_3 = 15 },
    ceilings = { CEIL1_13 = 40, GRATE1_4 = 20, METAL37_1 = 15 },
  },

  q2industrial_refinery =
  {
    env   = "building",
    prob  = 45,
    keep_prob = 50,

    walls    = { PLATE5_2 = 40, COMPU1_2 = 25, METAL36_1 = 20, CRUSH1_1 = 15 },
    floors   = { FLORR2_5 = 35, FLOOR3_7 = 25, METAL3_3 = 15 },
    ceilings = { CEIL1_13 = 35, WGRATE1_4 = 20 },

    light_adjusts = { -16, 0, 16 },
  },

  q2industrial_warehouse =
  {
    env   = "building",
    prob  = 40,
    keep_prob = 40,

    walls    = { BIGMET1_1 = 45, METAL36_1 = 30, PLATE5_2 = 15 },
    floors   = { FLORR1_1 = 35, FLOOR3_7 = 25 },
    ceilings = { METAL37_1 = 35, CEIL1_13 = 25, WGRATE1_4 = 15 },

    light_adjusts = { -16, 0 },
  },

  q2industrial_hallway =
  {
    env   = "hallway",
    prob  = 60,

    walls    = { BIGMET1_1 = 50, SUPPORT1_1 = 30 },
    floors   = { FLOOR3_7 = 50 },
    ceilings = { CEIL1_13 = 50 },
  },

  q2industrial_hallway_vent =
  {
    env   = "hallway",
    group = "vent",
    prob  = 50,

    walls    = { BMETAL11_1 = 50, METAL37_1 = 30 },
    floors   = { FLOOR3_7 = 50 },
    ceilings = { GRATE1_4 = 50 },
  },

  q2industrial_hallway_mineshaft =
  {
    env   = "hallway",
    group = "mineshaft",
    prob  = 50,

    walls    = { MINE05_1 = 50, ROCK1_1 = 30 },
    floors   = { ROCK0_1 = 50 },
    ceilings = { MINE06_3 = 50 },
  },

  q2industrial_hallway_deuce =
  {
    env   = "hallway",
    group = "deuce",
    prob  = 50,

    walls    = { PLATE5_2 = 50, BIGMET1_1 = 30 },
    floors   = { FLORR2_5 = 50 },
    ceilings = { CEIL1_13 = 50 },
  },

  q2industrial_hallway_metro =
  {
    env   = "hallway",
    group = "metro",
    prob  = 50,

    walls    = { COMPU1_2 = 50, BIGMET1_1 = 30 },
    floors   = { FLOOR3_7 = 50 },
    ceilings = { CEIL1_13 = 50 },
  },

  q2industrial_outdoor =
  {
    env   = "outdoor",
    prob  = 45,

    walls    = { BIGMET1_1 = 40, METAL36_1 = 30, TWALL5_1 = 15 },
    floors   = { FLOOR3_7 = 40, FLORR1_1 = 25 },
    ceilings = { _SKY = 50 },

    naturals = { ROCK1_1 = 40, ROCKS24_2 = 25, GRASS1_4 = 10 },
  },

  q2industrial_outdoor_yard =
  {
    env   = "outdoor",
    prob  = 30,

    walls    = { PLATE5_2 = 40, BMETAL11_1 = 30, TWALL5_1 = 20 },
    floors   = { FLORR2_5 = 35, FLOOR3_7 = 25 },
    ceilings = { _SKY = 50 },

    naturals = { ROCK1_1 = 30, GRASS1_4 = 20, ROCKS19_1 = 20 },
  },

  q2industrial_cave =
  {
    env   = "cave",
    prob  = 35,

    walls    = { ROCK1_1 = 45, MINE05_1 = 30, ROCK25_1 = 20 },
    floors   = { ROCK0_1 = 45, MINE06_3 = 25 },
    ceilings = { ROCK1_1 = 45, MINE05_1 = 25 },

    naturals = { ROCK1_1 = 45, ROCK0_1 = 25, ROCK25_1 = 20 },
  },

  q2industrial_cave_mine =
  {
    env   = "cave",
    prob  = 25,

    walls    = { MINE05_1 = 45, MINE06_3 = 30, ROCK25_1 = 15 },
    floors   = { MINE06_3 = 40, ROCK0_1 = 30 },
    ceilings = { MINE05_1 = 45, ROCK25_1 = 20 },

    naturals = { MINE05_1 = 35, ROCK1_1 = 30, ROCK25_1 = 20 },
  },

  q2industrial_park =
  {
    env   = "park",
    prob  = 20,

    walls    = { BIGMET1_1 = 50, TWALL5_1 = 30 },
    floors   = { GRASS1_4 = 45, FLOOR3_7 = 25 },
    ceilings = { _SKY = 50 },

    naturals = { GRASS1_4 = 45, ROCKS19_1 = 20, ROCK1_1 = 20 },
  },

  ------------------------------------------------------------------
  -- CITY rooms
  ------------------------------------------------------------------

  q2city_building =
  {
    env   = "building",
    prob  = 55,
    keep_prob = 65,

    walls    = { BRICK1_1 = 40, CITYCOMP1 = 25, DARKMET1_1 = 20 },
    floors   = { FLOOR2_2 = 40, DFLOOR1_1 = 20 },
    ceilings = { CEIL1_14 = 40, CEIL1_14 = 20 },
  },

  q2city_office =
  {
    env   = "building",
    prob  = 40,
    keep_prob = 50,

    walls    = { CITYCOMP1 = 40, WINDOW4_1 = 25, DARKMET1_1 = 20 },
    floors   = { DFLOOR1_1 = 35, FLOOR2_2 = 25 },
    ceilings = { CEIL1_14 = 45, CEIL1_24 = 20 },

    light_adjusts = { 0, 16 },
  },

  q2city_apartment =
  {
    env   = "building",
    prob  = 35,
    keep_prob = 40,

    walls    = { BRICK1_1 = 45, GEOWAL_02 = 25, BIGRED1_1 = 15 },
    floors   = { DFLOOR2_1 = 35, FLOOR2_2 = 25 },
    ceilings = { CEIL1_14 = 35, CEIL1_14 = 20 },

    light_adjusts = { -16, 0 },
  },

  q2city_hallway =
  {
    env   = "hallway",
    prob  = 55,

    walls    = { BRICK1_1 = 50, DARKMET1_1 = 30 },
    floors   = { FLOOR2_2 = 50 },
    ceilings = { CEIL1_14 = 50 },
  },

  q2city_hallway_vent =
  {
    env   = "hallway",
    group = "vent",
    prob  = 50,

    walls    = { DARKMET1_1 = 50, CITYCOMP1 = 30 },
    floors   = { DFLOOR1_1 = 50 },
    ceilings = { CEIL1_24 = 50 },
  },

  q2city_hallway_mineshaft =
  {
    env   = "hallway",
    group = "mineshaft",
    prob  = 50,

    walls    = { ROCK1_1 = 50, MINE05_1 = 30 },
    floors   = { ROCK0_1 = 50 },
    ceilings = { ROCK25_1 = 50 },
  },

  q2city_hallway_deuce =
  {
    env   = "hallway",
    group = "deuce",
    prob  = 50,

    walls    = { BRICK1_1 = 50, CITYCOMP1 = 30 },
    floors   = { FLOOR2_2 = 50 },
    ceilings = { CEIL1_14 = 50 },
  },

  q2city_hallway_metro =
  {
    env   = "hallway",
    group = "metro",
    prob  = 50,

    walls    = { DARKMET1_1 = 50, CITYCOMP1 = 30 },
    floors   = { DFLOOR1_1 = 50 },
    ceilings = { CEIL1_14 = 50 },
  },

  q2city_outdoor =
  {
    env   = "outdoor",
    prob  = 60,

    walls    = { BRICK1_1 = 40, DARKMET1_1 = 30, BIGRED1_1 = 20 },
    floors   = { FLOOR2_2 = 40, DFLOOR2_1 = 20 },
    ceilings = { _SKY = 50 },

    naturals = { GRASS1_2 = 40, ROCKS19_1 = 25, ROCK1_1 = 15 },
  },

  q2city_outdoor_street =
  {
    env   = "outdoor",
    prob  = 40,

    walls    = { DARKMET1_1 = 40, BRICK1_1 = 30, CITYCOMP1 = 20 },
    floors   = { DFLOOR1_1 = 40, FLOOR2_2 = 25 },
    ceilings = { _SKY = 50 },

    naturals = { ROCKS19_1 = 35, GRASS1_2 = 25, ROCK1_1 = 15 },
  },

  q2city_outdoor_plaza =
  {
    env   = "outdoor",
    prob  = 30,

    walls    = { BIGRED1_1 = 35, BRICK1_1 = 30, WINDOW4_1 = 15 },
    floors   = { DFLOOR2_1 = 40, FLOOR2_2 = 25 },
    ceilings = { _SKY = 50 },

    naturals = { GRASS1_2 = 45, ROCKS19_1 = 20, ROCK1_1 = 10 },
  },

  q2city_cave =
  {
    env   = "cave",
    prob  = 20,

    walls    = { ROCK1_1 = 50, ROCK25_1 = 30 },
    floors   = { ROCK0_1 = 50, ROCKS21_1 = 25 },
    ceilings = { ROCK1_1 = 50, ROCK25_1 = 25 },

    naturals = { ROCK1_1 = 45, ROCK25_1 = 30, ROCK0_1 = 20 },
  },

  q2city_cave_sewer =
  {
    env   = "cave",
    prob  = 25,

    walls    = { BRICK1_1 = 40, TUNL1_5 = 30, ROCK1_1 = 20 },
    floors   = { FLORR1_4 = 40, ROCK0_1 = 25 },
    ceilings = { CEIL1_14 = 35, ROCK25_1 = 25 },

    naturals = { ROCK1_1 = 40, ROCK0_1 = 25, ROCKS21_1 = 20 },
  },

  q2city_park =
  {
    env   = "park",
    prob  = 35,

    walls    = { BRICK1_1 = 50, DARKMET1_1 = 30 },
    floors   = { GRASS1_2 = 50, FLOOR2_2 = 20 },
    ceilings = { _SKY = 50 },

    naturals = { GRASS1_2 = 50, ROCKS19_1 = 20, ROCK1_1 = 15 },
  },

  q2city_park_plaza =
  {
    env   = "park",
    prob  = 25,

    walls    = { BIGRED1_1 = 45, BRICK1_1 = 30 },
    floors   = { DFLOOR2_1 = 40, GRASS1_2 = 25 },
    ceilings = { _SKY = 50 },

    naturals = { GRASS1_2 = 40, ROCKS19_1 = 20, ROCK1_1 = 10 },
  },
}

-- natural wall materials for outdoor zones, if a room theme did not
-- define its own set
for _, info in pairs(TAK4.ROOM_THEMES) do
  if not info.naturals then
    info.naturals = { ROCK1_1 = 40, ROCKS24_2 = 25, GRASS1_4 = 15 }
  end
end

--------------------------------------------------------------------

OB_THEMES["q2base"] =
{
  label = _("Base"),
  game = "4TAK",
  priority = 50,
  -- TODO: dedicated 4TAK name class
  name_class = "TECH",
  mixed_prob = 90,
}

OB_THEMES["q2industrial"] =
{
  label = _("Industrial"),
  game = "4TAK",
  priority = 40,
  -- TODO: dedicated 4TAK name class
  name_class = "URBAN",
  mixed_prob = 70,
}

OB_THEMES["q2city"] =
{
  label = _("City"),
  game = "4TAK",
  priority = 30,
  -- TODO: dedicated 4TAK name class
  name_class = "URBAN",
  mixed_prob = 50,
}



