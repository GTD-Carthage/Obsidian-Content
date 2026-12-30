-- Propose functions during growth, then reconcile with progression.
TAK4_FACILITY = {}

local profiles = {}
local function role(name, density, focus, console, pipe, vent, frame, fan, lever)
  profiles[name] = { density=density, focus=focus, fan=fan,
    weights={light=1, console=console, pipe=pipe, vent=vent, frame=frame,
             lever=lever or 0} }
end

role("receiving",   1, "frame",   1,0,1,3)
role("security",    2, "console", 3,0,1,2,nil,1)
role("dispatch",    2, "console", 4,0,1,2,nil,1)
role("freight",     1, "frame",   1,1,1,4,2,1)
role("transit",     1, "frame",   1,0,2,3)
role("storage",     1, "frame",   0,1,1,3)
role("processing",  2, "pipe",    1,4,2,1,3,1)
role("power",       2, "pipe",    1,5,1,2,4,2)
role("control",     2, "console", 5,0,2,1,nil,2)
role("ventilation", 2, "vent",    0,2,5,1,6)
role("maintenance", 1, "vent",    0,3,3,1,5,1)
role("drainage",    1, "pipe",    0,5,1,0,2)
role("passage",     0.5,"light",  0,0,1,1)
role("yard",        0.6,"frame",  0,1,0,2)
role("cavern",      0, nil,       0,0,0,0)
role("wilderness",  0, nil,       0,0,0,0)

local neighbors = {
  receiving={"storage","processing","security"}, security={"control","maintenance"},
  storage={"freight","processing"}, processing={"control","ventilation","power"},
  power={"ventilation","maintenance"}, control={"processing","security"},
  freight={"storage","transit","processing"}, transit={"freight","security"},
  drainage={"maintenance","processing"}, ventilation={"maintenance","power"},
  dispatch={"control","security"}, yard={"freight","storage","processing","security"},
  maintenance={"ventilation","drainage","power"},
}
local candidates = {"processing","storage","power","control","ventilation","maintenance","security"}

-- A weighted draw without sorting or building a second list of candidates.
-- Keep the highest ticket. Independent exponential clocks give each choice
-- probability weight / sum(weights), even with very uneven weights.
function TAK4_FACILITY.ticket(weight)
  return weight / -math.log(math.clamp(0.0000001, gui.random(), 0.9999999))
end

