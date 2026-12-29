------------------------------------------------------------------------
--  ENCOUNTER ARC + MAP INTEREST  --  4TAK progression shaping
------------------------------------------------------------------------
--
--  // Obsidian //
--
--  4TAK maps already have a room/quest graph and a per-room monster
--  "pressure".  This module adds a design layer on top of that:
--
--    1. ARC : classify rooms along the critical path into encounter
--       roles (intro / build / ambush / arena / climax / exit) and store
--       the role on the room.
--
--    2. PROGRESSION BUDGET : bias monster level, mix, density, cages
--       and nearby ammo by that role, while keeping the existing weapon
--       gating (weap_needed / weap_min_damage) untouched.
--
--    3. INTEREST : a deterministic per-map score with a readable report
--       and a warning when the map is dull.
--
--  Everything is a no-op unless GAME.format == "4TAK".
--
------------------------------------------------------------------------


ARC_Q2 =
{
  roles = { "intro", "build", "ambush", "arena", "climax", "exit" },

  -- upper edge of each role band, as a fraction of the critical path
  band =
  {
    intro  = 0.12,
    build  = 0.40,
    ambush = 0.58,
    arena  = 0.80,
  },

  -- combat pressure override (nil = keep the normal pacing)
  pressure =
  {
    intro  = "low",
    ambush = "high",
    arena  = "high",
    climax = "high",
    exit   = "high",
  },

  -- monster quantity multiplier (on top of pressure)
  qty =
  {
    intro  = 0.80,
    build  = 1.00,
    ambush = 1.05,
    arena  = 1.25,
    climax = 1.40,
    exit   = 1.45,
  },

  -- number of monster kinds in a room
  kinds =
  {
    intro  = 0.60,
    build  = 1.00,
    ambush = 1.10,
    arena  = 1.30,
    climax = 1.25,
    exit   = 1.30,
  },

  -- per-monster density multiplier
  density =
  {
    intro  = 0.60,
    build  = 1.00,
    ambush = 1.20,
    arena  = 1.55,
    climax = 1.75,
    exit   = 1.80,
  },

  -- monster level cap as a multiple of LEVEL.monster_level
  cap =
  {
    intro  = 0.45,
    build  = 1.00,
    ambush = 1.10,
    arena  = 1.35,
    climax = 1.60,
    exit   = 1.70,
  },

  -- probability divisor for monsters above the role's level cap
  over =
  {
    intro  = 1 / 30,
    build  = 1 / 20,
    ambush = 1 / 12,
    arena  = 1 / 6,
    climax = 1 / 3,
    exit   = 1 / 2,
  },

  -- lowest tier worth using, as a fraction of LEVEL.monster_level
  floor =
  {
    ambush = 0.10,
    arena  = 0.35,
    climax = 0.55,
    exit   = 0.60,
  },

  -- boss-tier (info.boss_type) preference
  boss =
  {
    intro  = 0.02,
    build  = 0.25,
    ambush = 0.60,
    arena  = 1.50,
    climax = 3.00,
    exit   = 4.00,
  },

  -- cage/trap preference
  cage =
  {
    ambush = 1.60,
    arena  = 1.20,
    climax = 1.30,
    exit   = 1.30,
  },

  cage_qty =
  {
    ambush = 1.35,
    arena  = 1.15,
    climax = 1.20,
    exit   = 1.20,
  },

  -- extra ammo (in ammo units) for the rooms which deserve a reward
  ammo =
  {
    ambush = 0.40,
    arena  = 1.00,
    climax = 1.00,
    exit   = 1.00,
  },
}


------------------------------------------------------------------------


function ArcTAK4_is_active()
  return GAME.format == "4TAK"
end


function ArcTAK4_budget_enabled()
  if not ArcTAK4_is_active() then return false end

  local gate = ob_param_or("bool_tak4_arc", true)

  if gate == false or gate == 0 or gate == "0" or gate == "false" then
    return false
  end

  return true
