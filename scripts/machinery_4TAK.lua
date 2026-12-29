-- Parametric machinery assemblies for 4TAK.
--
-- Complex mechanisms (elevators now; trains and conveyors later) are not
-- single rigid .map prefabs: their fixed parts (buttons, cars, rollers)
-- must keep authored size while frames, shafts and belts stretch or
-- repeat to fit the reserved space.  This module assembles such
-- mechanisms in Lua as Valve 220 map text -- rigid parts at authored
-- size, stretchy parts sized from parameters -- and fabricates the
-- result through the normal prefab pipeline (so __AUTO__ link naming,
-- rotation transforms and entity handling all behave as for .map fabs).
--
-- A builder collects entities; each entity's brushes are emitted with
-- b:box() inside its b:entity() callback, mirroring the authoring
-- recipe that produced the legacy freight.map.  b:box() outside an entity
-- belongs to the worldspawn entity.

TAK4_MACHINERY = {}

local DETAIL = 134217728          -- CONTENTS_DETAIL
local TRIM   = DETAIL + 64        -- + CONTENTS_MIST (visible, no collision)
local CLIP   = DETAIL + 131072    -- + monster clip

local STEEL  = "metal1_1"
local BEAM   = "support1_1"
local HAZARD = "yellow1_2"
local LAMP   = "baselt_2"
local TREAD  = "wplat1_2"

local function box_text(x, y, z, X, Y, Z, tex, flags)
  flags = flags or DETAIL
  local a = {x, y, z}  local b = {X, y, z}
  local c = {x, Y, z}  local d = {X, Y, z}
  local e = {x, y, Z}  local f = {X, y, Z}
  local g = {x, Y, Z}
  local lines = { "{" }
  for _, fc in ipairs({{e, g, f, 2}, {a, b, c, 2}, {a, e, b, 1},
                       {c, d, g, 1}, {a, c, e, 0}, {b, f, d, 0}}) do
    local axis = fc[4]
    local u = axis == 0 and "0 1 0" or "1 0 0"
    local v = axis == 2 and "0 0 -1" or "0 -1 0"
    -- Anchor UVs to the box centre on the 32-unit grid (pushbutton
    -- tiles stay centred, and every box gets a distinct UV style so
    -- the writer's world-brush merge cannot chain same-texture boxes
    -- at different positions into one tall solid).
    local du = 16 - (axis == 0 and (y + Y) or (x + X)) / 2
    local dv = 16 + (axis == 2 and (y + Y) or (z + Z)) / 2
    local pts = {}
    for i = 1, 3 do
      local p = fc[i]
      pts[i] = string.format("( %d %d %d )", p[1], p[2], p[3])
    end
    table.insert(lines, string.format("%s e1u1/%s [ %s %g ] [ %s %g ] 0 1 1 %d 0 0",
                                      table.concat(pts, " "), tex, u, du, v, dv, flags))
  end
  table.insert(lines, "}")
  return table.concat(lines, "\n")
end

function TAK4_MACHINERY.builder()
  local b = { parts = {}, cur = nil }

  function b:entity(classname, props, draw)
    local ls = { "{", string.format('"classname" "%s"', classname) }
    for k, v in pairs(props or {}) do
      table.insert(ls, string.format('"%s" "%s"', k, tostring(v)))
    end
    local prev = self.cur
    self.cur = ls
    if draw then draw() end
    self.cur = prev
    table.insert(ls, "}")
    table.insert(self.parts, table.concat(ls, "\n"))
  end

  function b:box(x, y, z, X, Y, Z, tex, flags)
    local ls = self.cur
    if not ls then error("machinery builder: box outside entity") end
    table.insert(ls, box_text(x, y, z, X, Y, Z, tex, flags))
  end

  function b:world(draw)
    self:entity("worldspawn", { mapversion = 220 }, draw)
  end

  function b:text()
    return table.concat(self.parts, "\n") .. "\n"
  end

  return b
end

-- Fabricate generated map text through the normal prefab pipeline.
-- def.file is a logical name only; the text is authoritative.
function TAK4_MACHINERY.fabricate(LEVEL, room, name, text, T)
  local def =
  {
    name = name, file = "machinery/generated.map", kind = "machinery",
    where = "seeds", prob = 100, map_text = text,
  }
  Fabricate(LEVEL, room, def, T, {})
  return def
end

-- Place an assembly at authored size inside a world rect: pin the
-- fitted size to the authored footprint (box_transform's fitted dims
-- would otherwise stretch the assembly when the rotation swaps axes)
-- and recompute the translation so the rotated authored rect lands
-- exactly on rect.  Rigid parts (buttons, cars) thus never deform.
function TAK4_MACHINERY.place_transform(T, rect, W, D)
  local rot = (T.rotate or 0) % 360
  local T2 = table.copy(T)
  T2.fitted_x, T2.fitted_y = W, D
  local minx, miny = math.huge, math.huge
  for _, c in ipairs({{0, 0}, {W, 0}, {0, D}, {W, D}}) do
    local rx, ry = geom.rotate_vec(c[1], c[2], rot)
    minx = math.min(minx, rx)
    miny = math.min(miny, ry)
  end
  T2.add_x = rect.x1 - minx
  T2.add_y = rect.y1 - miny
  return T2
end

-- The local point that maps to the world minimum corner of a car
-- rectangle under the placement rotation.  Originless brush models
-- (entity origin at the world origin) make the engine compute each
-- train destination as corner - car_mins, so corners must be
-- authored at this point or rotated placements displace the car.
function TAK4_MACHINERY.corner_point(rot, x1, y1, x2, y2)
  rot = (rot or 0) % 360
  if rot == 90 then return x1, y2
  elseif rot == 180 then return x2, y2
  elseif rot == 270 then return x2, y1 end
  return x1, y1
