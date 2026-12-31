----------------------------------------------------------------
--  4TAK MAP PREFAB SYSTEM
----------------------------------------------------------------
--
--  Loads 4TAK "Valve 220" .map files as Obsidian prefabs.
--  Geometry stays editable in Trenchbroom: brushes, brush
--  entities and Obsidian marker entities are all plain map data.
--
----------------------------------------------------------------

TAK4FAB = {}

-- Keep the fitted door and frame when a neighbouring window makes
-- area separation impossible. Remove only the portal and its wiring.
function TAK4FAB.remove_portal(fab)
  for i = #fab.entities, 1, -1 do
    local portal = fab.entities[i]
    if portal.id == "func_areaportal" and portal.link_id then
      for j = #fab.brushes, 1, -1 do
        if fab.brushes[j][1].link_entity == portal.link_id then
          table.remove(fab.brushes, j)
        end
      end
      for _,E in ipairs(fab.entities) do
        if E.id == "func_door" and E.target == portal.targetname then E.target = nil end
      end
      table.remove(fab.entities, i)
    end
  end
end

-- A chunk replacing the seed floor/ceiling must meet neighbouring
-- sectors even when their heights differ. Omit only the outside planes
-- so MapWriter caps them exactly like the ordinary seed brushes.
function TAK4FAB.extend_shell(fab, T)
  local solids = {}
  local low, high = math.huge, -math.huge
  for _,B in ipairs(fab.brushes) do
    local mode = B[1]
    if mode.m == "solid" and not mode.link_entity and not mode.detail then
      local b, t = brushlib.get_bottom_h(B), brushlib.get_top_h(B)
      if b and t then
        low, high = math.min(low, b), math.max(high, t)
        table.insert(solids, B)
      end
    end
  end

  for _,B in ipairs(solids) do
    for i = #B, 1, -1 do
      local C = B[i]
      if T.tak4_lintel and C.t == high and not C.slope then
        C.t = math.max(high, T.tak4_lintel)
      elseif not C.slope and ((T.tak4_floor and C.b == low) or
                          (T.tak4_ceil and C.t == high)) then
        table.remove(B, i)
      end
    end
  end
end

local abs = math.abs
local min = math.min
local max = math.max
local sqrt = math.sqrt

local CONTENTS_WATER  = 32
local CONTENTS_SLIME  = 16
local CONTENTS_LAVA   = 8
local CONTENTS_DETAIL = 0x8000000
local CONTENTS_ORIGIN = 0x1000000
local CONTENTS_PLAYERCLIP = 0x10000
local CONTENTS_MONSTERCLIP = 0x20000

local SURF_LIGHT = 0x1

----------------------------------------------------------------
--  vector helpers
----------------------------------------------------------------

local function vec_sub(a, b)
  return { a[1] - b[1], a[2] - b[2], a[3] - b[3] }
end

local function vec_dot(a, b)
  return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end

local function vec_cross(a, b)
  return
  {
    a[2] * b[3] - a[3] * b[2],
    a[3] * b[1] - a[1] * b[3],
    a[1] * b[2] - a[2] * b[1]
  }
end

----------------------------------------------------------------
--  tokenizer
----------------------------------------------------------------

function TAK4FAB.tokenize(text)
  local tokens = {}
  local i, n = 1, #text

  while i <= n do
    local c = string.sub(text, i, i)

    if c == '/' and string.sub(text, i + 1, i + 1) == '/' then
      local e = string.find(text, '\n', i, true)
      i = (e or n) + 1

    elseif string.match(c, '%s') then
      i = i + 1

    elseif c == '"' then
      local e = string.find(text, '"', i + 1, true)
      if not e then error("4TAK fab: unterminated string") end
      table.insert(tokens, string.sub(text, i + 1, e - 1))
      i = e + 1

    elseif c == '{' or c == '}' or c == '(' or c == ')' or c == '[' or c == ']' then
      table.insert(tokens, c)
      i = i + 1

    else
      local s, e = string.find(text, '[^%s{}%(%)%[%]]+', i)
      table.insert(tokens, string.sub(text, s, e))
      i = e + 1
    end
  end

  return tokens
end

----------------------------------------------------------------
--  map parser
----------------------------------------------------------------