end


local function ArcTAK4_role_of(R)
  return R and R.tak4_arc_role
end


local function ArcTAK4_factor(tab, R)
  local role = ArcTAK4_role_of(R)
  if not role then return 1 end
  return tab[role] or 1
end


------------------------------------------------------------------------
--  ARC CLASSIFICATION
------------------------------------------------------------------------


function ArcTAK4_classify(LEVEL)
  if not ArcTAK4_is_active() then return end

  -- the critical path is the entry-conn chain from start to exit, which
  -- Quest_order_by_visit already tagged with rough_exit_dist
  local path = {}

  for _,R in pairs(LEVEL.rooms) do
    if R.rough_exit_dist or R.is_start or R.is_exit then
      table.insert(path, R)
    end
  end

  table.sort(path, function(A, B)
    return (A.lev_along or 0) < (B.lev_along or 0)
  end)

  local n = #path

  local counts = {}
  local ranges = {}

  local function path_frac(idx)
    if n <= 1 then return 1 end
    return (idx - 1) / (n - 1)
  end

  local function assign(R, role, f)
    R.tak4_arc_role = role
    R.tak4_arc_phase = f
    R.tak4_arc_on_path = true

    counts[role] = (counts[role] or 0) + 1

    local r = ranges[role]
    if not r then
      ranges[role] = { min = R.lev_along or 0, max = R.lev_along or 0 }
    else
      r.min = math.min(r.min, R.lev_along or 0)
      r.max = math.max(r.max, R.lev_along or 0)
    end
  end

  for idx,R in ipairs(path) do
    local f = path_frac(idx)

    local role

    if R.is_start and R.is_exit then
      role = "exit"
    elseif R.is_start then
      role = "intro"
    elseif R.is_exit then
      role = "exit"
    elseif f < ARC_Q2.band.intro then
      role = "intro"
    elseif f < ARC_Q2.band.build then
      role = "build"
    elseif f < ARC_Q2.band.ambush then
      role = "ambush"
    elseif f < ARC_Q2.band.arena then
      role = "arena"
    else
      role = "climax"
    end

    -- shape the band with what the room actually is

    if not R.is_start and not R.is_exit then
      local conns = R:total_conns("ignore_secrets")
      local has_cage = (#(R.cages or {}) + #(R.traps or {})) > 0

      if R.boss_fight then
        role = "climax"
      elseif R.svolume >= 64 and f >= 0.45 then
        role = "arena"
      elseif (conns >= 3 or has_cage) and R.svolume <= 48 and f >= 0.15 and f < 0.65 then
        role = "ambush"
      elseif #(R.goals or {}) > 0 then
        if f >= 0.72 then
          role = "climax"
        elseif f >= 0.50 then
          role = "arena"
        end
      end

      -- hallways are transit, never an arena (unless they hold a cage)
      if R.is_hallway and role == "arena" and not has_cage then
        role = "ambush"
      end
    end

    assign(R, role, f)

    gui.debugf("ARC: %-8s %-6s f:%1.2f conns:%d svol:%d goals:%d\n",
      R.name, role, f, R:total_conns("ignore_secrets"),
      math.floor(R.svolume or 0), #(R.goals or {}))
  end

  -- make sure a longer path actually contains the beats it should

  if n >= 6 then
    local function promote(role, pred, score_fn)
      if (counts[role] or 0) > 0 then return end

      local best, best_score

      for idx,R in ipairs(path) do
        local f = path_frac(idx)

        if not R.is_start and not R.is_exit and pred(R, f) then
          local score = score_fn(R, f)
          if not best_score or score > best_score then
            best, best_score = R, score
          end
        end
      end

      if best then
        counts[best.tak4_arc_role] = counts[best.tak4_arc_role] - 1
        assign(best, role, best.tak4_arc_phase)
        gui.debugf("ARC: promoted %s to %s\n", best.name, role)
      end
    end

    promote("ambush",
      function(R, f) return f >= 0.25 and f <= 0.70 and not R.is_hallway end,
      function(R, f) return R:total_conns("ignore_secrets") * 10 + (R.svolume or 0) end)

    promote("arena",
      function(R, f) return f >= 0.25 and f <= 0.90 end,
      function(R, f) return (R.svolume or 0) end)
  end

  -- rooms off the critical path are neutral for the budget

  for _,R in pairs(LEVEL.rooms) do
    if not R.tak4_arc_on_path then
      R.tak4_arc_role = "build"
      R.tak4_arc_phase = nil
      R.tak4_arc_on_path = false
    end
  end

  LEVEL.tak4_arc =
  {
    path = n,
    teaching = ArcTAK4_teaching_monster(LEVEL),
  }
end


function ArcTAK4_teaching_monster(LEVEL)
  -- the "first" new monster is the lowest tier one, preferring one that
  -- needs no special weapon, and among equals the most common one.
  -- Bosses are never used as a teaching monster.
  local best, best_info

  local function is_gated(info)
    return (info.weap_needed or info.weap_min_damage) ~= nil
  end

  local function better(info, mon)
    if not best_info then return true end

    local g1 = is_gated(info)     and 1 or 0
    local g2 = is_gated(best_info) and 1 or 0

    if g1 ~= g2 then return g1 < g2 end
    if info.level ~= best_info.level then return info.level < best_info.level end
    if (info.prob or 0) ~= (best_info.prob or 0) then
      return (info.prob or 0) > (best_info.prob or 0)
    end

    return mon < best
  end

  for _,mon in ipairs(LEVEL.new_monsters or {}) do
    local info = GAME.MONSTERS[mon]

    if info and not info.boss_type and
       LEVEL.global_pal and LEVEL.global_pal[mon] and better(info, mon) then
      best, best_info = mon, info
    end
  end

  return best
end


function ArcTAK4_dump(LEVEL)
  if not ArcTAK4_is_active() then return end

  local arc = LEVEL.tak4_arc
  if not arc then return end

  -- recompute the summary: boss assignment may have changed a role since
  -- the arc was first classified
  local counts = {}
  local ranges = {}
  local path = 0

  for _,R in pairs(LEVEL.rooms) do
    if R.tak4_arc_on_path then
      path = path + 1

      local role = R.tak4_arc_role
      counts[role] = (counts[role] or 0) + 1

      local r = ranges[role]
      if not r then
        ranges[role] = { min = R.lev_along or 0, max = R.lev_along or 0 }
      else
        r.min = math.min(r.min, R.lev_along or 0)
        r.max = math.max(r.max, R.lev_along or 0)
      end
    end
  end

  gui.printf("ARC: encounter arc for %s (%d rooms on the critical path)\n",
    LEVEL.name, path)

  for _,role in ipairs(ARC_Q2.roles) do
    local count = counts[role] or 0

    if count > 0 then
      local r = ranges[role]

      gui.printf("ARC:   %-6s %2d room%s  [%3d%% .. %3d%%]\n",
        role, count, (count == 1) and " " or "s",
        math.floor((r.min or 0) * 100), math.floor((r.max or 0) * 100))
    end
  end

  if arc.teaching and ArcTAK4_budget_enabled() then
    gui.printf("ARC:   intro teaches: %s\n", arc.teaching)
  end
end


------------------------------------------------------------------------
--  PROGRESSION BUDGET
------------------------------------------------------------------------


function ArcTAK4_apply_pacing(LEVEL)
  if not ArcTAK4_budget_enabled() then return end

  for _,R in pairs(LEVEL.rooms) do
    local role = R.tak4_arc_role
    local want = role and ARC_Q2.pressure[role]

    if want and not R.is_secret then
      if R.is_start then want = "low" end
      if R.is_exit and want == "low" then want = "high" end

      if R.pressure ~= want then
        R.pressure_history =
          (R.pressure_history or "") .. "->ARC:" .. role .. ":" .. want
        R:set_pressure(want)
      end
    end
  end
end


function ArcTAK4_monster_allowed(LEVEL, R, mon, info)
  if not info then return false end
  if not LEVEL.global_pal or not LEVEL.global_pal[mon] then return false end
  if R.avoid_mons and R.avoid_mons[mon] then return false end

  if info.weap_min_damage and info.weap_min_damage > Player_max_damage(LEVEL) then
    return false
  end

  if info.weap_needed and not Player_has_weapon(LEVEL, info.weap_needed) then
    return false
  end

  return true
end


function ArcTAK4_monster_prob(LEVEL, R, info)
  if not ArcTAK4_budget_enabled() then return 1 end

  local role = ArcTAK4_role_of(R)
  if not role or role == "build" then return 1 end

  local f = 1

  local cap = ARC_Q2.cap[role]
  local mlevel = LEVEL.monster_level or 1

  if cap then
    local max_level = mlevel * cap

    -- intro encounters stay light even on a late-game map
    if role == "intro" then max_level = math.min(max_level, 4.5) end
    if max_level < 2 then max_level = 2 end

    if info.level > max_level then
      f = f * (ARC_Q2.over[role] or (1 / 20))
    end
  end

  local floor = ARC_Q2.floor[role]
  if floor and info.level < mlevel * floor then
    f = f * 0.5
  end

  if role == "ambush" then
    if info.attack ~= "melee" then f = f * 1.35 end
    if info.attack == "melee" then f = f * 0.75 end
    if info.float then f = f * 1.20 end
  end

  if role == "arena" and info.attack == "melee" then
    f = f * 0.85
  end

  if info.boss_type then
    f = f * (ARC_Q2.boss[role] or 1)

    -- boss-tier chance peaks at the end of a unit
    if (role == "climax" or role == "exit") and
       ((LEVEL.ep_along or 0) >= 0.75 or (R.lev_along or 0) >= 0.85) then
      f = f * 1.50
    end
  end

  return f
end


function ArcTAK4_density(R)
  if not ArcTAK4_budget_enabled() then return 1 end
  return ArcTAK4_factor(ARC_Q2.density, R)
end


function ArcTAK4_qty(R)
  if not ArcTAK4_budget_enabled() then return 1 end
  return ArcTAK4_factor(ARC_Q2.qty, R)
end


function ArcTAK4_kinds(R)
  if not ArcTAK4_budget_enabled() then return 1 end
  return ArcTAK4_factor(ARC_Q2.kinds, R)
end


function ArcTAK4_cage(R)
  if not ArcTAK4_budget_enabled() then return 1 end
  return ArcTAK4_factor(ARC_Q2.cage, R)
end


function ArcTAK4_cage_qty(R)
  if not ArcTAK4_budget_enabled() then return 1 end
  return ArcTAK4_factor(ARC_Q2.cage_qty, R)
end


function ArcTAK4_ammo_bonus(R, stat)
  if not ArcTAK4_budget_enabled() then return 0 end
  if stat == "health" then return 0 end

  local factor = ARC_Q2.ammo[ArcTAK4_role_of(R) or ""]
  if not factor then return 0 end

  return 10 * factor * (AMMO_FACTORS[OB_CONFIG.ammo] or 1)
end


------------------------------------------------------------------------
--  INTEREST SCORE
------------------------------------------------------------------------


-- Player-facing quality estimate v1. Pure measurement: never draw random
-- numbers here or change generation based on a score under evaluation.
function ArcTAK4_quality(LEVEL, nav)
  local I,B = LEVEL.interest,LEVEL.tak4_supply
  if not I or not B then return end
  local function unit(x) return math.clamp(0,x,1) end
  local function points(x) return math.floor(x+0.5) end
  local flow = points(30*unit(0.45*nav.rooms + 0.35*nav.nodes + 0.20*I.goals
    - 0.15*nav.repairs - 0.3*nav.issues))
  local spaces = points(20*(0.4*I.vert + 0.35*I.variety + 0.25*I.landmark))
  local loops = 0
  for _,R in ipairs(LEVEL.rooms) do
    if #R.conns >= 3 then loops = loops+1 end
  end
  local explore = points(15*(0.4*I.secrets + 0.3*unit(loops/2) +
    0.3*unit(#(LEVEL.mezzanines or {})/3 + (LEVEL.freight and 0.34 or 0))))
  local combat = points(15*I.mon_role)
  if B.hp > 0 then
    combat = combat + points(4*unit(B.ammo/(0.5*B.hp)) +
      3*unit(B.health/(0.15*B.hp)) + 3*unit(B.weapons/2))
  end
  gui.property("tak4_check_rating",tostring(flow+spaces+explore+combat))
  gui.property("tak4_check_parts",string.format(
    "progression %d/30, spaces %d/20, exploration %d/15, encounters %d/25",
    flow,spaces,explore,combat))
  if not nav.complete then gui.property("tak4_check_incomplete","1") end
  if LEVEL.freight then gui.property("tak4_check_freight","1") end
end

function Level_interest_report(LEVEL)
  if not ArcTAK4_is_active() then return end

  local function clamp01(v)
    return math.clamp(0, v, 1)
  end

  local function num(t)
    return (t and #t) or 0
  end

  -- ---- verticality ------------------------------------------------

  local mezz_count = num(LEVEL.mezzanines)

  local multi_rooms = 0
  local stair_total = 0
  local min_h, max_h = EXTREME_H, -EXTREME_H

  for _,R in pairs(LEVEL.rooms) do
    stair_total = stair_total + num(R.stairs)

    local hs = {}

    for _,A in pairs(R.areas or {}) do
      local h = A.floor_h

      if h and h > -EXTREME_H and h < EXTREME_H then
        hs[math.floor(h)] = true

        if h < min_h then min_h = h end
        if h > max_h then max_h = h end
      end
    end

    if table.size(hs) >= 2 then
      multi_rooms = multi_rooms + 1
    end
  end

  local floor_range = 0
  if max_h > min_h then floor_range = max_h - min_h end

  local vert = 0.40 * clamp01(mezz_count / 2)
             + 0.30 * clamp01(multi_rooms / 4)
             + 0.20 * clamp01(floor_range / 384)
             + 0.10 * clamp01(stair_total / 16)

  -- ---- room variety -----------------------------------------------

  local envs, sizes, themes = {}, {}, {}

  for _,R in pairs(LEVEL.rooms) do
    if not R.is_hallway then
      envs[R:get_env()] = true
    end

    local sz = "large"
    if R.svolume < 16 then sz = "small"
    elseif R.svolume < 48 then sz = "medium" end

    sizes[sz] = true

    if R.theme and R.theme.name then
      themes[R.theme.name] = true
    end
  end

  local variety = 0.5 * clamp01(table.size(envs) / 5)
                + 0.3 * clamp01(table.size(sizes) / 3)
                + 0.2 * clamp01(table.size(themes) / 3)

  -- ---- monster role variety ---------------------------------------

  local roles = {}

  for _,R in pairs(LEVEL.rooms) do
    if R.tak4_arc_role then roles[R.tak4_arc_role] = true end
  end

  local species = table.size(LEVEL.mon_stats or {})

  local bosses = 0
  for _,R in pairs(LEVEL.rooms) do
    if R.boss_fight then bosses = bosses + 1 end
  end

  local mon_role = 0.50 * clamp01(table.size(roles) / 6)
                 + 0.35 * clamp01(species / 8)
                 + 0.15 * clamp01(bosses / 2)

  -- ---- secrets -----------------------------------------------------

  local secrets = 0

  for _,R in pairs(LEVEL.rooms) do
    if R.is_secret then secrets = secrets + 1 end
  end

  local secret_score = clamp01(secrets / 3)

  if LEVEL.is_secret then secret_score = clamp01(secret_score + 0.2) end
  if LEVEL.secret_weapon then secret_score = clamp01(secret_score + 0.1) end

  -- ---- landmarks (special fabs / set pieces) ----------------------

  local marks = 0

  for _,R in pairs(LEVEL.rooms) do
    if R.boss_fight then marks = marks + 2 end
    if R.secondary_important then marks = marks + 2 end
    if num(R.important_spots) > 0 then marks = marks + 1 end
    if num(R.teleporters) > 0 then marks = marks + 1 end
    if num(R.cages) > 0 then marks = marks + 1 end
    if num(R.traps) > 0 then marks = marks + 1 end
  end

  marks = marks + mezz_count * 0.5

  local landmark = clamp01(marks / 8)

  -- ---- goal complexity --------------------------------------------

  local goals, locks, switches = 0, 0, 0
  local keys = {}

  for _,R in pairs(LEVEL.rooms) do
    for _,G in ipairs(R.goals or {}) do
      goals = goals + 1

      if G.kind == "KEY" then keys[G.item or "?"] = true end
      if G.kind == "SWITCH" then switches = switches + 1 end
    end
  end

  for _,C in pairs(LEVEL.conns) do
    if C.lock then locks = locks + 1 end
  end

  local goal_score = clamp01(
    (goals * 0.6 + locks * 1.0 + num(LEVEL.quests) * 0.25 +
     table.size(keys) * 0.8 + switches * 0.4 + bosses * 0.6) / 8)

  -- ---- total -------------------------------------------------------

  local total =
    vert        * 20 +
    variety     * 15 +
    mon_role    * 20 +
    secret_score * 15 +
    landmark    * 15 +
    goal_score  * 15

  total = math.floor(total + 0.5)

  local grade = "dull"
  if total >= 75 then grade = "excellent"
  elseif total >= 60 then grade = "good"
  elseif total >= 45 then grade = "fair" end

  LEVEL.interest =
  {
    total    = total,
    grade    = grade,
    vert     = vert,
    variety  = variety,
    mon_role = mon_role,
    secrets  = secret_score,
    landmark = landmark,
    goals    = goal_score,
  }

  gui.printf("\n--==| Map Interest |==--\n")
  gui.printf("Interest score for %s: %d / 100  (%s)\n", LEVEL.name, total, grade)

  gui.printf("   verticality    %4.1f / 20   mezzanines:%d  multi-level rooms:%d  floor range:%d  stairs:%d\n",
    vert * 20, mezz_count, multi_rooms, floor_range, stair_total)
  gui.printf("   room variety   %4.1f / 15   env types:%d  sizes:%d  themes:%d\n",
    variety * 15, table.size(envs), table.size(sizes), table.size(themes))
  gui.printf("   monster arc    %4.1f / 20   roles:%d  species:%d  bosses:%d\n",
    mon_role * 20, table.size(roles), species, bosses)
  gui.printf("   secrets        %4.1f / 15   secret rooms:%d\n",
    secret_score * 15, secrets)
  gui.printf("   landmarks      %4.1f / 15   set pieces:%d\n",
    landmark * 15, math.floor(marks))
  gui.printf("   goal complexity %4.1f / 15   goals:%d  locks:%d  keys:%d  switches:%d  quests:%d\n",
    goal_score * 15, goals, locks, table.size(keys), switches, num(LEVEL.quests))

  if total < 45 then
    gui.printf("WARNING: DULL MAP - interest score %d is below 45. Add vertical space,\n", total)
    gui.printf("WARNING: room variety, secrets, landmarks and a stronger encounter arc.\n")
  elseif total < 55 then
    gui.printf("NOTE: interest score %d is modest - the map could use another set piece or secret.\n", total)
  end
end
