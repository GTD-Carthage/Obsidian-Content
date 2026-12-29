------------------------------------------------------------------------
--  4TAK  :  SKY / AMBIENCE / MUSIC
------------------------------------------------------------------------
--
--  // Obsidian //
--
--  Sky
--    Outdoor ceilings use the _SKY material, which the 4TAK map writer
--    marks SURF_SKY.  At begin_level we point _SKY at the theme's real
--    baseq2 sky texture (e1u1/sky1, e2u1/sky1, e3u1/sky1) and add the
--    worldspawn "sky" key selecting the matching env/<name>_ skybox,
--    which the 4TAK DLL reads into CS_SKY.
--
--  Ambience
--    target_speaker entities with looping sounds that ship in baseq2.
--    The 4TAK DLL reads "noise", "volume" and "attenuation" and treats
--    spawnflags 1 as "looped-on", so the sound starts without a trigger.
--    Speakers are placed from the monster spots (already carved out of
--    solid space) with a small per-room-type chance.
--
--  Music
--    The 4TAK DLL reads the worldspawn "music" key into CS_CDTRACK.
--    The rerelease client resolves these as music/ paths, so we write
--    the rerelease track filenames.  The tracks are a client-side asset
--    and are not required for the map to compile or play.
--
------------------------------------------------------------------------

AMBIENCE_Q2 = {}

-- Small chance per room, by room environment.  Hallways are common, so
-- they get a lower chance to keep the map from turning into a chorus.
AMBIENCE_Q2.chance =
{
  building = 30,
  hallway  = 12,
  cave     = 40,
  outdoor  = 45,
  park     = 45,
  liquid   = 50,
}

-- Looping sounds that exist in a stock baseq2 (sound/<name>.wav).
AMBIENCE_Q2.sounds =
{
  building = { "world/comp_hum1", "world/l_hum1", "world/mach1", "world/steam1" },
  hallway  = { "world/comp_hum2", "world/airhiss1", "world/fan1" },
  cave     = { "world/drip_amb", "world/water1", "world/wind2" },
  outdoor  = { "world/wind2", "world/airhiss2" },
  park     = { "world/wind2", "world/drip_amb" },
  liquid   = { "world/water1", "world/bubbl4" },
}


-- Called from the begin_level hook: choose the theme sky and music and
-- send the worldspawn keys before any brushes are made.
function AmbienceTAK4_begin_level(mod, LEVEL)
  local theme = LEVEL.theme or THEME or {}

  -- sky material (_SKY is looked up when each sky brush is created)
  local sky_tex = theme.sky or "e1u1/sky1"

  GAME.MATERIALS._SKY = { t = sky_tex, f = sky_tex }

  -- worldspawn "sky" = env map name (the DLL defaults to unit1_)
  local sky_env = theme.skybox or "unit1_"

  gui.property("sky", sky_env)

  -- worldspawn "music" = rerelease music path
  local tracks = theme.music

  if tracks and #tracks > 0 then
    gui.property("music", rand.pick(tracks))
  end

  gui.printf("4TAK: sky material %s, skybox %s\n", sky_tex, sky_env)
end


-- Called from Render_determine_spots for every walkable floor area.
-- 'spots' are monster spots: rectangles already cleared of walls and
-- other solid geometry, so a speaker placed there cannot start in solid.
function AmbienceTAK4_from_spots(LEVEL, R, A, spots)
  if not LEVEL or not R or not spots or #spots == 0 then return end
  if R.tak4_ambience then return end

  local env = R:get_env()

  if A and A.mode == "liquid" then
    env = "liquid"
  end

  local chance = AMBIENCE_Q2.chance[env] or AMBIENCE_Q2.chance.building
  local factor = tonumber(PARAM.tak4_ambience_factor) or 1.0
  chance = math.min(100, chance * factor)

  if not rand.odds(chance) then return end

  local spot = rand.pick(spots)

  local x = (spot.x1 + spot.x2) / 2
  local y = (spot.y1 + spot.y2) / 2
  local z = spot.z1 + 8

  -- the speaker is an 8 unit box: don't bury it in a low ceiling
  if z + 8 > spot.z2 then return end

  local sounds = AMBIENCE_Q2.sounds[env] or AMBIENCE_Q2.sounds.building

  local noise = rand.pick(sounds)

  -- ambient attenuation (3).  One outdoor loop per level plays with no
  -- attenuation at all so wind carries across the whole map.
  local atten = 3

  if (env == "outdoor" or env == "park") and not LEVEL.tak4_ambient_no_atten then
    LEVEL.tak4_ambient_no_atten = true
    atten = -1
  end

  Trans.entity("target_speaker", x, y, z,
  {
    noise       = noise,
    spawnflags  = 1,  -- looped-on
    attenuation = atten,
    volume      = 1,
  })

  R.tak4_ambience = true

  LEVEL.tak4_ambience_count = (LEVEL.tak4_ambience_count or 0) + 1
end


-- Called from the end_level hook, after the rooms are built.
function AmbienceTAK4_end_level(mod, LEVEL)
  gui.printf("4TAK: ambience speakers placed: %d\n", LEVEL.tak4_ambience_count or 0)
end
