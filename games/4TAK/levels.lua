--------------------------------------------------------------------
--  4TAK LEVELS
--------------------------------------------------------------------

TAK4_LEVELS = {}

function TAK4.get_levels()
  local MAP_LEN_TAB = { single = 1, few = 4, episode = 11, game = 7 }

  local MAP_NUM = MAP_LEN_TAB[OB_CONFIG.length] or 1

  if OB_CONFIG.length == "game" then
    MAP_NUM = math.floor(tonumber(PARAM.tak4_pack_size or OB_CONFIG.tak4_pack_size) or 7)
  end

  local EPI =
  {
    ep_index = 1,
    name     = "unit1",
    theme    = "q2base",
    levels   = {},
  }

  GAME.episodes = { EPI }

  local theme_order = { "q2base", "q2industrial", "q2city" }

  for map = 1, MAP_NUM do
    local theme_name = theme_order[((map - 1) % #theme_order) + 1]

    local LEV =
    {
      episode    = EPI,
      name       = string.format("4TAK_%02d", map),
      theme_name = theme_name,
      ep_along   = map / MAP_NUM,
      game_along = map / MAP_NUM,
      hub        = true,
    }

    if map > MAP_NUM - 3 then
      LEV.dist_to_end = MAP_NUM - map + 1
    end

    table.insert(EPI.levels, LEV)
    table.insert(GAME.levels, LEV)
  end

  -- Keep a complete forward circuit. Optional return controls only point
  -- backwards, so a random shortcut cannot skip an unvisited objective.
  for i, LEV in ipairs(GAME.levels) do
    LEV.next_map = GAME.levels[(i % #GAME.levels) + 1].name
  end
  if MAP_NUM >= 3 then
    local weights = {}
    for i=1,MAP_NUM-1 do
      weights[i] = 1 + (MAP_NUM-i)/MAP_NUM
    end
    local hub = rand.index_by_probs(weights)
    local home = GAME.levels[hub]
    home.tak4_hub = true
    local choices, odds = {}, {}
    for i=hub+1,MAP_NUM do
      local L = GAME.levels[i]
      if L.next_map ~= home.name then
        table.insert(choices,L)
        table.insert(odds,1 + 3*L.game_along)
      end
    end
    if #choices > 0 then
      local selected = choices[rand.index_by_probs(odds)]
      for _,L in ipairs(choices) do
        if L == selected or rand.odds(15 + 25*L.game_along) then
          L.tak4_return_map = home.name
          gui.printf("4TAK hub: %s forward=%s optional return=%s\n",L.name,L.next_map,home.name)
        end
      end
    end
  end
end
