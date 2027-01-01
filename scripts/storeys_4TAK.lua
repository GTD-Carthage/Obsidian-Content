-- A storey grid is local to a building: ground floors need not share
-- a global Z datum. Each cell owns a floor and a distinct clear volume.
TAK4_STOREYS = { pitch=192, slab=MEZZANINE.slab }

local V = TAK4_STOREYS

function SEED_CLASS.storey_at(S, z)
  local span = S:z_span_at(z)
  return span and span.cell or nil
end

-- Grow from a two-cell landing. In local coordinates u runs across
-- the stair and v runs out from the doorway towards its foot.
function V.find(SEEDS, A, usable)
  local base, top = A.floor_h, A.ceil_h
  if A.mode ~= "floor" or not base or not top or not A:is_closed_to_sky()
     or top-base < 2*V.pitch-V.slab or #A.seeds < 12 then return end

  local best
  for _,origin in ipairs(A.seeds) do
    for _,dir in ipairs({2,4,6,8}) do
      local dx,dy = geom.delta(dir)
      local function cell(u,v)
        local col = SEEDS[origin.sx+dx*v+dy*u]
        local S = col and col[origin.sy+dy*v-dx*u]
        if S and S.area == A and usable(S) and not S.tak4_route_open
           and (S.floor_h or base) == base and (S.ceil_h or top) == top
           and S:z_span_free(base,top) then return S end
      end
      local function room(u)
        return cell(u,0) and cell(u,-1) and cell(u+1,0) and cell(u+1,-1)
      end
      local function candidate()
        if not room(0) then return end
        local exits = {}
        -- 288 run + 224 clear apron. Reserve every cell, including
        -- intermediate rows which a sparse stair probe can miss.
        for v=1,4 do
          for u=0,1 do
            local S = cell(u,v)
            if not S then return end
            exits[S] = true
          end
        end
        local wing = room(2) and 2 or (room(-2) and -2 or nil)
        local a,b = cell(math.min(0,wing or 0),-1),cell(math.max(0,wing or 0)+1,0)
        local p,q = cell(0,0),cell(1,0)
        return { A=A, base=base, top=top, rise=V.pitch, kind="storey",
          dir=dir, exits={[dir]=exits}, wing=wing, score=wing and 8 or 4,
          rx1=math.min(a.sx,b.sx), rx2=math.max(a.sx,b.sx),
          ry1=math.min(a.sy,b.sy), ry2=math.max(a.sy,b.sy),
          center=dx==0 and (p.mid_x+q.mid_x)/2 or (p.mid_y+q.mid_y)/2 }
      end
      local plan = candidate()
      if plan and (not best or plan.score > best.score) then best=plan end
      if best and best.score == 8 then return best end
    end
  end
  return best
end

