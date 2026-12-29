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
  b:entity("func_button", props, function()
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
        movewith = movewith and base or nil,
        pips = movewith and (stop + 1) or nil })
  end

  -- Corners at the local point mapping to the world mins corner
  -- (see TAK4_MACHINERY.corner_point); stops are terminal (selected
  -- by buttons via trigger_elevator, not chained).
  local cx, cy = TAK4_MACHINERY.corner_point(rot, 4, 20, W - 4, D - 20)
  local corners = {}
  for idx, deck in ipairs(floors) do
    corners[idx] = {cx, cy, deck - 12, wait = -1}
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
    local corners = {}
    for idx, sx in ipairs(stops) do
      local cx, cy = TAK4_MACHINERY.corner_point(rot,
        12 + sx, 20, 12 + sx + CL, 20 + CW)
      corners[idx] = {cx, cy, 4, wait = -1}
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
          tex = "lbutt5_3", movewith = base, pips = i + 1 })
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