function TAK4FAB.parse(text)
  local tokens = TAK4FAB.tokenize(text)
  local pos = 1

  local function next_token()
    local t = tokens[pos]
    pos = pos + 1
    return t
  end

  local entities = {}

  while pos <= #tokens do
    local tok = next_token()

    if tok ~= '{' then error("4TAK fab: expected { at top level") end

    local ent = { keys = {}, brushes = {} }

    while true do
      tok = next_token()
      if not tok then error("4TAK fab: unexpected end of file") end
      if tok == '}' then break end

      if tok == '{' then
        local brush = { sides = {} }

        while true do
          tok = next_token()
          if tok == '}' then break end
          if tok ~= '(' then error("4TAK fab: expected ( in brush") end

          local side = { points = {} }

          for p = 1, 3 do
            local x = tonumber(next_token())
            local y = tonumber(next_token())
            local z = tonumber(next_token())

            if not (x and y and z) then error("4TAK fab: bad plane point") end

            side.points[p] = { x, y, z }

            if next_token() ~= ')' then error("4TAK fab: expected )") end
            if p < 3 and next_token() ~= '(' then error("4TAK fab: expected (") end
          end

          side.texture = next_token()

          tok = next_token()

          if tok == '[' then
            side.uaxis = { tonumber(next_token()), tonumber(next_token()), tonumber(next_token()), tonumber(next_token()) }
            if next_token() ~= ']' then error("4TAK fab: expected ]") end
            if next_token() ~= '[' then error("4TAK fab: expected [") end
            side.vaxis = { tonumber(next_token()), tonumber(next_token()), tonumber(next_token()), tonumber(next_token()) }
            if next_token() ~= ']' then error("4TAK fab: expected ]") end
          else
            error("4TAK fab: legacy texture info is not supported, save as 4TAK (Valve) 220")
          end

          side.rotate = tonumber(next_token())
          side.scale = { tonumber(next_token()), tonumber(next_token()) }

          -- optional per-face contents/surface/value
          local save = pos
          local a = next_token()

          if a and tonumber(a) then
            local b = next_token()
            local c = next_token()

            if b and tonumber(b) and c and tonumber(c) then
              side.contents = tonumber(a)
              side.surf = tonumber(b)
              side.value = tonumber(c)
              side.has_flags = true
            else
              pos = save
            end
          else
            pos = save
          end

          table.insert(brush.sides, side)
        end

        table.insert(ent.brushes, brush)

      else
        local value = next_token()
        if not value then error("4TAK fab: missing value for key " .. tostring(tok)) end
        ent.keys[tok] = value
      end
    end

    table.insert(entities, ent)
  end

  return entities
end

----------------------------------------------------------------
--  brush conversion
----------------------------------------------------------------

local function plane_from_points(p0, p1, p2)
  -- q2tool: normal = cross(p0 - p1, p2 - p1)
  local t1 = vec_sub(p0, p1)
  local t2 = vec_sub(p2, p1)
  local n = vec_cross(t1, t2)
  local len = sqrt(vec_dot(n, n))

  if len < 1e-9 then return nil end

  n = { n[1] / len, n[2] / len, n[3] / len }

  return { n = n, d = vec_dot(n, p0) }
end

local function plane_intersect(a, b, c)
  local c23 = vec_cross(b.n, c.n)
  local c31 = vec_cross(c.n, a.n)
  local c12 = vec_cross(a.n, b.n)

  local det = vec_dot(a.n, c23)

  if abs(det) < 1e-7 then return nil end

  local p = {}

  for i = 1, 3 do
    p[i] = (a.d * c23[i] + b.d * c31[i] + c.d * c12[i]) / det
  end

  return p
end

local function brush_vertices(planes)
  local verts = {}
  local n = #planes

  for i = 1, n - 2 do
    for j = i + 1, n - 1 do
      for k = j + 1, n do
        local p = plane_intersect(planes[i], planes[j], planes[k])

        if p then
          local ok = true

          for _, pl in ipairs(planes) do
            if vec_dot(pl.n, p) - pl.d > 0.05 then
              ok = false
              break
            end
          end

          if ok then
            local duplicate = false

            for _, v in ipairs(verts) do
              if abs(v[1] - p[1]) < 0.01 and abs(v[2] - p[2]) < 0.01 and abs(v[3] - p[3]) < 0.01 then
                duplicate = true
                break
              end
            end

            if not duplicate then
              table.insert(verts, p)
            end
          end
        end
      end
    end
  end

  return verts
