------------------------------------------------------------------------
--  RENDER : CONSTRUCT AREAS
------------------------------------------------------------------------
--
--  // Obsidian //
--
--  Copyright (C) 2008-2017 Andrew Apted
--  Copyright (C) 2019-2022 MsrSgtShooterPerson
--
--  This program is free software; you can redistribute it and/or
--  modify it under the terms of the GNU General Public License
--  as published by the Free Software Foundation; either version 2,
--  of the License, or (at your option) any later version.
--
--  This program is distributed in the hope that it will be useful,
--  but WITHOUT ANY WARRANTY; without even the implied warranty of
--  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
--  GNU General Public License for more details.
--
------------------------------------------------------------------------


local function emit_surface(LEVEL, brush)
  if GAME.format == "4TAK" then
    TAK4_GEOMETRY.surface(LEVEL, brush)
  else
    Trans.brush(brush)
  end
end

function Render_add_exit_sign(E, z, SEEDS, LEVEL)

  if not PARAM.bool_exit_signs then return end

  if PARAM.bool_exit_signs ~= 1 then return end

  if ob_match_game({ game = "doomish" }) or GAME.format == "4TAK" then return end

  local def

  def = PREFABS["Decor_exit_sign"]

  if not def then return end

  assert(z)

  local x1,y1, x2,y2 = Edge_line_coords(E, SEEDS)

  local len = geom.dist(x1,y1, x2,y2)

  local ofs = math.floor(len / 6)
  if len > 340 then
    ofs = math.floor(len / 4)
  end

  local ax = x1 + ofs * (x2 - x1) / len
  local ay = y1 + ofs * (y2 - y1) / len

  local bx = x2 + ofs * (x1 - x2) / len
  local by = y2 + ofs * (y1 - y2) / len

  local dx = 32 * (y2 - y1) / len
  local dy = 32 * (x1 - x2) / len

  local dir = 10 - E.dir

  ax = math.round(ax + dx)
  ay = math.round(ay + dy)

  bx = math.round(bx + dx)
  by = math.round(by + dy)

  local T1 = Trans.spot_transform(ax, ay, z, dir)
  local T2 = Trans.spot_transform(bx, by, z, dir)

  Fabricate(LEVEL, nil, def, T1, {})
  Fabricate(LEVEL, nil, def, T2, {})
end



-- thickness used when an edge prefab does not declare its own depth
-- (edge fabs are placed against a wall line: their depth is the wall body)
local EDGE_DEFAULT_DEPTH = 16


local function edge_depth(def)
  local d = def and def.deep or 0

  if d > 0 then return d end

  return EDGE_DEFAULT_DEPTH
end


function Render_edge(LEVEL, E, SEEDS, walls)
  assert(E)
  assert(E.kind)

  if Edge_is_wallish(E) then
    Corner_mark_walls(LEVEL, E)
  elseif Edge_is_fencish(E) then
    Corner_mark_fences(LEVEL, E)
  end

  if E.kind == "nothing" or E.kind == "ignore" then
    return
  end

  -- machinery route crossings stay fully open (no door frame or
  -- wall segment; trains/conveyors pass through here)
  if E.S and E.S.tak4_route_open and E.dir and E.S.tak4_route_open[E.dir] then
    return
  end


  local A   = assert(E.area)
  local dir = assert(E.dir)

  if A.mode == "void" then return end


  local DIAG_DIR_MAP = { [1]=8, [9]=2, [3]=4, [7]=6 }

  -- Ceiling height to use for this edge.  Areas which are open to the
  -- sky may have no ceil_h at all (the sky is built elsewhere) -- use
  -- the area's ceiling, then the seed's, then the zone's real sky
  -- plane.  Returns nil when nothing sensible is known.
  local function resolved_ceil_h(AR, S)
    if AR and AR.ceil_h then return AR.ceil_h end
    if S and S.ceil_h then return S.ceil_h end

    if AR and AR:is_open_to_sky() and AR.zone and AR.zone.sky_h
    and AR.zone.sky_h > (AR.floor_h or 0) then
      return AR.zone.sky_h
    end

    return nil
  end


  local function pick_window_fab()
    -- find a window prefab to use
    local reqs =
    {
      kind = "window",

      seed_w = assert(E.long),
      group  = assert(E.window_group),
      height = assert(E.window_height)
    }

    if geom.is_corner(E.dir) then
      reqs.where = "diagonal"
      reqs.seed_h = reqs.seed_w
    else
      reqs.where = "edge"
    end

    local def = Fab_pick(LEVEL, reqs, "none_ok")

    if not def then
      if reqs.where == "diagonal" then
        gui.printf("--WARNING-- No diagonal found for window group: " .. reqs.group .. "\n")
      end
    end

    return def
  end


  local function pick_wall_prefab()

    local function check_area_state(S1, S2)
      if not S2.area then return true end

      if S1.area and S2.area then
        if S1.area ~= S2.area then return true end
        if S2.area.chunk then return true end
      end

      return false
    end

    local function has_solid_back(S1, S2)
      local A1 = S1.area
      local A2 = S2.area

      -- no area at the back (edge of the map?)
      if not S2 then return true end
      if not A2 then return true end

      if A2.mode == "void" then return true end

      if S2.diagonal then return false end
      if A2.chunk then return false end
      if A2.mode == "scenic" then return false end

      -- check for height differences
      if A2.mode == "floor" then
        if A1.floor_h and A2.floor_h then
          if A1.floor_h <= A2.floor_h + 128 then
            return true
          end
        end

        if A1.ceil_h and A2.floor_h then
          if A2.ceil_h > A1.floor_h then
            return true
          end
        end
      end

      return false
    end

    local reqs =
    {
      kind = "wall",

      seed_w = assert(E.long),

      height = math.abs((resolved_ceil_h(A, E.S) or ((A.floor_h or 0) + 128)) - (A.floor_h or 0)),

      on_liquids = E.area.mode
    }

    if reqs.height <= 2 then
      reqs.height = 2
    end

    if geom.is_corner(dir) then
      reqs.where = "diagonal"
      reqs.seed_h = reqs.seed_w
    else
      reqs.where = "edge"
    end

    if A.room then
      reqs.env = A.room:get_env()

      if A:is_closed_to_sky() then
        reqs.env = "building"
        reqs.porch = true
      end
    end

    if A.mode == "scenic" then
      reqs.env = "outdoor"
      reqs.scenic = true
    end

    if A.floor_group and A.floor_group.wall_group then
      reqs.group = A.floor_group.wall_group
    end

    if A.room and A.room:get_env() == "outdoor" and A.ceil_mat ~= "_SKY"
    and A.svolume >= 6 then
      reqs.group = LEVEL.porch_wall_groups[A.room.theme.theme_override or LEVEL.theme_name]
      if A.room.is_exit and A.room.theme.theme_override then
        reqs.group = LEVEL.porch_wall_groups[A.room.theme.theme_override or LEVEL.next_theme]
      end
    end

    if A:is_open_to_sky() then
      reqs.group = LEVEL.outdoor_wall_group

      if A.room and A.room.is_exit and LEVEL.alt_outdoor_wall_group then
        reqs.group = LEVEL.alt_outdoor_wall_group
        if reqs.group == "none" then reqs.group = nil end
      end

      if A.room then --debug purposes
        A.room.outdoor_wall_group = reqs.group
      end

      if reqs.group == "PLAIN" then
        reqs.group = nil
      end
    end

    if A.is_natural_park or (A.room and A.room.is_natural_park)
    or A.is_clearing then
      reqs.group = "natural_walls"
    end

    -- don't get prefabs with a z_fit other than "top" for parks.
    local S1 = E.S
    if A.room and A.room.is_park then
      if not S1.floor_h and
      (A.room.park_type == "hills"
      or A.room.park_type == "river") then
        reqs.no_top_fit = true
      end
    end

    -- smart checking for wall fabs that are too long
    -- stop them from occupying each others' space
    if reqs.where == "edge" then

      -- don't allow more than one wall that's not flat enough
      -- on the same seed
      if S1.depth and not table.empty(S1.depth) then
        reqs.deep = 16
      end

      local tx, ty

      -- use only flat walls if in a corner
      tx, ty = geom.nudge(S1.mid_x, S1.mid_y, 10-dir, SEED_SIZE)
      S2 = Seed_from_coord(tx, ty, SEEDS)
      if check_area_state(S1, S2) then
        reqs.deep = 16
      end

      -- use only flat walls if in a corner
      tx, ty = geom.nudge(S1.mid_x, S1.mid_y, geom.LEFT[dir], SEED_SIZE)
      S2 = Seed_from_coord(tx, ty, SEEDS)
      if check_area_state(S1, S2) then
        reqs.deep = 16
      end
      tx, ty = geom.nudge(S1.mid_x, S1.mid_y, geom.RIGHT[dir], SEED_SIZE)
      S2 = Seed_from_coord(tx, ty, SEEDS)
      if check_area_state(S1, S2) then
        reqs.deep = 16
      end

      local chunk
      if S1.chunk then
        chunk = S1.chunk

        -- if seed in front of the edge has anything on it
        -- choose a flat wall fab instead
        if chunk.content and chunk.content ~= "MON_TELEPORT" then
          if chunk.prefab_def and chunk.prefab_def.size then
            reqs.deep = math.clamp(16, chunk.space - (chunk.prefab_def.size + 32), 9999)

          -- prefabs without a size definition are assumed to occupy the whole chunk
          -- mostly for exit fabs
          else
            reqs.deep = 16
          end
        end

        -- never use anything other than the flat walls on stair chunks
        -- this is to prevent oddities like ZDoom slopes from being cut-off
        if chunk.kind == "stair" then
          reqs.deep = 16
          reqs.on_stairs = "yes"

          local HC = chunk:higher_stair_floor()
          reqs.height = (resolved_ceil_h(HC) or (A.floor_h + 128)) - A.floor_h

          if HC.floor_h == chunk.area.floor_h and HC.floor_group and HC.floor_group.wall_group then
            reqs.group = HC.floor_group.wall_group
          else
            if A.room.stair_wall_group and not chunk.dest_area.dead_end then
              reqs.group = A.room.stair_wall_group
            else
              if A.room:get_env() == "outdoor" then
                reqs.group = LEVEL.outdoor_wall_group
              elseif A.room:get_env() == "building" and HC.floor_group and HC.floor_group.wall_group then
                reqs.group = HC.floor_group.wall_group
              end
            end
          end
        end
      end

      -- check for wall pieces that require solid depth behind
      -- i.e. fake doors and windows
      tx, ty = geom.nudge(S1.mid_x, S1.mid_y, dir, SEED_SIZE)
      S2 = Seed_from_coord(tx, ty, SEEDS)
      tx, ty = geom.nudge(S1.mid_x, S1.mid_y, dir, SEED_SIZE * 2)
      S3 = Seed_from_coord(tx, ty, SEEDS)

--gui.printf(dir.." DIRECTION\n")
--gui.printf(S1.mid_x .. ", " .. S1.mid_y .. " -> " .. S2.mid_x .. ", " .. S2.mid_y .. "\n")
--gui.printf(S2.area.mode .. "\n")

      if has_solid_back(S1, S2) then
        reqs.solid_depth = 1
      end
      if has_solid_back(S1, S2)
      and has_solid_back(S1, S3) then
        reqs.solid_depth = 2
      end

--if reqs.solid_depth then gui.printf("solid_depth: " .. reqs.solid_depth .."\n") end

    end

    -- theme override
    if A.room and A.room.theme.theme_override then
      reqs.theme_override = A.room.theme.theme_override
    end

    local def = Fab_pick(LEVEL, reqs, sel(reqs.group, "none_ok", nil))

    -- autodetail and prefab control override
    if E.plain then
      if reqs.where == "edge" then def = PREFABS["Wall_plain"]
      elseif reqs.where == "diagonal" then def = PREFABS["Wall_plain_diag"] end
    end

    -- when a wall group is not selected, use the ungrouped walls
    if not def then
      reqs.group = nil
      def = Fab_pick(LEVEL, reqs)
    end

    return def
  end


  local function pick_fence_prefab()
    local reqs =
    {
      kind = "fence",

      group = assert(E.area.room.fence_group),

      seed_w = assert(E.long)
    }

    if E.area and E.area.room
    and E.area.room.is_exit and LEVEL.exit_fence then
      reqs.group = LEVEL.exit_fence
    end

    if geom.is_corner(dir) then
      reqs.where = "diagonal"
      reqs.seed_h = reqs.seed_w
    else
      reqs.where = "edge"
    end

    local def = Fab_pick(LEVEL, reqs)

    return def
  end


  local function pick_beam_prefab()
    local reqs =
    {
      kind = "beam",

      group = assert(E.area.room.beam_group),

      seed_w = assert(E.long)
    }

    if geom.is_corner(dir) then
      reqs.where = "diagonal"
      reqs.seed_h = reqs.seed_w
    else
      reqs.where = "edge"
    end

    local def = Fab_pick(LEVEL, reqs)

    return def
  end


  local function edge_outer_sky()
    assert(E.long == 1)

    local S = E.S

    local x1, y1 = S.x1, S.y1
    local x2, y2 = S.x2, S.y2

    if dir == 2 then y2 = y1 ; y1 = y1 - 8 end
    if dir == 8 then y1 = y2 ; y2 = y2 + 8 end

    if dir == 4 then x2 = x1 ; x1 = x1 - 8 end
    if dir == 6 then x1 = x2 ; x2 = x2 + 8 end

    local f_brush = brushlib.quad(x1, y1, x2, y2)

    if GAME.format == "4TAK" then
      -- A sky ceiling alone leaves the side of the outdoor sector open.
      -- Use the same sky surface on its vertical map edge.
      brushlib.set_mat(LEVEL, f_brush, "_SKY", "_SKY")
      TAK4_GEOMETRY.surface(LEVEL, f_brush)
      return
    end

    for _,C in pairs(f_brush) do
      C.flags = DOOM_LINE_FLAGS.draw_never
    end

    Ambient_push(LEVEL.sky_light)

    local c_brush = brushlib.copy(f_brush)

    table.insert(f_brush, { t=A.floor_h - 8192, reachable=false })
    table.insert(c_brush, { b=A.floor_h - 8192 + 16, delta_z = -8192 - 16 })

    brushlib.set_mat(LEVEL, f_brush, "_SKY", "_SKY")
    brushlib.set_mat(LEVEL, c_brush, "_SKY", "_SKY")

    Trans.brush(f_brush)
    Trans.brush(c_brush)

    Ambient_pop()
  end


  local function set_blocking_line(edge)

    local side_props =
    {
      tex = "O_INVIST",

      blocked = 1,
    }

    local x1,y1, x2,y2 = Edge_line_coords(edge, SEEDS)

    local z
    local z1 = (E.area.ceil_h or -EXTREME_H)
    local z2 = (E.peer.area.ceil_h or -EXTREME_H)
    z = math.max(z1,z2)

    for pass = 1, 2 do
      local B = brushlib.rail_brush(x1,y1, x2,y2, z, side_props)

      Trans.brush(B)

      x1, x2 = x2, x1
      y1, y2 = y2, y1
    end

  end


  local function edge_wall()
    local skin = {}

    skin.wall = assert(E.wall_mat)
    if E.area.ceil_mat then
      skin.ceil = assert(E.area.ceil_mat)
    end
    if E.area.floor_mat then
      skin.floor = assert(E.area.floor_mat)
    end

    local def = pick_wall_prefab()
    assert(def)

    -- Edge fabs which do not declare a depth are flat walls.  Use the
    -- standard wall thickness instead of asking the fitting code to
    -- squeeze the prefab into zero space (a cell-sized wall map would
    -- otherwise either fill the whole seed or collapse to nothing).
    local wall_deep = edge_depth(def)

    if not E.S.depth then E.S.depth = {} end
    E.S.depth[dir] = wall_deep
    E.S.wall_depth = 0

    -- calculate wall depth (remaining space in the seed)
    local D_deep = E.S.depth[2] or 0
    local L_deep = E.S.depth[4] or 0
    local R_deep = E.S.depth[6] or 0
    local U_deep = E.S.depth[8] or 0

    E.S.wall_depth = U_deep + D_deep
    E.S.wall_depth = math.max(E.S.wall_depth, R_deep + L_deep)

    local z1 = A.floor_h
    local z2 = resolved_ceil_h(A, E.S) or (z1 + 128)

    -- 4TAK gable sealing: a wall beside an open sky region must
    -- rise to that region's plane, not stop at this side's ceiling
    -- (otherwise a gap opens above the indoor ceiling).
    if GAME.format == "4TAK" and E.peer and E.peer.area then
      local pz2 = resolved_ceil_h(E.peer.area, E.peer.S)
      if pz2 and pz2 > z2 then z2 = pz2 end
    end

    if A.room and A.room.is_park then
      if E.S.floor_h then
        z1 = E.S.floor_h
      end
      skin.floor = E.S.floor_mat
    end

    if A.chunk and A.chunk.kind == "stair" then
      local HC = A.chunk:higher_stair_floor()
      z1 = HC.floor_h
      if GAME.format == "4TAK" then
        -- The low side of an open stair still needs a wall below the landing.
        z1 = math.min(A.chunk.from_area.floor_h, A.chunk.dest_area.floor_h)
      end
      skin.floor = HC.floor_mat
    end

    local T

    if geom.is_corner(dir) then
      local dir2 = DIAG_DIR_MAP[dir]
      local S = E.S

      if not def then def = PREFABS["Wall_plain_diag"] end

      T = Trans.box_transform(S.x1, S.y1, S.x2, S.y2, z1, dir2)

    else  -- axis-aligned edge

      if not def then def = PREFABS["Wall_plain"] end

      T = Trans.edge_transform(E, z1, 0, 0, wall_deep, 0, false)
    end

    Trans.set_fitted_z(T, z1, z2)

    if GAME.format == "4TAK" and (A.mode == "liquid" or A.mode == "scenic" or
       A.mode == "nature" or
       (A.fence_FLOOR and LEVEL.liquid and A.fence_FLOOR.floor_mat == LEVEL.liquid.mat)) then
      -- Displaced terrain cells can drop below the nominal area floor,
      -- including scenic shorelines with no fence_FLOOR.
      T.tak4_floor = true
    end
    if walls and def.file == "wall/4TAK_wall.map" and not geom.is_corner(dir)
       and wall_deep == 16 and z2 > z1 then
      TAK4_GEOMETRY.add_wall(walls, T, dir, z1, z2, skin.wall, E.plain)
      return
    end
    Fabricate(LEVEL, A.room, def, T, { skin })
  end


  local function straddle_railing()
    local mat = Mat_lookup_tex(LEVEL, assert(E.rail_mat))
    assert(mat.t)

    local side_props =
    {
      tex = mat.t,
      v1  = 0,

      blocked = E.rail_block,
      tridee_midtex = E.rail_3dmidtex
    }

    local x1,y1, x2,y2 = Edge_line_coords(E, SEEDS)

    local z = assert(E.rail_z)

    for pass = 1, 2 do
      local B = brushlib.rail_brush(x1,y1, x2,y2, z, side_props)

      Trans.brush(B)

      x1, x2 = x2, x1
      y1, y2 = y2, y1
    end
  end


  local function straddle_fence()
    assert(E.fence_mat)
    local skin = { wall=E.fence_mat }


    local def = E.prefab_def

    if not def then
      def = pick_fence_prefab()
      assert(def)
    end

    -- this is set in Room_pick_edge_prefab()
    skin.door_tag = E.door_tag


    local z = assert(E.fence_top_z) - (def.fence_h or 32)
    if def.post_offset_h then E.post_offset_h = def.post_offset_h end

    local T

    if geom.is_corner(dir) then
      local dir2 = DIAG_DIR_MAP[dir]
      local S = E.S

      T = Trans.box_transform(S.x1, S.y1, S.x2, S.y2, z, dir2)

    else  -- axis-aligned edge

      T = Trans.edge_transform(E, z, 0, 0, edge_depth(def), def.over)
    end

    -- choose lighting to be the minimum of each side
    Ambient_push(math.min(E.area.lighting, E.peer.area.lighting))

    -- for fences, add impassable lines on certain occasions
    if def.passable then
      if PARAM.passable_windows == "not_on_vistas"
      or not PARAM.passable_windows then
        if E.peer.area.mode == "scenic"
        or E.area.mode == "scenic" then
          set_blocking_line(E)
        end
      elseif PARAM.passable_windows == "never" then
        set_blocking_line(E)
      end
    end

    Fabricate(LEVEL, A.room, def, T, { skin })

    Ambient_pop()
  end


  local function straddle_beams()
    local def = pick_beam_prefab()
    assert(def)

    local z = assert(E.beam_z)

    --[[if E.area.room and E.area.room.beam_density then
      local beam_density = E.area.room.beam_density

      if not E.count then E.count = 1 end
      if E.count then E.count = E.count + 1 end
      if beam_density == "sparse-even" and E.count%2 == 0 then return end
      if beam_density == "sparse-odd" and E.count%2 ~= 0 then return end
    end]]

    local T

    if geom.is_corner(dir) then
      local dir2 = DIAG_DIR_MAP[dir]
      local S = E.S

      T = Trans.box_transform(S.x1, S.y1, S.x2, S.y2, z, dir2)

    else  -- axis-aligned edge

      T = Trans.edge_transform(E, z, 0, 0, edge_depth(def), def.over)
    end

    if def.z_fit then
      local min_ceil = math.min(E.area.ceil_h, E.peer.area.ceil_h)
      local max_floor = math.max(E.area.floor_h, E.peer.area.floor_h)
      Trans.set_fitted_z(T, max_floor, min_ceil)
    end

    -- choose lighting to be the minimum of each side
    Ambient_push(math.min(E.area.lighting, E.peer.area.lighting))

    Fabricate(LEVEL, A.room, def, T, { skin })

    Ambient_pop()
  end


  local function straddle_door()
    assert(E.peer)

    local C, z

    if E.kind == "window" then
      z = E.window_z
    else
      C = assert(E.conn)
      z = E.conn.door_h or A.floor_h
    end

    assert(z)


    local flip_it = E.flip_it


    -- setup skin
    local inner_mat = assert(E.wall_mat)
    local outer_mat = assert(E.peer.wall_mat)

    -- park hack
    if E.area.room and E.area.room.is_park then
      inner_mat = E.area.zone.facade_mat
    elseif E.peer.area.room and E.peer.area.room.is_park then
      outer_mat = E.peer.area.zone.facade_mat
    end

    local floor1_mat = E.area.floor_mat
    local floor2_mat = E.peer.area.floor_mat

    local ceil1_mat = E.area.ceil_mat
    local ceil2_mat = E.peer.area.ceil_mat

    if flip_it then
      inner_mat,  outer_mat  = outer_mat,  inner_mat
      floor1_mat, floor2_mat = floor2_mat, floor1_mat
      ceil1_mat,  ceil2_mat  = ceil2_mat,  ceil1_mat
    end

    local skin =
    {
      wall   = inner_mat,
      outer  = outer_mat,
      floor  = floor1_mat,
      floor2 = floor2_mat,
      ceil   = ceil1_mat,
      ceil2  = ceil2_mat
    }

    -- this is set in Room_pick_edge_prefab()
    skin.door_tag = E.door_tag

    local def

    if E.kind == "window" then
      def = pick_window_fab()
    else
      def = E.prefab_def
    end

    if LEVEL.is_procedural_gotcha and E.kind == "doorway"
    and PARAM.bool_proc_gotcha_open_start and PARAM.bool_proc_gotcha_open_start == 1 then
      def = PREFABS[rand.pick(THEME.generic_connectors.doors)]
    end

    assert(def, "No " .. E.kind .. " found for " ..
    table.tostr(E,1) .. "\nin\n" .. (E.area.room.id or E.area.id))

    local T

    if geom.is_corner(dir) then
      if flip_it then dir = 10 - dir end

      local dir2 = DIAG_DIR_MAP[dir]

      local S = E.S

      T = Trans.box_transform(S.x1, S.y1, S.x2, S.y2, z, dir2)

    else  -- axis-aligned edge

      T = Trans.edge_transform(E, z, 0, 0, def.deep, def.over, flip_it)
    end

    if def.z_fit then
      local min_ceil = math.min(E.area.ceil_h, E.peer.area.ceil_h)
      Trans.set_fitted_z(T, z, min_ceil)
    end

    -- A portal must divide two volumes, including the space above the frame.
    -- 4TAK clearance heights (ceilings now 144+) exceed most fab
    -- frame heights, so extend every door/window/arch frame to the
    -- higher adjoining ceiling; otherwise a gap opens above the
    -- frame whenever the adjoining rooms are taller than the fab.
    if GAME.format == "4TAK" then
      if def.area_portal or (C and C.tak4_bypass) then
        T.skip_portal = def.area_portal and ((C and C.tak4_loop) or
                        TAK4_GEOMETRY.shared_window(A.room, E.peer.area.room))
      end
      T.tak4_ceil = true
      T.tak4_lintel = math.max(resolved_ceil_h(A, E.S) or z,
                             resolved_ceil_h(E.peer.area, E.peer.S) or z)
    end

    -- choose lighting to be the minimum of each side
    Ambient_push(math.min(E.area.lighting, E.peer.area.lighting))

    Fabricate(LEVEL, A.room, def, T, { skin })

    Ambient_pop()

    -- for windows, add impassable lines on certain occasions
    if def.passable then
      if PARAM.passable_windows == "not_on_vistas"
      or not PARAM.passable_windows then
        if E.peer.area.mode == "scenic"
        or E.area.mode == "scenic" then
          set_blocking_line(E)
        end
      elseif PARAM.passable_windows == "never" then
        set_blocking_line(E)
      end
    end


    -- maybe add exit signs
    if C and C.leads_to_exit and not geom.is_corner(dir) then
      if E.area.room.is_exit then
         E = E.peer
      end

      Render_add_exit_sign(E, E.area.floor_h, SEEDS, LEVEL) --z
    end
  end


  ---| Render_edge |---

  if E.kind == "wall" then
    edge_wall()

  elseif E.kind == "sky_edge" and A.floor_h then
    edge_outer_sky()

  elseif E.kind == "railing" then
    straddle_railing()

  elseif E.kind == "fence" then
    straddle_fence()

  elseif E.kind == "doorway" or
         E.kind == "window" then
    straddle_door()

  elseif E.kind == "beams" then
    straddle_beams()

  else
    error("Unknown edge kind: " .. tostring(E.kind))
  end
