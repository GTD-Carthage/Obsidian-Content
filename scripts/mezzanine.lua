------------------------------------------------------------------------
--  MEZZANINE  --  a real second floor inside a 4TAK room
------------------------------------------------------------------------
--
--  // Obsidian //
--
--  4TAK has true 3D geometry, so one XY footprint can hold more than
--  one space.  This module builds a real mezzanine inside a suitable
--  room, procedurally, from the room's own seed map and final heights:
--
--     * a slab (optionally a ring around a central opening) raised
--       MEZZANINE.height above the lower floor,
--     * a railing around every open edge and around the opening,
--     * a staircase which connects the lower floor to the upper one.
--
--  Every slab seed gets TWO entries in its vertical occupancy list
--  (the lower room volume and the mezzanine volume), so the same XY
--  footprint provably holds two floors.
--
--  This is the conservative fallback of the vertical-stacking task.
--  The seed map is still single-valued in XY ('S.area'): replacing that
--  pointer with a z-aware list everywhere would touch hundreds of call
--  sites in grower/area/render and is not safe in one pass.  Instead a
--  real second floor is stacked inside one room, which is exactly the
--  two-level geometry 4TAK can express.
--
--  The feature only runs for the 4TAK target; other games are
--  completely unaffected.  It can be disabled with
--  "bool_tak4_mezzanine=0" on the command line / config.
--

MEZZANINE =
{
  -- 192 floor-to-floor pitch: 144 clear below a 48 slab (the slab
  -- may be recessed upward by 32, leaving 16; see TAK4 slab notes
  -- in games/4TAK/params.lua).  Stair width and headroom follow the
  -- 192x128 minimum clearance.
  height        = 192,  -- lower floor to mezzanine floor
  rises         = { 192, 256, 320 }, -- larger pitches only where headroom permits
  slab          = 48,   -- platform thickness
  rail_h        = 32,   -- railing height above the platform
  rail_thick    = 8,
  open_inset    = 96,   -- slab ring width around the vista opening
  support_width = 24,   -- discreet pilotis beneath taller upper plates
  support_step  = 256,
  step_rise     = 16,
  step_tread    = 24,
  stair_width   = 192,
  min_headroom  = 128,  -- free space above the mezzanine floor
  max_per_level = 2,
}


------------------------------------------------------------------------


function Mezzanine_is_enabled()
  if GAME.format ~= "4TAK" then return false end

  local gate = ob_param_or("bool_tak4_mezzanine", true)

  if gate == false or gate == 0 or gate == "0" or gate == "false" then
    return false
  end

  return true
end


local function Mezzanine_room_is_eligible(R)
  if not R then return false end
  if R.is_dead then return false end
  if R.is_hallway or R.is_cave or R.is_park or R.is_outdoor then return false end
  if R.is_street then return false end

  return true
end


------------------------------------------------------------------------


local function mez_seed_key(sx, sy)
  return sx * 10000 + sy
end


local function mez_area_seed_map(A)
  local map = {}

  for _, S in pairs(A.seeds) do
    -- only whole seeds can carry a rectangular platform
    if not S.is_dead and not S.diagonal then
      map[mez_seed_key(S.sx, S.sy)] = S
    end
  end

  return map
end


local function mez_seed_usable(S)
  if not S or S.is_dead then return false end
  if S.diagonal or S.top then return false end

  -- never cover a doorway / must-walk connection seed
  if S.must_walk then return false end

  for _, E in pairs(S.edge or {}) do
    if E.conn then return false end
  end

  local CK = S.chunk

  if CK then
    -- only plain floor chunks are acceptable; closets, joiners and
    -- staircases own their space
    if CK.kind ~= "floor" then return false end
    if CK.is_bossy then return false end

    if CK.content and CK.content ~= "NOTHING" then return false end

    local CEIL = CK.ceil_above

    if CEIL and CEIL.content and CEIL.content ~= "NOTHING" then
      return false
    end
  end

  return true
end


local function mez_rect_is_clear(SEEDS, map, sx1, sy1, sx2, sy2)
  for sx = sx1, sx2 do
  for sy = sy1, sy2 do
    local S = map[mez_seed_key(sx, sy)]

    if not S then return false end
    if not mez_seed_usable(S) then return false end
  end
  end

  return true
end


local function mez_rect_heights(A, SEEDS, sx1, sy1, sx2, sy2)
  local base = -1e9
  local top  =  1e9

  for sx = sx1, sx2 do
  for sy = sy1, sy2 do
    local S = SEEDS[sx][sy]

    local f = S.floor_h or A.floor_h
    local c = S.ceil_h  or A.ceil_h

    if not f or not c then return nil end

    base = math.max(base, f)
    top  = math.min(top, c)
  end
  end

  return base, top
end