end

local function convex_hull(points)
  local pts = table.copy(points)

  table.sort(pts, function(a, b)
    if a[1] ~= b[1] then return a[1] < b[1] end
    return a[2] < b[2]
  end)

  local function cross2(o, a, b)
    return (a[1] - o[1]) * (b[2] - o[2]) - (a[2] - o[2]) * (b[1] - o[1])
  end

  local h = {}

  for _, p in ipairs(pts) do
    while #h >= 2 and cross2(h[#h - 1], h[#h], p) <= 0 do table.remove(h) end
    table.insert(h, p)
  end

  local lower = #h + 1

  for i = #pts - 1, 1, -1 do
    local p = pts[i]
    while #h >= lower and cross2(h[#h - 1], h[#h], p) <= 0 do table.remove(h) end
    table.insert(h, p)
  end

  table.remove(h)

  return h
end

-- Work in the exit's local coordinates before rotation and fitting. Keep
-- the walk-through exit independent from the shootable return control.
function TAK4FAB.hub_exit(LEVEL,fab)
  local exit
  for _,E in ipairs(fab.entities) do
    if E.id == "target_changelevel" and E.map == "__NEXTMAP__" then exit = E end
  end
  if not exit then return end
  for _,E in ipairs(fab.entities) do
    if E.id == "trigger_once" and E.target == exit.targetname then
      E.id,E.wait = "trigger_multiple","2"
      E.angle = nil
    end
  end
  if not LEVEL.tak4_return_map then return end
  local target = exit.targetname.."_return"
  local function model(E,x,y,b,X,Y,t,tex)
    E.x,E.y,E.z,E.tak4_no_origin = 0,0,0,true
    E.link_id = target.."_"..E.id
    local B = brushlib.quad(x,y,X,Y,b,t)
    for _,C in ipairs(B) do C.tex = tex end
    table.insert(B,1,{m="solid",link_entity=E.link_id,
                      noclip=E.id == "trigger_multiple" and 1 or nil})
    table.insert(fab.brushes,B)
    table.insert(fab.entities,E)
  end
  -- Mount the switch beside the right jamb. It moves up only four units.
  model({id="func_button",health="15",angle=-1,lip="28",wait="2",target=target},
        96,0,40,112,16,72,"e1u1/comp1_1")
  model({id="trigger_multiple",wait="6",
         message="Shoot: "..LEVEL.tak4_return_map.." / Walk: "..LEVEL.next_map},
        8,-96,0,120,0,80,"e1u1/trigger")
  table.insert(fab.entities,{id="target_changelevel",x=64,y=48,z=32,
                             targetname=target,map=LEVEL.tak4_return_map})
end

local function side_uv(side)
  if not side.uaxis or not side.vaxis then return nil end

  return
  {
    side.uaxis[1], side.uaxis[2], side.uaxis[3], side.uaxis[4],
    side.vaxis[1], side.vaxis[2], side.vaxis[3], side.vaxis[4]
  }
end

local function face_flags(face, side)
  if not side.has_flags then return end

  if (side.contents or 0) ~= 0 then face.contents = side.contents end
  if (side.surf or 0) ~= 0 then face.surf = side.surf end
  if (side.value or 0) ~= 0 then face.value = side.value end

  if bit.band(side.surf or 0, SURF_LIGHT) ~= 0 then
    face.light_add = side.value or 0
  end
end

local function choose_plane(planes, verts, want_top)
  local extreme = want_top and -1e9 or 1e9

  for _, v in ipairs(verts) do
    if want_top then extreme = max(extreme, v[3]) else extreme = min(extreme, v[3]) end
  end

  local best, best_nz

  for _, pl in ipairs(planes) do
    local nz = pl.n[3]
    local right_side = (want_top and nz > 0.3) or (not want_top and nz < -0.3)

    if right_side then
      local tight = false

      for _, v in ipairs(verts) do
        if abs(v[3] - extreme) < 0.1 and abs(vec_dot(pl.n, v) - pl.d) < 0.1 then
          tight = true
          break
        end
      end

      if tight and (not best or (want_top and nz > best_nz) or (not want_top and nz < best_nz)) then
        best = pl
        best_nz = nz
      end
    end
  end

  return best