-- Only score leaves the quest splitter already proved eligible. Measure
-- detour length on the near side of the proposed lock, including junctions.
function TAK4_FACILITY.goal_weights(LEVEL, info)
  local start = info.before_R
  local queue, distance, branches = {start}, {[start]=0}, {[start]=0}
  for _,R in ipairs(queue) do
    for _,C in ipairs(R.conns) do
      local N = C:other_room(R)
      if N and info.before[N.id] and not distance[N] and not C.lock and not C.is_secret then
        distance[N] = distance[R]+1
        branches[N] = branches[R] + (#R.conns >= 3 and 1 or 0)
        table.insert(queue,N)
      end
    end
  end
  local progression = #GAME.levels > 1 and LEVEL.game_along or 0.5
  local reach = rand.sel(25, 0.2, 0.4 + progression)
  local weights = {}
  for _,R in pairs(info.leafs) do
    local depth = math.min(5,distance[R] or 0)
    weights[R] = (1 + reach*depth + 0.7*(branches[R] or 0)) *
                 (1 + math.min(5,R:usable_chunks())*0.16)
  end
  return weights
end

-- Growth limits are in seed area and floor groups. Rise is relative to
-- the source of a stair rule; never change the height of a fitted mover.
local layouts = {}
local function layout(name, size, floors, height, stairs, rise, lift, bypass)
  layouts[name] = {size=size, floors=floors, height=height, stairs=stairs,
                   rise=rise, lift=lift, bypass=bypass}
end
layout("receiving",   0.90, 0,160,0.7,nil,0.5,0)
layout("security",    0.80, 0,144,0.8,  1,0.2,0)
layout("dispatch",    0.95, 0,160,1.0,  1,0.5,0)
layout("freight",     1.50, 1,640,1.8,nil,6.0,2)
layout("transit",     1.10, 1,224,1.6,nil,4.0,2)
layout("storage",     1.15, 0,192,0.8,nil,2.0,1)
layout("processing",  1.25, 1,256,1.6, -1,1.5,2)
layout("power",       1.20, 1,256,1.5, -1,1.5,1)
layout("control",     0.85, 1,160,1.6,  1,0.4,1)
layout("ventilation", 1.05, 0,224,1.2,nil,0.7,2)
layout("maintenance", 0.75, 0,128,1.2, -1,0.3,4)
layout("drainage",    1.05, 1,192,1.5, -1,0.4,2)

function TAK4_FACILITY.propose(LEVEL,R)
  if LEVEL.is_procedural_gotcha or R.is_street then return end
  local parent = R.grow_parent
  if R.is_cave or R.is_park then return end
  if R.is_outdoor then R.tak4_role = "yard" ; return end
  if R.is_hallway then R.tak4_role = parent and parent.tak4_role ; return end
  if R.is_start then R.tak4_role = "receiving"
  elseif R.is_exit then R.tak4_role = "dispatch"
  else
    local choices = (parent and neighbors[parent.tak4_role]) or {}
    -- Keep some probability outside the preferred adjacency list.
    local used = {}
    for _,N in ipairs(LEVEL.rooms) do
      if N.grow_parent == parent and N.tak4_layout then used[N.tak4_role] = true end
    end
    local pool = table.copy(candidates)
    for _,name in ipairs(choices) do table.add_unique(pool,name) end
    local weights = {}
    local along = math.min(1,#LEVEL.rooms / math.max(1,LEVEL.max_rooms))
    for i,name in ipairs(pool) do
      local weight = table.has_elem(choices,name) and 7 or 1
      if layouts[name].height >= 224 then weight = weight * (0.75+along) end
      if used[name] then weight = weight * 0.25 end
      weights[i] = weight
    end
    R.tak4_role = pool[rand.index_by_probs(weights)]
  end
  R.tak4_layout = layouts[R.tak4_role]
end

function TAK4_FACILITY.transport_weights(name, matches)
  local plan = layouts[name]
  local weights = {}
  for key,prob in pairs(matches) do
    local def = PREFABS[key]
    local factor = 1
    if def and def.transport then
      factor = plan.lift
    elseif def and def.delta_h then
      if plan.height >= 224 and def.delta_h >= 64 then factor = 1.5 end
      if plan.height <= 160 and def.delta_h > 64 then factor = 0.25 end
    end
    weights[key] = prob * factor
  end
  return weights
end

local function fixed_role(R)
  if R.is_cave then return "cavern" end
  if R.is_park then return "wilderness" end
  if R.is_outdoor then return "yard" end
  if R.is_hallway then return "passage" end
  if R.is_start then return "receiving" end
  if R.is_exit then return "dispatch" end
  if R.is_secret then return "maintenance" end
  if R.tak4_layout then return R.tak4_role end
  for _,A in ipairs(R.areas) do
    if A.mode == "liquid" then return "drainage" end
  end
end

function TAK4_FACILITY.plan(LEVEL)
  LEVEL.tak4_motion = {}
  LEVEL.tak4_fixtures = {}
  LEVEL.tak4_lamps = {sconce=0, ceiling=0, post=0}
  -- Actual progression is known now. Rooms on the way back from a goal
  -- are good candidates for a second approach or a view across the hub.
  for _,R in ipairs(LEVEL.rooms) do
    R.tak4_returns = 0
  end
  for _,R in ipairs(LEVEL.rooms) do
    for _,goal in ipairs(R.goals or {}) do
      for _,hub in ipairs(goal.backtrack or {}) do
        hub.tak4_returns = hub.tak4_returns + 1
      end
    end
  end
  local pace = rand.range(0.65,1.35)
  for _,R in ipairs(LEVEL.rooms) do
    local along = R.lev_along or 0.5
    local arrivals = LEVEL.tak4_hub and R.is_start and 1 or 0
    local hub = math.min(3,arrivals + R.tak4_returns + math.max(0,#R.conns-2))
    local circulation = (R.tak4_layout and R.tak4_layout.bypass or 0) + hub
    R.tak4_flow = {
      hub = hub,
      loop = pace*(1 + circulation + 2*along),
      balcony = 3 + 4*(1-along) + hub,
      bridge = pace*(2 + 3*along + 2*circulation),
      upper_room = 2 + 4*along + (R.tak4_role == "control" and 4 or 0),
      gallery = 3 + 2*hub,
    }
    gui.printf("4TAK flow: %s progress=%.2f returns=%d loop=%.2f\n",
      R.name,along,R.tak4_returns,R.tak4_flow.loop)
  end
  local counts = {}
  local function assign(R, name)
    local p = assert(profiles[name])
    -- A freight hall can become the exit. Keep its planned section and
    -- circulation, while dressing the objective as dispatch.
    local budget = math.ceil(math.sqrt(#R.areas + (R.svolume or 0)) * 3 * p.density)
    R.tak4_plan = {name=name, profile=p, focus=p.focus, used={}, budget=budget, remaining=budget}
    counts[name] = (counts[name] or 0) + 1
  end
  for _,R in ipairs(LEVEL.rooms) do
    local name = fixed_role(R)
    if name then assign(R,name) end
  end
  for _,R in ipairs(LEVEL.rooms) do
    if not R.tak4_plan then
      local best, score
      for i,name in ipairs(candidates) do
        local s = (R.id*13 + i*7)%5 - 4*(counts[name] or 0)
        if name == "processing" and R.svolume >= 20 then s = s + 5 end
        if name == "control" and #R.conns >= 3 then s = s + 4 end
        for _,C in pairs(R.conns) do
          local N = C:other_room(R)
          local adj = N and N.tak4_plan
          if adj and (table.has_elem(neighbors[adj.name] or {}, name) or
                      table.has_elem(neighbors[name] or {}, adj.name)) then s = s + 6 end
        end
        if not score or s > score then best, score = name,s end
      end
      assign(R,best)
    end
  end
end

-- Trace a pre-existing unlocked route. A new arch can only shorten a
-- route already usable in this quest. Never cross keys or secret gates.
local function open_path(src,dst)
  if not src.quest or src.quest ~= dst.quest then return end
  local queue, seen = {src}, {[src]=true}
  for _,R in ipairs(queue) do
    for _,C in ipairs(R.conns) do
      local N = C:other_room(R)
      if N and not seen[N] and not C.lock and not C.is_secret and
         C.kind ~= "teleporter" and not N.is_secret and N.quest == src.quest then
        seen[N] = C
        if N == dst then
          local path = {}
          while N ~= src do
            local edge = seen[N]
            table.insert(path,edge)
            N = edge:other_room(N)
          end
          return path
        end
        table.insert(queue,N)
      end
    end
  end
end

local function landing(S,dir)
  if not S or S.top or S.diagonal or S.is_dead or S.must_walk or S.edge[dir] then return end
  local A = S.area
  local R = A and A.room
  if not R or not R.tak4_layout or R.is_secret or R.is_exit or (R.is_start and R.tak4_returns == 0) or
     A.mode ~= "floor" or not A.floor_h or not A.ceil_h or A.ceil_h-A.floor_h < 128 then return end
  local C = S.chunk
  if C and (C.kind ~= "floor" or C.is_bossy or (C.content and C.content ~= "NOTHING")) then return end
  return R
end

function TAK4_FACILITY.connect(LEVEL,SEEDS)
  local best, pairs_seen, options = nil, {}, {}
  for _,R in ipairs(LEVEL.rooms) do
    gui.printf("4TAK growth: %s %s -> %s size=%g/%g floor=%g..%g ceiling=%g..%g\n",
      R.name,R.tak4_role or "-",R.tak4_plan.name,R.svolume,R.size_limit,
      R.min_floor_h,R.max_floor_h,R.min_ceil_h,R.max_ceil_h)
    for _,C in ipairs(R.stairs or {}) do
      if C.prefab_def and C.area and not C.area.is_dead then
        gui.printf("4TAK transport: %s %s rise=%g\n", R.name,C.prefab_def.name,C.prefab_def.delta_h)
      end
    end
    for _,A in ipairs(R.areas) do
      TAK4_GEOMETRY.finish_area(LEVEL,A)
      for _,S in ipairs(A.seeds) do
        for _,dir in ipairs({6,8}) do
          if landing(S,dir) ~= R then goto skip end
          local T = S:raw_neighbor(dir,1,SEEDS)
          local N = landing(T,10-dir)
          if not N or N == R or A.floor_h ~= T.area.floor_h then goto skip end
          local path = open_path(R,N)
          if not path then goto skip end
          local score = #path*3 + R.tak4_flow.loop + N.tak4_flow.loop
          if #path == 1 then
            local C = path[1]
            if C.kind ~= "edge" or C.is_door then goto skip end
            local E = C.R1 == R and C.E1 or C.E2
            local dist = math.abs(S.sx-E.S.sx) + math.abs(S.sy-E.S.sy) - E.long
            if dist < 2 then goto skip end
            score = score + math.min(5,dist)
          end
          -- 192 clearance: the bypass arch needs a 2-seed wall run.
          local S2 = S:raw_neighbor(geom.RIGHT[dir],1,SEEDS)
          local N2 = S2 and landing(S2:raw_neighbor(dir,1,SEEDS),10-dir)
          if not S2 or not N2 or N2 ~= N or S2.no_assignment then goto skip end
          -- Long shared walls get one vote, not one per seed.
          local id = math.min(R.id,N.id)..":"..math.max(R.id,N.id)
          local option = pairs_seen[id]
          if not option then
            option = {long=2,kind="edge",score=0}
            pairs_seen[id] = option
            table.insert(options,option)
          end
          if score > option.score then
            option.R1,option.R2,option.S,option.dir = R,N,S,dir
            option.path,option.score = path,score
          end
          ::skip::
        end
      end
    end
  end
  if #options == 0 then gui.printf("4TAK bypass: no eligible shared edge\n") ; return end
  local ticket = TAK4_FACILITY.ticket(5) -- retain the original route sometimes
  for _,option in ipairs(options) do
    local t = TAK4_FACILITY.ticket(option.score)
    if t > ticket then best,ticket = option,t end
  end
  if not best then gui.printf("4TAK bypass: kept original route\n") ; return end
  local C = Connect_directly(best,LEVEL,SEEDS)
  C.is_cycle, C.tak4_bypass, C.door_h = true,true,C.A1.floor_h
  local arch_def = PREFABS.TAK4_Arch_1
  if not arch_def or (arch_def.use_prob or 0) == 0 then
    -- fallback: any enabled arch fab (name changed / checker-disabled)
    for _, d in pairs(PREFABS) do
      if d.kind == "arch" and (d.use_prob or 0) > 0 then arch_def = d ; break end
    end
  end
  C.E1.prefab_def = assert(arch_def, "no enabled arch prefab for bypass")
  C.E1.wall_mat = Junction_calc_wall_tex(C.A1,C.A2)
  C.E2.wall_mat = Junction_calc_wall_tex(C.A2,C.A1)
  for _,edge in ipairs(best.path) do edge.tak4_loop = true end
  gui.printf("4TAK bypass: %s -> %s at %d,%d dir=%d z=%g original edges=%d\n",
    C.R1.name,C.R2.name,best.S.sx,best.S.sy,best.dir,C.door_h,#best.path)
end

-- Keep overhead installations away from moving models. Use the whole
-- vertical column for lifts and the full route envelope for trains.
local movers = {func_door=true, func_door_rotating=true, func_door_secret=true,
  func_door_secret2=true, func_plat=true, func_plat2=true, func_train=true,
  func_rotating=true, func_button=true}

local tints = {
  blue="0.58 0.77 1", white="0.91 0.95 1", green="0.66 1 0.8",
  beige="1 0.88 0.72", orange="1 0.61 0.34", yellow="1 0.8 0.49", red="1 0.39 0.28",
}

function TAK4_FACILITY.light(LEVEL,room,fab,T)
  local role = room and room.tak4_plan and room.tak4_plan.name
  local lamps = LEVEL.tak4_lamps
  if fab.file == "architecture/ceiling_twin.map" then lamps.ceiling=lamps.ceiling+1 end
  if fab.file == "architecture/sconce.map" then lamps.sconce=lamps.sconce+1 end
  if fab.file == "architecture/yard_post.map" then lamps.post=lamps.post+1 end
  for _,E in ipairs(fab.entities) do
    if E.id == "light" then
      -- q2tool consumes _color. Unprefixed color is an invalid game field.
      E._color, E.color = E._color or E.color, nil
      if fab.file == "architecture/ceiling_twin.map" then
        E._color = tints[T.tak4_tint] or (role == "freight" and tints.beige or tints.white)
        E.light = math.floor(math.clamp(180,(T.tak4_throw or 192)+64,560))
      elseif fab.file == "architecture/sconce.map" then
        E._color = role == "security" and tints.blue or role == "power" and tints.orange or E._color
      elseif fab.file == "architecture/strip.map" then
        E.light = 145
        E._color = role == "dispatch" and tints.beige or tints.blue
      elseif fab.file == "architecture/console.map" then
        E._color = tints.green
        E.light = 110
      end
    end
  end
end

function TAK4_FACILITY.record(LEVEL, fab)
  if fab.kind == "light" or fab.kind == "fixture" then
    for _,B in ipairs(fab.brushes) do
      local x,y,X,Y = brushlib.bbox(B)
      table.insert(LEVEL.tak4_fixtures,{x=x,y=y,X=X,Y=Y})
    end
    for _,E in ipairs(fab.entities) do
      if E.id == "light" then
        table.insert(LEVEL.tak4_fixtures,{x=E.x,y=E.y,X=E.x,Y=E.y})
      end
    end
  end
  for _,E in ipairs(fab.entities) do
    if movers[E.id] and E.link_id then
      local x,y,X,Y = math.huge,math.huge,-math.huge,-math.huge
      for _,B in ipairs(fab.brushes) do
        if B[1].link_entity == E.link_id then
          local a,b,c,d = brushlib.bbox(B)
          x,y,X,Y = math.min(x,a),math.min(y,b),math.max(X,c),math.max(Y,d)
        end
      end
      if X > x then
        local dx,dy = X-x,Y-y
        if E.id == "func_train" then
          for _,P in ipairs(fab.entities) do
            if P.id == "path_corner" then
              -- train_resume aligns the model minimum, not the rotated
              -- local corner. All freight stops share the same XY bounds.
              if fab.file == "architecture/freight.map" then P.x,P.y = x,y end
              x,y = math.min(x,P.x),math.min(y,P.y)
              X,Y = math.max(X,P.x+dx),math.max(Y,P.y+dy)
            end
          end
        elseif E.id == "func_rotating" or E.id == "func_door_rotating" then
          local r = math.sqrt(math.max(X-E.x,E.x-x)^2 + math.max(Y-E.y,E.y-y)^2)
          x,y,X,Y = E.x-r,E.y-r,E.x+r,E.y+r
        elseif E.id:find("^func_door") then
          x,y,X,Y = x-dx,y-dy,X+dx,Y+dy
        end
        table.insert(LEVEL.tak4_motion,{x=x,y=y,X=X,Y=Y,id=E.id})
      end
    end
  end
end

local function clear(LEVEL,A,S)
  if not S or S.area ~= A or S.is_dead or S.diagonal or S.top or
     S.must_walk or S:z_span_count() > 0 then return false end
  local C = S.chunk
  if C and (C.kind ~= "floor" or C.is_bossy or (C.content and C.content ~= "NOTHING")) then
    return false
  end
  local ceil = C and C.ceil_above
  if ceil and ceil.content and ceil.content ~= "NOTHING" and
     not (ceil.prefab_def and ceil.prefab_def.kind == "light") then return false end
  for _,E in pairs(S.edge or {}) do if E.conn then return false end end
  for _,m in ipairs(LEVEL.tak4_motion) do
    if S.x1 < m.X+16 and S.x2 > m.x-16 and S.y1 < m.Y+16 and S.y2 > m.y-16 then return false end
  end
  return true
end

local function yard_lighting(LEVEL,R,SEEDS)
  if not R.is_outdoor or R.is_cave then return end
  local placed = {}
  for _,A in ipairs(R.areas) do
    if A.mode ~= "floor" or not A.floor_h or A.ceil_mat ~= "_SKY" and not A.is_outdoor then goto next_area end
    local z = A.floor_h
    for _,S in ipairs(A.seeds) do
      if S.diagonal or S.is_dead or S.x2-S.x1 ~= 128 or S.y2-S.y1 ~= 128 then goto next_cell end
      local cx,cy = S.x1+64,S.y1+64
      if not LEVEL.tak4_sun and not gui.trace_ray(cx,cy,z+16,cx,cy,z+108,"p") then
        -- Match Quake II's world _sun target plus a named light source.
        local sun_target = "tak4_daylight_target"
        gui.property("_sun",sun_target)
        gui.property("_sun_color","1 0.91 0.77")
        gui.property("_sun_light","380")
        gui.property("_sun_ambient","20")
        raw_add_entity({id="light",x=cx-24,y=cy+16,z=z+100,
          targetname="tak4_daylight_source",target=sun_target})
        raw_add_entity({id="info_null",x=cx+24,y=cy-16,z=z+36,
          targetname=sun_target})
        LEVEL.tak4_sun = true
      end
      if R.is_park or not clear(LEVEL,A,S) then goto next_cell end
      -- Place the footing against the perimeter, with the lamp facing in.
      -- Leave the remaining 80 units open even if the next cell is occupied.
      for _,dir in ipairs({2,4,6,8}) do
        local N = S:raw_neighbor(dir,1,SEEDS)
        local P = S:raw_neighbor(10-dir,1,SEEDS)
        if (N and N.area == A) or not P or P.area ~= A then goto next_edge end
        local dx = dir == 4 and 1 or dir == 6 and -1 or 0
        local dy = dir == 2 and 1 or dir == 8 and -1 or 0
        local x,y = cx-32*dx,cy-32*dy
        for _,L in ipairs(placed) do
          if (x-L.x)^2+(y-L.y)^2 < 384^2 then goto next_edge end
        end
        for _,u in ipairs({-10,0,10}) do
          for _,v in ipairs({-10,10,34}) do
            local a,b = x+u*dy+v*dx,y+u*dx+v*dy
            if gui.trace_ray(a,b,z+1,a,b,z+110,"p") or
               not gui.trace_ray(a,b,z+1,a,b,z-4,"p") then goto next_edge end
          end
        end
        Fabricate(LEVEL,R,PREFABS.TAK4_Yard_Post,Trans.spot_transform(x,y,z,dir),{})
        table.insert(R.solid_ents,{x=x,y=y,r=14,z=z,h=108})
        table.insert(placed,{x=x,y=y})
        if #placed >= 3 then return end
        break
        ::next_edge::
      end
      ::next_cell::
    end
    ::next_area::
  end
end

-- Longest straight runs of clear floor seeds along a wall, in both
-- axes.  A run is {axis="x"|"y", seeds, len, z, walldir}; walldir is
-- the compass direction from the run toward the wall (2/8 for x-runs,
-- 4/6 for y-runs).
local function wall_runs(LEVEL, SEEDS, A)
  local runs = {}
  local function wall_side(S, dir)
    local N = S:raw_neighbor(dir, 1, SEEDS)
    return (not N) or N.area ~= A
  end
  local function scan(axis, groups, walldirs)
    for _, row in pairs(groups) do
      table.sort(row, function(a, b)
        return axis == "x" and a.sx < b.sx or a.sy < b.sy
      end)
      local cur, curwall = {}, nil
      local function flush()
        if #cur >= 3 then
          local f, l = cur[1], cur[#cur]
          table.insert(runs, { axis = axis, seeds = cur, walldir = curwall,
            len = #cur * 128, z = A.floor_h,
            x1 = math.min(f.x1, l.x1), y1 = math.min(f.y1, l.y1),
            x2 = math.max(f.x2, l.x2), y2 = math.max(f.y2, l.y2) })
        end
        cur, curwall = {}, nil
      end
      for _, S in ipairs(row) do
        local wd = nil
        for _, d in ipairs(walldirs) do
          if wall_side(S, d) then wd = d break end
        end
        if clear(LEVEL, A, S) and wd and wd == curwall and #cur > 0 and
           ((axis == "x" and S.sx == cur[#cur].sx + 1) or
            (axis == "y" and S.sy == cur[#cur].sy + 1)) then
          table.insert(cur, S)
        elseif clear(LEVEL, A, S) and wd then
          flush()
          cur, curwall = {S}, wd
        else
          flush()
        end
      end
      flush()
    end
  end
  local rows, cols = {}, {}
  for _, S in ipairs(A.seeds) do
    rows[S.sy] = rows[S.sy] or {}
    table.insert(rows[S.sy], S)
    cols[S.sx] = cols[S.sx] or {}
    table.insert(cols[S.sx], S)
  end
  scan("x", rows, {2, 8})
  scan("y", cols, {4, 6})
  table.sort(runs, function(a, b) return a.len > b.len end)
  return runs
end

local function reserve_run(LEVEL, A, run, top, name)
  for _, S in ipairs(run.seeds) do
    S:add_z_span({z1 = run.z, z2 = run.z + top, owner = A,
                  kind = "machinery", name = name})
    table.insert(A.room.solid_ents,
      {x = (S.x1 + S.x2) / 2, y = (S.y1 + S.y2) / 2, r = 64,
       z = run.z, h = top})
  end
end

-- Cross-room machinery routes, planned pre-render (called from
-- Room_build_all after TAK4_FACILITY.connect).  A route is an
-- ordered list of adjacent clear floor seeds, possibly bending,
-- possibly crossing several rooms at one floor level.  Route seeds
-- are reserved with machinery z-spans, and junctions along the
-- route are forced open (full 128 width, no door frames) at render
-- time via S.tak4_route_open marks.  Boundary crossings are only
-- allowed between rooms already connected by an unlocked route, so
-- a train corridor can never bypass a quest lock.
--
-- Minimum dimensions: trains need a 1-seed-wide corridor with 128
-- clear height along the whole route (bed cap 96 + margin); bends
-- open the corner seed on all sides for the car sweep.  Conveyors
-- need 64 clear height.  Stations (train stops) additionally use
-- the seed beside the track for the platform.

local ROUTE_DIRS = {{1, 0, 4}, {-1, 0, 6}, {0, 1, 2}, {0, -1, 8}}

local function route_seed_ok(S, min_clear)
  if not S or S.is_dead or S.diagonal or S.top then return false end
  local A = S.area
  if not A or A.mode ~= "floor" or A.is_outdoor or A.is_cave or
     not A.floor_h or not A.ceil_h then return false end
  if A.ceil_h - A.floor_h < min_clear then return false end
  local R = A.room
  if not R or R.is_secret or R.is_outdoor or R.is_cave then return false end
  local C = S.chunk
  if C and (C.kind ~= "floor" or C.is_bossy) then return false end
  if S:z_span_count() > 0 then return false end
  return true
end

-- Decorative chunk content on a route seed gets buried by the track
-- bed; allow it (the planner penalises such seeds) but never bossy
-- or non-floor chunks.
local function route_seed_penalty(S)
  local C = S.chunk
  local p = (C and C.content and C.content ~= "NOTHING") and 40 or 0
  -- must_walk seeds are the well-connected interior/doorway seeds a
  -- route needs; allow them, with a small preference for others
  if S.must_walk then p = p + 5 end
  return p
end

local function unlocked_components(LEVEL)
  local comp, id = {}, 0
  for _, R in ipairs(LEVEL.rooms) do
    if not comp[R] then
      id = id + 1
      local queue = {R}
      comp[R] = id
      for _, X in ipairs(queue) do
        for _, C in ipairs(X.conns or {}) do
          local N = C:other_room(X)
          if N and not comp[N] and not C.lock and not C.is_secret and
             C.kind ~= "teleporter" and N.quest == X.quest then
            comp[N] = id
            table.insert(queue, N)
          end
        end
      end
    end
  end
  return comp
end

local function plan_one_route(LEVEL, SEEDS, comp, opts)
  local function seed_at(sx, sy)
    local c = SEEDS[sx]
    local N = type(c) == "table" and c[sy]
    return type(N) == "table" and N or nil
  end
  local function role_of(S)
    local R = S.area and S.area.room
    return R and R.tak4_plan and R.tak4_plan.name
  end
  -- Dijkstra over (seed, incoming dir) states, run per source seed:
  -- a multi-source run would make every path short by construction,
  -- but we want genuinely long routes between terminal rooms.
  -- State record: {S, dir, cost, steps, bends, roomchg, prev}
  local sources = {}
  for sx, col in pairs(SEEDS) do
    if type(col) == "table" then
      for sy, S in pairs(col) do
        if S.sx == sx and S.sy == sy and not opts.reserved[S] and
           opts.roles[role_of(S) or ""] and route_seed_ok(S, opts.min_clear) then
          sources[#sources + 1] = S
        end
      end
    end
  end
  local best, best_score
  for _, SRC in ipairs(sources) do
    local states, open = {}, {}
    local function add_state(rec)
      local key = rec.S.sx .. "," .. rec.S.sy .. "," .. rec.dir
      local old = states[key]
      if not old or rec.cost < old.cost then
        rec.key = key
        states[key] = rec
        open[#open + 1] = rec
      end
    end
    add_state({S = SRC, dir = 0, cost = 0, steps = 1, bends = 0, roomchg = 0})
    while #open > 0 do
      local bi = 1
      for i = 2, #open do if open[i].cost < open[bi].cost then bi = i end end
      local cur = table.remove(open, bi)
      if states[cur.key] ~= cur then goto cont end
      local S = cur.S
      -- candidate terminal: different room, terminal role, long enough
      if cur.steps >= opts.min_seeds and cur.roomchg >= 1 and
         opts.roles[role_of(S) or ""] then
        local score = cur.steps * 10 - cur.bends * 20 + cur.roomchg * 10
        if not best_score or score > best_score then
          best, best_score = cur, score
        end
      end
      for _, d in ipairs(ROUTE_DIRS) do
        local N = seed_at(S.sx + d[1], S.sy + d[2])
        -- simple paths only: never revisit a seed already on the path
        local revisit, wst = false, cur
        while wst do
          if wst.S == N then revisit = true break end
          wst = wst.prev
        end
        if N and not revisit and not opts.reserved[N] and route_seed_ok(N, opts.min_clear) and
           N.area.floor_h == S.area.floor_h then
          local same_room = N.area.room == S.area.room
          if same_room or comp[N.area.room] == comp[SRC.area.room] then
            local bends = cur.bends + ((cur.dir ~= 0 and cur.dir ~= d[3]) and 1 or 0)
            if bends <= opts.max_bends then
              add_state({S = N, dir = d[3],
                         cost = cur.cost + 10 + (cur.dir ~= 0 and cur.dir ~= d[3] and 25 or 0) +
                                (same_room and 0 or 15) + route_seed_penalty(N),
                         steps = cur.steps + 1, bends = bends,
                         roomchg = cur.roomchg + (same_room and 0 or 1),
                         prev = cur})
            end
          end
        end
      end
      ::cont::
    end
  end
  if not best then return nil end
  local seeds, st = {}, best
  while st do
    table.insert(seeds, 1, st.S)
    st = st.prev
  end
  return {seeds = seeds, z = seeds[1].area.floor_h}
end

local function route_corners(route)
  local idx = {1, #route.seeds}
  for i = 2, #route.seeds - 1 do
    local a, b, c = route.seeds[i - 1], route.seeds[i], route.seeds[i + 1]
    local d1x, d1y = b.sx - a.sx, b.sy - a.sy
    local d2x, d2y = c.sx - b.sx, c.sy - b.sy
    if d1x ~= d2x or d1y ~= d2y then table.insert(idx, i) end
  end
  table.sort(idx)
  return idx
end

local function reserve_route(route, top, name)
  for _, S in ipairs(route.seeds) do
    S:add_z_span({z1 = route.z, z2 = route.z + top, owner = S.area,
                  kind = "machinery", name = name})
    table.insert(S.area.room.solid_ents,
      {x = (S.x1 + S.x2) / 2, y = (S.y1 + S.y2) / 2, r = 64,
       z = route.z, h = top})
    S.tak4_route_open = S.tak4_route_open or {}
  end
  local function open_between(A, B)
    for _, d in ipairs(ROUTE_DIRS) do
      if A.sx + d[1] == B.sx and A.sy + d[2] == B.sy then
        A.tak4_route_open[d[3]] = true
        B.tak4_route_open[10 - d[3]] = true
      end
    end
  end
  for i = 1, #route.seeds - 1 do open_between(route.seeds[i], route.seeds[i + 1]) end
  -- bends: open the corner seed on all sides for the car sweep,
  -- plus the perpendicular sides of the seeds just before/after
  -- the bend (the 192-long car sweeps ~43 past the bed sides while
  -- rotating through 45 degrees)
  for _, i in ipairs(route_corners(route)) do
    if i > 1 and i < #route.seeds then
      for _, d in ipairs({2, 4, 6, 8}) do route.seeds[i].tak4_route_open[d] = true end
      for _, j in ipairs({i - 1, i + 1}) do
        local S = route.seeds[j]
        local horiz = (j > 1 and route.seeds[j].sy == route.seeds[j - 1].sy) or
                      (route.seeds[j + 1] and route.seeds[j].sy == route.seeds[j + 1].sy)
        if horiz then
          S.tak4_route_open[2] = true
          S.tak4_route_open[8] = true
        else
          S.tak4_route_open[4] = true
          S.tak4_route_open[6] = true
        end
      end
    end
  end
end

function TAK4_FACILITY.plan_routes(LEVEL, SEEDS)
  if GAME.format ~= "4TAK" then return end
  LEVEL.tak4_routes = {}
  local comp = unlocked_components(LEVEL)
  local reserved = {}
  local train = plan_one_route(LEVEL, SEEDS, comp,
    {roles = {freight = true, transit = true, storage = true,
              processing = true, yard = true},
     min_clear = 128, min_seeds = 6, max_bends = 4, reserved = reserved})
  if train then
    -- stops: every corner (ends + bends), plus points of interest
    -- (seeds in very large rooms) up to the 6-button panel limit
    local stops = {}
    for _, i in ipairs(route_corners(train)) do stops[i] = true end
    local pois = {}
    for i, S in ipairs(train.seeds) do
      if not stops[i] and S.area.room.svolume >= 20 then
        pois[#pois + 1] = {i = i, pri = S.area.room.svolume}
      end
    end
    table.sort(pois, function(a, b) return a.pri > b.pri end)
    local nstops = 0
    for _ in pairs(stops) do nstops = nstops + 1 end
    for _, p in ipairs(pois) do
      if nstops >= 6 then break end
      stops[p.i] = true
      nstops = nstops + 1
    end
    train.stops = stops
    reserve_route(train, 128, "train_route")
    for _, S in ipairs(train.seeds) do reserved[S] = true end
    LEVEL.tak4_routes.train = train
    gui.printf("4TAK train route: %d seeds, %d stops, rooms %s..%s\n",
      #train.seeds, nstops, train.seeds[1].area.room.name,
      train.seeds[#train.seeds].area.room.name)
  end
  local conv = plan_one_route(LEVEL, SEEDS, comp,
    {roles = {processing = true, power = true, freight = true,
              storage = true, transit = true},
     min_clear = 64, min_seeds = 5, max_bends = 8, reserved = reserved})
  if conv then
    reserve_route(conv, 64, "conveyor_route")
    LEVEL.tak4_routes.conveyor = conv
    gui.printf("4TAK conveyor route: %d seeds, rooms %s..%s\n",
      #conv.seeds, conv.seeds[1].area.room.name,
      conv.seeds[#conv.seeds].area.room.name)
  end
  if not LEVEL.tak4_routes.train and not LEVEL.tak4_routes.conveyor then
    gui.printf("4TAK routes: none qualified (train=%s conveyor=%s)\n",
      train and "ok" or "none", conv and "ok" or "none")
  end
end

-- One cycle train and one conveyor along wall runs in suitable
-- rooms, plus one wall lever in a lever-weighted room.
local function install_machinery(LEVEL, SEEDS)
  local train_done, conv_done, lever_done =
    LEVEL.tak4_train_done, LEVEL.tak4_conv_done, LEVEL.tak4_lever_done
  -- cross-room routes planned pre-render take precedence; the
  -- single-room wall-run assemblies below are the fallback
  local routes = LEVEL.tak4_routes
  if routes and routes.train and not train_done then
    TAK4_MACHINERY.train_route(LEVEL, routes.train.seeds[1].area.room,
      {seeds = routes.train.seeds, z = routes.train.z,
       stops = routes.train.stops, SEEDS = SEEDS, speed = 80})
    train_done = true
    LEVEL.tak4_train_done = true
    gui.printf("4TAK train route installed: %d seeds\n", #routes.train.seeds)
  end
  if routes and routes.conveyor and not conv_done then
    TAK4_MACHINERY.conveyor_route(LEVEL, routes.conveyor.seeds[1].area.room,
      {seeds = routes.conveyor.seeds, z = routes.conveyor.z,
       width = 64, top = 32, speed = 100})
    conv_done = true
    LEVEL.tak4_conv_done = true
    gui.printf("4TAK conveyor route installed: %d seeds\n", #routes.conveyor.seeds)
  end
  for _, R in ipairs(LEVEL.rooms) do
    local p = R.tak4_plan
    if not p then goto next_room end
    local role = p.name
    for _, A in ipairs(R.areas) do
      if A.mode ~= "floor" or A.is_outdoor or A.is_cave or not A.floor_h then
        goto next_area
      end
      if not (train_done and conv_done) then
        for _, run in ipairs(wall_runs(LEVEL, SEEDS, A)) do
          if not train_done and run.len >= 512 and
             (role == "freight" or role == "yard" or role == "processing") then
            local CL, CW = 192, 96
            local L = run.len - CL - 16
            local D = CW + 32
            local rect, rot
            if run.axis == "x" then
              rot = 0
              local y1 = (run.walldir == 2) and run.y1 or (run.y2 - D)
              rect = {x1 = run.x1, y1 = y1, x2 = run.x1 + run.len, y2 = y1 + D}
            else
              rot = 90
              local x1 = (run.walldir == 4) and run.x1 or (run.x2 - D)
              rect = {x1 = x1, y1 = run.y1, x2 = x1 + D, y2 = run.y1 + run.len}
            end
            local T = Trans.box_transform(rect.x1, rect.y1, rect.x2, rect.y2,
                                          run.z, rot == 0 and 2 or 6)
            TAK4_MACHINERY.train(LEVEL, R, T,
              { length = L, car_len = CL, car_wid = CW, speed = 80,
                wait = 2, mode = "cycle", rect = rect })
            reserve_run(LEVEL, A, run, 128, "train")
            gui.printf("4TAK train: %s along %s wall run %d..%d\n",
              R.name, run.axis, rect.x1, rect.y1)
            train_done = true
            LEVEL.tak4_train_done = true
          elseif not conv_done and run.len >= 384 and
             (role == "processing" or role == "freight" or role == "power") then
            local Dd = 76
            local rect, rot
            if run.axis == "x" then
              rot = 0
              local y1 = (run.walldir == 2) and run.y1 or (run.y2 - Dd)
              rect = {x1 = run.x1, y1 = y1, x2 = run.x1 + run.len, y2 = y1 + Dd}
            else
              rot = 90
              local x1 = (run.walldir == 4) and run.x1 or (run.x2 - Dd)
              rect = {x1 = x1, y1 = run.y1, x2 = x1 + Dd, y2 = run.y1 + run.len}
            end
            local T = Trans.box_transform(rect.x1, rect.y1, rect.x2, rect.y2,
                                          run.z, rot == 0 and 2 or 6)
            TAK4_MACHINERY.conveyor(LEVEL, R, T,
              { length = run.len, width = 64, top = 32, speed = 100,
                rect = rect })
            reserve_run(LEVEL, A, run, 64, "conveyor")
            gui.printf("4TAK conveyor: %s along %s wall run %d..%d\n",
              R.name, run.axis, rect.x1, rect.y1)
            conv_done = true
            LEVEL.tak4_conv_done = true
          end
          if train_done and conv_done then break end
        end
      end
      if not lever_done and (p.profile.weights.lever or 0) > 0 then
        for _, S in ipairs(A.seeds) do
          if S.diagonal or S.is_dead then goto next_seed end
          for _, dir in ipairs({2, 4, 6, 8}) do
            local N = S:raw_neighbor(dir, 1, SEEDS)
            local P = S:raw_neighbor(10 - dir, 1, SEEDS)
            if (N and N.area == A) or not P or P.area ~= A then goto next_dir end
            local wdx = dir == 6 and 1 or dir == 4 and -1 or 0
            local wdy = dir == 8 and 1 or dir == 2 and -1 or 0
            local tx, ty = -wdy, wdx
            local cx, cy = (S.x1 + S.x2) / 2, (S.y1 + S.y2) / 2
            local x = cx + wdx * 62 - tx * 32
            local y = cy + wdy * 62 - ty * 32
            local z = A.floor_h
            local free = true
            for _, u in ipairs({-16, 0, 16}) do
              for _, v in ipairs({0, 24}) do
                local a, b = x + u * tx - v * wdx, y + u * ty - v * wdy
                if gui.trace_ray(a, b, z + 1, a, b, z + 140, "p") or
                   not gui.trace_ray(a, b, z + 1, a, b, z - 4, "p") then
                  free = false
                end
              end
            end
            if free then
              local T = Trans.spot_transform(x, y, z + 28, dir)
              TAK4_MACHINERY.lever(LEVEL, R, T, {})
              table.insert(R.solid_ents, {x = x, y = y, r = 14, z = z, h = 64})
              gui.printf("4TAK lever: %s at %d,%d\n", R.name, x, y)
              lever_done = true
              LEVEL.tak4_lever_done = true
              break
            end
            ::next_dir::
          end
          if lever_done then break end
          ::next_seed::
        end
      end
      if train_done and conv_done and lever_done then return end
      ::next_area::
    end
    ::next_room::
  end
end

function TAK4_FACILITY.install(LEVEL, SEEDS)
  local best
  for _,R in ipairs(LEVEL.rooms) do
    local p = R.tak4_plan
    yard_lighting(LEVEL,R,SEEDS)
    gui.printf("4TAK facility: %s %s wall brushes %d/%d focus=%s\n",
      R.name,p.name,p.budget-p.remaining,p.budget,p.landmark or "none")
    if p.profile.fan then
      for _,A in ipairs(R.areas) do
        if A.mode == "floor" and not A.is_outdoor and not A.ceil_sink and
           not (A.ceil_group and A.ceil_group.sink) and A.ceil_h and A.floor_h then
          for _,S in ipairs(A.seeds) do
            if clear(LEVEL,A,S) and S.x2-S.x1 == 128 and S.y2-S.y1 == 128 then
              local h = A.ceil_h-A.floor_h
              local free = true
              for _,f in ipairs(LEVEL.tak4_fixtures) do
                if S.x1+16 < f.X and S.x2-16 > f.x and S.y1+16 < f.Y and S.y2-16 > f.y then free=false end
              end
              local through = clear(LEVEL,A,S:raw_neighbor(2,1,SEEDS)) and
                              clear(LEVEL,A,S:raw_neighbor(8,1,SEEDS))
              local def = through and h >= PREFABS.TAK4_Fan_Service.clearance and
                          PREFABS.TAK4_Fan_Service or PREFABS.TAK4_Fan_Guarded
              local score = p.profile.fan + (def.passage and 10 or 0)
              if free and h >= def.clearance and def.use_prob > 0 and (not best or score > best.score) then
                best = {S=S,A=A,def=def,score=score}
              end
            end
          end
        end
      end
    end
  end
  gui.printf("4TAK facility: %d mover reservations\n",#LEVEL.tak4_motion)
  local L = LEVEL.tak4_lamps
  gui.printf("4TAK lighting: %d sconces, %d ceiling fixtures, %d posts, sun=%s\n",
    L.sconce,L.ceiling,L.post,tostring(LEVEL.tak4_sun or false))
  install_machinery(LEVEL, SEEDS)
  if not best then return end
  local S,A,def = best.S,best.A,best.def
  local z = A.ceil_h-Fab_load_map(def).bbox.dz
  local T = Trans.box_transform(S.x1+16,S.y1+16,S.x2-16,S.y2-16,z,2)
  Fabricate(LEVEL,A.room,def,T,{})
  S:add_z_span({z1=z,z2=A.ceil_h,owner=A,kind="machinery",name=def.name})
  gui.printf("4TAK facility: %s in %s seed %d,%d floor=%d ceiling=%d\n",
    def.name,A.room.name,S.sx,S.sy,A.floor_h,A.ceil_h)
end