function V.build(LEVEL, SEEDS, plate, plan, material)
  local A = plan.A
  local lower, upper, roof = plan.base, plate.floor_h, plan.top
  local x,y,X,Y = plate.x1,plate.y1,plate.x2,plate.y2
  local across_x = plan.dir == 2 or plan.dir == 8
  local mid = across_x and (x+X)/2 or (y+Y)/2
  local function axis(px,py) return across_x and px or py end
  local graph = LEVEL.storeys or {rooms={}, links={}}
  LEVEL.storeys = graph
  local function new_room()
    local id = #graph.rooms+1
    local room = {id=id, name="STOREY_ROOM_"..id, level=1, cells={},
                  floor_h=upper, ceil_h=roof, host=A.room}
    graph.rooms[id] = room
    return room
  end
  local entry = new_room()
  local wing = plan.wing and new_room()
  plate.name,plate.entry = "STOREY_"..plate.id,entry
  local function register(S,level,owner,ceiling)
    local floor = lower + level*V.pitch
    local cell = {sx=S.sx, sy=S.sy, sz=level, room=owner, floor_h=floor,
                  ceil_h=ceiling, area=A, seed=S}
    S:add_z_span({z1=floor,z2=ceiling, floor_h=floor, kind="room",
                  name=owner.name,owner=owner,cell=cell})
    assert(S:storey_at(floor)==cell)
    return cell
  end
  for sx=plan.rx1,plan.rx2 do
    for sy=plan.ry1,plan.ry2 do
      local S = SEEDS[sx][sy]
      local room = entry
      if wing and (axis(S.mid_x,S.mid_y)-mid)*(plan.center-mid)<0 then room=wing end
      register(S,0,A.room,plate.slab_bottom)
      S:add_z_span({z1=plate.slab_bottom,z2=upper,kind="slab",owner=room,name=room.name})
      table.insert(room.cells,register(S,1,room,roof))
      table.insert(plate.seeds,S)
      S.must_walk = true
    end
  end
  plate.room_at = function(px,py)
    local S = Seed_from_coord(px,py,SEEDS)
    return assert(S:storey_at(upper),"missing upper cell").room
  end
  local stair = {kind="stair",from=A.room,to=entry,width=plate.stair_width,
                 dir=plan.dir,center=plan.center,seeds=plan.exits[plan.dir],
                 base_h=lower,floor_h=upper,steps=plate.stair_steps}
  plate.connector = stair
  table.insert(graph.links,stair)
  for S in pairs(stair.seeds) do
    S:add_z_span({z1=lower,z2=roof,owner=stair,kind="stair",name=entry.name})
  end

  -- Inset wall centrelines by half the backing depth. The common wall
  -- builder cuts complementary miters. The divider ends at the inside face.
  local walls = {}
  local function wall(dir,line,a,b)
    table.insert(walls,{dir=dir,outside=line,u1=a,u2=b,z1=upper,z2=roof,
      plain=true,material=material,key=dir..":"..line})
  end
  local function side(dir,line,a,b)
    if dir == stair.dir then
      wall(dir,line,a,stair.center-stair.width/2)
      wall(dir,line,stair.center+stair.width/2,b)
    else
      wall(dir,line,a,b)
    end
  end
  side(2,y+8,x+8,X-8)
  side(8,Y-8,x+8,X-8)
  side(4,x+8,y+8,Y-8)
  side(6,X-8,y+8,Y-8)
  if wing then
    local dir = across_x and 4 or 2
    local a,b = across_x and y or x, across_x and Y or X
    local center = (a+b)/2
    wall(dir,mid,a+16,center-96)
    wall(dir,mid,center+96,b-16)
    plate.door = {kind="door",from=entry,to=wing,width=192,
                  center=center,line=mid,dir=dir,floor_h=upper}
    table.insert(graph.links,plate.door)
  end
  TAK4_GEOMETRY.build_walls(LEVEL,A,walls)
  gui.printf("4TAK storeys: %s -> %s%s grid=128x128x192 xy=%d,%d..%d,%d floors=%d/%d clear=%d/%d stair=%d\n",
    A.room.name,entry.name,wing and " -> "..wing.name or "",x,y,X,Y,
    lower,upper,plate.slab_bottom-lower,roof-upper,stair.dir)
end

-- Account for hull radius at the jambs, including diagonal links and
-- placements whose centres lie just outside the divider brush.
function V.clear(plate,x,y,radius)
  local door = plate.door
  if not door then return true end
  local u,v = x,y
  if door.dir == 2 then u,v = y,x end
  return math.abs(u-door.line) >= 8+radius or
         math.abs(v-door.center) <= door.width/2-radius
end

function V.link(plate,a,b)
  local door = plate.door
  if not door or a.storey == b.storey then return true end
  local dx,dy = b.x-a.x,b.y-a.y
  local u,d = a.x,dx
  if door.dir == 2 then u,d = a.y,dy end
  if d == 0 then return false end
  for _,offset in ipairs({-24,24}) do
    local t = math.clamp(0,(door.line+offset-u)/d,1)
    local v = door.dir == 2 and a.x+t*dx or a.y+t*dy
    if math.abs(v-door.center)>door.width/2-16 then return false end
  end
  return true
end
