-- 4TAK structural geometry. Keep the planner's cells for gameplay
-- queries, but emit continuous rectangular spans for flat surfaces.
TAK4_GEOMETRY = {}

-- Store edge coordinates immediately: junctions reuse the same edge table.
-- u runs along the wall; depth runs from the outside towards the room.
function TAK4_GEOMETRY.add_wall(walls, T, dir, z1, z2, material, plain)
  local b = T.bbox
  local horizontal = dir == 2 or dir == 8
  local outside = ({ [2]=b.y1, [8]=b.y2, [4]=b.x1, [6]=b.x2 })[dir]
  local key = table.concat({dir, outside, z1, z2, material,
                            T.tak4_floor and 1 or 0, plain and 1 or 0}, ":")
  table.insert(walls, {
    key=key, dir=dir, outside=outside, z1=z1, z2=z2, plain=plain,
    footing=T.tak4_floor, material=material,
    u1=horizontal and b.x1 or b.y1, u2=horizontal and b.x2 or b.y2
  })
end

-- Keep this list local to the level: prefab probabilities and active
-- definitions can change between builds. Sorting keeps selection stable.
local function bay_catalog(LEVEL)
  if LEVEL.tak4_bays then return LEVEL.tak4_bays end
  local catalog = {}
  for _,def in pairs(PREFABS) do
    if def.kind == "architecture" and def.bay and def.use_prob > 0 then
      local fab = Fab_load_map(def)
      local decorative = true
      for _,B in ipairs(fab.brushes) do
        if B[1].m ~= "solid" or B[1].link_entity then decorative = false end
      end
      if decorative and fab.bbox.dy <= 8 and fab.bbox.y1 == 0 and
         fab.bbox.x1 == 0 and fab.bbox.z1 == 0 then
        table.insert(catalog, { def=def, width=fab.bbox.dx, height=fab.bbox.dz,
                                cost=#fab.brushes })
      end
    end
  end
  table.sort(catalog, function(a,b) return a.def.name < b.def.name end)
  LEVEL.tak4_bays = catalog
  return catalog
end

local function pick_bay(LEVEL, area, w, index, space, previous)
  local exterior = area.mode == "scenic" or area.is_outdoor
  -- Keep distant scenery and alternate short returns simple. Concentrate
  -- multi-brush features on the longer walls visible from play space.
  local short = space < 128 and (area.id + index + w.dir/2) % 2 == 0
  local budget = (area.mode == "scenic" or short) and 1 or 3
  local plan = area.room and area.room.tak4_plan
  if plan then budget = math.min(budget, plan.remaining) end
  local choices, total = {}, 0
  for _,part in ipairs(bay_catalog(LEVEL)) do
    local def = part.def
    if part.cost <= budget and part.width <= space and
       math.max(def.height or 0, part.height) <= w.z2-w.z1 and
       (not def.env or def.env == (exterior and "outdoor" or "building")) then
      local weight = def.use_prob
      if plan then
        local count = plan.used[def.name] or 0
        weight = weight * (plan.profile.weights[def.feature] or 0) / (1 + count)
        if def.max_per_room and count >= def.max_per_room then weight = 0 end
        if def.feature == plan.focus and not plan.landmark and weight > 0 then
          return part
        end
      end
      if def.preferred_theme == LEVEL.theme_name then weight = weight * 2 end
      if def == previous then weight = weight / 5 end
      total = total + weight
      table.insert(choices, {part=part, limit=total})
    end
  end
  if total == 0 then return end
  -- Local variation must not consume the encounter generator's RNG.
  local sample = (area.id*137 + w.dir*71 + w.outside*13 + w.u1*17 + index*109) % total
  for _,choice in ipairs(choices) do
    if sample < choice.limit then return choice.part end
  end
end

function TAK4_GEOMETRY.slab(LEVEL, T, wall, floor, ceil)
  Fabricate(LEVEL, nil, PREFABS.TAK4_Kit_Slab, T,
            {{ wall=wall, floor=floor or wall, ceil=ceil or wall }})
end

-- A cell may be triangular or have displaced cave corners, so a rectangular
-- box transform cannot fit it. Fit each prefab layer to the exact outline.
-- Retain the planner's exposed surface (including gameplay and sky flags)
-- and the prefab's internal faces. Never copy water textures onto the bed.
function TAK4_GEOMETRY.surface(LEVEL, cell)
  local top, bottom = brushlib.get_top_h(cell), brushlib.get_bottom_h(cell)
  local pool = cell[1].m == "liquid" and top and not bottom
  local fab = Fab_load_map(pool and PREFABS.TAK4_Kit_Pool or PREFABS.TAK4_Kit_Slab)
  local depth = tonumber(PARAM.tak4_liquid_depth) or 256
  local outline, cap, base = {}, nil, nil
  for _,C in ipairs(cell) do
    if C.x then table.insert(outline, C)
    elseif C.t then cap = C
    elseif C.b then base = C end
  end
  for _,B in ipairs(fab.brushes) do
    local low, high = brushlib.get_bottom_h(B), brushlib.get_top_h(B)
    local bed = pool and B[1].m == "solid"
    local fitted = {table.copy(B[1])}
    if not bed and cell[1].m then table.merge(fitted[1], cell[1]) end
    local side
    for _,C in ipairs(B) do
      if C.x then side = C ; break end
    end
    for _,C in ipairs(outline) do
      local V = table.copy(bed and side or C)
      V.x, V.y = C.x, C.y
      if bed then V.uv_mat = nil end
      table.insert(fitted, V)
    end
    for _,C in ipairs(B) do
      if C.t or C.b then
        local outer = (C.t and high == fab.bbox.z2) or (C.b and low == fab.bbox.z1)
        if outer then
          local plane = cap
          if C.b then plane = base end
          if plane then table.insert(fitted, table.copy(plane)) end
        else
          -- Shared pool floor: stretch the water layer, never the bed.
          C.uv_mat = nil
          if C.t then C.t = top-depth else C.b = top-depth end
          if not bed then
            -- The sample .map is water. The generated brush's medium
            -- supplies contents for all faces, including slime and lava.
            C.tex, C.contents = cap.tex, nil
          end
          table.insert(fitted, C)
        end
      end
    end
    Trans.brush(fitted)
  end
end

-- Stable choices per room and functional area, independent of encounter RNG.
local function finish(LEVEL,area,group,variant)
  local palette = TAK4.FINISHES[LEVEL.theme_name] or TAK4.FINISHES.q2base
  local list = palette[group]
  local R = area.room
  local index = (R and R.id or 0)*5 + (variant or 0)
  return list[1+index%#list]
end

function TAK4_GEOMETRY.finish_area(LEVEL,A)
  local R = A.room
  if not R or R.is_cave or R.is_park or R.is_outdoor or A.is_outdoor or
     A.mode ~= "floor" or A.external_sky then return end
  local mat = GAME.MATERIALS[A.ceil_mat]
  if mat and mat.t and mat.t:find("/ceil1_") and A.ceil_mat ~= "_SKY" then
    A.ceil_mat = finish(LEVEL,A,3)
  end
  local floor = GAME.MATERIALS[A.floor_mat]
  if floor and floor.t and (floor.t:find("/floor%d") or floor.t:find("/florr%d")) then
    A.floor_mat = finish(LEVEL,A,2,math.floor((A.floor_h or 0)/64))
  end
end

-- Legacy structural prefabs use the same three sample textures everywhere.
-- Leave mover skins, explicit surface effects and the authored kit intact.
function TAK4_GEOMETRY.dress(LEVEL, R, fab)
  if not R or not R.tak4_plan or not fab.file or fab.file:match("^architecture/") then return end
  local area = {room=R}
  local choices = {
    ["e1u1/ceil1_1"]=finish(LEVEL,area,3),
    ["e1u1/floor3_1"]=finish(LEVEL,area,2),
    ["e1u1/metal1_1"]=finish(LEVEL,area,1),
  }
  for _,B in ipairs(fab.brushes) do
    if B[1].m == "solid" and not B[1].link_entity then
      for _,C in ipairs(B) do
        local key = choices[C.tex]
        if key and not C.surf and not C.value then C.tex = GAME.MATERIALS[key].t end
      end
    end
  end
end

local function clipped_wall_footprint(u1, u2, d1, d2, point, miters)
  local x1,y1 = point(u1,d1)
  local x2,y2 = point(u2,d1)
  local x3,y3 = point(u2,d2)
  local x4,y4 = point(u1,d2)
  local poly = {
    {x=x1,y=y1}, {x=x2,y=y2},
    {x=x3,y=y3}, {x=x4,y=y4}
  }

  for side = 1, 2 do
    local plane = miters[side]
    if plane then
      local clipped, prev = {}, poly[#poly]
      local pv = plane.sign * (plane.nx*(prev.x-plane.x) +
                               plane.ny*(prev.y-plane.y))
      for _,curr in ipairs(poly) do
        local cv = plane.sign * (plane.nx*(curr.x-plane.x) +
                                 plane.ny*(curr.y-plane.y))
        local pin, cin = pv >= -0.0001, cv >= -0.0001
        if pin ~= cin then
          local t = pv / (pv - cv)
          table.insert(clipped, {
            x=prev.x + t*(curr.x-prev.x),
            y=prev.y + t*(curr.y-prev.y)
          })
        end
        if cin then table.insert(clipped, curr) end
        prev, pv = curr, cv
      end
      poly = clipped
    end
  end

  if #poly < 3 then return end
  local area2 = 0
  for i,p in ipairs(poly) do
    local q = poly[i % #poly + 1]
    area2 = area2 + p.x*q.y - q.x*p.y
  end
  if area2 < 0 then
    local reversed = {}
    for i = #poly, 1, -1 do table.insert(reversed, poly[i]) end
    poly = reversed
  end
  return poly
end

local function build_wall(LEVEL, area, w)
  local horizontal = w.dir == 2 or w.dir == 8
  local sign = (w.dir == 2 or w.dir == 4) and 1 or -1
  local function point(u, depth)
    local v = w.outside + sign * depth
    if horizontal then return u,v end
    return v,u
  end

  local prefix = ({q2city="tak4_city_", q2industrial="tak4_ind_"})[LEVEL.theme_name] or "tak4_base_"
  local function placement(u1,u2, d1,d2, z)
    local x1,y1 = point(u1,d1)
    local x2,y2 = point(u2,d2)
    return Trans.box_transform(math.min(x1,x2), math.min(y1,y2),
                               math.max(x1,x2), math.max(y1,y2), z, w.dir)
  end

  local length, height = w.u2-w.u1, w.z2-w.z1
  local material = w.material
  local function emit_mitered(u1,u2, d1,d2, miters)
    local poly = clipped_wall_footprint(u1,u2, d1,d2, point, miters)
    if not poly then return false end
    local brush = {}
    for _,p in ipairs(poly) do table.insert(brush, {x=p.x, y=p.y}) end
    if not w.footing then brushlib.add_bottom(brush, w.z1) end
    brushlib.add_top(brush, w.z2)
    brushlib.set_mat(LEVEL, brush, material, prefix.."wall1")
    Trans.brush(brush)
    return true
  end

  local tex = GAME.MATERIALS[material] and GAME.MATERIALS[material].t
  local role = area.room and area.room.tak4_plan
  if role and role.profile.density > 0 and not w.plain and
     (not tex or tex:find("/comp") or tex:find("/grate") or tex:find("/metal") or
       tex:find("/wslt") or tex:find("/basic") or tex:find("/support")) then
    -- Use the secondary finish on one wall axis, keeping adjoining spans together.
    material = finish(LEVEL,area,1,horizontal and 0 or 1)
  elseif not tex or material:sub(1,1) == "_" or tex:find("/comp") or tex:find("/grate") then
    -- Reserve computer screens for the small framed panels.
    material = prefix..((area.id+w.dir)%3 == 0 and "wall2" or "wall1")
  end
  -- The continuous backing alone seals the room. Relief stays within
  -- the original 16-unit depth reserved by the planner.
  -- Extend 8 units into the void side so CSG does not eat a wall that
  -- only touches a neighboring chunk or floor slab edge-to-edge.
  -- Keep the bay plan continuous across seams in long perimeter walls.
  local start = w.u1
  while start < w.u2 do
    local stop = math.min(start+1024, w.u2)
    if stop < w.u2 and w.u2-stop < 128 then stop = stop-128 end
    local miters = {}
    if start == w.u1 and w.miters then miters[1] = w.miters[1] end
    if stop == w.u2 and w.miters then miters[2] = w.miters[2] end

    if miters[1] or miters[2] then
      if not emit_mitered(start,stop, -8,8, miters) then
        local T = placement(start,stop, -8,8, w.z1)
        T.fitted_z = height
        T.tak4_floor = w.footing
        TAK4_GEOMETRY.slab(LEVEL, T, material, prefix.."wall1", prefix.."wall1")
      end
    else
      local T = placement(start,stop, -8,8, w.z1)
      T.fitted_z = height
      T.tak4_floor = w.footing
      TAK4_GEOMETRY.slab(LEVEL, T, material, prefix.."wall1", prefix.."wall1")
    end
    start = stop
  end

  -- Keep protruding wall relief away from the join. A short flat shoulder
  -- completes the miter through the full wall depth so it cannot read as a
  -- square notch behind an uncut panel.
  local shoulder = math.min(32, length/2)
  local decor_start = w.u1 + (w.miters and w.miters[1] and shoulder or 0)
  local decor_stop = w.u2 - (w.miters and w.miters[2] and shoulder or 0)
  local has_relief = not w.plain and height >= 80 and
                     decor_stop-decor_start >= 96
  if has_relief then
    if w.miters and w.miters[1] then
      emit_mitered(w.u1, w.u1+shoulder, 8,16, {[1]=w.miters[1]})
    end
    if w.miters and w.miters[2] then
      emit_mitered(w.u2-shoulder, w.u2, 8,16, {[2]=w.miters[2]})
    end
  end
  if not has_relief then return end

  local spacing = (area.mode == "scenic" or area.is_outdoor) and 384 or 256
  local decor_length = decor_stop-decor_start
  local bays = math.max(1, math.floor(decor_length/spacing + 0.5))
  local function boundary(i)
    if i == bays then return decor_stop end
    return decor_start + 64 * math.floor(i * decor_length / bays / 64 + 0.5)
  end
  local skin = {trim=prefix.."trim", panel=finish(LEVEL,area,1,3),
                screen=finish(LEVEL,area,4,area.id), lamp=prefix.."light"}
  local previous
  local plan = area.room and area.room.tak4_plan
  for i=1,bays do
    local left, right = boundary(i-1), boundary(i)
    local mid = (left+right)/2
    if i > 1 and (not plan or plan.remaining > 1) then
      local rib = placement(left-8,left+8, 8,16, w.z1)
      rib.fitted_z = height
      Fabricate(LEVEL, area.room, PREFABS.TAK4_Kit_Rib, rib, {skin})
      if plan then plan.remaining = plan.remaining - 1 end
    end
    local part = pick_bay(LEVEL, area, w, i, right-left-32, previous)
    if part then
      local def = part.def
      local offset = def.z_fit and 0 or math.max(0, math.min(def.mount or 0, height-part.height-16))
      local insert = placement(mid-part.width/2,mid+part.width/2, 8,16, w.z1+offset)
      insert.fitted_y = nil -- preserve authored relief and light offsets
      if def.z_fit then insert.fitted_z = height end
      Fabricate(LEVEL, area.room, def, insert, {skin})
      if plan then
        plan.remaining = plan.remaining - part.cost
        plan.used[def.name] = (plan.used[def.name] or 0) + 1
        if def.feature == plan.focus then plan.landmark = def.name end
      end
      previous = def
    end
  end
end

function TAK4_GEOMETRY.build_walls(LEVEL, area, walls, shared_walls)
  table.sort(walls, function(a,b)
    if a.key ~= b.key then return a.key < b.key end
    return a.u1 < b.u1
  end)
  local runs, run = {}, nil
  for _,w in ipairs(walls) do
    if run and run.key == w.key and run.u2 == w.u1 then
      run.u2 = w.u2
    else
      if run then table.insert(runs, run) end
      run = w
    end
  end
  if run then table.insert(runs, run) end

  local function endpoint(w, side)
    if w.dir == 2 or w.dir == 8 then
      return side == 1 and w.u1 or w.u2, w.outside
    end
    return w.outside, side == 1 and w.u1 or w.u2
  end

  local function inward(w, side)
    if w.dir == 2 or w.dir == 8 then
      return side == 1 and 1 or -1, 0
    end
    return 0, side == 1 and 1 or -1
  end

  -- Match perpendicular wall centerlines at their endpoints, including
  -- adjoining areas whose walls are collected in separate render passes.
  -- Complementary 45-degree cuts miter both convex and concave joins.
  for i,w in ipairs(runs) do
    w.miters = {}
    local horizontal = w.dir == 2 or w.dir == 8
    for side = 1, 2 do
      local x, y = endpoint(w, side)
      local rx, ry = inward(w, side)
      local matches, seen = {}, {}
      for j,v in ipairs(runs) do
        if i ~= j then
          local v_horizontal = v.dir == 2 or v.dir == 8
          if horizontal ~= v_horizontal and w.z1 == v.z1 and w.z2 == v.z2 then
            for vside = 1, 2 do
              local vx, vy = endpoint(v, vside)
              if x == vx and y == vy then
                local qx, qy = inward(v, vside)
                local key = qx .. ":" .. qy
                if not seen[key] then
                  seen[key] = true
                  table.insert(matches, {x=qx, y=qy})
                end
              end
            end
          end
        end
      end
      for _,v in ipairs(shared_walls or {}) do
        local v_horizontal = v.dir == 2 or v.dir == 8
        if horizontal ~= v_horizontal and w.z1 == v.z1 and w.z2 == v.z2 then
          for vside = 1, 2 do
            local vx, vy = endpoint(v, vside)
            if x == vx and y == vy then
              local qx, qy = inward(v, vside)
              local key = qx .. ":" .. qy
              if not seen[key] then
                seen[key] = true
                table.insert(matches, {x=qx, y=qy})
              end
            end
          end
        end
      end
      if #matches == 1 then
        local nx, ny = rx-matches[1].x, ry-matches[1].y
        local dot = nx*rx + ny*ry
        if dot ~= 0 then
          w.miters[side] = {
            x=x, y=y, nx=nx, ny=ny, sign=dot > 0 and 1 or -1
          }
        end
      end
    end
    if not w.miters[1] and not w.miters[2] then w.miters = nil end
  end

  for _,w in ipairs(runs) do build_wall(LEVEL, area, w) end
end

-- A glass window blocks movement but connects BSP areas. Only one
-- direction of a window pair is marked "window".
function TAK4_GEOMETRY.shared_window(R, other)
  if not R or not other then return false end
  for _,A in pairs(R.areas) do
    for _,E in pairs(A.edges) do
      if E.peer and E.peer.area.room == other and
         (E.kind == "window" or E.peer.kind == "window") then
        return true
      end
    end
  end
  return false
end

local function rectangle(brush)
  local first = brush[1].m and 2 or 1
  local a,b,c,d = brush[first], brush[first+1], brush[first+2], brush[first+3]
  if not (d and d.x and a.x and b.x and c.x) then return end
  if a.x ~= d.x or b.x ~= c.x or a.y ~= b.y or c.y ~= d.y or
     a.x >= b.x or a.y >= d.y then return end

  -- Only accept the plain side attributes produced by seed/cell rendering.
  -- Explicit UVs, slopes and custom edges need their own planes.
  for i,C in ipairs(brush) do
    if C.slope or C.uv_mat or C.link_entity then return end
    if C.x then
      if i > first+3 then return end
      for k in pairs(C) do
        if k ~= "x" and k ~= "y" and k ~= "__dir" and k ~= "tex" and k ~= "v1" then return end
      end
    end
  end
  return { x1=a.x, y1=a.y, x2=c.x, y2=c.y, brush=brush, first=first }
end

local function compatible(a, b)
  if #a ~= #b then return false end
  for i,A in ipairs(a) do
    local B = b[i]
    for k,v in pairs(A) do
      if k ~= "x" and k ~= "y" and B[k] ~= v then return false end
    end
    for k in pairs(B) do
      if A[k] == nil then return false end
    end
  end
  return true
end

-- Combine only complete shared edges. A partial match would fill a
-- corner, potentially closing a stairwell or a room-over-room opening.
local function sweep(rects, along, finish, across, far)
  table.sort(rects, function(a,b)
    if a[across] ~= b[across] then return a[across] < b[across] end
    if a[far] ~= b[far] then return a[far] < b[far] end
    return a[along] < b[along]
  end)
  local result = {}
  for _,r in ipairs(rects) do
    local prev = result[#result]
    -- Match the writer's span limit. Once a whole scenic strip has
    -- become a single brush, a limit on later merges cannot shorten it.
    if prev and r[finish]-prev[along] <= 1024 and
       prev[finish] == r[along] and prev[across] == r[across] and
       prev[far] == r[far] and compatible(prev.brush, r.brush) then
      prev[finish] = r[finish]
    else
      table.insert(result, r)
    end
  end
  return result
end

-- One batch per area, surface and lighting pass. Submit irregular cells
-- immediately so their original shape and face data are left intact.
function TAK4_GEOMETRY.batch(emit, enabled)
  if GAME.format ~= "4TAK" or not enabled then
    return emit, function() end
  end
  local rects = {}
  local function submit(brush)
    local r = rectangle(brush)
    if r then table.insert(rects, r) else emit(brush) end
  end
  local function flush()
    local rows = sweep(rects, "x1", "x2", "y1", "y2")
    for _,r in ipairs(sweep(rows, "y1", "y2", "x1", "x2")) do
      local B, i = brushlib.copy(r.brush), r.first
      B[i+1].x, B[i+2].x = r.x2, r.x2
      B[i+2].y, B[i+3].y = r.y2, r.y2
      emit(B)
    end
    rects = {}
  end
  return submit, flush
end