end

local function convert_brush(qb)
  if #qb.sides < 4 then return nil end

  local planes = {}
  local origin = false

  for i, side in ipairs(qb.sides) do
    planes[i] = plane_from_points(side.points[1], side.points[2], side.points[3])
    -- Plane selection uses geometry; face attributes live on the source side.
    if planes[i] then planes[i].side = side end

    if side.has_flags and bit.band(side.contents or 0, CONTENTS_ORIGIN) ~= 0 then
      origin = true
    end
  end

  local verts = brush_vertices(planes)

  if #verts < 4 then return nil end

  if origin then
    local x1, y1, z1 = 1e9, 1e9, 1e9
    local x2, y2, z2 = -1e9, -1e9, -1e9

    for _, v in ipairs(verts) do
      x1 = min(x1, v[1]) ; x2 = max(x2, v[1])
      y1 = min(y1, v[2]) ; y2 = max(y2, v[2])
      z1 = min(z1, v[3]) ; z2 = max(z2, v[3])
    end

    return "origin", { (x1 + x2) / 2, (y1 + y2) / 2, (z1 + z2) / 2 }
  end

  local hull = convex_hull(verts)

  if #hull < 3 then return nil end

  local cx, cy = 0, 0
  for _, p in ipairs(hull) do cx = cx + p[1] ; cy = cy + p[2] end
  cx, cy = cx / #hull, cy / #hull

  local zmin, zmax = 1e9, -1e9
  for _, v in ipairs(verts) do zmin = min(zmin, v[3]) ; zmax = max(zmax, v[3]) end

  if zmax - zmin < 0.01 then return nil end

  local top = choose_plane(planes, verts, true)
  local bottom = choose_plane(planes, verts, false)

  -- brush kind
  local kind = "solid"
  local kind_props = {}
  local medium
  local all_detail = true

  for _, side in ipairs(qb.sides) do
    local c = side.contents or 0

    if bit.band(c, CONTENTS_WATER) ~= 0 then medium = medium or "water" ; all_detail = false end
    if bit.band(c, CONTENTS_SLIME) ~= 0 then medium = "slime" ; all_detail = false end
    if bit.band(c, CONTENTS_LAVA)  ~= 0 then medium = "lava" ; all_detail = false end

    if bit.band(c, CONTENTS_PLAYERCLIP + CONTENTS_MONSTERCLIP) ~= 0 then
      kind = "clip"
      if bit.band(c, CONTENTS_PLAYERCLIP + CONTENTS_MONSTERCLIP) == CONTENTS_MONSTERCLIP then
        kind_props.noclip = 1
        kind_props.contents = CONTENTS_MONSTERCLIP
      end
    end

    if bit.band(c, CONTENTS_DETAIL) == 0 then all_detail = false end
  end

  if medium then
    kind = "liquid"
    kind_props.medium = medium
  elseif all_detail then
    kind_props.detail = 1
  end

  local B = { { m = kind } }

  for k, v in pairs(kind_props) do B[1][k] = v end

  local vert_list = {}

  for i, p in ipairs(hull) do
    local a = p
    local b = hull[i % #hull + 1]

    local mx, my = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2

    local V = { x = p[1], y = p[2] }

    local best, best_out

    for j, side in ipairs(qb.sides) do
      local pl = planes[j]

      if pl and abs(pl.n[3]) < 0.01 then
        if abs(vec_dot(pl.n, a) - pl.d) < 0.1 and abs(vec_dot(pl.n, b) - pl.d) < 0.1 then
          local outward = pl.n[1] * (mx - cx) + pl.n[2] * (my - cy)

          if outward > 0 and (not best_out or outward > best_out) then
            best = side
            best_out = outward
          end
        end
      end
    end

    if best then
      V.tex = best.texture
      V.uv_mat = side_uv(best)
      face_flags(V, best)
    end

    table.insert(vert_list, V)
  end

  for _, v in ipairs(vert_list) do table.insert(B, v) end

  -- top
  local T = { t = zmax }

  if top then
    T.tex = top.side.texture
    T.uv_mat = side_uv(top.side)
    face_flags(T, top.side)

    if abs(top.n[3]) < 0.999 then
      T.slope = { nx = top.n[1], ny = top.n[2], nz = top.n[3] }
    end
  end

  table.insert(B, T)

  -- bottom
  local Bo = { b = zmin }

  if bottom then
    Bo.tex = bottom.side.texture
    Bo.uv_mat = side_uv(bottom.side)
    face_flags(Bo, bottom.side)

    if abs(bottom.n[3]) < 0.999 then
      Bo.slope = { nx = bottom.n[1], ny = bottom.n[2], nz = bottom.n[3] }
    end
  end

  table.insert(B, Bo)

  return B
end

----------------------------------------------------------------
--  fab loading
----------------------------------------------------------------

----------------------------------------------------------------
--  per-instance link ids
----------------------------------------------------------------
--
-- Brush entities are joined to their brushes through link_id /
-- link_entity.  The ids inside a fab are only unique within that fab,
-- and cached fabs are reused, so two instances (or two different fabs)
-- can easily both contain "tak4_link_1".  CSG_LinkBrushToEntity() matches
-- the first entity with that id, which silently steals the brushes from
-- every later one -- keyed doors end up brushless and are dropped.
--
-- Renumber right before rendering: every fab instance then owns a
-- globally unique set of link ids.

local link_serial = 0

function TAK4FAB.renumber_links(fab)
  local remap = {}

  for _, E in pairs(fab.entities) do
    if E.link_id then
      link_serial = link_serial + 1

      local new_id = "tak4_link_" .. link_serial

      remap[E.link_id] = new_id
      E.link_id = new_id
    end
  end

  for _, B in pairs(fab.brushes) do
    local head = B[1]

    if head and head.link_entity then
      head.link_entity = remap[head.link_entity] or head.link_entity
    end
  end
end

function Fab_load_map(def)
  if not GAME.cached_mapfabs then
    GAME.cached_mapfabs = {}
  end

  if GAME.cached_mapfabs[def] then
    return table.deep_copy(GAME.cached_mapfabs[def])
  end

  local fab = table.copy(def)

  fab.state = "raw"
  fab.brushes = {}
  fab.models = {}
  fab.entities = {}

  local text

  if def.map_text then
    -- Parametric machinery assembly generated in Lua (see machinery_4TAK).
    text = def.map_text
  else
    local filename = assert(def.dir_name) .. "/" .. def.file

    gui.debugf("Loading map-fab %s\n", filename)

    text = gui.load_text_file(filename)
  end
  local entities = TAK4FAB.parse(text)

  -- Self-contained mechanisms use __AUTO__ placeholders for targetnames.
  -- Each fab instance gets a unique name so two copies never cross-link.
  local has_auto = string.find(text, "__AUTO__", 1, true) ~= nil

  if has_auto then
    local auto_name

    for _, ent in ipairs(entities) do
      for k, v in pairs(ent.keys) do
        if type(v) == "string" and string.find(v, "__AUTO__", 1, true) then
          if not auto_name then
            TAK4FAB.auto_counter = (TAK4FAB.auto_counter or 0) + 1
            auto_name = "tak4_auto_" .. TAK4FAB.auto_counter
          end

          ent.keys[k] = string.gsub(v, "__AUTO__", auto_name)
        end
      end
    end
  end

  local next_link = 0
  local door_key_index = 0

  for _, ent in ipairs(entities) do
    local classname = ent.keys.classname or ""

    -- resolve abstract key names coming from shared game data
    if GAME.format == "4TAK" then
      classname = Key_canonical_name(classname) or classname
    end

    local x, y, z = 0, 0, 0

    if ent.keys.origin then
      local ox, oy, oz = string.match(ent.keys.origin, '([^%s]+)%s+([^%s]+)%s+([^%s]+)')
      x = tonumber(ox) or 0
      y = tonumber(oy) or 0
      z = tonumber(oz) or 0
    end

    local angle = tonumber(ent.keys.angle) or 0

    local function copy_keys(E)
      for k, v in pairs(ent.keys) do
        if k ~= "classname" and k ~= "origin" and k ~= "mapversion" then
          E[k] = v
        end
      end
      E.angle = angle
    end

    if classname == "obsidian_spot" then
      local r = tonumber(ent.keys.radius) or 32
      local h = tonumber(ent.keys.height) or 128

      local B =
      {
        { m = "spot", spot_kind = ent.keys.kind or "monster", angle = angle,
          rank = tonumber(ent.keys.rank) },
        { x = x - r, y = y - r },
        { x = x + r, y = y - r },
        { x = x + r, y = y + r },
        { x = x - r, y = y + r },
        { b = z },
        { t = z + h },
      }

      table.insert(fab.brushes, B)

    elseif classname == "obsidian_light" then
      table.insert(fab.entities, { id = "light", x = x, y = y, z = z,
        light = ent.keys.light or "160" })

    elseif classname == "obsidian_secret" then
      table.insert(fab.entities, { id = "oblige_secret", x = x, y = y, z = z })

    else
      local has_brushes = #ent.brushes > 0

      if classname == "worldspawn" then
        -- world brushes belong to the world, not to a brush model
        for _, qb in ipairs(ent.brushes) do
          local B = convert_brush(qb)

          if B and B ~= "origin" then
            table.insert(fab.brushes, B)
          end
        end

      elseif has_brushes then
        next_link = next_link + 1
        local link_id = "tak4_link_" .. next_link

        local E = { id = classname, x = x, y = y, z = z, link_id = link_id }
        E.tak4_no_origin = not ent.keys.origin
        copy_keys(E)

        -- let the fab manifest configure native 4TAK brush entities
        if E.id == "func_door" then
          if def.door_keys then
            door_key_index = door_key_index + 1
            E.key = assert(def.door_keys[door_key_index],
              "more func_door entities than declared door_keys in " .. tostring(def.name))
          elseif def.door_key then
            E.key = def.door_key
          end
        end

        -- one canonical key classname for the door and the key item
        if E.key then
          E.key = Key_canonical_name(E.key) or E.key
        end

        for _, qb in ipairs(ent.brushes) do
          local B, origin = convert_brush(qb)

          if B == "origin" then
            E.tak4_no_origin = false
            E.x, E.y, E.z = origin[1], origin[2], origin[3]
          elseif B then
            B[1].link_entity = link_id
            -- Touch volumes are traversable during navigation sampling.
            if classname:match("^trigger_") then B[1].noclip = 1 end
            table.insert(fab.brushes, B)
          end
        end

        table.insert(fab.entities, E)

      elseif classname ~= "" then
        local E = { id = classname, x = x, y = y, z = z }
        copy_keys(E)
        table.insert(fab.entities, E)
      end
    end
  end

  if def.door_keys then
    assert(door_key_index == #def.door_keys,
      "door_keys count does not match func_door entities in " .. tostring(def.name))
  end

  Fab_determine_bbox(fab)

  if has_auto then
    -- do not cache: every instance needs fresh targetnames
    return fab
  end

  GAME.cached_mapfabs[def] = fab

  return table.deep_copy(fab)
end

----------------------------------------------------------------
--  clearance validation
----------------------------------------------------------------

local PASSABLE_KINDS =
{
  joiner = true, hall = true, hallway = true, stairs = true,
  door = true, arch = true, start = true, exit = true,
  terminator = true, teleporter = true, bridge = true,
}

function Fab_is_passable_kind(kind)
  return PASSABLE_KINDS[kind] or false
end

function Fab_check_clearance(fab, min_width, min_height)
  min_width = min_width or 64

  if not fab.brushes or #fab.brushes == 0 then
    return true, min_width
  end

  -- Brushes owned by a moving entity (doors, plats, buttons, areaportals)
  -- are not permanent obstacles: they open or move out of the way.  Counting
  -- a closed door as a wall would reject every keyed corridor.
  local mover_links = {}

  local MOVER_PREFIXES =
  {
    "func_door", "func_plat", "func_train", "func_button", "func_areaportal",
    "trigger_",  -- volumes the player passes through, not obstacles
  }

  for _, E in pairs(fab.entities or {}) do
    if E.link_id and E.id then
      for _, prefix in ipairs(MOVER_PREFIXES) do
        if string.sub(E.id, 1, #prefix) == prefix then
          mover_links[E.link_id] = true
          break
        end
      end
    end
  end

  local function is_clearance_obstacle(B)
    -- Liquids are traversable; they must not consume the opening's usable
    -- width or headroom. Keep them in the prefab bounds below.
    return B[1].m ~= "spot" and B[1].m ~= "light"
       and B[1].m ~= "liquid"
       and not mover_links[B[1].link_entity] and not B[1].detail
  end

  local x1, y1, z1 = 1e9, 1e9, 1e9
  local x2, y2, z2 = -1e9, -1e9, -1e9

  for _, B in ipairs(fab.brushes) do
    if B[1].m ~= "spot" and B[1].m ~= "light" then
      for _, C in ipairs(B) do
        if C.x then
          x1 = math.min(x1, C.x) ; x2 = math.max(x2, C.x)
          y1 = math.min(y1, C.y) ; y2 = math.max(y2, C.y)
        end
        if C.b then z1 = math.min(z1, C.b) end
        if C.t then z2 = math.max(z2, C.t) end
      end
    end
  end

  if x2 <= x1 or y2 <= y1 then
    return true, min_width
  end

  -- flat pads/plates have their walkable space above them
  if z2 - z1 < 32 then
    return true, min_width
  end

  local res = 8
  local nx = math.max(1, math.floor((x2 - x1) / res))
  local ny = math.max(1, math.floor((y2 - y1) / res))

  local best = nil

  local is_edge = (fab.where == "edge")

  if not is_edge then
    -- Passage pieces (halls, stairs, joins, bridges): a column
    -- qualifies when it has at least min_clear_height of free
    -- space above some surface (a tread, a deck, the floor), or
    -- is open-topped (no ceiling in the fab -- the room's height
    -- then governs).  The width is the widest span of qualifying
    -- free columns at any level, in either axis.  This measures
    -- headroom from the local walking surface, so solid stair
    -- blocks do not falsely fail the way absolute-level slicing
    -- would.
    local min_h = min_height or 128
    local r3 = 16
    local gx = math.max(1, math.floor((x2 - x1) / r3))
    local gy = math.max(1, math.floor((y2 - y1) / r3))
    local gz = math.max(1, math.floor((z2 - z1) / r3))

    local solid3 = {}
    for i = 1, gx do solid3[i] = {} end

    for _, B in ipairs(fab.brushes) do
      if is_clearance_obstacle(B) then
        local b, t = nil, nil
        local poly = {}
        local bx1, by1, bx2, by2 = 1e9, 1e9, -1e9, -1e9
        for _, C in ipairs(B) do
          if C.x then
            table.insert(poly, C)
            bx1 = math.min(bx1, C.x) ; bx2 = math.max(bx2, C.x)
            by1 = math.min(by1, C.y) ; by2 = math.max(by2, C.y)
          end
          if C.b then b = C.b end
          if C.t then t = C.t end
        end
        if b and t and #poly >= 3 then
          local i1 = math.max(1, math.floor((bx1 - x1) / r3) + 1)
          local i2 = math.min(gx, math.ceil((bx2 - x1) / r3))
          local j1 = math.max(1, math.floor((by1 - y1) / r3) + 1)
          local j2 = math.min(gy, math.ceil((by2 - y1) / r3))
          local k1 = math.max(1, math.floor((b - z1) / r3) + 1)
          local k2 = math.min(gz, math.ceil((t - z1) / r3))
          for i = i1, i2 do
            local px = x1 + (i - 0.5) * r3
            for j = j1, j2 do
              local py = y1 + (j - 0.5) * r3
              local inside = false
              for e = 1, #poly do
                local C1 = poly[e]
                local C2 = poly[e % #poly + 1]
                if (C1.y > py) ~= (C2.y > py) then
                  local xint = C1.x + (py - C1.y) * (C2.x - C1.x) / (C2.y - C1.y)
                  if px < xint then inside = not inside end
                end
              end
              if inside then
                solid3[i][j] = solid3[i][j] or {}
                for k = k1, k2 do solid3[i][j][k] = true end
              end
            end
          end
        end
      end
    end

    local good = {}
    for i = 1, gx do
      good[i] = {}
      for j = 1, gy do
        local col = solid3[i] and solid3[i][j]
        local ok = false
        local run = 0
        for k = 1, gz do
          if col and col[k] then
            if run * r3 >= min_h then ok = true end
            run = 0
          else
            run = run + 1
          end
        end
        -- open-topped column: no ceiling in the fab above it, so
        -- the enclosing room's height governs, not the fab's bbox
        if not (col and col[gz]) then ok = true end
        if run * r3 >= min_h then ok = true end
        good[i][j] = ok
      end
    end

    local span = 0
    local k_lo = (gz >= 8) and 3 or 1  -- skip the floor-slab level (tall fabs only)
    for k = k_lo, gz do
      for j = 1, gy do
        local run, longest = 0, 0
        for i = 1, gx do
          local col = solid3[i] and solid3[i][j]
          if good[i][j] and not (col and col[k]) then
            run = run + 1 ; longest = math.max(longest, run)
          else run = 0 end
        end
        span = math.max(span, longest)
      end
      for i = 1, gx do
        local run, longest = 0, 0
        for j = 1, gy do
          local col = solid3[i] and solid3[i][j]
          if good[i][j] and not (col and col[k]) then
            run = run + 1 ; longest = math.max(longest, run)
          else run = 0 end
        end
        span = math.max(span, longest)
      end
    end

    local width3 = span * r3
    return width3 >= min_width, width3
  end

  -- Sample from just above the walkable floor up to (but not past)
  -- the 128-unit minimum clear height: the required width must be
  -- free at *every* level, so a low lintel fails even if the floor
  -- span is wide.  Levels are relative to the fab bbox bottom
  -- (typically 16 under the floor slab, so 24..120 is 8..104 above
  -- the walking surface; the 128 ceiling itself is checked via
  -- bound_z / room heights, this guards against lintels below it).
  for _, dz in ipairs({ 24, 56, 88, 120 }) do
    local level_best = 0
    local z = z1 + dz
    if z < z2 then
      local solid = {}

      for i = 1, nx do
        solid[i] = {}
        for j = 1, ny do
          local px = x1 + (i - 0.5) * res
          local py = y1 + (j - 0.5) * res
          local blocked = false

          for _, B in ipairs(fab.brushes) do
            if is_clearance_obstacle(B) then
              local b, t = nil, nil
              local poly = {}

              for _, C in ipairs(B) do
                if C.x then poly[#poly + 1] = C end
                if C.b then b = C.b end
                if C.t then t = C.t end
              end

              if b and t and z >= b and z <= t and #poly >= 3 then
                local inside = false
                local n = #poly

                for k = 1, n do
                  local A = poly[k]
                  local C2 = poly[k % n + 1]

                  if ((A.y > py) ~= (C2.y > py)) then
                    local xint = A.x + (py - A.y) * (C2.x - A.x) / (C2.y - A.y)
                    if px < xint then inside = not inside end
                  end
                end

                if inside then blocked = true ; break end
              end
            end
          end

          solid[i][j] = blocked
        end
      end

      if is_edge then
        -- thin edge fabs: measure the free opening span across X
        for j = 1, ny do
          local run, longest = 0, 0

          for i = 1, nx do
            if solid[i][j] then
              run = 0
            else
              run = run + 1
              longest = math.max(longest, run)
            end
          end

          level_best = math.max(level_best, longest)
        end
      else
        -- passage pieces (halls, stairs, joins): the clear span in
        -- either axis.  A corridor piece is only one seed long, so
        -- an inscribed-circle test would cap the result at the
        -- piece length instead of its width.
        for j = 1, ny do
          local run, longest = 0, 0
          for i = 1, nx do
            if solid[i][j] then run = 0 else run = run + 1 ; longest = math.max(longest, run) end
          end
          level_best = math.max(level_best, longest)
        end
        for i = 1, nx do
          local run, longest = 0, 0
          for j = 1, ny do
            if solid[i][j] then run = 0 else run = run + 1 ; longest = math.max(longest, run) end
          end
          level_best = math.max(level_best, longest)
        end
      end

      if best == nil or level_best < best then best = level_best end
    end
  end

  local width = (best or 0) * res

  return width >= min_width, width
end