local function mez_stair_strip_ok(LEVEL, SEEDS, map, A, base,
                                  sx1, sy1, sx2, sy2, dir, rise, reserve)
  local S1 = SEEDS[sx1][sy1]
  local S2 = SEEDS[sx2][sy2]

  local x1, y1 = S1.x1, S1.y1
  local x2, y2 = S2.x2, S2.y2

  local edge, center

  if dir == 4 then
    edge, center = x1, (y1 + y2) / 2
  elseif dir == 6 then
    edge, center = x2, (y1 + y2) / 2
  elseif dir == 2 then
    edge, center = y1, (x1 + x2) / 2
  else
    edge, center = y2, (x1 + x2) / 2
  end

  local steps = math.floor(rise / MEZZANINE.step_rise)
  local run   = steps * MEZZANINE.step_tread

  local half_w = MEZZANINE.stair_width / 2

  local function sample(depth, ofs)
    local px, py

    if dir == 4 then
      px, py = edge - depth, center + ofs
    elseif dir == 6 then
      px, py = edge + depth, center + ofs
    elseif dir == 2 then
      px, py = center + ofs, edge - depth
    else
      px, py = center + ofs, edge + depth
    end

    local S = Seed_from_coord(px, py, SEEDS)

    if not S then return false end
    if map[mez_seed_key(S.sx, S.sy)] ~= S then return false end
    if not mez_seed_usable(S) then return false end

    local f = S.floor_h or A.floor_h

    if not f then return false end
    if f ~= base then return false end
    if reserve then reserve[S] = true end

    return true
  end

  for _, depth in ipairs({ 4, 64, 128, run - 4, run + 40 }) do
    for _, ofs in pairs({ -half_w, 0, half_w }) do
      if not sample(depth, ofs) then return false end
    end
  end

  return true
end


local function mez_find_in_area(LEVEL, SEEDS, A)
  MEZZANINE.stats = MEZZANINE.stats or {}

  local stats = MEZZANINE.stats
  stats.areas = (stats.areas or 0) + 1

  if A.mode ~= "floor" then return nil end
  stats.floor_areas = (stats.floor_areas or 0) + 1

  if not A.floor_h or not A.ceil_h then return nil end

  stats.heights_seen = math.max(stats.heights_seen or 0, A.ceil_h - A.floor_h)

  local min_room_h = MEZZANINE.step_rise * 6 + MEZZANINE.slab +
                     MEZZANINE.min_headroom

  if A.ceil_h - A.floor_h < min_room_h then
    stats.too_low = (stats.too_low or 0) + 1
    return nil
  end

  stats.tall_areas = (stats.tall_areas or 0) + 1

  local map = mez_area_seed_map(A)
  if table.empty(map) then return nil end

  local sx1, sy1, sx2, sy2 = A:calc_seed_bbox()

  local sizes = { {4,4}, {4,3}, {3,4}, {3,3}, {3,2}, {2,3},
                  {2,2}, {1,2}, {2,1}, {1,3}, {3,1}, {1,4}, {4,1},
                  {2,5}, {5,2} }
  rand.shuffle(sizes)

  local options = {}
  local function offer(kind,score,info)
    if options[kind] and score <= options[kind].score then return end
    info.kind,info.score = kind,score
    options[kind] = info
  end

  for _, size in pairs(sizes) do
    local w, h = size[1], size[2]

    if (sx2 - sx1 + 1) >= w and (sy2 - sy1 + 1) >= h then
      for attempt = 1, 40 do
        local rx1 = rand.irange(sx1, sx2 - w + 1)
        local ry1 = rand.irange(sy1, sy2 - h + 1)
        local rx2 = rx1 + w - 1
        local ry2 = ry1 + h - 1

        if mez_rect_is_clear(SEEDS, map, rx1, ry1, rx2, ry2) then
          stats.rects_clear = (stats.rects_clear or 0) + 1

          local base, top = mez_rect_heights(A, SEEDS, rx1, ry1, rx2, ry2)

          local max_rise = nil

          if base then
            max_rise = top - base - MEZZANINE.slab - MEZZANINE.min_headroom
          end

          if max_rise and max_rise >= MEZZANINE.step_rise * 6 then
            stats.rects_tall = (stats.rects_tall or 0) + 1

            local rises = {}
            for _, pitch in ipairs(MEZZANINE.rises or {}) do
              if pitch <= max_rise then table.insert(rises, pitch) end
            end
            -- Preserve the original adaptive behavior for rooms too short
            -- for one of the preferred tower pitches.
            if #rises == 0 then
              local pitch = math.min(MEZZANINE.height,
                math.floor(max_rise / MEZZANINE.step_rise) * MEZZANINE.step_rise)
              if pitch >= MEZZANINE.step_rise * 6 then
                table.insert(rises, pitch)
              end
            end
            rand.shuffle(rises)

            for _, rise in ipairs(rises) do
              local dirs = { 2, 4, 6, 8 }
              rand.shuffle(dirs)

              local exits = {}
              for _, dir in ipairs(dirs) do
                local strip = {}
                if mez_stair_strip_ok(LEVEL, SEEDS, map, A, base,
                                      rx1, ry1, rx2, ry2, dir, rise, strip) then
                  exits[dir] = strip
                end
              end
              for _, dir in ipairs(dirs) do
                if exits[dir] then
                  stats.stairs_ok = (stats.stairs_ok or 0) + 1

                  -- Prefer spacious plates, then use additional available
                  -- headroom to vary the floor pitch without making a tall
                  -- room automatically become a repetitive maximum stack.
                  local score = w*h + (top-base)/256 + rise/2048
                  local other
                  for _,side in ipairs({10-dir,geom.LEFT[dir],geom.RIGHT[dir]}) do
                    if exits[side] then other = side ; break end
                  end
                  local function candidate(second)
                    return { A=A, rx1=rx1, ry1=ry1, rx2=rx2, ry2=ry2,
                      base=base, top=top, dir=dir, rise=rise, second=second, exits=exits }
                  end
                  if w == 1 or h == 1 then
                    local along = (w == 1) == (dir == 2 or dir == 8)
                    if along and exits[10-dir] then
                      offer("bridge",score,candidate(10-dir))
                    end
                    -- A balcony hugs an edge and looks into the open area.
                    local dx,dy = geom.delta(10-dir)
                    local bx,by = rx1+dx,ry1+dy
                    if dx > 0 then bx = rx2+dx end
                    if dy > 0 then by = ry2+dy end
                    if not along and not map[mez_seed_key(bx,by)] then
                      offer("balcony",score,candidate(nil))
                    end
                  else
                    local bonus = other and 3 or 0
                    offer("gallery",score+bonus,candidate(other))
                    if top-base-rise >= 128 then
                      offer("upper_room",score+bonus,candidate(other))
                    end
                  end

                end
              end
            end
          end
        end
      end
    end
  end

  return options
