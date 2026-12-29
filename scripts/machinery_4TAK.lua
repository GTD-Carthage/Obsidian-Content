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

  -- Place at authored size: box_transform's fitted dims describe the
  -- target rect in world axes, which would stretch the assembly when
  -- the placement rotation swaps axes.  Pin fitted to the authored
  -- footprint (no scaling -- buttons must not deform) and recompute
  -- the translation so the rotated authored rect lands on the shaft.
  local rect = assert(opts.rect)
  local rot = (T.rotate or 0) % 360
  local T2 = table.copy(T)
  T2.fitted_x, T2.fitted_y = W, D
  do
    local minx, miny = math.huge, math.huge
    for _, c in ipairs({{0, 0}, {W, 0}, {0, D}, {W, D}}) do
      local rx, ry = geom.rotate_vec(c[1], c[2], rot)
      minx = math.min(minx, rx)
      miny = math.min(miny, ry)
    end
    T2.add_x = rect.x1 - minx
    T2.add_y = rect.y1 - miny
  end
  T = T2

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
    local props = { angle = angle, lip = 5, wait = 1, speed = 56,
                    target = base .. "_control",
                    pathtarget = base .. "_" .. stop }
    if movewith then props.movewith = base end
    b:entity("func_button", props, function()
      b:box(x, y, z, X, Y, Z, tex, 0)
      if movewith then
        -- Floor-indicator pips ride with their button (part of the
        -- same brush entity): stop+1 lamps above the button face.
        -- Static shaft-wall pips would be clipped by passing buttons.
        local n = math.min(stop + 1, 6)
        local total = n * 5 - 2
        local x0 = math.floor(x + ((X - x) - total) / 2)
        for j = 0, n - 1 do
          b:box(x0 + j * 5, Y - 4, Z + 6, x0 + j * 5 + 3, Y, Z + 12, LAMP, trim)
        end
      end
    end)
  end

  -- The train's origin is the world origin (originless brush model),
  -- so the engine computes each destination as corner - car_mins.
  -- Author each corner at the local point that maps to the world
  -- mins corner under the placement rotation; otherwise a rotated
  -- placement displaces the car by the car footprint at spawn.
  local cx, cy = 4, 20
  if rot == 90 then cx, cy = 4, D - 20
  elseif rot == 180 then cx, cy = W - 4, D - 20
  elseif rot == 270 then cx, cy = W - 4, 20 end

  for idx, deck in ipairs(floors) do
    local i = idx - 1
    b:entity("path_corner",
      { origin = string.format("%d %d %d", cx, cy, deck - 12),
        targetname = base .. "_" .. i, wait = -1 })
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