end

-- Emit a path_corner chain.  corners: {{x,y,z,wait,speed}, ...} in
-- builder-local coordinates.  With cycle=true the last corner targets
-- the first; otherwise corners are terminal (elevator stops, selected
-- by buttons instead of chaining).  Returns the corner names.
function TAK4_MACHINERY.path(b, base, corners, cycle)
  local names = {}
  for i, c in ipairs(corners) do
    local name = base .. "_" .. (i - 1)
    names[i] = name
    local props = { origin = string.format("%s %s %s", c[1], c[2], c[3]),
                    targetname = name, wait = c.wait or -1 }
    if c.speed then props.speed = c.speed end
    local nxt = corners[i + 1]
    if nxt then props.target = base .. "_" .. i
    elseif cycle then props.target = names[1] end
    b:entity("path_corner", props)
  end
  return names
end

-- A touch button (func_button, no health/targetname so it fires on
-- touch and cannot be shot).  o = {control, stop, angle, box={...},
-- tex, movewith=<train base or nil>, pips=count or nil, target}.  Pips
-- are extra brushes of the same entity, above the button face.
function TAK4_MACHINERY.button(b, o)
  local props = { angle = o.angle, lip = o.lip or 5, wait = o.wait or 1,
                  speed = o.speed or 56 }
  if o.target then props.target = o.target end
  if o.stop then props.pathtarget = o.stop end
  if o.movewith then props.movewith = o.movewith end
  local x, y, z, X, Y, Z = o.box[1], o.box[2], o.box[3], o.box[4], o.box[5], o.box[6]
  -- riding selectors use func_trainbutton (no press travel, so the
  -- panel stays locked to the car through bends/rotations)
  b:entity(o.cls or "func_button", props, function()
    b:box(x, y, z, X, Y, Z, o.tex, 0)
    if o.extra then o.extra(b) end
    if o.pips and o.pips > 0 then
      local n = math.min(o.pips, 6)
      local total = n * 5 - 2
      local x0 = math.floor(x + ((X - x) - total) / 2)
      for j = 0, n - 1 do
        b:box(x0 + j * 5, Y - 4, Z + 6, x0 + j * 5 + 3, Y, Z + 12, LAMP, TRIM)
      end
    end
  end)
end

----------------------------------------------------------------
-- Freight elevator
--
-- opts:
--   floors   = { deck_z, ... } ascending landing deck surfaces in
--              local coordinates (deck 0 is the ground step-up deck)
--   shaft_w  = shaft width along local X (panel wall direction)
--   shaft_d  = shaft depth along local Y (default 128)
--   speed    = car speed (default 96)
--
-- The car and its button panel are rigid: panel buttons stay 24x24 on
-- a 32 pitch and wrap into rows as floors grow.  Shaft posts, wall
-- panels and the top cap stretch to the reserved footprint/height.
-- Returns the assembly height (top of shaft, local).