end


------------------------------------------------------------------------


local function mez_emit_box(LEVEL, x1, y1, x2, y2, b, t,
                            side_mat, top_mat, bot_mat)
  if x2 - x1 < 1 or y2 - y1 < 1 or t - b < 1 then return end

  if GAME.format == "4TAK" then
    local T = Trans.box_transform(x1,y1,x2,y2,b,2)
    T.fitted_z = t-b
    TAK4_GEOMETRY.slab(LEVEL, T, side_mat, top_mat, bot_mat)
    return
  end

  local brush = brushlib.quad(x1, y1, x2, y2, b, t)

  local function flat_tex(name)
    local m = Mat_lookup_flat(LEVEL, name or side_mat)
    return m.f or m.t
  end

  local function wall_tex(name)
    local m = Mat_lookup_tex(LEVEL, name or side_mat)
    return m.t
  end

  for _, C in pairs(brush) do
    if C.t then C.tex = flat_tex(top_mat) end
    if C.b then C.tex = flat_tex(bot_mat) end
  end

  brushlib.set_tex(brush, wall_tex(side_mat))

  Trans.clear()
  Trans.brush(brush)
end


-- Reserve a through-car beside a long landing, before crates or spots.
-- The original stairs remain usable even with the car stopped upstairs.
-- Floors are planner-derived: ground, the mezzanine level, and any
-- extra builder decks the ceiling headroom allows (deck surfaces at
-- base+rise, base+2*rise, ...; the ground deck steps up 16 from base).
local function freight_site(LEVEL, SEEDS, M, info)
  if LEVEL.freight or (M.kind ~= "balcony" and M.kind ~= "bridge") then return end
  local rise = M.rise
  if not rise or rise < 96 then return end
  local avail = M.ceil_h - M.base_h
  local n_max = math.min(6, math.floor((avail - 96) / rise) + 1)
  if n_max < 2 then return end
  local n = n_max
  local shaft_top, need_ceil
  local function clear(S)
    return mez_seed_usable(S) and S.area == M.area and S:z_span_count() == 0 and
      (S.floor_h or S.area.floor_h) == M.base_h and
      (S.ceil_h or S.area.ceil_h) >= need_ceil and
      not info.exits[info.dir][S] and not (info.second and info.exits[info.second][S])
  end
  local function local_decks()
    local decks = {}
    for k = 0, n - 1 do decks[k + 1] = (k == 0) and 16 or k * rise end
    return decks
  end
  -- The destination panel is a single row of 24x24 buttons at pitch
  -- 32 (hull-touch selection is unambiguous only at pitch >= hull
  -- width): a 1-seed shaft fits 3 buttons, a 2-seed shaft fits 7.
  -- More than 3 floors therefore require the wide shaft; if none is
  -- found, serve 3 floors on the narrow shaft.
  -- 192 clearance: the 1-seed (128u) narrow shaft is no longer
  -- legal, so only the 2-seed wide shaft is attempted.
  local attempts = { {wide = true, n = n} }
  for _,att in ipairs(attempts) do
    local wide = att.wide
    n = att.n
    shaft_top = (n - 1) * rise + 96
    need_ceil = M.base_h + shaft_top + 16
    for _,dir in ipairs({4,6,2,8}) do
      local vertical = dir == 4 or dir == 6
      local lo,hi = M.y1,M.y2
      if not vertical then lo,hi = M.x1,M.x2 end
      if hi-lo < (wide and 512 or 384) then goto skip_side end
      local off = wide and 128 or 64
      for _,c in ipairs({lo+off,hi-off}) do
        local x = vertical and (dir == 4 and M.x1+64 or M.x2-64) or c
        local y = vertical and c or (dir == 2 and M.y1+64 or M.y2-64)
        local D = Seed_from_coord(x,y,SEEDS)
        local S = D:raw_neighbor(dir,1,SEEDS)
        local apron = D:raw_neighbor(dir,2,SEEDS)
        if not (S and apron) then goto next_c end
        local S2 = nil
        if wide then
          local fdirs = vertical and {2,8} or {4,6}
          for _,fd in ipairs(fdirs) do
            local cand = S:raw_neighbor(fd,1,SEEDS)
            -- The second shaft seed must lie outside this mezzanine's
            -- own footprint, or its machinery span would collide with
            -- the mezzanine's room spans on that seed.
            local outside = cand and (cand.x2 <= M.x1 or cand.x1 >= M.x2 or
                                      cand.y2 <= M.y1 or cand.y1 >= M.y2)
            if cand and outside and clear(cand) then S2 = cand break end
          end
          if not S2 then goto next_c end
        end
        if clear(S) and clear(apron) then
          local rx1, ry1 = S.x1, S.y1
          local rx2, ry2 = S.x2, S.y2
          if S2 then
            rx1 = math.min(rx1, S2.x1) ry1 = math.min(ry1, S2.y1)
            rx2 = math.max(rx2, S2.x2) ry2 = math.max(ry2, S2.y2)
          end
          local decks = local_decks()
          local world_floors = {}
          for k, dz in ipairs(decks) do world_floors[k] = M.base_h + dz end
          local lift = { dir = dir, c = c, shaft = S, shaft2 = S2, deck = D,
                         apron = apron, base = M.base_h, rise = rise, n = n,
                         floors = world_floors, top = M.base_h + shaft_top,
                         shaft_top = shaft_top, shaft_w = wide and 256 or 128,
                         rect = { x1 = rx1, y1 = ry1, x2 = rx2, y2 = ry2 } }
          LEVEL.freight, M.freight, info.freight = lift,lift,lift
          S.must_walk, apron.must_walk, D.must_walk = true,true,true
          if S2 then S2.must_walk = true end
          -- Only shaft seeds carry the machinery span (deck/apron seeds
          -- may lie inside the mezzanine footprint, where their own
          -- room spans would collide with it); all reserved cells get
          -- solid-entity exclusion.
          for _,cell in ipairs({S,S2}) do
            if cell then
              cell:add_z_span({z1=M.base_h,z2=M.base_h+shaft_top,owner=M,kind="machinery",name="freight"})
            end
          end
          for _,cell in ipairs({S,S2,apron,D}) do
            if cell then
              table.insert(M.room.solid_ents,{x=cell.x1+64,y=cell.y1+64,r=64,z=M.base_h,h=shaft_top})
            end
          end
          return
        end
        ::next_c::
      end
      ::skip_side::
    end
  end