end



function Render_junction(LEVEL, A, S, dir, SEEDS, walls)
  -- this actually only does ONE side of the junction

  local N = S:neighbor(dir, "NODIR", SEEDS)

  if N == "NODIR" then return end

  -- create edge-lines for spot finding code
  if N and N.area ~= A then
    local x1,y1, x2,y2 = S:line_coords(dir)

    table.insert(A.side_edges, { x1=x1, y1=y1, x2=x2, y2=y2 })
  end

  -- 4TAK threshold seal: openings between areas whose floors differ
  -- by <=64 leave an 8-unit slot between the floor slabs (wall
  -- backing depth) open below the lower floor, connecting the
  -- under-floor void to the room.  Fill the strip, top at the lower
  -- area floor, deduped by segment.  Runs before the proper-edge
  -- return below because doorway fabs sit at the area floor while
  -- seed surfaces can be higher, leaving the same slot under them.
  if GAME.format == "4TAK" and N and N.area and N.area ~= A
  and A.floor_h and N.area.floor_h
  and not ((A.mode == "nature" or A.mode == "scenic")
           and (N.area.mode == "nature" or N.area.mode == "scenic"))
  and not (S.tak4_route_open and S.tak4_route_open[dir]) then
    -- Seal when area floors differ by <=64, or when either side's
    -- walking surface is uncertain (chunk fabs inset their slabs,
    -- nature/scenic blob heights exceed area floors): in all cases
    -- an 8-unit slot can remain between the floor slabs.  The
    -- filler top sits at the lower area floor, below every walking
    -- surface, so nav traces are unaffected.
    local uncertain = A.mode == "chunk" or N.area.mode == "chunk"
      or A.mode == "nature" or A.mode == "scenic"
      or N.area.mode == "nature" or N.area.mode == "scenic"
      or A.mode == "liquid" or N.area.mode == "liquid"
    if A.floor_h ~= N.area.floor_h
    and math.abs(A.floor_h - N.area.floor_h) > 64 then
      uncertain = false
    end
    local x1, y1, x2, y2 = S:line_coords(dir)
    -- no dedupe: segments overlap by 64 at both ends so the slot
    -- stays sealed where the trigger condition flips between
    -- neighbouring segments (area changes along the boundary)
    local sideA = math.max(A.floor_h, A.max_floor_h or A.floor_h,
                           S.floor_h or A.floor_h)
    local sideB = math.max(N.area.floor_h, N.area.max_floor_h or N.area.floor_h,
                           N.floor_h or N.area.floor_h)
    local liquidA = A.mode == "liquid"
    local liquidB = N.area.mode == "liquid"
    local same_level_liquid_seam = liquidA and liquidB and
      A.floor_h == N.area.floor_h and sideA == sideB
    -- Equal-height liquid seams already have continuous floor coverage.
    -- A full-depth seal is redundant there and creates a visible wall
    -- inside the liquid volume. Check either side so area iteration order
    -- cannot reintroduce the wall from the non-liquid side.
    if (A.floor_h ~= N.area.floor_h or uncertain) and not same_level_liquid_seam then
      if math.abs(sideA - sideB) <= 64 then
        local ztop = math.min(sideA, sideB)
        local bx1, by1, bx2, by2 = x1, y1, x2, y2
        if liquidA ~= liquidB then
          -- Keep the structural seal, but put it wholly on the dry side.
          -- The ordinary 64-unit end overlap would put corner wings back
          -- inside adjacent liquid cells, so liquid edges use the exact
          -- seed segment.
          if dir == 2 then
            by1, by2 = liquidA and y1 - 16 or y1,
                       liquidA and y1 or y1 + 16
          elseif dir == 8 then
            by1, by2 = liquidA and y1 or y1 - 16,
                       liquidA and y1 + 16 or y1
          elseif dir == 4 then
            bx1, bx2 = liquidA and x1 - 16 or x1,
                       liquidA and x1 or x1 + 16
          elseif dir == 6 then
            bx1, bx2 = liquidA and x1 or x1 - 16,
                       liquidA and x1 + 16 or x1
          end
        elseif dir == 2 or dir == 8 then
          by1, by2 = y1 - 8, y1 + 8
          bx1, bx2 = math.min(bx1, bx2) - 64, math.max(bx1, bx2) + 64
        elseif dir == 4 or dir == 6 then
          bx1, bx2 = x1 - 8, x1 + 8
          by1, by2 = math.min(by1, by2) - 64, math.max(by1, by2) + 64
        end
        if bx1 > bx2 then bx1, bx2 = bx2, bx1 end
        if by1 > by2 then by1, by2 = by2, by1 end
        local mat = A.floor_mat or N.area.floor_mat or "e1u1/floor3_1"
        -- Liquid-to-solid boundaries still seal down to the bed: the
        -- liquid face is flood-transparent and cannot close the underfloor.
        local zbot = ztop - 16
        if A.mode == "liquid" or N.area.mode == "liquid" then
          zbot = ztop - (tonumber(PARAM.tak4_liquid_depth) or 256)
        end
        local brush = brushlib.quad(bx1, by1, bx2, by2, zbot, ztop)
        brushlib.set_mat(LEVEL, brush, mat, mat)
        Trans.brush(brush)
      end
    end
  end

  -- 4TAK gable seal over plain openings: beside a sky region, the
  -- closed side's ceiling is below the region plane, so the band
  -- between them must be filled or the yard connects over the
  -- neighbouring roof to the outside void.
  if GAME.format == "4TAK" and N and N.area and N.area ~= A
  and N.area._tak4_sky_region and A.ceil_h
  and A.ceil_h < N.area._tak4_sky_region.plane then
    local x1, y1, x2, y2 = S:line_coords(dir)
    LEVEL._tak4_gable_done = LEVEL._tak4_gable_done or {}
    local gkey = table.concat({ math.min(x1,x2), math.min(y1,y2),
                                math.max(x1,x2), math.max(y1,y2) }, ":")
    if not LEVEL._tak4_gable_done[gkey] then
      LEVEL._tak4_gable_done[gkey] = true
      local bx1, by1, bx2, by2 = x1, y1, x2, y2
      if dir == 2 or dir == 8 then
        by1, by2 = y1 - 8, y1 + 8
        bx1, bx2 = math.min(bx1, bx2) - 64, math.max(bx1, bx2) + 64
      elseif dir == 4 or dir == 6 then
        bx1, bx2 = x1 - 8, x1 + 8
        by1, by2 = math.min(by1, by2) - 64, math.max(by1, by2) + 64
      end
      if bx1 > bx2 then bx1, bx2 = bx2, bx1 end
      if by1 > by2 then by1, by2 = by2, by1 end
      local mat = A.wall_mat or A.floor_mat or N.area.floor_mat or "e1u1/floor3_1"
      local brush = brushlib.quad(bx1, by1, bx2, by2, A.ceil_h, N.area._tak4_sky_region.plane)
      brushlib.set_mat(LEVEL, brush, mat, mat)
      Trans.brush(brush)
    end
  end

  -- proper EDGE objects are handled elsewhere (so don't clobber them here)
  if S.edge[dir] and S.edge[dir].kind ~= "ignore" then
    return
  end

  -- machinery route crossings stay fully open (128 wide, no wall)
  if S.tak4_route_open and S.tak4_route_open[dir] then
    return
  end


  -- same area?  absolutely nothing needed
  if N and N.area == A then return end

  -- find the junction (N.area may be NIL)
  local junc

  if N and N.area then
    junc = Junction_lookup(LEVEL, A, N.area)
  else
    junc = Junction_lookup(LEVEL, A, "map_edge")
  end

  if not junc then return end


  -- get the corresponding EDGE info
  local E = sel(junc.A1 == A, junc.E1, junc.E2)

  if not E then return end

  E.S    = S
  E.dir  = dir
  E.long = 1
  E.deep = 16

  -- 4TAK floor-seam seal: plain openings (no wall backing, no fab
  -- floor slab) leave the inset gap between neighbouring floor
  -- slabs open to the under-floor void.  Fill the strip at the
  -- lower floor level (shared dedupe with the threshold seal).
  if GAME.format == "4TAK" and (E.kind == "nothing" or E.kind == "ignore")
  and N and N.area and N.area.floor_h and A.floor_h then
    local x1, y1, x2, y2 = S:line_coords(dir)
    LEVEL._tak4_filler_done = LEVEL._tak4_filler_done or {}
    local fkey = table.concat({ math.min(x1,x2), math.min(y1,y2),
                                math.max(x1,x2), math.max(y1,y2) }, ":")
    if not LEVEL._tak4_filler_done[fkey] then
      LEVEL._tak4_filler_done[fkey] = true
      local ztop = math.min(A.floor_h, N.area.floor_h)
      local bx1, by1, bx2, by2 = x1, y1, x2, y2
      if dir == 2 or dir == 8 then
        by1, by2 = y1 - 8, y1 + 8
        bx1, bx2 = math.min(bx1, bx2) - 64, math.max(bx1, bx2) + 64
      elseif dir == 4 or dir == 6 then
        bx1, bx2 = x1 - 8, x1 + 8
        by1, by2 = math.min(by1, by2) - 64, math.max(by1, by2) + 64
      end
      if bx1 > bx2 then bx1, bx2 = bx2, bx1 end
      if by1 > by2 then by1, by2 = by2, by1 end
      local mat = A.floor_mat or N.area.floor_mat or "e1u1/floor3_1"
      local brush = brushlib.quad(bx1, by1, bx2, by2, ztop - 16, ztop)
      brushlib.set_mat(LEVEL, brush, mat, mat)
      Trans.brush(brush)
    end
  end

  Render_edge(LEVEL, E, SEEDS, walls)
end



function Render_corner(LEVEL, cx, cy)

  local corner

  local analysis


  local function make_post()
    local mx, my = corner.x, corner.y
    local mat    = corner.post_mat or THEME.post_mat or "METAL"

    if not corner.post_type then
      local brush  = brushlib.quad(mx - 8, my - 8, mx + 8, my + 8)

      for _,C in pairs(brush) do
        C.u1 = 0
        C.v1 = 0
      end

      if corner.post_top_h then
        brushlib.add_top(brush, corner.post_top_h)
      end

      brushlib.set_mat(LEVEL, brush, mat, mat)

      emit_surface(LEVEL, brush)

    elseif corner.post_type then
      local def = assert(PREFABS[corner.post_type])
      local z = corner.post_top_h

      local offset_h = -EXTREME_H

      for _,J in pairs(corner.junctions) do
        if J.E1 and J.E1.post_offset_h then
          offset_h = math.max(offset_h, J.E1.fence_top_z + J.E1.post_offset_h)
        end
      end
      z = math.max(z, offset_h)

      local T = Trans.spot_transform(mx, my, z, 2)

      local skins =
      {
        wall = mat,
        floor = mat
      }

      Fabricate(LEVEL, corner.areas[1].room, def, T, {skins})
    end
  end


  local function make_pillar()
    -- Doom's floating sector markers have no supporting geometry in 4TAK.
    if GAME.format == "4TAK" then return end
    local mx, my = corner.x, corner.y
    local mat = corner.mat

    local def = corner.areas[1].zone.pillar_def

    local T = Trans.spot_transform(mx, my, 1024--[[, dir]])

    local skin = {wall=mat}

    Fabricate(LEVEL, nil, def, T, {skin})
  end


  local function init_wall_analysis()
    analysis = {}

    for _,dir in pairs(geom.ALL_DIRS) do
      if corner.walls[dir] then
        analysis[dir] = corner.walls[dir]
      else
        analysis[dir] = {}
      end
    end
  end


  local function init_fence_analysis()
    analysis = {}

    for _,dir in pairs(geom.ALL_DIRS) do
      if corner.fences[dir] then
        analysis[dir] = corner.fences[dir]
      else
        analysis[dir] = {}
      end
    end
  end


  local MITER_DEBUG = ob_param_or("debug_miter", "0") ~= "0"

  local function miter_sectors()
    local sectors = Corner_get_area_sectors(corner)
    if not sectors then return "(nil)" end
    local t = {}
    for i = 1, 8 do
      local A = sectors[i]
      t[i] = A and string.format("%d:%s", A.id, tostring(A.mode)) or "-"
    end
    return table.concat(t, " ")
  end

  local function miter_walls()
    local t = {}
    for _,d in pairs(geom.ALL_DIRS) do
      local W = analysis[d]
      if W.L or W.R then
        t[#t+1] = string.format("%d[L:%s R:%s]", d,
                               W.L and tostring(W.L) or "-",
                               W.R and tostring(W.R) or "-")
      end
    end
    return table.concat(t, " ")
  end

  local function corner_vertical_bounds()
    local floor_z, ceil_z
    for _,S in ipairs(corner.seeds or {}) do
      local A = S.area
      if A then
        local f = S.floor_h or A.floor_h
        local c = S.ceil_h or A.ceil_h or
                  (A._tak4_sky_region and A._tak4_sky_region.plane)
        if f then floor_z = math.min(floor_z or f, f) end
        if c then ceil_z = math.min(ceil_z or c, c) end
      end
    end
    return floor_z, ceil_z
  end

  local function build_filler_normal(dir, L_tex, top_z)
    -- builds a triangle at the given corner.

    local x = corner.x
    local y = corner.y

    local ax, ay = geom.delta(geom.RIGHT_45[dir])
    local bx, by = geom.delta(geom. LEFT_45[dir])

    ax = ax * 16 ; ay = ay * 16
    bx = bx * 16 ; by = by * 16

    if MITER_DEBUG then
      stderrf("MITER-N C=(%d,%d) dir=%d tri=(%d,%d) (%d,%d) (%d,%d) sectors[E,SE,S,SW,W,NW,N,NE]=%s\n            walls: %s\n",
              corner.cx, corner.cy, dir, x, y, x+ax, y+ay, x+bx, y+by, miter_sectors(), miter_walls())
    end

    local brush = brushlib.triangle(x, y, x+ax, y+ay, x+bx, y+by)

    local bottom_z, ceil_z = corner_vertical_bounds()
    top_z = top_z or ceil_z
    if not bottom_z or not top_z or top_z <= bottom_z then return end
    brushlib.add_bottom(brush, bottom_z)
    brushlib.add_top(brush, top_z)
    brushlib.set_y_offset(brush, 0)

    brushlib.set_mat(LEVEL, brush, L_tex, L_tex)

    emit_surface(LEVEL, brush)
  end


  local function build_filler_sharp(dir, L_tex, top_z)
    -- builds a wedge shape suitable for a sharp-ish corner.
    -- 'dir' parameter is a side (2, 4, 6 or 8).

    local x = corner.x
    local y = corner.y

    local nx, ny = geom.delta(dir)
    local ax, ay = geom.delta(geom.LEFT[dir])

    -- dir is the clear ray being filled. Put the chamfer in that gap,
    -- not behind the wall ends where it becomes an outside wing.
    -- NOTE: points are kept in counter-clockwise order, like other brushes.
    local brush =
    {
      { x = x - ax*16, y = y - ay*16 },
      { x = x + ax*16, y = y + ay*16 },

      { x = x + ax*8 + nx*8, y = y + ay*8 + ny*8 },
      { x = x - ax*8 + nx*8, y = y - ay*8 + ny*8 }
    }

    if MITER_DEBUG then
      stderrf("MITER-S C=(%d,%d) dir=%d quad=(%d,%d) (%d,%d) (%d,%d) (%d,%d) sectors[E,SE,S,SW,W,NW,N,NE]=%s\n            walls: %s\n",
              corner.cx, corner.cy, dir,
              brush[1].x, brush[1].y, brush[2].x, brush[2].y,
              brush[3].x, brush[3].y, brush[4].x, brush[4].y, miter_sectors(), miter_walls())
    end

    local bottom_z, ceil_z = corner_vertical_bounds()
    top_z = top_z or ceil_z
    if not bottom_z or not top_z or top_z <= bottom_z then return end
    brushlib.add_bottom(brush, bottom_z)
    brushlib.add_top(brush, top_z)
    brushlib.set_y_offset(brush, 0)

    brushlib.set_mat(LEVEL, brush, L_tex, L_tex)

    emit_surface(LEVEL, brush)
  end


  local function detect_gap(dir, num_left, num_right, is_sharp)
    -- dir is a corner direction (1, 3, 7, 9)

    -- the starting line must be clear
    if analysis[dir].L or analysis[dir].R then return false end

    local L_dir = dir
    local R_dir = dir

    -- require given number of lines to the left to be clear
    for i = 1, num_left do
      L_dir = geom.LEFT_45[L_dir]

      if analysis[L_dir].L or analysis[L_dir].R then return false end
    end

    -- require given number of lines to the right to be clear
    for i = 1, num_right do
      R_dir = geom.RIGHT_45[R_dir]

      if analysis[R_dir].L or analysis[R_dir].R then return false end
    end

    L_dir = geom.LEFT_45 [L_dir]
    R_dir = geom.RIGHT_45[R_dir]

    local L_tex = analysis[L_dir].R
    local R_tex = analysis[R_dir].L

    -- need solid walls now
    if not (L_tex and R_tex) then return false end

    -- OK --

    -- handle different textures, use a neutral value
    if L_tex ~= R_tex and THEME.corner_fill_tex then
      L_tex = THEME.corner_fill_tex
    end

    -- handle fence heights
    local L_fence_z = analysis[L_dir].R_z
    local R_fence_z = analysis[R_dir].L_z

    if L_fence_z or R_fence_z then
      assert(L_fence_z and R_fence_z)
      L_fence_z = math.min(L_fence_z, R_fence_z)
    end

    local bottom_z, ceil_z = corner_vertical_bounds()
    local top_z = L_fence_z or ceil_z
    if not bottom_z or not top_z or top_z <= bottom_z then return false end

    if is_sharp then
      build_filler_sharp(dir, L_tex, top_z)
    else
      build_filler_normal(dir, L_tex, top_z)
    end

    return true
  end


  local function polish_walls(do_fence)
    --
    -- Find gaps where two walls meet at a corner, and fill that gap
    -- (producing a nice polished finish).
    --
    -- Algorithm:
    --   1. analyse the eight lines coming off this corner.
    --      each line may have a wall on each side (left and right).
    --      [ this data is collected while rendering all the edges ]
    --
    --   2. detect the cases where we need a gap filler.
    --      e.g. two axis-aligned walls 90 degrees apart do not need
    --      anything (no gap), but two diagonal walls with a 180 degree
    --      gap needs to be filled at the corner.
    --

    -- MSSP-TODO: how about some prefabs-based gap fillers?

    if do_fence then
      if table.empty(corner.fences) then return end

      -- don't fill fence gaps if there is a wall here
      if not table.empty(corner.walls) then return end

      init_fence_analysis()

    else
      if table.empty(corner.walls) then return end

      init_wall_analysis()
    end

    for _,dir in pairs(geom.CORNERS) do
      if detect_gap(dir, 1, 1) or
         detect_gap(dir, 1, 2) or
         detect_gap(dir, 2, 1) or
         detect_gap(dir, 2, 2)
      then
        -- Ok, gap was filled
      end
    end

    for _,dir in pairs(geom.SIDES) do
      if detect_gap(dir, 2, 2, "is_sharp") or
         detect_gap(dir, 3, 2, "is_sharp") or
         detect_gap(dir, 2, 3, "is_sharp")
      then
        -- Ok, gap at sharp corner was filled
      end
    end
  end


  ---| Render_corner |---

  corner = Corner_lookup(LEVEL, cx, cy)

  -- TODO: fix this
  Ambient_push(LEVEL.sky_light)

  if corner.kind == nil or corner.kind == "nothing" then
    polish_walls()
    polish_walls("do_fence")

  elseif corner.kind == "post" then
    make_post()

  elseif corner.kind == "pillar" then
    make_pillar()

  else
    error("Unknown corner kind: " .. tostring(corner.kind))
  end

  Ambient_pop()
end



function Render_sink_part(LEVEL, A, S, where, sink, SEEDS)

  local corner_field = where .. "_inner"

  local c_style = assert(A.room.corner_style or "curved")

  local function check_inner_point(cx, cy)
    local corner = Corner_lookup(LEVEL, cx, cy)

    if corner and corner[corner_field] then
      return true
    else
      return false
    end
  end


  -- check whether a particular corner of a seed belongs to an area
  --
  -- for diagonal seeds:
  --   * diagonal corner belongs to the original (bottom) half
  --   * opposite corner belongs to the top half
  --   * two remaining corners lie along the shared diagonal,
  --     and therefore require BOTH halves to belong to the area

  local function cell_corner_is_in_area(sx, sy, corner, area)
    if not Seed_valid(sx, sy) then return false end

    local cell = SEEDS[sx][sy]

    -- ordinary square seed
    if not cell.diagonal then
      return cell.area == area
    end

    -- diagonal seed
    local other_half = cell.top

    if not other_half then return false end

    if corner == cell.diagonal then
      return cell.area == area

    elseif corner == 10 - cell.diagonal then
      return other_half.area == area

    end

    -- corner lies along the shared diagonal
    return cell.area == area and other_half.area == area
  end


  -- surrounding cell regions belong to the same area.
  local function vertex_is_inner(cx, cy, area)
    return
      cell_corner_is_in_area(cx,     cy,     1, area) and
      cell_corner_is_in_area(cx - 1, cy,     3, area) and
      cell_corner_is_in_area(cx,     cy - 1, 7, area) and
      cell_corner_is_in_area(cx - 1, cy - 1, 9, area)
  end


  local function corner_coord(C)
    local x, y = S.x1, S.y1

    if C == 3 or C == 9 then x = S.x2 end
    if C == 7 or C == 9 then y = S.y2 end

    return x, y
  end


  local function apply_brush(brush, is_trim)
    local mul
    local base_dz

    if where == "floor" then
      brushlib.add_top(brush, A.floor_h + 1)
      base_dz = 1
    else
      brushlib.add_bottom(brush, A.ceil_h - 1)
      base_dz = -1
    end

    local T = brush[#brush]

    if is_trim then
      if not sink.trim_mat then return end

      T.delta_z = (sink.trim_dz or 0) - base_dz

      T.light_add = sink.trim_light

      local trim_mat
      if sink.trim_mat == "_FLOOR" then
        trim_mat = assert(A.room.floor_sink_mat or "_ERROR")
      elseif sink.trim_mat == "_WALL" then
        trim_mat = A.room.main_tex
      elseif sink.trim_mat == "_CEIL" then
        trim_mat = assert(A.room.ceil_sink_mat or "_ERROR")
      else trim_mat = sink.trim_mat end

      brushlib.set_mat(LEVEL, brush, trim_mat, trim_mat)

      -- ensure trim is unpeg (especially for trims like COMPTALL)
      if where == "ceil" then
        brushlib.set_kind(brush, "solid", { mover=1 })
      end

    else
      T.delta_z = (sink.dz or 0) - base_dz

      -- these can be nil
      T.light_add = sink.light
      T.special   = sink.special

      local sink_mat
      if sink.mat == "_FLOOR" then
        sink_mat = assert(A.room.floor_sink_mat or "_ERROR")
      elseif sink.mat == "_WALL" then
        sink_mat = A.room.main_tex
      elseif sink.mat == "_CEIL" then
        sink_mat = assert(A.room.ceil_sink_mat or "_ERROR")
      else sink_mat = sink.mat end

      brushlib.set_mat(LEVEL, brush, sink_mat, sink_mat)
    end

    emit_surface(LEVEL, brush)
  end


  local function do_whole_square()
    local brush =
    {
      { x = S.x1, y = S.y1 },
      { x = S.x2, y = S.y1 },
      { x = S.x2, y = S.y2 },
      { x = S.x1, y = S.y2 }
    }

    apply_brush(brush)
  end


  local function do_whole_triangle(A, C, B)
    local cx, cy = corner_coord(C)
    local ax, ay = corner_coord(A)
    local bx, by = corner_coord(B)

    local brush =
    {
      { x = ax, y = ay },
      { x = cx, y = cy },
      { x = bx, y = by }
    }

    apply_brush(brush)
  end


  local function do_triangle(A, C, B, away)
    -- A, B, C are corner numbers
    -- C is the corner either near or away from where the sink goes
    -- the brush formed by A->C->B should be valid (anti-clockwise)

    local curve_mode = away

    if away == "curve" then away = false end
    if away == "outie" then away = true  end

    local cx, cy = corner_coord(C)
    local ax, ay = corner_coord(A)
    local bx, by = corner_coord(B)

    local ax2, ay2 = (ax + cx) / 2, (ay + cy) / 2
    local bx2, by2 = (bx + cx) / 2, (by + cy) / 2

    local k1 = 0.375 --0.375,
    local k2 = 1 - k1

    if away then k1, k2 = k2, k1 end

    local ax3, ay3 = ax * k2 + cx * k1, ay * k2 + cy * k1
    local bx3, by3 = bx * k2 + cx * k1, by * k2 + cy * k1

    if c_style == "curved" then
      if curve_mode == "curve" or curve_mode == "outie" then
        -- either B and C are on the diagonal line, otherwise A and C are

        if B + C == 10 then
          if curve_mode == "outie" then
            bx3 = bx * 0.25 + cx * 0.75
            by3 = by * 0.25 + cy * 0.75
          else
            bx3, by3 = bx2, by2
          end

          bx2 = bx * 0.375 + cx * 0.625 --.375 .625,
          by2 = by * 0.375 + cy * 0.625

        elseif A + C == 10 then
          if curve_mode == "outie" then
            ax3 = ax * 0.25 + cx * 0.75
            ay3 = ay * 0.25 + cy * 0.75
          else
            ax3, ay3 = ax2, ay2
          end

        ax2 = ax * 0.375 + cx * 0.625
        ay2 = ay * 0.375 + cy * 0.625

        else
          error("do_triangle problem")
        end
      end
    end

--[[ DEBUG
stderrf("C = (%d %d)\n", cx, cy)
stderrf("A = (%d %d)  | (%d %d)  | (%d %d)\n", ax,ay, ax2,ay2, ax3,ay3)
stderrf("B = (%d %d)  | (%d %d)  | (%d %d)\n", bx,by, bx2,by2, bx3,by3)
stderrf("away = %s\n\n", string.bool(away))
--]]

    local brush, trim

    if away then
      brush =
      {
        { x = ax,  y = ay  },
        { x = ax2, y = ay2 },
        { x = bx2, y = by2 },
        { x = bx,  y = by  }
      }

      trim =
      {
        { x = ax2, y = ay2 },
        { x = ax3, y = ay3 },
        { x = bx3, y = by3 },
        { x = bx2, y = by2 }
      }

    else -- near
      brush =
      {
        { x = ax2, y = ay2 },
        { x = cx,  y = cy  },
        { x = bx2, y = by2 }
      }

      trim =
      {
        { x = ax3, y = ay3 },
        { x = ax2, y = ay2 },
        { x = bx2, y = by2 },
        { x = bx3, y = by3 }
      }
    end

    apply_brush(brush)
    apply_brush(trim, "is_trim")
  end


  ---| Render_sink_part |---


  -- categorize corners
  local p1 = check_inner_point(S.sx    , S.sy)
  local p3 = check_inner_point(S.sx + 1, S.sy)
  local p7 = check_inner_point(S.sx    , S.sy + 1)
  local p9 = check_inner_point(S.sx + 1, S.sy + 1)

  -- ungrouped liquid ceilings have no populated inner-points
  -- need to rebuild corners info based on neighbors
  if where == "ceil" and S.area.mode == "liquid" then
    if S.diagonal == 1 then
      p1, p3, p7, p9 = true, false, false, false

    elseif S.diagonal == 3 then
      p1, p3, p7, p9 = false, true, false, false

    elseif S.diagonal == 7 then
      p1, p3, p7, p9 = false, false, true, false

    elseif S.diagonal == 9 then
      p1, p3, p7, p9 = false, false, false, true

    else

      -- square seeds
      local area = assert(S.area)

      p1 = vertex_is_inner(S.sx,     S.sy,     area)
      p3 = vertex_is_inner(S.sx + 1, S.sy,     area)
      p7 = vertex_is_inner(S.sx,     S.sy + 1, area)
      p9 = vertex_is_inner(S.sx + 1, S.sy + 1, area)
    end
  end


  if S.diagonal == 1 then
    local p_val = sel(p1,1,0) + sel(p3,2,0) + sel(p7,4,0)

    if p_val == 7 then do_whole_triangle(1,3,7) end

    if p_val == 1 then do_triangle(7,1,3, false) end
    if p_val == 2 then do_triangle(1,3,7, false) end
    if p_val == 4 then do_triangle(3,7,1, false) end

    if p_val == 6 then do_triangle(7,1,3, true) end
    if p_val == 5 then do_triangle(1,3,7, true) end
    if p_val == 3 then do_triangle(3,7,1, true) end

  elseif S.diagonal == 3 then
    local p_val = sel(p1,1,0) + sel(p3,2,0) + sel(p9,4,0)

    if p_val == 7 then do_whole_triangle(1,3,9) end

    if p_val == 1 then do_triangle(9,1,3, false) end
    if p_val == 2 then do_triangle(1,3,9, false) end
    if p_val == 4 then do_triangle(3,9,1, false) end

    if p_val == 6 then do_triangle(9,1,3, true) end
    if p_val == 5 then do_triangle(1,3,9, true) end
    if p_val == 3 then do_triangle(3,9,1, true) end

  elseif S.diagonal == 9 then
    local p_val = sel(p9,1,0) + sel(p7,2,0) + sel(p3,4,0)

    if p_val == 7 then do_whole_triangle(9,7,3) end

    if p_val == 1 then do_triangle(3,9,7, false) end
    if p_val == 2 then do_triangle(9,7,3, false) end
    if p_val == 4 then do_triangle(7,3,9, false) end

    if p_val == 6 then do_triangle(3,9,7, true) end
    if p_val == 5 then do_triangle(9,7,3, true) end
    if p_val == 3 then do_triangle(7,3,9, true) end

  elseif S.diagonal == 7 then

    local p_val = sel(p9,1,0) + sel(p7,2,0) + sel(p1,4,0)

    if p_val == 7 then do_whole_triangle(9,7,1) end

    if p_val == 1 then do_triangle(1,9,7, false) end
    if p_val == 2 then do_triangle(9,7,1, false) end
    if p_val == 4 then do_triangle(7,1,9, false) end

    if p_val == 6 then do_triangle(1,9,7, true) end
    if p_val == 5 then do_triangle(9,7,1, true) end
    if p_val == 3 then do_triangle(7,1,9, true) end

  else  -- Square --

    local p_val = sel(p1,1,0) + sel(p3,2,0) + sel(p7,4,0) + sel(p9,8,0)

    -- nothing open
    if p_val == 0 then return end

    -- all corners open
    if p_val == 15 then do_whole_square() end

    -- one corner open

    if p_val ==  1 then do_triangle(7,1,9, "curve") ; do_triangle(9,1,3, "curve") end
    if p_val ==  2 then do_triangle(1,3,7, "curve") ; do_triangle(7,3,9, "curve") end

    if p_val ==  4 then do_triangle(3,7,1, "curve") ; do_triangle(9,7,3, "curve") end
    if p_val ==  8 then do_triangle(1,9,7, "curve") ; do_triangle(3,9,1, "curve") end

    -- two open, two closed

    if p_val == 3  then do_triangle(7,1,9, false) ; do_triangle(3,9,1, true)  end
    if p_val == 12 then do_triangle(7,1,9, true)  ; do_triangle(3,9,1, false) end

    if p_val == 5  then do_triangle(1,3,7, true)  ; do_triangle(9,7,3, false) end
    if p_val == 10 then do_triangle(1,3,7, false) ; do_triangle(9,7,3, true)  end

    -- the "proper" way
    -- if p_val ==  9 then do_triangle(7,1,3, false) ; do_triangle(3,9,7, false) end
    -- if p_val ==  6 then do_triangle(9,7,1, false) ; do_triangle(1,3,9, false) end

    -- the "alternative" way : connects the two sub-areas
    if p_val ==  6 then do_triangle(7,1,3, true) ; do_triangle(3,9,7, true) end
    if p_val ==  9 then do_triangle(9,7,1, true) ; do_triangle(1,3,9, true) end

    -- three corners open

    if c_style == "sharp" then
      if p_val == 14 then do_triangle(7,1,3, "outie")  ; do_whole_triangle(3,9,7)  end
      if p_val == 13 then do_triangle(1,3,9, "outie")  ; do_whole_triangle(7,1,9)  end

      if p_val == 11 then do_triangle(9,7,1, "outie")  ; do_whole_triangle(3,9,1)  end
      if p_val ==  7 then do_triangle(3,9,7, "outie")  ; do_whole_triangle(1,3,7)  end
    else
      if p_val == 14 then do_triangle(7,1,9, "outie")  ; do_triangle(9,1,3, "outie")  end
      if p_val == 13 then do_triangle(1,3,7, "outie")  ; do_triangle(7,3,9, "outie")  end

      if p_val == 11 then do_triangle(3,7,1, "outie")  ; do_triangle(9,7,3, "outie")  end
      if p_val ==  7 then do_triangle(1,9,7, "outie")  ; do_triangle(3,9,1, "outie")  end
    end
  end
end



function Render_void_area(LEVEL, A, S, SEEDS)
  -- Seal only void cells directly bordering occupied space. These
  -- also prevent placements and navigation probes just outside a room.
  if GAME.format ~= "4TAK" or not SEEDS or not A.seeds then return end

  -- Map every seed to the non-void areas covering it, built from the
  -- area list (complete before rendering) rather than the seed's top
  -- area/spans, which depend on render order and stacking.
  if not LEVEL._tak4_seed_areas then
    local map = {}
    for _, AA in ipairs(LEVEL.areas or {}) do
      if AA.mode ~= "void" and AA.seeds then
        for _, S in ipairs(AA.seeds) do
          map[S] = map[S] or {}
          table.insert(map[S], AA)
        end
      end
    end
    LEVEL._tak4_seed_areas = map
  end
  local seed_areas = LEVEL._tak4_seed_areas

  local function seal_seed(VS)
    local lo, hi = nil, nil
    local function consider(fh, ch)
      lo = math.min(lo or fh, fh)
      hi = math.max(hi or ch, ch)
    end
    local function consider_seed(N)
      if not N then return end
      if N.floor_h or N.ceil_h then
        local fh = N.floor_h or 0
        consider(fh, N.ceil_h or (fh + 256))
      end
      for _, NA in ipairs(seed_areas[N] or {}) do
        local fh = NA.floor_h or N.floor_h or 0
        local ch = NA.ceil_h or N.ceil_h or (fh + 256)
        consider(fh, ch)
      end
      for _, span in ipairs(N.z_spans or {}) do
        local ow = span.owner
        if ow and ow.mode ~= "void" then
          consider(span.z1, span.z2)
        end
      end
    end
    consider_seed(VS)
    for _, d in ipairs({{1,0},{-1,0},{0,1},{0,-1}}) do
      local col = SEEDS[VS.sx + d[1]]
      consider_seed(col and col[VS.sy + d[2]])
    end
    if lo then
      if VS.area and VS.area.mode == "chunk" then
        -- Whole-chunk seeds in a notch: cap with world floor/ceiling
        -- slabs and wall strips on edges facing other areas.
        -- (Junction walls and chunk-prefab caps there are eaten by
        -- CSG region merging; plain world quads survive.)
        local saved = Trans.TRANSFORM
        Trans.set({})
        local function quad(x1, y1, x2, y2, z1, z2)
          local q = brushlib.quad(x1, y1, x2, y2, z1, z2)
          brushlib.set_mat(LEVEL, q, "_DEFAULT", "_DEFAULT")
          Trans.brush(q)
        end
        -- Cap slabs are 32 thick (never thinner): the shortest seal
        -- brush is 32 units high.
        quad(VS.x1, VS.y1, VS.x2, VS.y2, lo - 32, lo)
        quad(VS.x1, VS.y1, VS.x2, VS.y2, hi, hi + 32)
        local shi = math.max(hi, lo + 32)
        local function nseed(dx, dy)
          local c = SEEDS[VS.sx + dx]
          local N = type(c) == "table" and c[VS.sy + dy]
          return type(N) == "table" and N or nil
        end
        local S = nseed(0, -1)
        if not S or S.area ~= VS.area then quad(VS.x1, VS.y1 - 8, VS.x2, VS.y1 + 8, lo, shi) end
        local Nn = nseed(0, 1)
        if not Nn or Nn.area ~= VS.area then quad(VS.x1, VS.y2 - 8, VS.x2, VS.y2 + 8, lo, shi) end
        local W = nseed(-1, 0)
        if not W or W.area ~= VS.area then quad(VS.x1 - 8, VS.y1, VS.x1 + 8, VS.y2, lo, shi) end
        local E = nseed(1, 0)
        if not E or E.area ~= VS.area then quad(VS.x2 - 8, VS.y1, VS.x2 + 8, VS.y2, lo, shi) end
        Trans.TRANSFORM = saved
      else
        local saved = Trans.TRANSFORM
        Trans.set({})
        local q = brushlib.quad(VS.x1, VS.y1, VS.x2, VS.y2, lo-32, math.max(hi+32,lo))
        brushlib.set_mat(LEVEL,q,"_DEFAULT","_DEFAULT")
        Trans.brush(q)
        Trans.TRANSFORM = saved
      end
    end
  end

  for _,VS in ipairs(A.seeds) do seal_seed(VS) end

  -- Chunk seeds with no floor/ceil/span coverage of their own can
  -- sit in a concave notch next to void: their chunk prefab does
  -- not fill them, walls/ceilings built for them are CSG-eaten,
  -- and void-only sealing never sees them.  Cap those too.
  -- Exposure propagates within the same chunk area (a notch seed
  -- may only touch other chunk seeds of its own chunk).
  if not LEVEL._tak4_chunk_sealed then
    LEVEL._tak4_chunk_sealed = true
    local function seed_at(sx, sy)
      local c = SEEDS[sx]
      local N = type(c) == "table" and c[sy]
      return type(N) == "table" and N or nil
    end
    local cand, exposed_set = {}, {}
    for sx, col in pairs(SEEDS) do
      if type(col) == "table" then
        for sy, CS in pairs(col) do
          if CS.sx == sx and CS.sy == sy and not CS.is_dead and
             not CS.floor_h and not CS.ceil_h and
             (not CS.z_spans or #CS.z_spans == 0) and
             CS.area and CS.area.mode == "chunk" then
            cand[CS] = true
            for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
              local N = seed_at(sx + d[1], sy + d[2])
              if not N or not N.area or N.area.mode == "void" then
                exposed_set[CS] = true
                break
              end
            end
          end
        end
      end
    end
    local changed = true
    while changed do
      changed = false
      for CS in pairs(cand) do
        if not exposed_set[CS] then
          for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
            local N = seed_at(CS.sx + d[1], CS.sy + d[2])
            if N and cand[N] and N.area and CS.area and
               N.area == CS.area and exposed_set[N] then
              exposed_set[CS] = true
              changed = true
              break
            end
          end
        end
      end
    end
    for CS in pairs(exposed_set) do seal_seed(CS) end
  end

  -- Follow the actual footprint. Outdoor areas provide their own sky;
  -- perimeter strips span only the occupied heights at this seed.
  if not LEVEL._tak4_skysealed then
    LEVEL._tak4_skysealed = true
    local saved = Trans.TRANSFORM
    Trans.set({})
    local function seed_at2(sx, sy)
      local c = SEEDS[sx]
      local N = type(c) == "table" and c[sy]
      return type(N) == "table" and N or nil
    end
    local function bounds(S)
      local bottom,top = math.huge,-math.huge
      for _,area in ipairs(seed_areas[S] or {S.area}) do
        local floor = area.floor_h or S.floor_h or 0
        local ceiling = area._tak4_sky_region and area._tak4_sky_region.plane
                     or area.ceil_h or S.ceil_h or floor+256
        bottom = math.min(bottom, floor-16)
        top = math.max(top, ceiling)
      end
      return bottom,top
    end
    for sx, col in pairs(SEEDS) do
      if type(col) == "table" then
        for sy, S in pairs(col) do
          if type(S) == "table" and S.sx == sx and S.sy == sy and
             not S.is_dead then
            if S.area and S.area.mode ~= "void" then
              local bot_z,top_z = bounds(S)
              -- Fill only missing parts of the ceiling at its own
              -- plane. The writer subtracts the fitted surfaces first.
              local roof = brushlib.quad(S.x1,S.y1,S.x2,S.y2,top_z,top_z+16)
              brushlib.set_kind(roof,"solid")
              local mat = (S.area._tak4_sky_region or S.area.ceil_mat == "_SKY")
                          and "_SKY" or "_DEFAULT"
              brushlib.set_mat(LEVEL,roof,mat,mat)
              roof[1].roof_fill = 1
              Trans.brush(roof)
              for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
                local N = seed_at2(sx + d[1], sy + d[2])
                local outer = not N or not N.area or N.area.mode == "void" or N.is_dead
                local low = bot_z
                if not outer then
                  local _,adjacent = bounds(N)
                  low = adjacent
                end
                if low < top_z then
                  local x1, y1, x2, y2 = S.x1, S.y1, S.x2, S.y2
                  if d[1] > 0 then x1, x2 = S.x2 - 8, S.x2 + 8
                  elseif d[1] < 0 then x1, x2 = S.x1 - 8, S.x1 + 8
                  elseif d[2] > 0 then y1, y2 = S.y2 - 8, S.y2 + 8
                  else y1, y2 = S.y1 - 8, S.y1 + 8 end
                  local wq = brushlib.quad(x1, y1, x2, y2, low, top_z+16)
                  brushlib.set_mat(LEVEL, wq, "_DEFAULT", "_DEFAULT")
                  Trans.brush(wq)
                end
              end
            end
          end
        end
      end
    end
    Trans.TRANSFORM = saved
  end
end



function Render_floor(LEVEL, A, SEEDS)
  local submit, flush = TAK4_GEOMETRY.batch(function(B) emit_surface(LEVEL, B) end,
                                          not (A.floor_group and A.floor_group.sink))

  local function should_do_seed(S)
    assert(not S.is_dead)
    assert(S.area == A)

    if S.chunk then
      if S.chunk.occupy == "floor" then return false end
      if S.chunk.occupy == "whole" then return false end
    end

    return true
  end


  local function render_seed(S)
    local f_brush = S:make_brush()

    local f_h = S.floor_h or A.floor_h
    assert(f_h)

    local f_mat = S.floor_mat or A.floor_mat
    local f_side = S.floor_side or S.floor_mat or A.floor_side or f_mat

    local tag = S.tag
  -- tag = A.id
  -- if A.room then tag = A.room.id end
  -- if A.ceil_group then tag = A.ceil_group.id end

    table.insert(f_brush, { t=f_h, tag=tag })

    if A.sector_fx then f_brush[#f_brush].special = A.sector_fx end

    brushlib.set_mat(LEVEL, f_brush, f_side, f_mat)

    -- remember floor brush for the spot logic
    table.insert(A.floor_brushes, f_brush)

    submit(f_brush)
  end


  ---| Render_floor |---

  for _,S in pairs(A.seeds) do
    if should_do_seed(S) then
      render_seed(S)

      if A.floor_group and A.floor_group.sink then
        Render_sink_part(LEVEL, A, S, "floor", A.floor_group.sink, SEEDS)
      end
    end
  end
  flush()
end



function Render_ceiling(LEVEL, A, SEEDS)
  local submit, flush = TAK4_GEOMETRY.batch(function(B) emit_surface(LEVEL, B) end,
      not A.ceil_sink and not (A.ceil_group and A.ceil_group.sink))

  local function should_do_seed(S)
    assert(not S.is_dead)
    assert(S.area == A)

    if S.chunk then
      if S.chunk.occupy == "ceil"  then return false end
      if S.chunk.occupy == "whole" then return false end
    end

    return true
  end


  local function render_seed(S)
    local c_h = S.ceil_h or A.ceil_h

    if not c_h then
      -- open to the sky: the sky is built elsewhere
      if A.is_outdoor or A.external_sky or A.ceil_mat == "_SKY" then
        return
      end

      c_h = (A.floor_h or 0) + 128
    end

    local c_mat  = S.ceil_mat  or A.ceil_mat
    local c_side = S.ceil_side or S.ceil_mat or A.ceil_side or c_mat

    local c_brush = S:make_brush()

    table.insert(c_brush, { b=c_h })
    -- 4TAK sky ceilings are thin slabs (plane..plane+16), not
    -- columns to the writer cap: sky-textured side faces above
    -- the plane show as convex corners protruding into space.
    if GAME.format == "4TAK" and c_mat == "_SKY" then
      table.insert(c_brush, { t=c_h + 16 })
    end

    brushlib.set_mat(LEVEL, c_brush, c_side, c_mat)

    submit(c_brush)
  end


  ---| Render_ceiling |---

  for _,S in pairs(A.seeds) do
    if should_do_seed(S) then
      render_seed(S)

      if A:is_closed_to_sky() then

        if A.ceil_group and A.ceil_group.sink then
          Render_sink_part(LEVEL, A, S, "ceil", A.ceil_group.sink, SEEDS)
        end

        if A.ceil_sink and not A.ceil_group then
          Render_sink_part(LEVEL, A, S, "ceil", A.ceil_sink, SEEDS)
        end

      end

    end
  end
  flush()
end



function Render_chunk(LEVEL, chunk, SEEDS)
  --
  -- this handles prefabs which occupy a seed rectangle (chunk) and
  -- are responsible for making the whole floor and/or ceiling.
  --
  -- >>>>  handling "content" stuff too now  <<<<
  --

  -- unused closets will be rendered as void (elsewhere)
  if chunk.kind == "closet" and chunk.content == "void" then
    return
  end

  if chunk.kind == "floor" or chunk.kind == "ceil" then
    if chunk.content == nil or chunk.content == "NOTHING" then
      return
    end
  end

  local A = chunk.area
  local R = A.room

  local z1 = chunk.floor_h or A.floor_h
  local z2 = chunk.ceil_h or A.ceil_h or A.zone.sky_h

  local floor_mat = chunk.floor_mat or A.floor_mat
  local  ceil_mat = chunk.ceil_mat  or A.ceil_mat

  assert(z1, "Render: No calculated z1 found for chunk.\n")
  assert(z2, "Render: No calculated z2 found for chunk.\n")


  gui.debugf("\n\n Render_chunk %d in %s (%s / %s)\n", chunk.id, A.room.name, chunk.kind, chunk.content or "-")

  local dir
  local reqs
  local skin
  local goal


  local function see_dist_from_seed(R, sx, sy, dir)
    -- look at seeds in a line, until we find where the room ends.
    -- returns number of seeds, where 0 means right against a wall.

    local dist = 0
    local dx, dy = geom.delta(dir)

    while dist < 20 do
      sx = sx + dx
      sy = sy + dy

      if not Seed_valid(sx, sy) then break; end

      local N  = SEEDS[sx][sy]
      local NR = N and N.area and N.area.room

      if NR ~= R then break; end

      -- stop at closets and joiners too
      if N.area.mode == "void" then break; end

      local chunk = (N.area.mode == "chunk" and N.chunk)

      if chunk and chunk.kind == "closet" then break; end
      if chunk and chunk.kind == "joiner" then break; end

      -- for diagonals, stop when either half is not the same room
      if N.top then
        N  = N.top
        NR = N and N.area and N.area.room

        if NR ~= R then break; end
        if N.area.mode == "void" then break; end
      end

      dist = dist + 1
    end

    return dist
  end


  local function calc_player_see_dist(chunk, dir)
    local R = assert(chunk.area.room)

    local avg = 0

    -- for wide chunks, check each seed along the chunk edge
    -- and average the result

    if geom.is_vert(dir) then
      local sy = sel(dir == 2, chunk.sy1, chunk.sy2)

      for sx = chunk.sx1, chunk.sx2 do
        avg = avg + see_dist_from_seed(R, sx, sy, dir) / chunk.sw
      end

    else -- is_horiz(dir)
      local sx = sel(dir == 4, chunk.sx1, chunk.sx2)

      for sy = chunk.sy1, chunk.sy2 do
        avg = avg + see_dist_from_seed(R, sx, sy, dir) / chunk.sh
      end
    end

    -- tie breaker
    return avg + gui.random() * 0.1
  end


  local function player_face_dir(chunk)
    local D2 = calc_player_see_dist(chunk, 2)
    local D4 = calc_player_see_dist(chunk, 4)
    local D6 = calc_player_see_dist(chunk, 6)
    local D8 = calc_player_see_dist(chunk, 8)

--  stderrf("player_face_dir: %1.3f  %1.3f  %1.3f  %1.3f\n", D2,D4,D6,D8)

    -- up against a wall?  if so, favor the other direction
    if D2 <= 1 and D8 > 1 then D8 = D8 * 1.8 end
    if D8 <= 1 and D2 > 1 then D2 = D2 * 1.8 end
    if D4 <= 1 and D6 > 1 then D6 = D6 * 1.8 end
    if D6 <= 1 and D4 > 1 then D4 = D4 * 1.8 end

    if D2 > D4 and D2 > D6 and D2 > D8 then return 2 end
    if D4 > D2 and D4 > D6 and D4 > D8 then return 4 end
    if D6 > D2 and D6 > D4 and D6 > D8 then return 6 end
    if D8 > D2 and D8 > D4 and D8 > D6 then return 8 end

    -- extremely rare to get here
    return rand.dir()
  end


  local function place_tak4_key_item(chunk)
    -- 4TAK fabs do not carry the key thing themselves: place the
    -- actual key at the important spot.  One item per key type is enough
    -- (4TAK shares keys between players), and the canonical classname
    -- keeps every naming layer in agreement.
    if GAME.format ~= "4TAK" then return end

    local key_goal = chunk.goal

    if not (key_goal and key_goal.kind == "KEY" and key_goal.item) then return end

    local dir = player_face_dir(chunk)

    local key_id = Key_canonical_name(key_goal.item)

    if key_id then
      LEVEL.placed_key_items = LEVEL.placed_key_items or {}

      if not LEVEL.placed_key_items[key_id] then
        LEVEL.placed_key_items[key_id] = true
        Trans.entity(key_id, chunk.mx, chunk.my, z1 + 16, { angle = geom.ANGLES[dir] or 0 })
      end
    else
      Trans.entity(key_goal.item, chunk.mx, chunk.my, z1 + 16, { angle = geom.ANGLES[dir] or 0 })
    end
  end


  local function content_big_item(chunk, item)
    local dir = player_face_dir(chunk)

    --TODO : area_base_reqs()

    local reqs =
    {
      kind  = "item",
      where = "point",

      size   = assert(chunk.space),
      height = z2 - z1,
    }

    local A = assert(chunk.area)
    reqs.env = A.room:get_env()

    local skin = { object=item }

    local key_goal = chunk.goal

    if chunk.lock then
      reqs.key = "barred"
      goal = chunk.lock.goals[1]
      key_goal = goal
      skin.door_tag = assert(goal.tag)
    end

    if key_goal and key_goal.kind == "KEY" then
      reqs.item_kind = "key"
    end

    local def = Fab_pick(LEVEL, reqs)

    local T = Trans.spot_transform(chunk.mx, chunk.my, z1, dir)

    Fabricate(LEVEL, R, def, T, { skin })

    place_tak4_key_item(chunk)

    if goal and (goal.kind == "SWITCH" or goal.kind == "LOCAL_SWITCH") then
      goal.action = def.door_action or "S1_OpenDoor"
    end
  end


  local function content_start_pad(chunk, dir)
    local reqs =
    {
      kind  = "start",
      where = "point",

      size  = assert(chunk.space),
      height = z2 - z1,
    }

    -- 4TAK start fabs are seed-sized (see content_exit note)
    local tak4_seeds = (GAME.format == "4TAK")
    if tak4_seeds then
      reqs.where = "seeds"
      reqs.seed_w = chunk.sw
      reqs.seed_h = chunk.sh
    end

    local def = Fab_pick(LEVEL, reqs)

    local T
    if tak4_seeds then
      T = Trans.box_transform(chunk.x1, chunk.y1, chunk.x2, chunk.y2, z1, dir)
    else
      T = Trans.spot_transform(chunk.mx, chunk.my, z1, dir)
    end

    Fabricate(LEVEL, R, def, T, { })
  end


  local function content_coop_pair(chunk, dir)
    -- no prefab for this : add player entities directly

    local mx = chunk.mx
    local my = chunk.my

    local angle = geom.ANGLES[dir]

    local dx, dy = geom.delta(dir)

    dx = dx * 24 ; dy = dy * 24

    Trans.entity(R.player_set[1], mx - dy, my + dx, z1, { angle=angle })
    Trans.entity(R.player_set[2], mx + dy, my - dx, z1, { angle=angle })
  end


  local function content_start(chunk)
    local dir = player_face_dir(chunk)

    if R.player_set then
      content_coop_pair(chunk, dir)
    else
      content_start_pad(chunk, dir)
    end
  end


  local function find_open_spot(x, y, z)
    for r = 0, 160, 32 do
      for dx = -r, r, 32 do
        for dy = -r, r, 32 do
          if math.max(math.abs(dx), math.abs(dy)) == r then
            local px, py = x + dx, y + dy

            if not gui.trace_ray(px, py, z + 8, px, py, z + 56, "p") and
                gui.trace_ray(px, py, z + 8, px, py, z - 24, "p") then
              return px, py
            end
          end
        end
      end
    end

    return x, y
  end


  local function content_exit(chunk, secret_exit)

    if LEVEL.is_procedural_gotcha and PARAM.bool_boss_gen == 1 then return -1 end

    local dir = player_face_dir(chunk)

    local reqs =
    {
      kind  = "exit",
      where = "point",

      size  = assert(chunk.space),
      height = z2 - z1,
    }

    if secret_exit then
      reqs.kind = "secret_exit"
    end

    -- 4TAK exit fabs are seed-sized (where="seeds", like the
    -- layout-preset path): a point request can never match them,
    -- which crashed generation whenever an exit chunk had no
    -- preset prefab.  Ask for a seeds fab and place it with the
    -- chunk box transform, exactly like the preset path.
    local tak4_seeds_exit = (GAME.format == "4TAK")

    if tak4_seeds_exit then
      reqs.where = "seeds"
      reqs.seed_w = chunk.sw
      reqs.seed_h = chunk.sh
    end

    local def = Fab_pick(LEVEL, reqs)

    local skin1 = { }

    local T
    if tak4_seeds_exit then
      T = Trans.box_transform(chunk.x1, chunk.y1, chunk.x2, chunk.y2, z1, dir)
    else
      T = Trans.spot_transform(chunk.mx, chunk.my, z1, dir)
    end

    Fabricate(LEVEL, R, def, T, { skin1 })

    -- 4TAK: guarantee a working exit.  The fab's trigger can be
    -- consumed by CSG, and a target_changelevel without a trigger
    -- leaves the map unexitable.
    if GAME.format == "4TAK" and LEVEL.next_map and not secret_exit then
      local ex, ey = find_open_spot(chunk.mx, chunk.my, z1)

      local targ = string.format("tak4_exit_%s_%d_%d",
        tostring(LEVEL.id or 0), math.floor(ex), math.floor(ey))

      Trans.entity("change_lev", ex, ey, z1 + 8,
        { map = LEVEL.next_map, targetname = targ })

      raw_add_entity(
      {
        id = "trigger_once",
        x = ex, y = ey, z = z1,
        target = targ,
        link_id = targ,
      })

      local brush = brushlib.quad(ex - 48, ey - 48,
                                 ex + 48, ey + 48, z1, z1 + 72)

      for _, C in pairs(brush) do
        C.tex = "e1u1/metal1_1"
      end

      brush[1].link_entity = targ

      raw_add_brush(brush)
    end
  end


  local function content_switch(chunk)
    local dir = player_face_dir(chunk)

    local reqs =
    {
      kind  = "switch",
      where = "point",

      size   = assert(chunk.space),
      height = z2 - z1,
    }

    reqs.key = "sw_metal"  -- FIXME GET IT PROPERLY
chunk.goal.action = "S1_OpenDoor"  -- FIXME IT SHOULD BE SET WHEN JOINER IS RENDERED

    local def = Fab_pick(LEVEL, reqs)

    local skin1 = { }

    skin1.switch_tag    = assert(chunk.goal.tag)
    if GAME.sub_format == "hexen" then
      local info = Action_lookup_hexen(chunk.goal.action)
      skin1.switch_action = info.id
      if info.arg1 then
        if info.arg1 == "tag" then
          skin1.switch_arg1 = skin1.switch_tag
        else
          skin1.switch_arg1 = info.arg1
        end
      end
      if info.arg2 then
        if info.arg2 == "tag" then
          skin1.switch_arg2 = skin1.switch_tag
        else
          skin1.switch_arg2 = info.arg2
        end
      end
      if info.arg3 then
        if info.arg3 == "tag" then
          skin1.switch_arg3 = skin1.switch_tag
        else
          skin1.switch_arg3 = info.arg3
        end
      end
      if info.arg4 then
        if info.arg4 == "tag" then
          skin1.switch_arg4 = skin1.switch_tag
        else
          skin1.switch_arg4 = info.arg4
        end
      end
      if info.arg5 then
        if info.arg5 == "tag" then
          skin1.switch_arg5 = skin1.switch_tag
        else
          skin1.switch_arg5 = info.arg5
        end
      end
      if info.flags then
        skin1.switch_flags = info.flags
      end
    else
      skin1.switch_action = Action_lookup(chunk.goal.action)
    end

    local T = Trans.spot_transform(chunk.mx, chunk.my, z1, dir)

    Fabricate(LEVEL, R, def, T, { skin1 })
  end


  local function content_item(chunk)
    local item = assert(chunk.content_item)
    if (R.is_start or R.is_hallway) and not chunk.lock then
      -- bare item
      Trans.entity(item, chunk.mx, chunk.my, z1)
    else
      content_big_item(chunk, item)
    end
  end


  local function content_teleporter(chunk)
    local C = assert(chunk.conn)

    local reqs =
    {
      kind  = "teleporter",
      where = "point",

      size   = assert(chunk.space),
      height = z2 - z1,
    }

    local def = Fab_pick(LEVEL, reqs)

    local skin1 = {}

    if C.R1 == R then
      skin1. in_tag = C.tele_tag2
      skin1.out_tag = C.tele_tag1
    else
      skin1. in_tag = C.tele_tag1
      skin1.out_tag = C.tele_tag2
    end

    skin1. in_target = string.format("tele%d", skin1. in_tag)
    skin1.out_target = string.format("tele%d", skin1.out_tag)

    local dir = player_face_dir(chunk)

    local T = Trans.spot_transform(chunk.mx, chunk.my, z1, dir)

    Fabricate(LEVEL, R, def, T, { skin1 })
  end


  local function content_mon_teleport(chunk)
    -- creates a small sector with a tag and teleportman entity

    local mx = chunk.mx
    local my = chunk.my

    local r = 8

    local brush = brushlib.quad(mx - r, my - r, mx + r, my + r)

    -- mark as "no draw",
    for _,C in pairs(brush) do
      C.draw_never = 1
    end

    -- make it higher to ensure it doesn't get eaten by the floor brush
    -- (use delta_z to lower to real height)

    local top =
    {
      t = z1 + 1,
      delta_z = -1,
      tag = assert(chunk.out_tag)
    }

    table.insert(brush, top)

    brushlib.set_mat(LEVEL, brush, floor_mat, floor_mat)

    emit_surface(LEVEL, brush)

    -- add teleport entity
    if GAME.sub_format == "hexen" then
      Trans.entity("teleport_spot", mx, my, top.t + 1, { tid = top.tag })
    else
      Trans.entity("teleport_spot", mx, my, top.t + 1)
    end
  end


  local function content_decoration(chunk)
    local def = assert(chunk.prefab_def)
    local A   = chunk.area

    local floor_h = z1 + (chunk.floor_dz or 0)
    local ceil_h  = z2 + (chunk.ceil_dz  or 0)

    local skin = { floor=floor_mat, ceil=ceil_mat }

    if def.face_open then
      chunk.prefab_dir = player_face_dir(chunk)
    end

    local T = Trans.spot_transform(chunk.mx, chunk.my, floor_h, chunk.prefab_dir or 2)

    if def.z_fit then
      Trans.set_fitted_z(T, floor_h, ceil_h)
    end

    Fabricate(LEVEL, A.room, def, T, { skin })
  end


  local function build_important()
    Ambient_push(chunk.area.lighting)

    if chunk.content == "START" then
      content_start(chunk)

    elseif chunk.content == "EXIT" then
      content_exit(chunk)

    elseif chunk.content == "SECRET_EXIT" then
      content_exit(chunk, "secret_exit")

    elseif chunk.content == "KEY" then
      content_big_item(chunk, assert(chunk.content_item))

    elseif chunk.content == "SWITCH" then
      content_switch(chunk)

    elseif chunk.content == "WEAPON" then
      content_item(chunk)
      gui.debugf("Placed weapon '%s' @ (%d,%d,%d)\n", chunk.content_item, chunk.mx, chunk.my, z1)

    elseif chunk.content == "ITEM" then
      content_item(chunk)

    elseif chunk.content == "TELEPORTER" then
      content_teleporter(chunk)

    elseif chunk.content == "MON_TELEPORT" then
      content_mon_teleport(chunk)

    elseif chunk.content == "DECORATION" or chunk.content == "CAGE" then
      content_decoration(chunk)

    else
      error("unknown important: " .. tostring(chunk.content))
    end

    Ambient_pop()
  end


  -- Resolve the local top (z2) of a ceiling fixture so that it can be
  -- anchored flush below the ceiling plane.  The prefab def does not carry
  -- a bbox -- that is only computed when the fab geometry is loaded during
  -- Fabricate -- so load the fab here (it is cached) and memoize the result
  -- on the def, rather than relying on def.bbox being populated already.
  local function fixture_local_top(def)
    if def._ceil_top ~= nil then
      return def._ceil_top
    end

    local top = 0

    if def.file then
      local fab
      if string.match(def.file, "%.map$") then
        fab = Fab_load_map(def)
      else
        fab = Fab_load_wad(def)
      end

      if fab and fab.bbox then
        top = fab.bbox.z2 or 0
      end
    end

    def._ceil_top = top
    return top
  end


  local function build_ceiling_thang()
    if chunk.content ~= "DECORATION" then
      error("Unknown ceiling thang: " .. tostring(chunk.content))
    end

    Ambient_push(chunk.area.lighting)

    local def = assert(chunk.prefab_def)
    local A   = chunk.area

    local ceil_h = assert(A.ceil_h) + (chunk.ceil_dz or 0)
    local fixture_color
    if GAME.format == "4TAK" and def.kind == "light" and def.file:match("^light/4TAK_light") then
      fixture_color = def.light_color
      def = PREFABS.TAK4_Ceiling_Twin
    end

    -- Ceiling fixtures hang below the ceiling plane, flush with it at the
    -- top of the fixture, instead of being buried inside the ceiling brush.
    -- The fixture's local top (z2) is only known once the fab geometry has
    -- been loaded, so resolve it here (memoized on the def) instead of
    -- relying on def.bbox, which is not populated until Fabricate runs.
    local fixture_top = fixture_local_top(def)
    local anchor_z = ceil_h - fixture_top

    local skin = { ceil=ceil_mat }
    local T = Trans.spot_transform(chunk.mx, chunk.my, anchor_z, chunk.prefab_dir or 2)
    if GAME.format == "4TAK" and def == PREFABS.TAK4_Ceiling_Twin then
      T.tak4_tint = fixture_color
      T.tak4_throw = ceil_h - (A.floor_h or ceil_h-160)
    end

    -- dynamic light fabrication for ZDoom dynamic lights module
    if PARAM.bool_dynamic_lights == 1 then
      if def.kind == "light" and def.light_color ~= "none" then
        local light_ent = {
          x = chunk.mx,
          y = chunk.my,
          z = anchor_z - 8,
        }

        local light_id_table =
        {
          red = 14998,
          orange = 14997,
          yellow = 14996,
          blue = 14995,
          green = 14994,
          beige = 14993,
          purple = 14992,
          white = 14999,
        }

        if def.light_color then
          light_ent.id = light_id_table[def.light_color]
        end

        raw_add_entity(light_ent)
      end
    end

    assert(def.z_fit == nil)

    Fabricate(LEVEL, A.room, def, T, { skin })

    Ambient_pop()
  end

  ----------------------------------------------------------------

  local function do_start()
    reqs.kind = "start"
  end

  local function do_exit()
    reqs.kind = "exit"
  end

  local function do_secret_exit()
    reqs.kind = "secret_exit"
  end

  local function do_cage()
    reqs.kind = "cage"
  end

  local function do_trap()
    reqs.kind  = "trap"
    reqs.shape = "U"

    assert(chunk.trigger)

    skin.trap_tag = assert(chunk.trigger.tag)
  end

  local function do_decoration()
    -- prefab already chosen
    assert(chunk.prefab_def)

    -- hack for normal parks - no height info
    -- is available when the fab is initially
    -- picked, so pick a new one if the height
    -- has a mismatch
    if R.is_park and not R.is_natural_park then
      local h_diff = R.zone.sky_h - chunk.floor_h

      if chunk.prefab_def.height and
      chunk.prefab_def.height > h_diff then
        chunk.prefab_def = nil
        reqs.kind = "picture"
        reqs.height = h_diff
      end
    end
  end

  local function do_teleporter()
    reqs.kind = "teleporter"

    local C = assert(chunk.conn)

    if C.R1 == A.room then
      skin. in_tag = C.tele_tag2
      skin.out_tag = C.tele_tag1
    else
      skin. in_tag = C.tele_tag1
      skin.out_tag = C.tele_tag2
    end

    skin. in_target = string.format("tele%d", skin. in_tag)
    skin.out_target = string.format("tele%d", skin.out_tag)
  end

  local function do_stairs()
    if not chunk.prefab_def then
      -- The grower can leave a stair chunk without a prefab (for
      -- example after a failed rule attempt).  Pick a compatible one.
      gui.debugf("STAIR CHUNK WITHOUT PREFAB: area=%s from=%s dest=%s shape=%s (picking fallback)\n",
        tostring(chunk.area and chunk.area.name),
        tostring(chunk.from_area and chunk.from_area.name),
        tostring(chunk.dest_area and chunk.dest_area.name),
        tostring(chunk.shape))

      chunk.prefab_def = Fab_pick(LEVEL,
      {
        kind   = "stairs",
        where  = "seeds",
        shape  = chunk.shape or "I",
        seed_w = chunk.sw or 1,
        seed_h = chunk.sh or 1,
        env    = A.room and A.room:get_env() or nil,
      })
    end

    assert(chunk.prefab_def)
  end

  local function do_joiner(is_terminator)
    assert(chunk.prefab_def)

    local C = assert(chunk.conn)

    if C.lock and C.lock.goals then
      goal = C.lock.goals[1]

      if goal.tag then
        skin.door_tag = goal.tag
      end
    end

    -- maybe add exit signs
    if C.leads_to_exit and geom.is_straight(dir) then
      local E

      if C.R2.lev_along > C.R1.lev_along then
        E = C.E1
      else
        E = C.E2
      end

      if E and not E.area.room.is_hallway then
        Render_add_exit_sign(E, E.area.floor_h, SEEDS, LEVEL) --z1
      end
    end
  end

  local function do_hallway()
    assert(chunk.prefab_def)

    if chunk.is_terminator then
      do_joiner("is_terminator")
    end
  end

  local function do_local_switch()
    reqs.kind = "switch"

    local goal = assert(chunk.goal)

    -- 4TAK fabs drive their switches with native entities; the Doom
    -- action metadata is optional.
    if not goal.action then goal.action = "S1_OpenDoor" end

    skin.switch_tag = assert(goal.tag)
    if GAME.sub_format == "hexen" then
      local info = Action_lookup_hexen(goal.action)
      skin.switch_action = info.id
      if info.arg1 then
        if info.arg1 == "tag" then
          skin.switch_arg1 = skin.switch_tag
        else
          skin.switch_arg1 = info.arg1
        end
      end
      if info.arg2 then
        if info.arg2 == "tag" then
          skin.switch_arg2 = skin.switch_tag
        else
          skin.switch_arg2 = info.arg2
        end
      end
      if info.arg3 then
        if info.arg3 == "tag" then
          skin.switch_arg3 = skin.switch_tag
        else
          skin.switch_arg3 = info.arg3
        end
      end
      if info.arg4 then
        if info.arg4 == "tag" then
          skin.switch_arg4 = skin.switch_tag
        else
          skin.switch_arg4 = info.arg4
        end
      end
      if info.arg5 then
        if info.arg5 == "tag" then
          skin.switch_arg5 = skin.switch_tag
        else
          skin.switch_arg5 = info.arg5
        end
      end
      if info.flags then
        skin.switch_flags = info.flags
      end
    else
      skin.switch_action = Action_lookup(chunk.goal.action)
    end

  end

  local function do_remote_switch()
    reqs.key  = "sw_metal"  -- FIXME GET IT PROPERLY
chunk.goal.action = "S1_OpenDoor"  -- FIXME IT SHOULD BE SET WHEN JOINER IS RENDERED

    do_local_switch()
  end

  local function do_item()
    reqs.kind = "item"

    if chunk.content == "KEY" then
      reqs.item_kind = "key"
    end

    -- for entity remapping (e.g. skull keys), rely on prefab system
    skin.object = assert(chunk.content_item)
  end


  local function chunk_coords(def)
    local x1, y1 = chunk.x1, chunk.y1
    local x2, y2 = chunk.x2, chunk.y2

    -- move closets and joiners to align with nearby walls
    local dir = chunk.from_dir

    if def.deep then
      if dir == 2 then y1 = y1 - def.deep end
      if dir == 8 then y2 = y2 + def.deep end
      if dir == 4 then x1 = x1 - def.deep end
      if dir == 6 then x2 = x2 + def.deep end
    end

    if def.over then
      if dir == 2 then y2 = y2 + def.over end
      if dir == 8 then y1 = y1 - def.over end
      if dir == 4 then x2 = x2 + def.over end
      if dir == 6 then x1 = x1 - def.over end
    end

    return x1,y1, x2,y2
  end

  -- code for peered exits
  local function check_peered_exits(def, chunk)
    if def.kind == "start" then
      local p_start_fab = {}

      if SCRIPTS.start_fab_peer then
        p_start_fab = PREFABS[SCRIPTS.start_fab_peer]

        SCRIPTS.start_fab_peer = nil

        -- check chunk sizes
        if p_start_fab.seed_h <= chunk.sh
        and p_start_fab.seed_w <= chunk.sw then
          return p_start_fab
        else
          return nil
        end
      end
    end

    if def.kind == "exit" then
      if def.start_fab_peer then
        if type(def.start_fab_peer) == "table" then
          SCRIPTS.start_fab_peer = rand.pick(def.start_fab_peer)
        else
          SCRIPTS.start_fab_peer = def.start_fab_peer
        end
      end
    end
  end


  ---| Render_chunk |---

  dir  = chunk.from_dir or chunk.dir or 2
  reqs = chunk:base_reqs(dir)
  skin = {}


  -- handle a ceiling paired with a floor  [ NOT USED ATM ]
  if chunk.next_highest then
    Render_chunk(LEVEL, chunk.next_highest, SEEDS)
  end


  if chunk.kind == "floor" then
    build_important()
    return

  elseif chunk.kind == "ceil" then
    build_ceiling_thang()
    return
  end


  -- FIXME : reqs.shape

  -- room kind and (for joiners) neighbor room kind
  if A.room then
    reqs.env = A.room:get_env()

    reqs.open_to_sky  = chunk.open_to_sky
    reqs.open_to_room = chunk.open_to_room

    if reqs.env == "outdoor" then
      z2 = A.zone.sky_h
    end

    if not chunk.ceil_h and chunk.from_area then
      if chunk.from_area:is_closed_to_sky() then
        z2 = chunk.from_area.ceil_h
      end
    end

    if A.room.is_natural_park or A.is_clearing then
      reqs.group = "natural_walls"
    end

    if A.room.theme.theme_override then
      reqs.theme_override = A.room.theme.theme_override
    end
  end

  -- wall group association
  if A.floor_group and A.floor_group.wall_group then
    reqs.group = A.floor_group.wall_group
  end
  if chunk.from_area
  and chunk.from_area.floor_group
  and chunk.from_area.floor_group.wall_group then
    reqs.group = chunk.from_area.floor_group.wall_group
  end

  if z2 then
    reqs.height = z2 - z1
    assert(reqs.height > 0, 
      "Chunk height bounding is 0!\n" .. 
      z2 .. "-" .. z1 .."\n" .. 
      table.tostr(chunk,1))
  end


  -- handle secret closets and joiners to a secret room
  if chunk.is_secret then
    reqs.key = "secret"
  end

  local what = chunk.content

  if chunk.kind == "stair" then
    do_stairs()

  elseif chunk.kind == "joiner" then
    do_joiner()

  elseif chunk.kind == "hallway" then
    do_hallway()

  elseif what == "START" then
    do_start()

  elseif what == "EXIT" then
    do_exit()

  elseif what == "SECRET_EXIT" then
    do_secret_exit()

  elseif what == "TELEPORTER" then
    do_teleporter()

  elseif what == "LOCAL_SWITCH" then
    do_local_switch()

  elseif what == "SWITCH" then
    do_remote_switch()

  elseif what == "KEY" or what == "WEAPON" or what == "ITEM" then
    do_item()

  elseif what == "CAGE" then
    do_cage()

  elseif what == "TRAP" then
    do_trap()

  elseif what == "DECORATION" then
    do_decoration()

  else
    error("Unsupported chunk kind: " .. tostring(chunk.kind) .. " / " .. tostring(what))
  end


  --- pick the prefab ---

  if GAME.format == "4TAK" then
    reqs.secondary = chunk.is_secret
      or (chunk.conn and TAK4_conn_is_secondary(LEVEL, chunk.conn))
      or (chunk.kind == "hallway" and chunk.area
          and TAK4_room_is_secondary(LEVEL, chunk.area.room))
  end

  local def = chunk.prefab_def or Fab_pick(LEVEL, reqs, "none_ok")

  if not def then
    reqs.group = nil
    def = Fab_pick(LEVEL, reqs)
  end

  assert(def)

  -- lighting --
  -- FIX-ME: transfer dynamic lighting code from ceiling lights to here
  -- this just disables dynamic light entities if they are used directly
  -- when Dynamic Lights is off
  if not PARAM.bool_dynamic_lights
  or PARAM.bool_dynamic_lights and PARAM.bool_dynamic_lights == 0 then
    def.thing_14998 = 0
    def.thing_14997 = 0
    def.thing_14996 = 0
    def.thing_14995 = 0
    def.thing_14994 = 0
    def.thing_14993 = 0
    def.thing_14999 = 0
  end

  -- texturing --

  if chunk.kind == "hallway" then
    table.merge(skin, A.room.skin)

    if A.room.theme.y_offsets and skin.wall then
      skin.y_offset1 = A.room.theme.y_offsets[skin.wall]
    else
      skin.y_offset1 = 0
    end

  elseif chunk.from_area then
    skin.wall  = Junction_calc_wall_tex(chunk.from_area, A, chunk.kind, def.group)
    skin.floor = chunk.floor_mat or chunk.from_area.floor_mat
    skin.ceil  = chunk.from_area.ceil_mat
  end

  if chunk.is_terminator then
    local C = assert(chunk.conn)
    local A2 = sel(C.R1 == A.room, C.A2, C.A1)

    skin.outer  = Junction_calc_wall_tex(A2, A, chunk.kind, def.group)
    skin.floor2 = A2.floor_mat
    skin.ceil2  = A2.ceil_mat

  elseif chunk.dest_area then
    skin.outer  = Junction_calc_wall_tex(chunk.dest_area, A, chunk.kind, def.group)
    skin.floor2 = chunk.dest_area.floor_mat
    skin.ceil2  = chunk.dest_area.ceil_mat
  end

  if def.open_to_sky then
    -- ensure a sky ceiling is made for this
    chunk.occupy = "floor"

    A:set_ceil( assert(A.zone.sky_h) )
    A:set_ceil_mat("_SKY")

    -- disable walls around/inside this chunk
    for _,N in pairs(A.neighbors) do
      Junction_make_empty(Junction_lookup(LEVEL, A, N))
    end
  end

  if A.is_natural_park or A.is_clearing then
    skin.wall = A.zone.facade_mat
    if def.group == "natural_walls" or reqs.key == "secret" then

      skin.wall = A.zone.nature_facade
      if chunk.kind == "joiner" then
        if chunk.from_area.is_natural_park then
          skin.wall = chunk.from_area.zone.nature_facade
        end
        if chunk.dest_area.is_natural_park then
          skin.outer = chunk.dest_area.zone.nature_facade
        end
      end

    end
  end


  if LEVEL.is_procedural_gotcha and chunk.kind == "joiner"
  and PARAM.bool_proc_gotcha_open_start and PARAM.bool_proc_gotcha_open_start == 1 then
    if THEME.generic_connectors.joiners then
      def = PREFABS[rand.pick(THEME.generic_connectors.joiners)]
    end
  end

  -- build the prefab --

  local x1, y1, x2, y2 = chunk_coords(def)

  local T = Trans.box_transform(x1, y1, x2, y2, z1, dir)

  if def.z_fit then
    if not z2 and chunk.from_area.ceil_h then
      z2 = chunk.from_area.ceil_h
    end

    if z2 then
      Trans.set_fitted_z(T, z1, z2)
    end
  end

  if (chunk.kind == "stair" or chunk.kind == "joiner" or chunk.kind == "hallway") and
     chunk.shape == "L" and
     chunk.dest_dir == geom.LEFT[chunk.from_dir]
  then
    T.mirror_x = chunk.sw * SEED_SIZE / 2
  end

  -- MSSP: special code for flipped hallway sections, mostly for stairs
  if chunk.hallway_flip then
    T.mirror_y = chunk.sw * SEED_SIZE / 2
  end

  -- code for mirroring hallway sections sideways (mostly for plain I pieces)
  if chunk.hallway_mirror then
    T.mirror_x = chunk.sw * SEED_SIZE / 2
  end

  if def.mirror_x and rand.odds(50) then
    T.mirror_x = chunk.sw * SEED_SIZE / 2
  end

  Ambient_push(A.lighting)

  if PARAM.bool_peered_exits and PARAM.bool_peered_exits == 1 then
    local start_fab_override = check_peered_exits(def, chunk)
    if start_fab_override then
      def = start_fab_override
    end
  end


  if GAME.format == "4TAK" then
    if chunk.kind == "stair" and def.needs_floor then
      -- Curved treads leave the corners of the stair footprint open.
      local base = Trans.box_transform(chunk.x1,chunk.y1,chunk.x2,chunk.y2,z1-16,2)
      base.fitted_z, base.tak4_floor = 16, true
      TAK4_GEOMETRY.slab(LEVEL, base, "_DEFAULT")
    end
    T.tak4_floor = chunk.occupy == "whole" or (chunk.occupy == "floor" and not def.needs_floor)
    T.tak4_ceil = chunk.occupy == "whole"
    -- Seal above joiner/hallway frames whose authored height is
    -- below the adjoining ceilings (see straddle_door note).
    if chunk.kind == "joiner" or chunk.kind == "hallway" then
      local lintel = z2 or z1
      if chunk.from_area and chunk.from_area.ceil_h then
        lintel = math.max(lintel, chunk.from_area.ceil_h)
      end
      if chunk.dest_area and chunk.dest_area.ceil_h then
        lintel = math.max(lintel, chunk.dest_area.ceil_h)
      end
      T.tak4_lintel = lintel
    end
  end
  Fabricate(LEVEL, A.room, def, T, { skin })

  if def.allow_low then
    LEVEL._tak4_low_count = (LEVEL._tak4_low_count or 0) + 1
  end

  -- a KEY goal inside a closet is rendered here (floor chunks go through
  -- build_important), so the key entity needs placing in both paths
  if what == "KEY" then
    place_tak4_key_item(chunk)
  end

  Ambient_pop()

  if goal and goal.kind == "LOCAL_SWITCH" then
    -- 4TAK fabs carry their own switch entities; keep the Doom
    -- action metadata optional there.
    goal.action = def.door_action or "S1_OpenDoor"
  end

  -- assign prefab name to chunk
  chunk.prefab_def = def
end



function Render_area(LEVEL, A, SEEDS)
  if A.mode == "void" then
    Render_void_area(LEVEL, A, nil, SEEDS)
    return
  end

  Ambient_push(A.lighting)

  do
    -- handle caves, parks and landscapes
    if A.mode == "nature" or A.mode == "scenic" then
      Render_cells(LEVEL, A)
    else
      Render_floor(LEVEL, A, SEEDS)
    end

    if not (A.mode == "nature" or A.mode == "scenic") or A.external_sky then
      Render_ceiling(LEVEL, A, SEEDS)
    end
  end

  -- render edges and junctions which face OUT from this area

  if A.chunk and A.chunk.occupy == "whole" then
    -- whole chunks never build walls inside them
  else
    local walls = GAME.format == "4TAK" and {} or nil
    for _,E in pairs(A.edges) do
      assert(E.area == A)
      Render_edge(LEVEL, E, SEEDS, walls)
    end

    for _,S in pairs(A.seeds) do
      for _,dir in pairs(geom.ALL_DIRS) do
        Render_junction(LEVEL, A, S, dir, SEEDS, walls)
      end
    end
    if walls then TAK4_GEOMETRY.build_walls(LEVEL, A, walls) end
  end

  Ambient_pop()
end



function Render_all_chunks(LEVEL, SEEDS)

  local SWITCHES_ONLY


  local function build_a_pool(chunk)

    -- TEMPORARY TESTING STUFF, NOT USED ATM

    if chunk.sw < 2 then return end
    if chunk.sh < 2 then return end

    local floor_mat = chunk.area.floor_mat
    if not floor_mat then return end

    local reqs =
    {
      kind  = "floor",
      where = "seeds",

      seed_w = chunk.sw,
      seed_h = chunk.sh
    }

    local def = Fab_pick(LEVEL, reqs)
    local skin1 = { floor=floor_mat }

    local S1 = SEEDS[chunk.sx1][chunk.sy1]
    local S2 = SEEDS[chunk.sx2][chunk.sy2]

    local T = Trans.box_transform(S1.x1, S1.y1, S2.x2, S2.y2, chunk.area.floor_h, 2)

    Fabricate(LEVEL, chunk.area.room, def, T, { skin1 })

    chunk.occupy = "floor"
  end


  local function visit_chunk(chunk)
    local is_switch = (chunk.content == "SWITCH" or chunk.content == "LOCAL_SWITCH")

    if sel(is_switch, 1, 0) ~= sel(SWITCHES_ONLY, 1, 0) then
      return
    end

    local kind = chunk.kind or chunk.content or "unknown"
    local area_id = chunk.area and chunk.area.id or "?"
    TAK4_DIAG.with_source("chunk:" .. tostring(kind) .. ":area=" .. tostring(area_id),
      function() Render_chunk(LEVEL, chunk, SEEDS) end)
  end


  ---| Render_all_chunks |---

  for pass = 1, 2 do
    -- we must do switches after everything else
    -- [ to get correct action of the remote door, etc ]
    SWITCHES_ONLY = (pass == 2)

    for _,R in pairs(LEVEL.rooms) do
      for _,chunk in pairs(R.floor_chunks) do visit_chunk(chunk) end
      for _,chunk in pairs(R.ceil_chunks ) do visit_chunk(chunk) end

      for _,chunk in pairs(R.closets) do visit_chunk(chunk) end
      for _,chunk in pairs(R.stairs) do
        -- a failed grower attempt can leave a dead chunk in the list
        if not (chunk.area and chunk.area.is_dead) then visit_chunk(chunk) end
      end
      for _,chunk in pairs(R.joiners) do visit_chunk(chunk) end
      for _,chunk in pairs(R.pieces ) do visit_chunk(chunk) end
    end
  end
end



function Render_depot(LEVEL, depot)
  -- dest_R is the room which gets the trap spots
  local dest_R = assert(depot.room)

  gui.debugf("Render_depot for %s\n", dest_R.name)

  local x1 = depot.x1
  local y1 = depot.y1

  local z1 = 0

  -- TODO : use Fab_pick() system
  local def = PREFABS["Depot_raise"]
  assert(def)

  local x2 = x1 + def.seed_w * SEED_SIZE
  local y2 = y1 + def.seed_h * SEED_SIZE

  local T = Trans.box_transform(x1, y1, x2, y2, z1, 2)

  Ambient_push(96)

  Fabricate(LEVEL, dest_R, def, T, { depot.skin })

  Ambient_pop()

  -- reduce sizes of monster spots based on the space at the
  -- teleport destinations
  local cur_trap = assert(dest_R.traps[#dest_R.traps])

  if depot.max_spot_size then
    for _,spot in pairs(cur_trap.mon_spots) do
      if spot.x2 > spot.x1 + depot.max_spot_size then
         spot.x2 = spot.x1 + depot.max_spot_size
      end
      if spot.y2 > spot.y1 + depot.max_spot_size then
         spot.y2 = spot.y1 + depot.max_spot_size
      end
    end
  end
end



function Render_skybox(LEVEL)
  -- 4TAK uses the worldspawn "sky" key and sky surfaces, not a
  -- physical skybox model placed outside the level.
  if GAME.format == "4TAK" then return end

  local skybox = LEVEL.skybox or LEVEL.episode.skybox
  if not skybox then return end

  local x = SEED_W * SEED_SIZE - 512
  local y = SEED_H * SEED_SIZE + 1024 -- should probably the actual prefab bbox size

  local T = Trans.spot_transform(x, y, 0, 0)
  Fabricate(LEVEL, nil, skybox, T, {})
end



function Render_all_areas(LEVEL, SEEDS)
  LEVEL._tak4_filler_done = {}  -- per-attempt dedupe (layout rerolls reuse LEVEL)
  for _,A in pairs(LEVEL.areas) do
    local area_id = A.id or "?"
    TAK4_DIAG.with_source("area:" .. tostring(area_id),
      function() Render_area(LEVEL, A, SEEDS) end)
  end

  for cx = 1, SEED_W + 1 do
  for cy = 1, SEED_H + 1 do
    TAK4_DIAG.with_source("corner:" .. cx .. "," .. cy,
      function() Render_corner(LEVEL, cx, cy) end)
  end
  end

  -- Keep the isolated trap depots together just beyond the occupied
  -- area, rather than anchoring them to the far corner of the seed grid.
  if GAME.format == "4TAK" and #LEVEL.depots > 0 then
    local left,back = math.huge,-math.huge
    for _,area in ipairs(LEVEL.areas) do
      if area.mode ~= "void" then
        for _,seed in ipairs(area.seeds or {}) do
          left,back = math.min(left,seed.x1),math.max(back,seed.y2)
        end
      end
    end
    if left < math.huge then
      local def = PREFABS.Depot_raise
      for i,depot in ipairs(LEVEL.depots) do
        depot.x1 = left + ((i-1)%8)*(def.seed_w*SEED_SIZE+64)
        depot.y1 = back + 2*SEED_SIZE + math.floor((i-1)/8)*(def.seed_h*SEED_SIZE+64)
      end
    end
  end
  for _,depot in pairs(LEVEL.depots) do
    Render_depot(LEVEL, depot)
  end

  Render_skybox(LEVEL)

  if LEVEL.has_streets and PARAM.bool_road_markings == 1 then
    Render_find_street_markings(LEVEL, SEEDS)
    Render_all_street_markings(LEVEL)
    Render_establish_street_lanes(LEVEL, SEEDS)
    Render_all_street_traffic(LEVEL, SEEDS)
  end

  Render_scenic_fabs(LEVEL, SEEDS)

end


------------------------------------------------------------------------


function Render_all_street_markings(LEVEL)

  if not (ob_match_game({game = "doomish"}) or GAME.format == "4TAK") then return end

  local road_fab_list =
  {
    Road_lane_marker = 100,
    Road_crosswalk = 5,
    Road_lane_marker_with_stop = 5,
  }
  local road_segments = 0
  local road_dead_ends = 0
  for name,info in pairs(LEVEL.road_marking_spots) do
    local x = info.x
    local y = info.y
    local z = info.z
    local dir = info.dir
    local kind = info.kind

    if kind == "segment" then
      local name = rand.key_by_probs(road_fab_list)

      if rand.odds(50) then
        if dir == 2 then
          dir = 8
        else
          dir = 4
        end
      end

      local T = Trans.spot_transform(x, y, z, dir)
      Fabricate(LEVEL, nil, PREFABS[name], T, {})
      road_segments = road_segments + 1
    elseif kind == "dead_end" then
      road_dead_ends = road_dead_ends + 1
    end
  end
  gui.printf("Road dead ends: " .. road_dead_ends .. "\n")
  gui.printf("Road segments: " .. road_segments .. "\n")
end



function Render_all_street_traffic(LEVEL, SEEDS)
  LEVEL.street_traffic = {}

  local function get_parking_distance(pos)
    local smallest_distance = 9999

    local i = 1
    while i <= #LEVEL.street_traffic do

      local cur_distance = geom.dist(pos.x,pos.y,

      LEVEL.street_traffic[i].x,LEVEL.street_traffic[i].y)

      if LEVEL.street_traffic[i].size then
        cur_distance = cur_distance - LEVEL.street_traffic[i].size
      end

      if cur_distance < smallest_distance and pos.dir == LEVEL.street_traffic[i].dir then
        smallest_distance = cur_distance
      end

      i = i + 1
    end

    return smallest_distance
  end


  local function distance_to_dead_end(seed,dir)

    local function seed_from_nudge(seed, direction, distance)
      x,y = geom.nudge(seed.sx, seed.sy, direction, distance)
      return SEEDS[x][y]
    end

    local distance = 0

    local cur_area = seed.area
    local S = {}
    S.area = cur_area

    local gaining_distance = 1

    while S.area == cur_area and S.area.mode == "floor" do
      S = seed_from_nudge(seed,dir,gaining_distance)
      gaining_distance = gaining_distance + 1
      distance = distance + SEED_SIZE
    end

    -- compensation for the thickness of the assumed wall ahead
    distance = distance -16

    -- corrections for the fact that the reference seed is offset
    -- SS
    -- XS
    if dir == 8 or dir == 6 then
      distance = distance - (SEED_SIZE)
    end

    return distance
  end


  gui.debugf("Found " .. #LEVEL.road_street_traffic_spots .. " places to park the car.\n")

  rand.shuffle(LEVEL.road_street_traffic_spots)

  for _,SPOT in pairs(LEVEL.road_street_traffic_spots) do

    -- stagger positions a bit
    SPOT.x = SPOT.x + math.floor(rand.range(-32,32))
    SPOT.y = SPOT.y + math.floor(rand.range(-32,32))

    local T = Trans.spot_transform(SPOT.x, SPOT.y, SPOT.z, SPOT.dir)
    local reqs = {}

    reqs =
    {
      kind = "decor",
      env = "outdoor",

      is_road = true,
      where = "point",
      size = 9999,
      height = SPOT.height
    }

    -- check distance to dead end
    local forward_distance = 9999
    local back_distance = 9999
    local initial_size

    if SPOT.dir == 2 then SPOT.back_dir = 8 end
    if SPOT.dir == 8 then SPOT.back_dir = 2 end
    if SPOT.dir == 4 then SPOT.back_dir = 6 end
    if SPOT.dir == 6 then SPOT.back_dir = 4 end

    forward_distance = distance_to_dead_end(SPOT.ref_seed, SPOT.dir)
    back_distance = distance_to_dead_end(SPOT.ref_seed, SPOT.back_dir)
    initial_size = math.min(forward_distance, back_distance)

    -- check spot size against everything
    local distance_to_nearest_used_spot = 9999
    if #LEVEL.street_traffic > 0 then
      distance_to_nearest_used_spot = get_parking_distance(SPOT)
    end

    reqs.size = math.min(initial_size, distance_to_nearest_used_spot)

    local def
    local prob = style_sel("street_traffic", 0, 13, 27, 40)

    if rand.odds(prob) then
      def = Fab_pick(LEVEL, reqs, "is_ok_man")
    end

    local skin =
    {
      floor = SPOT.floor_mat
    }

    if def then
      Fabricate(LEVEL, nil, def, T, {skin})

      local street_traffic_spot =
      {
        x = SPOT.x,
        y = SPOT.y,
        dir = SPOT.dir,
        size = def.size,
        def = def.name
      }

      table.insert(LEVEL.street_traffic, street_traffic_spot)
    end
  end

  gui.printf(#LEVEL.street_traffic .. " cars parked.\n")

end



function Render_find_street_markings(LEVEL, SEEDS)

  -- Render street markings
  --
  -- This street marking algorithm attempts to scan
  -- seeds that are inside a street area.
  --
  -- 1. Given a seed, it will scan either south
  --    or east.
  -- 2. From the pivot, it will scan in the pattern of
  --    XVRRRX where X means anything that's not a road,
  --    R is a road and V is the pivot seed (which, of course
  --    is also a road). If this pattern exists, this is
  --    therefore a valid and markable road section.
  -- 3. Given all new road marking spot info, render
  --    road markings.
  --
  -- The idea being this algorithm should reliably retrieve
  -- all straight markable spots, but ignore curves, junctions
  -- and intersections for now.
  --
  -- table road_marking_spots
  --
  --   id : unique ID for debug
  --   x : x-position
  --   y : y-position
  --   z : z-position
  --   dir : direction
  --   kind : "dead_end" or "segment",

  gui.printf("--== Render street markings ==--\n")

  LEVEL.road_marking_spots = {}

  local markable_seeds = 0

  local function update_seeds_table()
    for _,R in pairs(LEVEL.rooms) do
      for _,A in pairs(R.areas) do
        for _,S in pairs(A.seeds) do
          SEEDS[S.sx][S.sy] = S
          if S.area.is_road and R.svolume > 48 then
            markable_seeds = markable_seeds + 1
          end
        end
      end
    end
  end

  local function seed_from_nudge(seed, direction, distance)
    local x,y = geom.nudge(seed.sx, seed.sy, direction, distance)
    return SEEDS[x][y]
  end

  local function check_extents()

    local function check_road_border(S, dir)

      local distance_to_check = 5
      local distance_checked = 1
      local score = 0

      if S.area.is_road and S.area.mode == "floor" then
        score = score + 1
      end

      -- check seeds from the pivot seed
      local S2 = seed_from_nudge(S,dir,-1)

      if not S2.area.is_road then
        score = score + 1
      elseif S2.area.is_road and
      S.area.room.id ~= S2.area.room.id then
        score = score + 1
      end

      repeat

        S2 = seed_from_nudge(S,dir,distance_checked)

        if distance_checked < 4
        and S2.area.is_road
        and S2.area.room == S.area.room
        and S2.area.mode == "floor" then
          score = score + 1
        end

        if distance_checked == 4 then
          if not S2.area.is_road then
            score = score + 1
          elseif S2.area.is_road and
          S.area.room.id ~= S2.area.room.id then
            score = score + 1
          end
        end

        distance_checked = distance_checked + 1
      until distance_checked >= distance_to_check

      -- if the XVRRRX pattern checks out, this
      -- road section can be marked
      if score == 6 then
        local mark_x = S.x2
        local mark_y = S.y1
        local mark_z = S.area.floor_h
        local mark_dir = 2
        local mark_kind = "segment"

        -- include proper offsets for each road section
        if dir == 2 then
          mark_x = mark_x - 64
          mark_y = mark_y - 128
        elseif dir == 6 then
          mark_x = mark_x + 128
          mark_y = mark_y + 64
          mark_dir = 6
        end

        -- determine if road section is a dead end
        -- for dead ends on horizontal roads
        if dir == 2 then

          S2 = seed_from_nudge(S,4,1)
          if not S2.area.is_road or
          S2.area.mode ~= "floor" or
          S2.area.room ~= S.area.room then
            mark_kind = "dead_end"
          end

          S2 = seed_from_nudge(S,6,1)
          if not S2.area.is_road or
          S2.area.mode ~= "floor" or
          S2.area.room ~= S.area.room then
            mark_kind = "dead_end"
          end
        end

        -- for dead ends on vertical roads
        if dir == 6 then

          S2 = seed_from_nudge(S,8,1)
          if not S2.area.is_road or
          S2.area.mode ~= "floor" or
          S2.area.room ~= S.area.room then
            mark_kind = "dead_end"
          end

          S2 = seed_from_nudge(S,2,1)
          if not S2.area.is_road or
          S2.area.mode ~= "floor" or
          S2.area.room ~= S.area.room then
            mark_kind = "dead_end"
          end
        end

        -- mark lane facing directions for street traffic code
        if dir == 2 then
          S.lane_dir = 4
          seed_from_nudge(S,dir,1).lane_dir = 4
          seed_from_nudge(S,dir,2).lane_dir = 6
          seed_from_nudge(S,dir,3).lane_dir = 6
        end

        if dir == 6 then
          S.lane_dir = 2
          seed_from_nudge(S,dir,1).lane_dir = 2
          seed_from_nudge(S,dir,2).lane_dir = 8
          seed_from_nudge(S,dir,3).lane_dir = 8
        end

        local road_pos =
        {
          id = #LEVEL.road_marking_spots + 1,
          x = mark_x,
          y = mark_y,
          z = mark_z,
          dir = mark_dir,
          kind = mark_kind
        }

        table.insert(LEVEL.road_marking_spots,road_pos)
      end
    end

    local x = 1
    local y = 1
    local max_x = SEED_W
    local max_y = SEED_H

    repeat
      x = 1
      repeat
        S = SEEDS[x][y]
        if S.area and S.area.is_road
        and S.area.room.svolume > 48
        and not S.diagonal then
          check_road_border(S, 2)
          check_road_border(S, 6)
        end
        x = x + 1
      until x >= max_x
      y = y + 1
    until y >= max_y

  end

  update_seeds_table()
  gui.printf("Total road tile/seed count: " .. markable_seeds .. "\n")
  check_extents()
  gui.printf("Road mark spots found: " .. #LEVEL.road_marking_spots .. "\n")
end



function Render_establish_street_lanes(LEVEL, SEEDS)

  -- Render_establish_street_lanes
  --
  -- This next phase of the street building process
  -- is directed towards properly grouping marked road spots
  -- into linear street lanes. By having a general distance and positions
  -- for lanes around the marking spots, it would be possible
  -- to spawn things like vehicles and other fabs on those lanes.
  --
  -- 1. For each existing seed, check if they have a lane_dir,
  --    which should already have been establishe in the street
  --    marking code.
  -- 2. Get 2x2 bounding boxes of seeds with the same directions
  --    in the following pattern:
  --    SS
  --    XS
  --    Where X is the pivot, and S are the neighboring seeds to check.
  -- 3. If all seeds in the box have the same lane_dir, this is a potential spot
  --    for street objects like vehicles, barricades, whatever. Add it to
  --    LEVEL.road_street_traffic_spots

  local remaining_street_spots = LEVEL.road_marking_spots
  LEVEL.road_street_traffic_spots = {}

  local function get_viable_spot(S)
    local spot = {}

    local cur_dir = S.lane_dir
    local S2 = SEEDS[S.sx + 1][S.sy]
    local S3 = SEEDS[S.sx][S.sy + 1]
    local S4 = SEEDS[S.sx + 1][S.sy + 1]

    if S2.lane_dir ~= cur_dir then return false end
    if S3.lane_dir ~= cur_dir then return false end
    if S4.lane_dir ~= cur_dir then return false end

    local off_x = (S.mid_x + S4.mid_x) / 2
    local off_y = (S.mid_y + S4.mid_y) / 2

    if cur_dir == 4 then
      off_y = off_y - 32
    elseif cur_dir == 6 then
      off_y = off_y + 32
    elseif cur_dir == 2 then
      off_x = off_x + 32
    elseif cur_dir == 8 then
      off_x = off_x - 32
    end

    if not S.area.ceil_h then
      return nil
    end

    spot =
    {
      ref_seed = S,
      x = off_x,
      y = off_y,
      z = S.area.floor_h + 2,
      height = S.area.ceil_h - 2,
      dir = cur_dir
    }

    local A = S.area
    if A.floor_group.sink then
      spot.floor_mat = A.floor_group.sink.mat
    else
      return nil
    end

    return spot
  end

  local x = 1
  local y = 1
  local max_x = SEED_W
  local max_y = SEED_H

  repeat
    x = 1
    repeat
      S = SEEDS[x][y]
      if S.area and S.area.is_road
      and not S.diagonal and S.lane_dir then
        local SPOT = get_viable_spot(S)
        if SPOT then
          table.insert(LEVEL.road_street_traffic_spots, SPOT)
        end
      end
      x = x + 1
    until x >= max_x
    y = y + 1
  until y >= max_y

end



function Render_scenic_fabs(LEVEL, SEEDS)

  --[[local function place_scenic_fabs(area)
    local function try_decor_here(area)
      local reqs =
      {
        height = area.ceil_h - area.floor_h,
        env = "outdoor",
        kind = "decor",
        where = "point"
      }

      local skin =
      {
        floor = area.floor_mat,
        wall = area.zone.facade_mat,
        ceil = "_SKY"
      }

      local pick = rand.pick(area.seeds)
      assert(pick)
      local x = pick.sx
      local y = pick.sy

      local cell_size = 2
      if x + cell_size > SEED_W then return end
      if y + cell_size > SEED_H then return end

      reqs.size = cell_size * SEED_SIZE

      --check if this fab doesn't crossover others
      local bb_x = 0
      local bb_y = 0
      while bb_x < cell_size do
        bb_y = 0
        while bb_y < cell_size do
          local new_x = x + bb_x
          local new_y = y + bb_y

          local S = SEEDS[new_x][new_y]

          if not S.area then return end
          if S.area and S.area ~= area then return end
          if S.depth and not table.empty(S.depth) then
            for _,dir_depth in pairs(S.depth) do
              if dir_depth > 16 then return end
            end
          end
          if S.diagonal then return end
          if S.occupied then return end
          S.occupied = true

          bb_y = bb_y + 1
        end
        bb_x = bb_x + 1
      end

      local def = Fab_pick(LEVEL, reqs, "none_ok")

      if def then
        local fx = pick.mid_x + (SEED_SIZE/2)
        local fy = pick.mid_y + (SEED_SIZE/2)

        local fab =
        {
          prefab_def = def,
          x = fx,
          y = fy,
          z1 = area.floor_h,
          z2 = area.ceil_h,
          prefab_skin = skin
        }

        table.insert(LEVEL.scenic_fabs, fab)
      end
    end

    for i = 1, math.floor(area.svolume/32) do
      try_decor_here(area)
    end
  end]]

  local function render_the_fabs()
    for _,info in pairs(LEVEL.scenic_fabs) do
      local T = Trans.spot_transform(info.x, info.y, info.z1, rand.pick({2,4,6,8}))

      local def = info.prefab_def
      local skin = info.prefab_skin

      if def.z_fit then
        Trans.set_fitted_z(T, info.z1, info.z2)
      end

      Fabricate(LEVEL, nil, def, T, {skin})
    end
  end

  for _,A in pairs(LEVEL.areas) do
    if A.border_type == "fake_room" then
      place_scenic_fabs(A)
    end
  end
  render_the_fabs()
end



------------------------------------------------------------------------


function Render_properties_for_area(LEVEL, A)
  --
  -- FIXME : decide all this elsewhere!
  --

  local R = A.room

  -- natural parts done elsewhere...
  if A.mode == "nature" or A.mode == "scenic" then
    if not A.lighting then
      if R and R.is_cave then
        A:set_lighting(A.base_light)
      else
        A:set_lighting(LEVEL.sky_light)
      end
    end

    return
  end

  -- nothing needed for void areas
  if A.mode == "void" then
    A:set_lighting(144)
    return
  end


  if not A.lighting then
    if R then
      if R:get_env() == "outdoor" or R:get_env() == "park" then

        -- this for outdoor closets
        if A:is_closed_to_sky() then
          if A.chunk and A.chunk.kind == "closet" then
            A:set_lighting(LEVEL.sky_light)
          else
            A:set_lighting(LEVEL.sky_light - LEVEL.sky_shadow)
          end
        else
          A:set_lighting(LEVEL.sky_light--[[ - LEVEL.sky_shadow]])
        end

      else
        A:set_lighting((A.base_light or 144) + (A.bump_light or 0))
      end
    else
      A:set_lighting((A.base_light or 144) + (A.bump_light or 0))
    end
  end


  if not A.floor_h then
    A.floor_h = -7
  end


  if R then
---##  A.wall_mat = assert(R.main_tex)

  else
    A:set_floor_mat("_ERROR")
  end

  if A.mode == "liquid" then
    A:set_floor_mat("_LIQUID")
  end

  if A:is_open_to_sky() then
    if GAME.format == "4TAK" and A.mode == "scenic"
    and not A._tak4_sky_region then
      -- unseen scenic backdrop: solid cap, no sky face
      local m = nil
      if A.room and A.room.ceil_mats then m = next(A.room.ceil_mats) end
      if m then A:set_ceil_mat(m) end
    else
      A:set_ceil_mat("_SKY")
    end
  end

  if A.chunk then
    if A.chunk.kind == "stair" then
      if A.room.is_outdoor then
        if R.ceil_mats[A.ceil_h] then
          A:set_ceil_mat(R.ceil_mats[A.ceil_h])
        elseif A.chunk.dest_area.ceil_mat ~= "_SKY" then
          A:set_ceil_mat(A.chunk.dest_area.ceil_mat)
        elseif A.chunk.from_area.ceil_mat ~= "_SKY" then
          A:set_ceil_mat(A.chunk.from_area.ceil_mat)
        end
      end
    end
  end

  if A:is_closed_to_sky() and A.mode == "floor" then
    A:set_floor_mat(R.floor_mats[A.floor_h] or R.main_tex)
    A:set_ceil_mat(R.ceil_mats[A.ceil_h] or R.main_tex)
  end
end



function Render_set_all_properties(LEVEL)
  for _,A in pairs(LEVEL.areas) do
    Render_properties_for_area(LEVEL, A)
  end

  -- joiners gain the average lighting between connecting areas
  for _,R in pairs(LEVEL.rooms) do
    for _,J in pairs(R.joiners) do

      if J.kind == "joiner" then
        local L1 = (J.from_area.lighting)
        local L2 = (J.dest_area.lighting)
        J.area:set_lighting((L1 + L2) / 2)
      end

    end
  end
end



------------------------------------------------------------------------


function Render_triggers(LEVEL)

  local function setup_coord(C, trig)
    C.special = Action_lookup(trig.action)
    C.tag     = assert(trig.tag)
  end

  local function setup_coord_hexen(C, trig)
    local info = Action_lookup_hexen(trig.action)
    C.special = info.id
    if info.arg1 then
      if info.arg1 == "tag" then
        C.arg1 = assert(trig.tag)
      else
        C.arg1 = info.arg1
      end
    else
      C.arg1 = 0
    end
    if info.arg2 then
      if info.arg2 == "tag" then
        C.arg2 = assert(trig.tag)
      else
        C.arg2 = info.arg2
      end
    else
      C.arg2 = 0
    end
    if info.arg3 then
      if info.arg3 == "tag" then
        C.arg3 = assert(trig.tag)
      else
        C.arg3 = info.arg3
      end
    else
      C.arg3 = 0
    end
    if info.arg4 then
      if info.arg4 == "tag" then
        C.arg4 = assert(trig.tag)
      else
        C.arg4 = info.arg4
      end
    else
      C.arg4 = 0
    end
    if info.arg5 then
      if info.arg5 == "tag" then
        C.arg5 = assert(trig.tag)
      else
        C.arg5 = info.arg5
      end
    else
      C.arg5 = 0
    end
    if info.flags then
      C.flags = info.flags
    end
  end

  local function handle_brush(brush, trig)
    brushlib.set_kind(brush, "trigger")

    Trans.brush(brush)
  end


  local function do_spot_trigger(R, trig)
    local chunk = assert(trig.spot)
    local brush

    if chunk.trig_radius then
      local r = chunk.trig_radius

      brush = brushlib.quad(chunk.mx - r, chunk.my - r, chunk.mx + r, chunk.my + r)
    else
      local w = chunk.sw * 24
      local h = chunk.sh * 24

      brush = brushlib.quad(chunk.x1 + w, chunk.y1 + h, chunk.x2 - w, chunk.y2 - h)
    end

    for _,C in pairs(brush) do
      if GAME.sub_format == "hexen" then
        setup_coord_hexen(C, trig)
      else
        setup_coord(C, trig)
      end
    end

    handle_brush(brush, trig)
  end


  local function do_diagonal_trigger(R, trig)
    local E = assert(trig.edge)

    -- FIXME : handle long diagonal edges

    local x1, y1 = E.S.x1, E.S.y1
    local x2, y2 = E.S.x2, E.S.y2

    -- offset from the sides, in case another trigger would overlap us
    x1 = x1 + 16 ; y1 = y1 + 16
    x2 = x2 - 16 ; y2 = y2 - 16

    -- construct the brush
    local brush = {}

    local side_dir = geom.RIGHT_45[E.dir]

    for side_num = 1, 4 do
      local C = {}

      if side_dir == 2 then C.x = x1 ; C.y = y1 end
      if side_dir == 4 then C.x = x1 ; C.y = y2 end
      if side_dir == 6 then C.x = x2 ; C.y = y1 end
      if side_dir == 8 then C.x = x2 ; C.y = y2 end

      assert(C.x)

      -- two sides have the trigger info, other two sides are empty
      if side_num >= 3 then
        print("RENDER STAGE")
        if GAME.sub_format == "hexen" then
          setup_coord_hexen(C, trig)
        else
          setup_coord(C, trig)
        end
      end

      table.insert(brush, C)

      side_dir = geom.LEFT[side_dir]
    end

    handle_brush(brush, trig)
  end


  local function do_edge_trigger(R, trig, E)
    if geom.is_corner(E.dir) then
      do_diagonal_trigger(R, trig)
      return
    end

    local out_dist = trig.out_dist or 64

    -- compute the bounding box of the trigger
    local x1, y1 = E.S.x1, E.S.y1
    local x2, y2 = E.S.x2, E.S.y2

    local l_add = (E.long - 1) * SEED_SIZE - 16

    if E.dir == 8 then x1 = x1 + 16 ; x2 = x2 + l_add ; y1 = y2 - out_dist end
    if E.dir == 4 then y1 = y1 + 16 ; y2 = y2 + l_add ; x2 = x1 + out_dist end

    if E.dir == 2 then x1 = x1 - l_add ; x2 = x2 - 16 ; y2 = y1 + out_dist end
    if E.dir == 6 then y1 = y1 - l_add ; y2 = y2 - 16 ; x1 = x2 - out_dist end

    -- construct the brush
    local brush = {}

    local side_dir = E.dir

    for side_num = 1, 4 do
      local C = {}

      if side_dir == 2 then C.x = x1 ; C.y = y1 end
      if side_dir == 4 then C.x = x1 ; C.y = y2 end
      if side_dir == 6 then C.x = x2 ; C.y = y1 end
      if side_dir == 8 then C.x = x2 ; C.y = y2 end

      assert(C.x)

      -- three sides have the trigger info, other one is empty
      if side_num >= 2 then
        if GAME.sub_format == "hexen" then
          setup_coord_hexen(C, trig)
        else
          setup_coord(C, trig)
        end
      end

      table.insert(brush, C)

      side_dir = geom.LEFT[side_dir]
    end

    handle_brush(brush, trig)
  end


  local function build_trigger(R, trig)
    if trig.kind == "spot" then
      do_spot_trigger(R, trig)

    elseif trig.kind == "edge" then
      for _,E in pairs(trig.edges) do
        do_edge_trigger(R, trig, E)
      end

    else
      error("Unknown trigger kind: " .. tostring(trig.kind))
    end
  end


  local function test_triggers()
    for _,C in pairs(LEVEL.conns) do
      local E = C.E1
      if C.R1.lev_along > C.R2.lev_along then E = C.E2 end
      if E then
        local TRIG =
        {
          kind = "edge",
          edge = E,
          action = "W1_OpenDoorFast",
          tag = C.R1.id
        }
        build_trigger(R, TRIG)
      end
    end
  end


  ---| Render_triggers |---

  for _,R in pairs(LEVEL.rooms) do
    for _,trig in pairs(R.triggers) do
      build_trigger(R, trig)
    end
  end
end


------------------------------------------------------------------------


function Render_determine_spots(LEVEL, SEEDS)
  --
  -- ALGORITHM:
  --
  -- For each area of each room:
  --
  --   1. initialize grid to be LEDGE.
  --
  --   2. CLEAR the polygons for area's floor.  This will produce areas
  --      which are somewhat too large.
  --
  --   3. use draw_line to set edges of area to LEDGE again, fixing the
  --      "too large" problem of the above step.
  --
  --   4. use the CSG code to kill any blocking brushes.
  --      This step creates the WALL cells.
  --

  local function spots_in_flat_floor(R, A, mode)
    -- the 'mode' is normally NIL, can also be "cage" or "trap",
    if not mode then mode = A.mode end

    -- get bbox of room
    local rx1, ry1, rx2, ry2 = A:calc_real_bbox(SEEDS)

    -- initialize grid to "ledge",
    local floor_height = A.floor_h

    if A.is_road then floor_height = A.floor_h + 2 end

    gui.spots_begin(rx1 - 48, ry1 - 48, rx2 + 48, ry2 + 48, floor_height, SPOT_LEDGE)

    -- clear polygons making up the floor
    for _,brush in pairs(A.floor_brushes) do
      gui.spots_fill_poly(brush, SPOT_CLEAR)
    end

    -- set the edges of the area
    for _,E in pairs(A.side_edges) do
      gui.spots_draw_line(E.x1, E.y1, E.x2, E.y2, SPOT_LEDGE)
    end

    -- remove decoration entities
    R:spots_do_decor(A.floor_h)

    -- remove walls and blockers (using nearby brushes)
    gui.spots_apply_brushes()

--- gui.spots_dump("Spot dump in " .. R.name .. "/" .. A.mode)

    -- add the spots to the room
    local item_spots = {}
    local  mon_spots = {}

    gui.spots_get_items(item_spots)
    gui.spots_get_mons(mon_spots)

    if GAME.format == "4TAK" and mode ~= "cage" and mode ~= "trap" then
      AmbienceTAK4_from_spots(LEVEL, R, A, mon_spots)
    end

--- gui.debugf("mon_spots @ %s floor:%d : %d\n", R.name, A.floor_h, #mon_spots)

    -- this is mainly for traps
    if A.mon_focus then
      for _,spot in pairs(mon_spots) do
        spot.face = A.mon_focus
      end
    end

    -- for large cages/traps, adjust quantities
    if mode == "cage" or mode == "trap" then
      for _,spot in pairs(mon_spots) do
        spot.use_factor = 1.0 / (A.svolume ^ 0.64)
      end
    end

    if mode == "cage" then
      table.insert(R.cages, { mon_spots=mon_spots })

    elseif mode == "trap" then
      table.insert(R.traps, { mon_spots=mon_spots })
      table.append(R.item_spots, item_spots)

    else
      -- do not place items in damaging liquids
      -- [ we skip monsters too because we can place big items in a mon spot ]
      --if A.mode ~= "liquid" then
        table.append(R.item_spots, item_spots)
        table.append(R.mon_spots,  mon_spots)
      --end
    end

    gui.spots_end()

--- DEBUG:
--- stderrf("AREA_%d has %d mon spots, %d item spots\n", A.id, #mon_spots, #item_spots)
  end


  local function do_floor_cell(x, y, area, FL)
    assert(not (x < 1 or x > area.cw))
    assert(not (y < 1 or y > area.ch))

    local B = area.blobs[x][y]
    if not B then return end

    if B == FL or B.parent == FL then
      local poly = Cave_brush(area, x, y)

      gui.spots_fill_poly(poly, SPOT_CLEAR)
    end
  end


  local function do_lower_cell(x, y, area, FL)
    if (x < 1 or x > area.cw) then return end
    if (y < 1 or y > area.ch) then return end

    local B = area.blobs[x][y]
    if not B then return end

    if B ~= FL then
      local poly = Cave_brush(area, x, y)

      gui.spots_fill_poly(poly, SPOT_LEDGE)
    end
  end


  local function spots_in_cave_floor(R, area, FL)
    assert(FL.cx1 and FL.cy2)

    -- determine bbox (with a bit extra)
    local x1 = area.base_x + (FL.cx1 - 2) * 64
    local y1 = area.base_y + (FL.cy1 - 2) * 64

    local x2 = area.base_x + (FL.cx2 + 1) * 64
    local y2 = area.base_y + (FL.cy2 + 1) * 64

    -- initialize grid to "ledge",
    gui.spots_begin(x1, y1, x2, y2, FL.floor_h, SPOT_LEDGE)

    -- clear the floors
    for cx = FL.cx1, FL.cx2 do
    for cy = FL.cy1, FL.cy2 do
      do_floor_cell(cx, cy, area, FL)
    end
    end

    -- handle nearby lower floors or liquid pools
    for cx = FL.cx1 - 1, FL.cx2 + 1 do
    for cy = FL.cy1 - 1, FL.cy2 + 1 do
      do_lower_cell(cx, cy, area, FL)
    end
    end

    -- set the edges of the room
    for _,E in pairs(area.side_edges) do
      gui.spots_draw_line(E.x1, E.y1, E.x2, E.y2, SPOT_LEDGE)
    end

    -- remove decoration entities
    R:spots_do_decor(FL.floor_h)

    -- remove walls and blockers (using nearby brushes)
    gui.spots_apply_brushes()

gui.spots_dump("Cave spot dump")


    -- now grab all the spots...

    local item_spots = {}
    local  mon_spots = {}

    gui.spots_get_items(item_spots)
    gui.spots_get_mons(mon_spots)

    if GAME.format == "4TAK" then
      AmbienceTAK4_from_spots(LEVEL, R, area, mon_spots)
    end

    if LEVEL.liquid then
      if FL.floor_mat == LEVEL.liquid.mat and LEVEL.liquid.damage then
        gui.spots_end()
        return
      end
    end

    if not FL.no_items then
      table.append(R.item_spots, item_spots)
    end

    if not FL.no_monsters then
      table.append(R.mon_spots,  mon_spots)
    end

    gui.spots_end()
  end


  local function spots_in_natural_area(R, area)
    for _,FL in pairs(area.walk_floors) do
      spots_in_cave_floor(R, area, FL)
    end
  end


  local function spots_in_room(R)
    for _,A in pairs(R.areas) do
      if A.mode == "floor" or A.mode == "cage" then
        if not A.floor_group then
          spots_in_flat_floor(R, A)
        elseif A.floor_group then
          if A.floor_group.sink then
            if A.floor_group.sink.mat == "_LIQUID" and LEVEL.liquid and not LEVEL.liquid.damage then
              spots_in_flat_floor(R, A)
            elseif A.floor_group.sink.mat ~= "_LIQUID" then
              spots_in_flat_floor(R, A)
            end
          else
            spots_in_flat_floor(R, A)
          end
        end

      elseif A.mode == "liquid" and LEVEL.liquid and not LEVEL.liquid.damage
      and A.seeds[1] then
        spots_in_flat_floor(R, A)

      elseif A.mode == "nature" then
        spots_in_natural_area(R, A)
      end
    end
  end


  local function entry_spot_for_conn(R, C)
    -- FIXME : entry_spot_for_conn
  end


  local function find_entry_spots(R)
    if R.entry_conn then
      entry_spot_for_conn(R, C)
    end

    -- TODO : start pad, teleporter pad

    -- TODO : closets
  end


  ---| Render_determine_spots |---

  for _,R in pairs(LEVEL.rooms) do
    spots_in_room(R)

    R:exclude_monsters()

    find_entry_spots(R)
  end
end


------------------------------------------------------------------------


function Render_cells(LEVEL, area)
  -- Torch-lit cells have individual ambient values and use live ray tests.
  local floor_cell, flush_floors = TAK4_GEOMETRY.batch(
      function(B) emit_surface(LEVEL, B) end, not area.cave_lighting)
  local ceil_cell, flush_ceilings = TAK4_GEOMETRY.batch(
      function(B) emit_surface(LEVEL, B) end, not area.cave_lighting)

  -- the delta map specifies how to move each corner of the 64x64 cells
  -- (where the cells form a continuous mesh).
  local delta_x_map
  local delta_y_map


  local function grab_cell(x, y)
    -- Produce a string representing the cell, or NIL for invalid cells.
    -- The string is of the form "S-FFFFF-CCCCC-LLL", where:
    --    S is solidity (2 for solid, 1 is normal)
    --    F is floor height (adjusted to prevent negative values)
    --    C is ceiling height (negated, since lower ceils can block the player)

    if x < 1 or x > area.cw or y < 1 or y > area.ch then
      return nil
    end

    local B = area.blobs[x][y]

    -- in some places we build nothing (e.g. other rooms)
    if B == nil then return nil end

    -- bridges need aligned corners
    if B.is_bridge then return nil end

    -- check for a solid cell
    if B.is_wall then return "2-99999-99999" end

    -- otherwise there should be a floor area here

    assert(B)
    assert(B.floor_h)

    return string.format("1-%5d-%5d", math.floor(B.floor_h + 50000), math.floor(50000 - (B.ceil_h or 0)))
  end


  local function analyse_corner(x, y)
    --  A | B
    --  --+--
    --  C | D

    local A = grab_cell(x-1, y)
    local B = grab_cell(x,   y)
    local C = grab_cell(x-1, y-1)
    local D = grab_cell(x,   y-1)

    -- never move a corner at edge of room
    if not A or not B or not C or not D then
      return
    end

    -- pick highest floor (since that can block a lower floor).
    -- solid cells will always override floor cells.

    local max_h = A
    if B > max_h then max_h = B end
    if C > max_h then max_h = C end
    if D > max_h then max_h = D end

    -- convert A/B/C/D to boolean values
    A = (A == max_h)
    B = (B == max_h)
    C = (C == max_h)
    D = (D == max_h)

    -- no need to move when all cells are the same
    if A == B and A == C and A == D then
      return
    end

    local x_mul =  1
    local y_mul = -1

    -- flip horizontally and/or vertically to ease analysis
    if not A and B then
      A, B = B, A
      C, D = D, C
      x_mul = -1

    elseif not A and C then
      A, C = C, A
      B, D = D, B
      y_mul = 1

    elseif not A and D then
      A, D = D, A
      B, C = C, B
      x_mul = -1
      y_mul =  1
    end

    assert(A)

    -- get nearby values
    local prev_x, prev_y

    if y >= 2 then prev_x = delta_x_map[x][y-1] end
    if x >= 2 then prev_y = delta_y_map[x-1][y] end

    prev_x = (prev_x or 0) * x_mul
    prev_y = (prev_y or 0) * y_mul

    --- ANALYSE! ---

    if not B and not C and not D then
      -- sticking out corner
      if prev_x == 0 or (prev_x > 0 and rand.odds(75)) then delta_x_map[x][y] = -16 * x_mul end
      if prev_y == 0 or (prev_y > 0 and rand.odds(75)) then delta_y_map[x][y] = -16 * y_mul end

    elseif B and not C and not D then
      -- horizontal wall
      if prev_y == 0 or (prev_y > 0 and rand.odds(25)) then delta_y_map[x][y] = -24 * y_mul end

    elseif C and not B and not D then
      -- vertical wall
      if prev_x == 0 or (prev_x > 0 and rand.odds(25)) then delta_x_map[x][y] = -24 * x_mul end

    elseif D and not B and not C then
      -- checkerboard
      -- (not moving it : this situation should not occur)

    else
      -- an empty corner
      -- expand a bit, but not enough to block player movement
          if not B then y_mul = -y_mul
      elseif not C then x_mul = -x_mul
      end

      if prev_x == 0 or (prev_x < 0 and rand.odds(90)) then delta_x_map[x][y] = 12 * x_mul end
      if prev_y == 0 or (prev_y < 0 and rand.odds(90)) then delta_y_map[x][y] = 12 * y_mul end
    end
  end


  local function create_delta_map()
    local dw = area.cw + 1
    local dh = area.ch + 1

    delta_x_map = table.array_2D(dw, dh)
    delta_y_map = table.array_2D(dw, dh)

    area.delta_x_map = delta_x_map
    area.delta_y_map = delta_y_map

    for x = 1, dw do
    for y = 1, dh do
      analyse_corner(x, y)
    end
    end
  end


  local function cell_middle(x, y)
    local mx = area.base_x + (x - 1) * 64 + 32
    local my = area.base_y + (y - 1) * 64 + 32

    return mx, my
  end


  local function dist_to_light_level(d)
    if d >= 312 then return 0  end
    if d >= 208 then return 16 end
    if d >= 104 then return 32 end
    return 48
  end

--[[
  local function OLD__dist_to_light_level(d)
    if d >  276 then return 0  end
    if d >  104 then return 16 end
    if d >   40 then return 32 end
    if R.light_level ~= "verydark" then return 32 end
    return 48,
  end
--]]


  local function calc_lighting_for_cell(x, y, B)
    if not B then return 0 end
    if not B.floor_h then return 0 end

    local cell_x, cell_y = cell_middle(x, y)
    local cell_z = B.floor_h + 80

    local result = 0

    for _,L in pairs(area.cave_lights) do
      -- compute distance
      local dx = L.x - cell_x
      local dy = L.y - cell_y

      local dist = math.sqrt(dx * dx + dy * dy)

      local val = dist_to_light_level(dist)

      -- check if result would be updated.
      -- this does a distance check too (val is zero for far away lights)
      if val <= result then goto skip end

      -- check if line of sight is blocked
      -- [ this is expensive, so call it AFTER distance test ]
      if not gui.trace_ray(L.x, L.y, L.z, cell_x, cell_y, cell_z, "v") then
        result = val
      end
      ::skip::
    end

    return result
  end


  local function render_floor(x, y, B)
    local f_brush = Cave_brush(area, x, y)

    -- this is NIL for completely solid areas
    local f_h = B.floor_h

    if f_h then
      local top = { t=f_h }

      if area.torch_mode ~= "none" then
        top.is_cave = 1
      end

-- top.reachable = 1,

-- if area.room and area.room.id then top.tag = 1000 + area.room.id end

      -- scenic areas need to block sound
      if area.mode == "scenic" then
        top.sound_area = 70000 + area.id
      end

      table.insert(f_brush, top)
    end

    local f_mat

    -- Scenic pools and waterfalls use the selected material directly.
    if B.is_liquid or (GAME.format == "4TAK" and f_h and LEVEL.liquid and
                       B.floor_mat == LEVEL.liquid.mat) then
      f_mat = "_LIQUID"
    elseif f_h then
      f_mat = assert(B.floor_mat or "_ERROR")
    else
      f_mat = assert(B.wall_mat or "_ERROR")
    end

    -- disable liquid lighting in outdoor rooms
    if f_mat == "_LIQUID" and area:is_open_to_sky() and not LEVEL.is_dark then
      for _,C in pairs(f_brush) do
        if C.t then C.light_add = 0 end
      end
    end

    brushlib.set_mat(LEVEL, f_brush, f_mat, f_mat)

    if B.floor_y_offset then
      brushlib.set_y_offset(f_brush, B.floor_y_offset)
    end

    floor_cell(f_brush)
  end


  local function render_ceiling(x, y, B)
    if not B.ceil_h then return end

    local c_brush = Cave_brush(area, x, y)

    local bottom = { b=B.ceil_h }
    table.insert(c_brush, bottom)
    if GAME.format == "4TAK" and B.is_sky then
      table.insert(c_brush, { t=B.ceil_h + 16 })
    end

    local c_mat

    if B.is_sky then
      c_mat = "_SKY"

      if not LEVEL.is_dark then
        bottom.light_add = 32
      end
    else
      c_mat = B.ceil_mat or "_ERROR"
    end

    brushlib.set_mat(LEVEL, c_brush, c_mat, c_mat)

    if B.ceil_y_offset then
      brushlib.set_y_offset(c_brush, B.ceil_y_offset)
    end

    ceil_cell(c_brush)
  end


  local function render_lit_cell(x, y, B)
    local bump_light

    if area.cave_lighting then
      bump_light = calc_lighting_for_cell(x, y, B)

      if bump_light <= 0 then bump_light = nil end
    end

    if bump_light then
      Ambient_push(area.lighting + bump_light)
    end

    render_floor  (x, y, B)
    render_ceiling(x, y, B)

    if bump_light then
      Ambient_pop()
    end
  end


  local function render_cell(x, y, pass)
    local B = area.blobs[x][y]

    if not B then return end

    local is_solid = (B.floor_h == nil)

    if is_solid and pass == 1 then
      render_floor(x, y, B)
    end

    if not is_solid and pass == 2 then
      render_lit_cell(x, y, B)
    end
  end


  local function render_all_cells(pass)
    -- pass is 1 for solid cells, 2 for normal (open) cells

    for cx = 1, area.cw do
    for cy = 1, area.ch do
      render_cell(cx, cy, pass)
    end
    end
  end


  ---| Render_cells |---

  Trans.clear()

  create_delta_map()

  -- send all solid cells to the CSG system
  -- [ to allow gui.trace_ray() to hit them ]

  render_all_cells(1)
  flush_floors()

  if area.torch_mode ~= "none" then
---    do_torch_lighting()
  end

  render_all_cells(2)
  flush_floors()
  flush_ceilings()
end