function TAK4_MACHINERY.elevator(LEVEL, room, T, opts)
  local W = assert(opts.shaft_w)
  local D = opts.shaft_d or 128
  local floors = assert(opts.floors)
  assert(#floors >= 2)
  local speed = opts.speed or 96

  local deck0 = floors[1]
  local top_deck = floors[#floors]
  local H = top_deck + 96

  local rect = assert(opts.rect)
  local rot = (T.rotate or 0) % 360
  T = TAK4_MACHINERY.place_transform(T, rect, W, D)

  local b = TAK4_MACHINERY.builder()
  local base = "__AUTO___freight"
  local detail, trim = DETAIL, TRIM

  b:world(function()
    -- Keep pursuing monsters out of the moving deck and its crush zone.
    b:box(0, 0, 0, W, D, H - 20, STEEL, CLIP)
    local post_xs = { 8, W - 24 }
    for _, y in ipairs({ 0, D - 12 }) do
      for _, x in ipairs(post_xs) do
        b:box(x, y, 0, x + 16, y + 12, H - 16, BEAM)
        for _, deck in ipairs(floors) do
          local z = deck - 16
          if y == 0 then
            b:box(x - 3, 0, z, x + 19, 14, z + 12, HAZARD, trim)
          else
            b:box(x - 3, D - 14, z, x + 19, D, z + 12, HAZARD, trim)
          end
        end
        -- hazard cap near the top of each post
        local z = H - 32
        if y == 0 then
          b:box(x - 3, 0, z, x + 19, 14, z + 12, HAZARD, trim)
        else
          b:box(x - 3, D - 14, z, x + 19, D, z + 12, HAZARD, trim)
        end
      end
      b:box(0, y, H - 16, W, y + 12, H, BEAM)
      b:box(W / 2 - 4, y, 0, W / 2 + 4, y + 12, H - 16, STEEL)
    end
    for _, x in ipairs(post_xs) do
      b:box(x, 12, H - 16, x + 16, D - 12, H, STEEL)
    end
    b:box(W / 2 - 32, 12, H - 16, W / 2 + 32, D - 12, H, BEAM)
    b:box(W / 2 - 32, D / 2 - 12, H - 16, W / 2 + 32, D / 2 + 12, H - 12, LAMP)

    for idx, deck in ipairs(floors) do
      -- back wall panel for this floor
      b:box(16, D - 12, deck + 16, W - 16, D, deck + 68, STEEL)
      -- east landing face: panel, lamp trim and call surround
      b:box(W - 28, 0, deck + 12, W - 8, 16, deck + 60, STEEL)
      b:box(W - 20, 0, deck + 60, W - 8, 16, deck + 66, LAMP, trim)
    end
    -- west panel beside the ground-floor entrance
    b:box(8, 0, deck0 + 8, 28, 16, deck0 + 60, STEEL)
  end)

  b:entity("func_train",
    { targetname = base, target = base .. "_0", speed = speed, dmg = 10 },
    function()
      b:box(4, 20, 4, W - 4, D - 20, 12, STEEL, 0)
      b:box(12, 20, 12, W - 12, D - 20, 16, TREAD, 0)
      b:box(4, 20, 12, 12, D - 20, 16, HAZARD, 0)
      b:box(W - 12, 20, 12, W - 8, D - 20, 16, HAZARD, 0)
    end)

  b:entity("trigger_elevator",
    { origin = string.format("%d %d %d", W / 2, D / 2, H - 52),
      targetname = base .. "_control", target = base })

  local function button(stop, angle, x, y, z, X, Y, Z, tex, movewith)
    TAK4_MACHINERY.button(b,
      { target = base .. "_control", stop = base .. "_" .. stop,
        angle = angle, box = {x, y, z, X, Y, Z}, tex = tex,
        cls = movewith and "func_trainbutton" or nil,
        movewith = movewith and base or nil,
        pips = movewith and (stop + 1) or nil })
  end

  -- Corners at the local point mapping to the world mins corner
  -- (see TAK4_MACHINERY.corner_point); stops are terminal (selected
  -- by buttons via trigger_elevator, not chained).
  local cx, cy = TAK4_MACHINERY.corner_point(rot, 4, 20, W - 4, D - 20)
  local approach = opts.approach or math.max(24, math.floor(speed * 0.4))
  local corners = {}
  for idx, deck in ipairs(floors) do
    corners[idx] = {cx, cy, deck - 12, wait = -1, speed = approach}
  end
  TAK4_MACHINERY.path(b, base, corners, false)

  for idx, deck in ipairs(floors) do
    local i = idx - 1
    -- east landing call (fixed to the shaft at this floor)
    button(i, 180, W - 8, 0, deck + 20, W, 18, deck + 52, HAZARD, false)
  end
  -- west landing call at the ground floor
  button(0, 0, 0, 0, deck0 + 20, 8, 18, deck0 + 52, HAZARD, false)

  -- Single destination panel rides with the car on the back wall:
  -- one row of 24x24 buttons at pitch 32.  Pitch must stay >= player
  -- hull width for touch selection to be unambiguous, and a second
  -- row would sit above hull reach, so the shaft must be wide enough
  -- for every floor (freight_site guarantees cols >= #floors).
  local cols = math.max(1, math.floor((W - 20 - 24) / 32) + 1)
  assert(cols >= #floors, "elevator panel too narrow for floor count")
  for idx, deck in ipairs(floors) do
    local i = idx - 1
    local x = 20 + i * 32
    local z = deck0 + 26
    button(i, 90, x, D - 20, z, x + 24, D - 12, z + 24, "lbutt5_3", true)
  end

  local def = TAK4_MACHINERY.fabricate(LEVEL, room,
    "TAK4_Machinery_Elevator", b:text(), T)
  def.clearance = H
  return H
end

----------------------------------------------------------------
-- Horizontal train on a straight track (cycle or elevator mode).
--
-- Local frame: +X along the path, car mins at (12,20,4), deck top at
-- z=16.  opts: length (travel), car_len, car_wid, speed, wait,
-- mode ("cycle" default), stops (elevator mode: car-min x offsets),
-- rect (world footprint).  Cycle mode chains corners A->B->A;
-- elevator mode uses trigger_elevator with named terminal corners,
-- a riding panel and static platform calls per stop.
function TAK4_MACHINERY.train(LEVEL, room, T, opts)
  local L = assert(opts.length)
  local CL = opts.car_len or 192
  local CW = opts.car_wid or 96
  local mode = opts.mode or "cycle"
  local W = L + CL + 16
  local D = (mode == "elevator") and (CW + 88) or (CW + 32)
  local rect = assert(opts.rect)
  local rot = (T.rotate or 0) % 360
  T = TAK4_MACHINERY.place_transform(T, rect, W, D)

  local b = TAK4_MACHINERY.builder()
  local base = "__AUTO___train"
  local detail, trim = DETAIL, TRIM

  b:world(function()
    b:box(0, 0, 0, W, D, 96, STEEL, CLIP)
    -- track bed and repeating ties (repeat part)
    b:box(0, 8, 0, W, 24 + CW, 4, BEAM)
    for x = 16, W - 24, 32 do
      b:box(x, 12, 4, x + 8, 20 + CW, 7, HAZARD, detail)
    end
    b:box(0, 16, 4, W, 24, 8, STEEL)
    b:box(0, 16 + CW, 4, W, 24 + CW, 8, STEEL)
    -- end buffers
    b:box(0, 8, 0, 8, 24 + CW, 32, HAZARD)
    b:box(W - 8, 8, 0, W, 24 + CW, 32, HAZARD)
    if mode == "elevator" then
      for idx, sx in ipairs(assert(opts.stops)) do
        local cx = 12 + sx
        -- platform slab beside the car, deck flush with car deck (16)
        b:box(cx - 16, 24 + CW, 0, cx + CL + 16, 24 + CW + 64, 16, STEEL)
        -- call post at the platform's far edge
        b:box(cx + CL / 2 - 12, 24 + CW + 56, 16, cx + CL / 2 + 12, 24 + CW + 64, 64, STEEL)
      end
    end
  end)

  b:entity("func_train",
    { targetname = base, target = base .. "_0",
      speed = opts.speed or 80, dmg = 10 },
    function()
      b:box(12, 20, 4, 12 + CL, 20 + CW, 12, STEEL, 0)
      b:box(20, 20, 12, 4 + CL, 20 + CW, 16, TREAD, 0)
      -- low end walls and corner posts (sides stay open for boarding)
      b:box(12, 20, 16, 20, 20 + CW, 48, STEEL, 0)
      b:box(4 + CL, 20, 16, 12 + CL, 20 + CW, 48, STEEL, 0)
      for _, px in ipairs({12, 4 + CL}) do
        for _, py in ipairs({20, 12 + CW}) do
          b:box(px, py, 16, px + 8, py + 8, 64, BEAM, 0)
        end
      end
      -- cargo crates fixed on the deck
      if CL >= 160 then
        b:box(36, 32, 16, 84, 64, 48, BEAM, 0)
        b:box(96, 44, 16, 136, 76, 40, HAZARD, 0)
      end
    end)

  if mode == "elevator" then
    local stops = assert(opts.stops)
    b:entity("trigger_elevator",
      { origin = string.format("%d %d %d", W / 2, D / 2, 80),
        targetname = base .. "_control", target = base })
    local approach = opts.approach or math.max(24, math.floor((opts.speed or 80) * 0.4))
    local corners = {}
    for idx, sx in ipairs(stops) do
      local cx, cy = TAK4_MACHINERY.corner_point(rot,
        12 + sx, 20, 12 + sx + CL, 20 + CW)
      corners[idx] = {cx, cy, 4, wait = -1, speed = approach}
    end
    TAK4_MACHINERY.path(b, base, corners, false)
    local cols = math.max(1, math.floor((CL - 16 - 24) / 32) + 1)
    assert(cols >= #stops, "train panel too narrow for stop count")
    for idx, sx in ipairs(stops) do
      local i = idx - 1
      -- riding call panel on the car's near side
      TAK4_MACHINERY.button(b,
        { target = base .. "_control", stop = base .. "_" .. i,
          angle = 270, box = {20 + i * 32, 12, 42, 44 + i * 32, 20, 66},
          tex = "lbutt5_3", cls = "func_trainbutton",
          movewith = base, pips = i + 1 })
      -- platform call facing the car
      local px = 12 + sx + CL / 2
      TAK4_MACHINERY.button(b,
        { target = base .. "_control", stop = base .. "_" .. i,
          angle = 270, box = {px - 12, 24 + CW + 48, 36, px + 12, 24 + CW + 56, 60},
          tex = HAZARD })
    end
  else
    local ax, ay = TAK4_MACHINERY.corner_point(rot, 12, 20, 12 + CL, 20 + CW)
    local bx, by = TAK4_MACHINERY.corner_point(rot, 12 + L, 20, 12 + L + CL, 20 + CW)
    TAK4_MACHINERY.path(b, base,
      { {ax, ay, 4, wait = opts.wait or 2}, {bx, by, 4, wait = opts.wait or 2} },
      true)
  end

  local def = TAK4_MACHINERY.fabricate(LEVEL, room,
    "TAK4_Machinery_Train", b:text(), T)
  return def
end

----------------------------------------------------------------
-- Conveyor belt along local +X.  opts: length, width (belt, default
-- 64), top (belt surface z, default 32), speed (stored on the entity;
-- the engine carries riders at a fixed 100 u/s from the top face's
-- CONTENTS_CURRENT_* bits, which the builder sets from the
-- placement rotation), rect.
function TAK4_MACHINERY.conveyor(LEVEL, room, T, opts)
  local L = assert(opts.length)
  local Wd = opts.width or 64
  local top = opts.top or 32
  local W, D = L, Wd + 12
  local rect = assert(opts.rect)
  local rot = (T.rotate or 0) % 360
  T = TAK4_MACHINERY.place_transform(T, rect, W, D)
  local cur_bit = ({[0] = 262144, [90] = 524288,
                    [180] = 1048576, [270] = 2097152})[rot] or 262144

  local b = TAK4_MACHINERY.builder()
  local detail, trim = DETAIL, TRIM
  b:world(function()
    -- repeating legs (repeat part)
    for x = 16, L - 16, 128 do
      b:box(x, Wd / 2 - 2, 0, x + 16, Wd / 2 + 10, top - 8, BEAM)
    end
    -- side rails (stretch parts)
    b:box(0, 0, top - 16, L, 6, top + 4, STEEL)
    b:box(0, 6 + Wd, top - 16, L, 12 + Wd, top + 4, STEEL)
    -- end rollers and drive motor
    b:box(0, 0, top - 24, 8, D, top - 8, HAZARD)
    b:box(L - 8, 0, top - 24, L, D, top - 8, HAZARD)
    b:box(L - 48, D - 24, top - 32, L - 16, D, top, BEAM)
    b:box(L - 48, D - 24, top - 32, L - 16, D, top - 24, HAZARD, trim)
  end)
  b:entity("func_conveyor",
    { speed = opts.speed or 100, spawnflags = 1 },
    function()
      b:box(0, 6, top - 8, L, 6 + Wd, top, "belt1_2", 1 + cur_bit)
    end)
  return TAK4_MACHINERY.fabricate(LEVEL, room,
    "TAK4_Machinery_Conveyor", b:text(), T)
end

----------------------------------------------------------------
-- Route helpers shared by cross-room trains and conveyors.  A route
-- is an ordered list of adjacent seed objects (128x128, axis aligned)
-- at one floor level.  Geometry is authored in route-local coords
-- (origin at the route bbox minimum) and fabricated unrotated, so
-- bends are just axis-aligned runs meeting at corner seeds.
--
-- Minimum dimensions (planner enforces): both assemblies need a
-- 1-seed (128) wide corridor; trains need 128 clear height (bed cap
-- 96 + margin), conveyors 64.  Bends need the corner seed opened on
-- all sides (car sweep).  Train stations need one extra seed beside
-- the track for the platform (route depth 256 there).

local DIR_ANGLE = {["1,0"] = 0, ["0,1"] = 90, ["-1,0"] = 180, ["0,-1"] = 270}

local function route_runs(seeds)
  -- group consecutive collinear seeds into runs sharing bend seeds;
  -- returns {dirx, diry, first, last} seed-index ranges
  local runs, start = {}, 1
  local function dir_at(i)
    local a, b = seeds[i], seeds[i + 1]
    return {b.x1 - a.x1 == 0 and 0 or (b.x1 > a.x1 and 1 or -1),
            b.y1 - a.y1 == 0 and 0 or (b.y1 > a.y1 and 1 or -1)}
  end
  local cur = dir_at(1)
  for i = 2, #seeds - 1 do
    local d = dir_at(i)
    if d[1] ~= cur[1] or d[2] ~= cur[2] then
      runs[#runs + 1] = {cur[1], cur[2], start, i}
      start, cur = i, d
    end
  end
  runs[#runs + 1] = {cur[1], cur[2], start, #seeds}
  return runs
end

local function route_frame(seeds)
  local ox, oy, X, Y = math.huge, math.huge, -math.huge, -math.huge
  for _, S in ipairs(seeds) do
    ox, oy = math.min(ox, S.x1), math.min(oy, S.y1)
    X, Y = math.max(X, S.x2), math.max(Y, S.y2)
  end
  return ox, oy, X - ox, Y - oy
end

local function seed_center_local(S, ox, oy)
  return (S.x1 + S.x2) / 2 - ox, (S.y1 + S.y2) / 2 - oy
end

-- Elevator-mode train following a multi-corner route across rooms.
-- opts: seeds, z (floor), stops (set of seed indices that are
-- elevator stops; every corner must be a stop -- the C++ machinery
-- check requires a landing call + riding selector at every named
-- corner), SEEDS (grid, for platform side choice), speed, car_len,
-- car_wid.  Returns the fab def.
function TAK4_MACHINERY.train_route(LEVEL, room, opts)
  local seeds = assert(opts.seeds)
  local CL, CW = opts.car_len or 192, opts.car_wid or 96
  local runs = route_runs(seeds)
  local ncorner = #runs + 1
  assert(ncorner >= 2 and ncorner <= 6, "train route: panel holds at most 6 stops")

  local b = TAK4_MACHINERY.builder()
  local base = "__AUTO___trainroute"
  local detail = DETAIL

  -- which seed indices are corners (run boundaries)
  local corner_idx = {}
  for _, r in ipairs(runs) do corner_idx[r[4]] = true end
  corner_idx[1] = true

  -- Precompute station platforms (side choice + slab rects in world
  -- coords) so the route frame can include platform extents: local
  -- authored coords must start at 0 and match the fitted size.
  local function sdiff(A, B)
    return (A.x1 > B.x1 and 1 or A.x1 < B.x1 and -1 or 0),
           (A.y1 > B.y1 and 1 or A.y1 < B.y1 and -1 or 0)
  end
  local route_set = {}
  for _, S in ipairs(seeds) do route_set[S] = true end
  local platforms = {}
  local nseeds = #seeds
  for si, S in ipairs(seeds) do
    if opts.stops[si] then
      local dx, dy
      if si < nseeds then dx, dy = sdiff(seeds[si + 1], S)
      else dx, dy = sdiff(S, seeds[si - 1]) end
      local sides = {{-dy, dx}, {dy, -dx}}
      local chosen
      for _, sd in ipairs(sides) do
        local col = opts.SEEDS and opts.SEEDS[S.sx + sd[1]]
        local N = type(col) == "table" and col[S.sy + sd[2]]
        if type(N) == "table" and not route_set[N] and N.area and
           N.area.mode == "floor" and N.area.room == S.area.room then
          chosen = sd
          break
        end
      end
      chosen = chosen or sides[1]
      local px, py = chosen[1], chosen[2]
      local x1, y1, x2, y2 = S.x1, S.y1, S.x2, S.y2
      if px > 0 then x2 = x2 + 64 elseif px < 0 then x1 = x1 - 64 end
      if py > 0 then y2 = y2 + 64 elseif py < 0 then y1 = y1 - 64 end
      if dx ~= 0 then x1, x2 = x1 - 16, x2 + 16 else y1, y2 = y1 - 16, y2 + 16 end
      platforms[si] = {x1 = x1, y1 = y1, x2 = x2, y2 = y2, px = px, py = py}
    end
  end
  local sox, soy, sW, sD = route_frame(seeds)
  local minx, miny, maxx, maxy = sox, soy, sox + sW, soy + sD
  -- the car (authored at the first seed, along the first run) is
  -- longer than a seed: include its rect (plus riding-panel margin)
  do
    local S1 = seeds[1]
    local ccx, ccy = (S1.x1 + S1.x2) / 2, (S1.y1 + S1.y2) / 2
    local hu, hv = CL / 2, CW / 2 + 8
    local ex = runs[1][1] ~= 0 and hu or hv
    local ey = runs[1][1] ~= 0 and hv or hu
    minx, miny = math.min(minx, ccx - ex), math.min(miny, ccy - ey)
    maxx, maxy = math.max(maxx, ccx + ex), math.max(maxy, ccy + ey)
  end
  for _, P in pairs(platforms) do
    minx, miny = math.min(minx, P.x1), math.min(miny, P.y1)
    maxx, maxy = math.max(maxx, P.x2), math.max(maxy, P.y2)
  end
  ox, oy, W, D = minx, miny, maxx - minx, maxy - miny
  local calls = {}

  b:world(function()
    for _, r in ipairs(runs) do
      local dx, dy, i1, i2 = r[1], r[2], r[3], r[4]
      local A, B = seeds[i1], seeds[i2]
      local x1, y1 = math.min(A.x1, B.x1) - ox, math.min(A.y1, B.y1) - oy
      local x2, y2 = math.max(A.x2, B.x2) - ox, math.max(A.y2, B.y2) - oy
      -- track bed (full seed width) with ties and rails
      b:box(x1, y1, 0, x2, y2, 96, STEEL, CLIP)
      local horiz = dx ~= 0
      local along_len = horiz and (x2 - x1) or (y2 - y1)
      local function tie_box(a0, a1)
        if horiz then b:box(a0, y1 + 12, 4, a1, y1 + 20 + CW, 7, HAZARD, detail)
        else b:box(x1 + 12, a0, 4, x1 + 20 + CW, a1, 7, HAZARD, detail) end
      end
      for a = 16, along_len - 24, 32 do
        if horiz then tie_box(x1 + a, x1 + a + 8) else tie_box(y1 + a, y1 + a + 8) end
      end
      if horiz then
        b:box(x1, y1 + 16, 4, x2, y1 + 24, 8, STEEL)
        b:box(x1, y1 + 16 + CW, 4, x2, y1 + 24 + CW, 8, STEEL)
      else
        b:box(x1 + 16, y1, 4, x1 + 24, y2, 8, STEEL)
        b:box(x1 + 16 + CW, y1, 4, x1 + 24 + CW, y2, 8, STEEL)
      end
    end
    -- end buffers at both route terminals
    local function buffer(S, dx, dy)
      local x1, y1 = S.x1 - ox, S.y1 - oy
      if dx > 0 then b:box(x1, y1 + 8, 0, x1 + 8, y1 + 120, 32, HAZARD)
      elseif dx < 0 then b:box(x1 + 120, y1 + 8, 0, x1 + 128, y1 + 120, 32, HAZARD)
      elseif dy > 0 then b:box(x1 + 8, y1, 0, x1 + 120, y1 + 8, 32, HAZARD)
      else b:box(x1 + 8, y1 + 120, 0, x1 + 120, y1 + 128, 32, HAZARD) end
    end
    buffer(seeds[1], seeds[2].x1 - seeds[1].x1 == 0 and 0 or (seeds[2].x1 > seeds[1].x1 and 1 or -1),
           seeds[2].y1 - seeds[1].y1 == 0 and 0 or (seeds[2].y1 > seeds[1].y1 and 1 or -1))
    local n = #seeds
    buffer(seeds[n], seeds[n].x1 - seeds[n - 1].x1 == 0 and 0 or (seeds[n].x1 > seeds[n - 1].x1 and 1 or -1),
           seeds[n].y1 - seeds[n - 1].y1 == 0 and 0 or (seeds[n].y1 > seeds[n - 1].y1 and 1 or -1))

    -- station platforms + call posts at every stop (precomputed)
    for si, S in ipairs(seeds) do
      local P = platforms[si]
      if P then
        local cx, cy = seed_center_local(S, ox, oy)
        local px, py = P.px, P.py
        b:box(P.x1 - ox, P.y1 - oy, 0, P.x2 - ox, P.y2 - oy, 16, STEEL)
        -- call post at the platform's far edge (64 deep from the bed
        -- edge = 120 from the seed centre), centred on the seed;
        -- button box on its track-facing side
        local pcx, pcy = cx + px * 120, cy + py * 120
        local cbox
        if px > 0 then
          b:box(pcx - 4, cy - 12, 16, pcx + 4, cy + 12, 64, STEEL)
          cbox = {pcx - 12, cy - 12, 36, pcx - 4, cy + 12, 60}
        elseif px < 0 then
          b:box(pcx - 4, cy - 12, 16, pcx + 4, cy + 12, 64, STEEL)
          cbox = {pcx + 4, cy - 12, 36, pcx + 12, cy + 12, 60}
        elseif py > 0 then
          b:box(cx - 12, pcy - 4, 16, cx + 12, pcy + 4, 64, STEEL)
          cbox = {cx - 12, pcy - 12, 36, cx + 12, pcy - 4, 60}
        else
          b:box(cx - 12, pcy - 4, 16, cx + 12, pcy + 4, 64, STEEL)
          cbox = {cx - 12, pcy + 4, 36, cx + 12, pcy + 12, 60}
        end
        calls[si] = {box = cbox, angle = DIR_ANGLE[(-px) .. "," .. (-py)] or 0}
      end
    end
  end)

  -- car, authored along the first segment's direction (u axis),
  -- centred on the first seed; v is the left perpendicular
  local S1 = seeds[1]
  local ux, uy = runs[1][1], runs[1][2]
  local vx, vy = -uy, ux
  local c1x, c1y = seed_center_local(S1, ox, oy)
  local function uvbox(u0, v0, z0, u1, v1, z1, tex, flags)
    local ax, ay = c1x + ux * u0 + vx * v0, c1y + uy * u0 + vy * v0
    local bx, by = c1x + ux * u1 + vx * v1, c1y + uy * u1 + vy * v1
    b:box(math.min(ax, bx), math.min(ay, by), z0,
          math.max(ax, bx), math.max(ay, by), z1, tex, flags)
  end
  b:entity("func_train",
    { targetname = base, target = base .. "_0",
      speed = opts.speed or 80, dmg = 10 },
    function()
      uvbox(-CL / 2, -CW / 2, 4, CL / 2, CW / 2, 12, STEEL, 0)
      uvbox(-CL / 2 + 8, -CW / 2, 12, CL / 2 - 8, CW / 2, 16, TREAD, 0)
      uvbox(-CL / 2, -CW / 2, 16, -CL / 2 + 8, CW / 2, 48, STEEL, 0)
      uvbox(CL / 2 - 8, -CW / 2, 16, CL / 2, CW / 2, 48, STEEL, 0)
      for _, pu in ipairs({-CL / 2, CL / 2 - 8}) do
        for _, pv in ipairs({-CW / 2, CW / 2 - 8}) do
          uvbox(pu, pv, 16, pu + 8, pv + 8, 64, BEAM, 0)
        end
      end
      if CL >= 160 then
        uvbox(-CL / 2 + 24, -CW / 2 + 12, 16, -CL / 2 + 72, -CW / 2 + 44, 48, BEAM, 0)
        uvbox(-CL / 2 + 84, -CW / 2 + 24, 16, -CL / 2 + 124, -CW / 2 + 56, 40, HAZARD, 0)
      end
    end)

  -- elevator control + path corners (one per stop, in route order;
  -- straight through-seeds are not corners)
  b:entity("trigger_elevator",
    { origin = string.format("%d %d %d", math.floor(c1x), math.floor(c1y), 80),
      targetname = base .. "_control", target = base })
  local corners, stop_list = {}, {}
  for i, S in ipairs(seeds) do
    if opts.stops[i] then stop_list[#stop_list + 1] = i end
  end
  for ci, si in ipairs(stop_list) do
    local S = seeds[si]
    local dx, dy
    if si == 1 then dx, dy = ux, uy
    else dx, dy = S.x1 - seeds[si - 1].x1 == 0 and 0 or (S.x1 > seeds[si - 1].x1 and 1 or -1),
                S.y1 - seeds[si - 1].y1 == 0 and 0 or (S.y1 > seeds[si - 1].y1 and 1 or -1) end
    local along_x = dx ~= 0
    local w, d = along_x and CL or CW, along_x and CW or CL
    local cx, cy = seed_center_local(S, ox, oy)
    local approach = opts.approach or math.max(24, math.floor((opts.speed or 80) * 0.4))
    corners[ci] = {cx - w / 2, cy - d / 2, 4, wait = -1, speed = approach}
  end
  TAK4_MACHINERY.path(b, base, corners, false)

  -- buttons: riding selectors on the car (u frame, right side),
  -- landing calls on the station posts
  for ci, si in ipairs(stop_list) do
    local i = ci - 1
    local pb = {c1x + ux * (-CL / 2 + 8 + i * 32) + vx * (-CW / 2 - 8),
                c1y + uy * (-CL / 2 + 8 + i * 32) + vy * (-CW / 2 - 8), 42}
    local box = {
      math.min(pb[1], pb[1] + ux * 24 + vx * 8), math.min(pb[2], pb[2] + uy * 24 + vy * 8), 42,
      math.max(pb[1], pb[1] + ux * 24 + vx * 8), math.max(pb[2], pb[2] + uy * 24 + vy * 8), 66}
    TAK4_MACHINERY.button(b,
      { target = base .. "_control", stop = base .. "_" .. i,
        angle = 270, box = box, tex = "lbutt5_3", cls = "func_trainbutton",
        movewith = base, pips = ci })
    local call = calls[si]
    assert(call, "train_route: missing platform call for stop " .. si)
    TAK4_MACHINERY.button(b,
      { target = base .. "_control", stop = base .. "_" .. i,
        angle = call.angle, box = call.box, tex = HAZARD })
  end

  local T = Trans.box_transform(ox, oy, ox + W, oy + D, opts.z, 2)
  return TAK4_MACHINERY.fabricate(LEVEL, room, "TAK4_Machinery_TrainRoute", b:text(), T)
end

-- Multi-corner conveyor route: one func_conveyor entity per
-- straight run (contents bits carry riders along each run's
-- direction), corner plates at bends.
function TAK4_MACHINERY.conveyor_route(LEVEL, room, opts)
  local seeds = assert(opts.seeds)
  local Wd = opts.width or 64
  local top = opts.top or 32
  local ox, oy, W, D = route_frame(seeds)
  local runs = route_runs(seeds)
  local CUR = {["1,0"] = 262144, ["0,1"] = 524288, ["-1,0"] = 1048576, ["0,-1"] = 2097152}
  local bit_of = function(dx, dy) return CUR[dx .. "," .. dy] or 262144 end

  local b = TAK4_MACHINERY.builder()
  b:world(function()
    for _, r in ipairs(runs) do
      local dx, dy, i1, i2 = r[1], r[2], r[3], r[4]
      local A, B = seeds[i1], seeds[i2]
      local x1, y1 = math.min(A.x1, B.x1) - ox, math.min(A.y1, B.y1) - oy
      local x2, y2 = math.max(A.x2, B.x2) - ox, math.max(A.y2, B.y2) - oy
      local horiz = dx ~= 0
      local function rbox(a0, p0, a1, p1, z0, z1, tex, flags)
        if horiz then b:box(a0, p0, z0, a1, p1, z1, tex, flags)
        else b:box(p0, a0, z0, p1, a1, z1, tex, flags) end
      end
      local lo_a = horiz and x1 or y1
      local hi_a = horiz and x2 or y2
      local lo_p = horiz and y1 or x1
      local hi_p = horiz and y2 or x2
      for a = lo_a + 16, hi_a - 16, 128 do
        rbox(a, lo_p + Wd / 2 - 2, a + 16, lo_p + Wd / 2 + 10, 0, top - 8, BEAM)
      end
      rbox(lo_a, lo_p, hi_a, lo_p + 6, top - 16, top + 4, STEEL)
      rbox(lo_a, hi_p - 6, hi_a, hi_p, top - 16, top + 4, STEEL)
      rbox(lo_a, lo_p, lo_a + 8, hi_p, top - 24, top - 8, HAZARD)
      rbox(hi_a - 8, lo_p, hi_a, hi_p, top - 24, top - 8, HAZARD)
    end
    -- corner plates at bends
    for _, r in ipairs(runs) do
      local S = seeds[r[3]]
      if r[3] > 1 then
        b:box(S.x1 - ox, S.y1 - oy, top - 8, S.x2 - ox, S.y2 - oy, top, HAZARD, DETAIL)
      end
    end
  end)
  for _, r in ipairs(runs) do
    local dx, dy, i1, i2 = r[1], r[2], r[3], r[4]
    local A, B = seeds[i1], seeds[i2]
    local x1, y1 = math.min(A.x1, B.x1) - ox, math.min(A.y1, B.y1) - oy
    local x2, y2 = math.max(A.x2, B.x2) - ox, math.max(A.y2, B.y2) - oy
    local horiz = dx ~= 0
    local lo_a = horiz and x1 or y1
    local hi_a = horiz and x2 or y2
    local lo_p = horiz and y1 or x1
    b:entity("func_conveyor", { speed = opts.speed or 100, spawnflags = 1 },
      function()
        if horiz then b:box(lo_a, lo_p + 6, top - 8, hi_a, lo_p + 6 + Wd, top, "belt1_2", 1 + bit_of(dx, dy))
        else b:box(lo_p + 6, lo_a, top - 8, lo_p + 6 + Wd, hi_a, top, "belt1_2", 1 + bit_of(dx, dy)) end
      end)
  end

  local T = Trans.box_transform(ox, oy, ox + W, oy + D, opts.z, 2)
  return TAK4_MACHINERY.fabricate(LEVEL, room, "TAK4_Machinery_ConveyorRoute", b:text(), T)
end

----------------------------------------------------------------
-- Hinged rotating door.  Local frame matches the legacy door fab:
-- opening along X (w wide, h tall), frame depth 64, hinge origin
-- brush at the panel's left edge.  Axis flag 64 rotates about world
-- Z (the DLL's X_AXIS bit).  rotating_door_text is also used to
-- generate the standard door fab definition.
function TAK4_MACHINERY.rotating_door_text(opts)
  opts = opts or {}
  local W = opts.w or 128
  local H = opts.h or 128
  local b = TAK4_MACHINERY.builder()
  b:world(function()
    b:box(0, 0, -16, W, 64, 0, "floor3_1")
    b:box(0, 0, H, W, 64, H + 16, "ceil1_1")
    b:box(0, 0, 0, 16, 64, H, STEEL)
    b:box(W - 16, 0, 0, W, 64, H, STEEL)
    b:box(16, 0, H - 32, W - 16, 64, H, STEEL)
  end)
  b:entity("func_door_rotating",
    { angle = 0, spawnflags = 64, speed = opts.speed or 120,
      distance = opts.angle or 105, wait = opts.wait or -1,
      dmg = opts.dmg or 2 },
    function()
      -- hinge origin brush (centre = pivot point)
      b:box(8, 24, H / 2 - 8, 24, 40, H / 2 + 8, "ceil1_1", 16777216)
      b:box(16, 28, 0, W - 16, 36, H - 32, "metal2_1", 0)
      b:box(W - 24, 28, 0, W - 16, 36, H - 32, HAZARD, 0)
      b:box(W - 32, 36, 40, W - 24, 44, 48, STEEL, 0)
    end)
  return b:text()
end

function TAK4_MACHINERY.rotating_door(LEVEL, room, T, opts)
  opts = opts or {}
  local W = opts.w or 128
  T = TAK4_MACHINERY.place_transform(T, assert(opts.rect), W, 64)
  return TAK4_MACHINERY.fabricate(LEVEL, room,
    "TAK4_Machinery_RotatingDoor",
    TAK4_MACHINERY.rotating_door_text(opts), T)
end

----------------------------------------------------------------
-- Wall lever: plate on the wall (+Y into the room), arm button that
-- depresses into the plate on touch.  Placed with spot_transform.
function TAK4_MACHINERY.lever(LEVEL, room, T, opts)
  local b = TAK4_MACHINERY.builder()
  b:world(function()
    b:box(0, 0, 0, 64, 8, 64, STEEL)
    b:box(24, 8, 20, 40, 10, 52, LAMP, TRIM)
  end)
  TAK4_MACHINERY.button(b,
    { angle = 270, box = {30, 8, 20, 34, 20, 54}, tex = STEEL,
      extra = function(bb)
        bb:box(28, 8, 8, 36, 20, 20, BEAM, 0)
        bb:box(26, 6, 54, 38, 22, 62, HAZARD, 0)
      end })
  return TAK4_MACHINERY.fabricate(LEVEL, room,
    "TAK4_Machinery_Lever", b:text(), T)
end