end

local function mez_emit_rails(LEVEL, rx1, ry1, rx2, ry2, z, rail_mat, info)
  local T = MEZZANINE.rail_thick

  local enclosed = info.kind == "upper_room"
  local function emit(bx1, by1, bx2, by2)
    mez_emit_box(LEVEL, bx1, by1, bx2, by2, z, z + MEZZANINE.rail_h,
                 rail_mat, rail_mat, rail_mat)
    if enclosed then
      -- Window bands above the sill, with solid corners up to the ceiling.
      local function wall(x,y,X,Y,b)
        mez_emit_box(LEVEL,x,y,X,Y,b,info.top,info.wall_mat,info.wall_mat,info.wall_mat)
      end
      local wide = bx2-bx1 > by2-by1
      local dx,dy = wide and 24 or 0, wide and 0 or 24
      local sill = z+MEZZANINE.rail_h
      if math.max(bx2-bx1,by2-by1) <= 96 then
        wall(bx1,by1,bx2,by2,sill)
      else
        wall(bx1,by1,wide and bx1+dx or bx2,wide and by2 or by1+dy,sill)
        wall(wide and bx2-dx or bx1,wide and by1 or by2-dy,bx2,by2,sill)
        wall(bx1+dx,by1+dy,bx2-dx,by2-dy,z+80)
      end
    end
  end

  local function emit_split(ax1, ay1, ax2, ay2, side, along_x)
    local F = info.freight
    if F and F.dir == side then
      local a,b = F.c-56,F.c+56
      if along_x then
        emit(ax1,ay1,a,ay2)
        emit(b,ay1,ax2,ay2)
      else
        emit(ax1,ay1,ax2,a)
        emit(ax1,b,ax2,ay2)
      end
      return
    end
    if side ~= info.dir and side ~= info.second then
      emit(ax1, ay1, ax2, ay2)
      return
    end

    local center = along_x and (rx1+rx2)/2 or (ry1+ry2)/2
    local gap_a = center - MEZZANINE.stair_width/2 - 8
    local gap_b = center + MEZZANINE.stair_width/2 + 8
    if enclosed then
      mez_emit_box(LEVEL,along_x and gap_a or ax1,along_x and ay1 or gap_a,
                   along_x and gap_b or ax2,along_x and ay2 or gap_b,
                   z+96,info.top,info.wall_mat,info.wall_mat,info.wall_mat)
    end
    if along_x then
      local g1 = math.clamp(ax1, gap_a, ax2)
      local g2 = math.clamp(ax1, gap_b, ax2)

      if g1 > ax1 then emit(ax1, ay1, g1, ay2) end
      if g2 < ax2 then emit(g2, ay1, ax2, ay2) end
    else
      local g1 = math.clamp(ay1, gap_a, ay2)
      local g2 = math.clamp(ay1, gap_b, ay2)

      if g1 > ay1 then emit(ax1, ay1, ax2, g1) end
      if g2 < ay2 then emit(ax1, g2, ax2, ay2) end
    end
  end

  -- south / north
  emit_split(rx1, ry1, rx2, ry1 + T, 2, true)
  emit_split(rx1, ry2 - T, rx2, ry2, 8, true)

  -- west / east
  emit_split(rx1, ry1 + T, rx1 + T, ry2 - T, 4, false)
  emit_split(rx2 - T, ry1 + T, rx2, ry2 - T, 6, false)
end


local function mez_emit_stairs(LEVEL, base, x1, y1, x2, y2, dir,
                               step_mat, top_mat, rise, landing_center)
  local steps = math.floor(rise / MEZZANINE.step_rise)

  local edge, center

  if dir == 4 then
    edge, center = x1, (y1 + y2) / 2
  elseif dir == 6 then
    edge, center = x2, (y1 + y2) / 2
  elseif dir == 2 then
    edge, center = y1, (x1 + x2) / 2
  else
    edge, center = y2, (x1 + x2) / 2
  end

  center = landing_center or center
  local half_w = MEZZANINE.stair_width / 2
  local tread  = MEZZANINE.step_tread

  for i = 1, steps do
    local top = base + i * MEZZANINE.step_rise

    local d1 = (steps - i) * tread
    local d2 = d1 + tread

    local bx1, by1, bx2, by2

    if dir == 4 then
      bx1, bx2 = edge - d2, edge - d1
      by1, by2 = center - half_w, center + half_w
    elseif dir == 6 then
      bx1, bx2 = edge + d1, edge + d2
      by1, by2 = center - half_w, center + half_w
    elseif dir == 2 then
      bx1, bx2 = center - half_w, center + half_w
      by1, by2 = edge - d2, edge - d1
    else
      bx1, bx2 = center - half_w, center + half_w
      by1, by2 = edge + d1, edge + d2
    end

    mez_emit_box(LEVEL, bx1, by1, bx2, by2, base - 16, top,
                 step_mat, top_mat, step_mat)
  end
end


------------------------------------------------------------------------


function Mezzanine_build(LEVEL, SEEDS, R, info)
  local A = info.A

  local S1 = SEEDS[info.rx1][info.ry1]
  local S2 = SEEDS[info.rx2][info.ry2]

  local x1, y1, x2, y2 = S1.x1, S1.y1, S2.x2, S2.y2

  local base = info.base
  local rise = info.rise or MEZZANINE.height

  local z1 = base + rise                   -- mezzanine floor
  local zb = z1 - MEZZANINE.slab           -- underside of the slab

  -- check every seed first, so a failure leaves no half-built stack
  for sx = info.rx1, info.rx2 do
  for sy = info.ry1, info.ry2 do
    local S = SEEDS[sx][sy]

    local lower_z1 = S.floor_h or A.floor_h

    if not S:z_span_free(lower_z1, info.top) then
      gui.printf("MEZZANINE: no room to stack on seed (%d,%d): %s\n",
        sx, sy, S:z_span_list_str())
      return false
    end
  end
  end

  local MEZ =
  {
    id       = alloc_id(LEVEL, "mezzanine"),
    room     = R,
    kind     = info.kind,
    area     = A,
    seeds    = {},
    x1 = x1, y1 = y1, x2 = x2, y2 = y2,
    floor_h  = z1,
    ceil_h   = info.top,
    base_h   = base,
    slab_bottom = zb,
    stair_dir = info.dir,
    stair_dirs = {info.dir, info.second},
    stair_steps = math.floor(rise / MEZZANINE.step_rise),
    stair_width = MEZZANINE.stair_width,
    rise        = rise,
  }

  MEZ.name = string.format("MEZZANINE_%d", MEZ.id)

  LEVEL.mezzanines = LEVEL.mezzanines or {}
  R.mezzanines = R.mezzanines or {}

  table.insert(LEVEL.mezzanines, MEZ)
  table.insert(R.mezzanines, MEZ)

  -- materials ----------------------------------------------------------

  local wall_mat = R.main_tex or rand.key_by_probs(R.theme.walls or {})
  local floor_mat = A.floor_mat or wall_mat
  local ceil_mat  = A.ceil_mat  or wall_mat
  local step_mat  = THEME.steps_mat or wall_mat
  local rail_mat  = wall_mat

  if R.theme.fences and not table.empty(R.theme.fences) then
    rail_mat = rand.key_by_probs(R.theme.fences)
  end

  -- geometry -----------------------------------------------------------

  Ambient_push(A.lighting or 144)

  -- opening in the middle of the slab, so the lower level stays
  -- visible from the mezzanine (a controlled vista)
  local ox1, oy1, ox2, oy2

  local inset = MEZZANINE.open_inset

  if info.kind == "gallery" and (x2 - x1) > inset * 2 + 32 and (y2 - y1) > inset * 2 + 32 then
    ox1 = x1 + inset
    oy1 = y1 + inset
    ox2 = x2 - inset
    oy2 = y2 - inset
  end

  -- the opening in the slab (nil when the slab is solid), used by the
  -- gameplay and navigation code to keep clear of the railing
  MEZ.open_x1, MEZ.open_y1 = ox1, oy1
  MEZ.open_x2, MEZ.open_y2 = ox2, oy2

  local function slab(bx1, by1, bx2, by2)
    mez_emit_box(LEVEL, bx1, by1, bx2, by2, zb, z1,
                 wall_mat, floor_mat, ceil_mat)
  end

  if not ox1 then
    slab(x1, y1, x2, y2)
  else
    slab(x1, y1, x2, oy1)   -- south strip
    slab(x1, oy2, x2, y2)   -- north strip
    slab(x1, oy1, ox1, oy2) -- west strip
    slab(ox2, oy1, x2, oy2) -- east strip
  end

  -- Taller, broad upper plates can otherwise read as a floating slab above
  -- a cavernous empty room. Add a sparse perimeter colonnade, staying clear
  -- of the stair approach (which terminates outside the platform edge).
  if rise >= 256 and (x2-x1 >= 256 or y2-y1 >= 256) then
    local width = MEZZANINE.support_width
    local inset = 32
    local xs, ys = {x1+inset}, {y1+inset}
    for x = x1+inset+MEZZANINE.support_step, x2-inset-width, MEZZANINE.support_step do
      table.insert(xs, x)
    end
    for y = y1+inset+MEZZANINE.support_step, y2-inset-width, MEZZANINE.support_step do
      table.insert(ys, y)
    end
    local xend, yend = x2-inset-width, y2-inset-width
    if xend > xs[#xs] then table.insert(xs, xend) end
    if yend > ys[#ys] then table.insert(ys, yend) end

    local posts = {}
    local function post(x, y)
      local key = x .. "," .. y
      if posts[key] then return end
      posts[key] = true
      mez_emit_box(LEVEL, x, y, x+width, y+width, base, zb,
                   wall_mat, wall_mat, wall_mat)
    end
    for _, x in ipairs(xs) do
      post(x, y1+inset)
      post(x, yend)
    end
    for _, y in ipairs(ys) do
      post(x1+inset, y)
      post(xend, y)
    end
    MEZ.support_posts = table.size(posts)
  end

  info.wall_mat = wall_mat
  if info.kind ~= "storey" then freight_site(LEVEL,SEEDS,MEZ,info) end
  if MEZ.freight then
    local F = MEZ.freight
    local S,D = F.shaft,F.deck
    local rect = F.rect
    local rot = ({[4]=2,[6]=8,[2]=6,[8]=4})[F.dir]
    local T = Trans.box_transform(rect.x1,rect.y1,rect.x2,rect.y2,base,rot)
    local decks = {}
    for k = 0, F.n - 1 do decks[k + 1] = (k == 0) and 16 or k * rise end
    TAK4_MACHINERY.elevator(LEVEL, R, T,
      { floors = decks, shaft_w = F.shaft_w, shaft_d = 256, rect = rect })
    -- Extra landing decks above the mezzanine floor (k >= 2). Leave the
    -- side toward the balcony centre open for a walk-off return.
    local function guard_at(dz)
      local function guard(x,y,X,Y)
        mez_emit_box(LEVEL,x,y,X,Y,dz,dz+40,rail_mat,rail_mat,rail_mat)
      end
      if F.dir == 4 or F.dir == 6 then
        local x = F.dir == 4 and D.x2-8 or D.x1
        local y = D.y1 == y1 and D.y1 or D.y2-8
        guard(x,D.y1,x+8,D.y2)
        guard(D.x1,y,D.x2,y+8)
      else
        local x = D.x1 == x1 and D.x1 or D.x2-8
        local y = F.dir == 2 and D.y2-8 or D.y1
        guard(x,D.y1,x+8,D.y2)
        guard(D.x1,y,D.x2,y+8)
      end
    end
    for k = 2, F.n - 1 do
      local dz = base + k * rise
      mez_emit_box(LEVEL,D.x1,D.y1,D.x2,D.y2,dz-16,dz,wall_mat,floor_mat,ceil_mat)
      guard_at(dz)
    end
    if F.n >= 3 then
      raw_add_entity({id="item_armor_body",x=D.x1+64,y=D.y1+64,
                      z=base+(F.n-1)*rise+24})
    end
    local stop_list = {}
    for _, dz in ipairs(F.floors) do table.insert(stop_list, dz) end
    gui.printf("4TAK freight: %s car %d,%d deck %d,%d shaft_w=%d floors %s\n",
      R.name,rect.x1,rect.y1,D.x1,D.y1,F.shaft_w,table.concat(stop_list, "/"))
  end
  if info.kind == "storey" then
    TAK4_STOREYS.build(LEVEL, SEEDS, MEZ, info, wall_mat)
  else
    mez_emit_rails(LEVEL, x1, y1, x2, y2, z1, rail_mat, info)
  end

  -- railing around the opening (the controlled vista down)
  if ox1 then
    local T = MEZZANINE.rail_thick

    local function rail(bx1, by1, bx2, by2)
      mez_emit_box(LEVEL, bx1, by1, bx2, by2, z1, z1 + MEZZANINE.rail_h,
                   rail_mat, rail_mat, rail_mat)
    end

    rail(ox1, oy1 - T, ox2, oy1)
    rail(ox1, oy2, ox2, oy2 + T)
    rail(ox1 - T, oy1, ox1, oy2)
    rail(ox2, oy1, ox2 + T, oy2)
  end

  for _,dir in ipairs(MEZ.stair_dirs) do
    for S in pairs(info.exits[dir]) do S.must_walk = true end
    mez_emit_stairs(LEVEL, base, x1, y1, x2, y2, dir, step_mat, floor_mat, rise, info.center)
  end
  if info.second then
    gui.printf("4TAK upper route: %s in %s stairs %d and %d\n",MEZ.name,R.name,info.dir,info.second)
  end

  Ambient_pop()

  -- vertical occupancy --------------------------------------------------

  if info.kind == "storey" then return true end

  for sx = info.rx1, info.rx2 do
  for sy = info.ry1, info.ry2 do
    local S = SEEDS[sx][sy]

    local lower_z1 = S.floor_h or A.floor_h

    S:add_z_span({ z1 = lower_z1, z2 = zb, floor_h = lower_z1,
                   owner = A, kind = "room",
                   name = A.name })

    S:add_z_span({ z1 = z1, z2 = info.top, floor_h = z1,
                   owner = MEZ, kind = "mezzanine",
                   name = MEZ.name })

    table.insert(MEZ.seeds, S)
  end end

  -- logging -------------------------------------------------------------

  gui.printf("\nMEZZANINE: built %s in %s over %s (%s)\n",
    MEZ.name, R.name, A.name, MEZ.kind)
  gui.printf("MEZZANINE:   footprint seeds (%d,%d)..(%d,%d) = %d seeds, world %d,%d .. %d,%d\n",
    info.rx1, info.ry1, info.rx2, info.ry2, #MEZ.seeds, x1, y1, x2, y2)
  gui.printf("MEZZANINE:   lower floor z=%.0f  slab z=%.0f..%.0f  upper floor z=%.0f  ceiling z=%.0f\n",
    base, zb, z1, z1, info.top)
  local opening_str = "none"

  if ox1 then
    opening_str = string.format("%d,%d..%d,%d", ox1, oy1, ox2, oy2)
  end

  gui.printf("MEZZANINE:   stair dir=%d steps=%d width=%d  opening=%s\n",
    info.dir, MEZ.stair_steps, MEZ.stair_width, opening_str)
  if MEZ.support_posts then
    gui.printf("MEZZANINE:   perimeter support posts=%d spacing=%d\n",
      MEZ.support_posts, MEZZANINE.support_step)
  end
  gui.printf("MEZZANINE:   TWO FLOORS AT THE SAME XY on %d seeds:\n", #MEZ.seeds)

  for _, S in pairs(MEZ.seeds) do
    gui.printf("MEZZANINE:     seed (%d,%d) mid (%d,%d) : %s\n",
      S.sx, S.sy, S.mid_x, S.mid_y, S:z_span_list_str())
  end

  gui.printf("\n")

  return true
end


function Mezzanine_try_room(LEVEL, SEEDS, R)
  if not Mezzanine_room_is_eligible(R) then return false end

  local options = {}

  for _, A in ipairs(R.areas) do
    for kind,cand in pairs(mez_find_in_area(LEVEL, SEEDS, A) or {}) do
      if not options[kind] or options[kind].score < cand.score then options[kind] = cand end
    end
  end

  -- Draw once per feasible form. A broad floor can admit hundreds of
  -- gallery positions without drowning out a single viable bridge.
  local best, ticket
  for _,kind in ipairs({"balcony","bridge","gallery","upper_room"}) do
    if options[kind] then
      local count = LEVEL.tak4_upper_counts[kind] or 0
      local t = TAK4_FACILITY.ticket(R.tak4_flow[kind] / (1 + count*3))
      if not ticket or t > ticket then best,ticket = options[kind],t end
    end
  end
  if not best then return false end

  if not Mezzanine_build(LEVEL, SEEDS, R, best) then return false end
  LEVEL.tak4_upper_counts[best.kind] = (LEVEL.tak4_upper_counts[best.kind] or 0)+1
  return true
end


------------------------------------------------------------------------
--  GAMEPLAY ON THE MEZZANINE
------------------------------------------------------------------------
--
--  The upper floor should be worth climbing to: one important pickup
--  and a small monster encounter.  Spots are chosen on the slab ring
--  and validated against the real brush geometry (hull probes via
--  gui.trace_ray), so nothing lands inside the slab or the railing.

function Mezzanine_place_gameplay_all(LEVEL)
  if not Mezzanine_is_enabled() then return end
  if not LEVEL.mezzanines or table.empty(LEVEL.mezzanines) then return end

  local placed = 0

  for _, MEZ in pairs(LEVEL.mezzanines) do
    local z = MEZ.floor_h

    local function blocked(x, y, dz)
      return gui.trace_ray(x, y, z + 8, x, y, z + dz, "p")
    end

    local function has_floor(x, y)
      return gui.trace_ray(x, y, z + 8, x, y, z - 24, "p")
    end

    local function on_slab(x, y, margin)
      if x < MEZ.x1 + margin or x > MEZ.x2 - margin then return false end
      if y < MEZ.y1 + margin or y > MEZ.y2 - margin then return false end

      if MEZ.open_x1 then
        if x > MEZ.open_x1 - margin and x < MEZ.open_x2 + margin and
           y > MEZ.open_y1 - margin and y < MEZ.open_y2 + margin then
          return false
        end
      end

      return true
    end

    local function spot_ok(x, y, radius, height)
      local D = MEZ.freight and MEZ.freight.deck
      if D and x > D.x1-radius and x < D.x2+radius and y > D.y1-radius and y < D.y2+radius then return false end
      local margin = MEZZANINE.rail_thick + radius + 8

      if not on_slab(x, y, margin) then return false end
      if MEZ.connector and not TAK4_STOREYS.clear(MEZ,x,y,radius) then return false end

      local off = math.max(0, radius - 8)
      local probes =
      {
        { 0, 0 }, { off, 0 }, { -off, 0 }, { 0, off }, { 0, -off },
      }

      for _, p in pairs(probes) do
        if blocked(x + p[1], y + p[2], height + 8) then return false end
        if not has_floor(x + p[1], y + p[2]) then return false end
      end

      return true
    end

    local function collect_spots(radius, height)
      local list = {}

      for x = MEZ.x1 + 8, MEZ.x2 - 8, 16 do
        for y = MEZ.y1 + 8, MEZ.y2 - 8, 16 do
          if spot_ok(x, y, radius, height) then
            table.insert(list, { x = x, y = y })
          end
        end
      end

      return list
    end

    local used = {}

    local function far_from_used(x, y, min_dist)
      for _, u in pairs(used) do
        local d = math.sqrt((u.x - x) ^ 2 + (u.y - y) ^ 2)
        if d < min_dist then return false end
      end

      return true
    end

    local function mark_used(x, y)
      table.insert(used, { x = x, y = y })
    end

    local function pick_important_item()
      local tab = {}

      for name, info in pairs(GAME.PICKUPS or {}) do
        local prob = info.add_prob or 0

        if prob > 0 then
          if info.kind == "powerup" then
            tab[name] = prob * 2
          elseif name == "mega" or name == "medikit" then
            tab[name] = prob
          end
        end
      end

      if table.empty(tab) then return nil end

      return rand.key_by_probs(tab)
    end

    local function pick_monster()
      local tab = {}

      for name, qty in pairs(LEVEL.global_pal or {}) do
        local info = GAME.MONSTERS[name]

        if info and qty > 0 and not info.boss_type and not info.liquid_only then
          if (info.r or 16) <= 24 and (info.h or 56) <= 64 then
            tab[name] = info.prob or 50
          end
        end
      end

      if table.empty(tab) then return nil end

      return rand.key_by_probs(tab)
    end

    -- staircase edge, used to prefer rewards away from the entrance
    local stair_x = (MEZ.x1 + MEZ.x2) / 2
    local stair_y = (MEZ.y1 + MEZ.y2) / 2

    if MEZ.stair_dir == 4 then stair_x = MEZ.x1
    elseif MEZ.stair_dir == 6 then stair_x = MEZ.x2
    elseif MEZ.stair_dir == 2 then stair_y = MEZ.y1
    else stair_y = MEZ.y2 end
    if MEZ.connector then
      if MEZ.stair_dir == 2 or MEZ.stair_dir == 8 then
        stair_x = MEZ.connector.center
      else
        stair_y = MEZ.connector.center
      end
    end

    local function owner(spot)
      if not MEZ.room_at then return MEZ.name end
      local room = MEZ.room_at(spot.x,spot.y)
      room.entities = (room.entities or 0)+1
      return room.name
    end

    -- one important pickup --------------------------------------------

    local item = pick_important_item()

    if item then
      local info = GAME.PICKUPS[item]
      local spots = collect_spots(16, 24)

      local best, best_d

      for _, spot in pairs(spots) do
        local d = (spot.x - stair_x) ^ 2 + (spot.y - stair_y) ^ 2
        d = d + gui.random() * 1024

        if not best_d or d > best_d then best_d, best = d, spot end
      end

      if best then
        Trans.entity(item, best.x, best.y, z, {})

        LEVEL.item_stats = LEVEL.item_stats or {}
        LEVEL.item_stats[item] = (LEVEL.item_stats[item] or 0) + 1

        mark_used(best.x, best.y)
        placed = placed + 1

        gui.printf("MEZZANINE: gameplay: %s at (%d,%d,%d) on %s\n",
          tostring(info.id or item), best.x, best.y, z, owner(best))
      end
    end

    -- a small monster encounter ---------------------------------------

    local num_mons = MEZ.kind == "bridge" and 0 or rand.irange(1, 3)

    for i = 1, num_mons do
      local mon = pick_monster()
      if not mon then break end

      local info = GAME.MONSTERS[mon]
      local radius = info.r or 16
      local height = info.h or 56

      local spots = collect_spots(radius, height)

      local best, best_d

      for _, spot in pairs(spots) do
        if far_from_used(spot.x, spot.y, 48 + radius) then
          local d = gui.random()

          if not best_d or d > best_d then best_d, best = d, spot end
        end
      end

      if best then
        Trans.entity(mon, best.x, best.y, z, { angle = 0 })

        LEVEL.mon_stats = LEVEL.mon_stats or {}
        LEVEL.mon_stats[mon] = (LEVEL.mon_stats[mon] or 0) + 1
        LEVEL.mon_count = (LEVEL.mon_count or 0) + 1

        mark_used(best.x, best.y)
        placed = placed + 1

        gui.printf("MEZZANINE: gameplay: monster %s at (%d,%d,%d) on %s\n",
          tostring(info.id or mon), best.x, best.y, z, owner(best))
      end
    end
  end

  gui.printf("MEZZANINE: placed %d gameplay entities on upper floors\n", placed)
end


------------------------------------------------------------------------


function Mezzanine_build_all(LEVEL, SEEDS)
  if not Mezzanine_is_enabled() then return end
  if not SEEDS then return end

  LEVEL.mezzanines = LEVEL.mezzanines or {}

  MEZZANINE.stats = {}

  LEVEL.tak4_upper_counts = {}
  local room_list = {}
  for _,R in ipairs(LEVEL.rooms) do
    if Mezzanine_room_is_eligible(R) then
      R.tak4_upper_ticket = TAK4_FACILITY.ticket(R.tak4_flow.loop)
      table.insert(room_list,R)
    end
  end
  table.sort(room_list,function(a,b) return a.tak4_upper_ticket > b.tak4_upper_ticket end)

  local built = 0

  -- Allocate the best stack before spending the remaining budget on
  -- open platforms. Keep the XY host in the legacy quest graph.
  local best, host
  for _,R in ipairs(room_list) do
    if not R.is_start and not R.is_exit then
      for _,A in ipairs(R.areas) do
        local plan = TAK4_STOREYS.find(SEEDS,A,mez_seed_usable)
        if plan and (not best or plan.score > best.score) then
          best, host = plan, R
        end
      end
    end
  end
  if best and TAK4_DIAG.with_source("storey:"..host.name, function()
    return Mezzanine_build(LEVEL,SEEDS,host,best)
  end) then
    built = 1
  else
    host = nil
  end

  for _, R in ipairs(room_list) do
    if built >= MEZZANINE.max_per_level then break end

    if R ~= host and Mezzanine_try_room(LEVEL, SEEDS, R) then
      built = built + 1
    end
  end

  local stats = MEZZANINE.stats

  gui.printf("MEZZANINE: %d built in %d rooms (areas=%s floor=%s tall=%s too_low=%s max_height=%s rects_clear=%s rects_tall=%s stairs_ok=%s)\n",
    built, #room_list,
    tostring(stats.areas or 0), tostring(stats.floor_areas or 0),
    tostring(stats.tall_areas or 0), tostring(stats.too_low or 0),
    tostring(stats.heights_seen or 0),
    tostring(stats.rects_clear or 0), tostring(stats.rects_tall or 0),
    tostring(stats.stairs_ok or 0))
end
