----------------------------------------------------------------
--  4TAK NAVIGATION GRAPH
----------------------------------------------------------------
--
--  Builds a .nav graph from the generated floor areas and runs a
--  key-aware reachability simulation over it.
--
--  Nodes are placed once per seed at a probed standing height (stairs
--  included) and linked to their seed neighbours, across room
--  connections and up mezzanine staircases.  Links are validated
--  against the actual brush geometry (rays for walls, floor and
--  headroom).
--
----------------------------------------------------------------

NAV_Q2 = {}

-- Close bottomless holes in the generated floor shell.  Intentional
-- shafts with a lower floor are preserved: a patch is only added when
-- there is no floor near the area height AND nothing solid for 1024
-- units below.
function TAK4_patch_floors(LEVEL)
  local count = 0
  local skipped = 0

  for _, R in pairs(LEVEL.rooms) do
    for _, A in pairs(R.areas or {}) do
      if A.floor_h and A.mode ~= "void" and A.mode ~= "scenic" then
        local flat = A.floor_mat or "_DEFAULT"
        local wall = A.floor_side or flat

        for _, S in pairs(A.seeds or {}) do
          local mx = (S.x1 + S.x2) / 2
          local my = (S.y1 + S.y2) / 2

          -- is there a floor near the area height?
          local floor_hit = gui.trace_ray(mx, my, A.floor_h + 8, mx, my, A.floor_h - 32, "p")

          -- is there anything at all below?
          local deep_hit = gui.trace_ray(mx, my, A.floor_h - 32, mx, my, A.floor_h - 1024, "p")

          if not floor_hit and not deep_hit then
            local T = Trans.box_transform(S.x1,S.y1,S.x2,S.y2,A.floor_h-32,2)
            T.fitted_z = 16
            TAK4_GEOMETRY.slab(LEVEL, T, wall, flat, flat)

            count = count + 1
          else
            skipped = skipped + 1
          end
        end
      end
    end
  end

  gui.printf("4TAK: patched %d floor cells (%d already solid)\n", count, skipped)
end

-- node flags (match the 4TAK nav.h)
local NODE_TELEPORTER = 1
local NODE_ELEVATOR   = 4
local NODE_UNDERWATER = 16
local NODE_HAZARD     = 32
local NODE_NOMONSTERS = 256
local NODE_DOOR_CHECK = 4096

-- link types (match the 4TAK nav.h)
local LINK_WALK     = 0
local LINK_TELEPORT = 2
local LINK_BARRIER  = 5
local LINK_ELEVATOR = 6

local LINK_DISABLED = 64

function NavTAK4_build(LEVEL)
  gui.nav_begin()

  local total_seeds = SEED_W * SEED_H

  -- keep nodes and links under the 16 bit file limits
  local cell = (total_seeds <= 1600) and 64 or 128

  local nodes = {}
  local node_at = {}
  local edges = {}
  local nodes_by_room = {}
  local mezz_nodes = {}

  local function qkey(x, y, z)
    return string.format("%d,%d,%d",
      math.floor(x / 32 + 0.5), math.floor(y / 32 + 0.5), math.floor(z / 8 + 0.5))
  end

  local function add_node(x, y, z, room, area, flags, key, no_room_index)
    local k = key or qkey(x, y, z)

    local id = node_at[k]
    if id then return id end

    id = gui.nav_add_node(flags or 0, x, y, z, 16)

    node_at[k] = id
    nodes[id] = { x = x, y = y, z = z, room = room, area = area }

    if room and not no_room_index then
      nodes_by_room[room] = nodes_by_room[room] or {}
      table.insert(nodes_by_room[room], id)
    end

    return id
  end

  -- NAV3 file stores link targets/indices as s16: total directed
  -- links must stay under 32767 or the whole .nav is dropped.
  local link_total = 0
  local LINK_BUDGET = 26000

  local function add_link(a, b, ltype, flags, door_keys)
    if a == b then return end

    gui.nav_add_link(a, b, ltype, flags or 0)
    gui.nav_add_link(b, a, ltype, flags or 0)
    link_total = link_total + 2

    edges[a] = edges[a] or {}
    edges[b] = edges[b] or {}

    table.insert(edges[a], { to = b, type = ltype, door_keys = door_keys })
    table.insert(edges[b], { to = a, type = ltype, door_keys = door_keys })
  end

  ----------------------------------------------------------------
  -- geometry helpers: find a standing height and validate links
  ----------------------------------------------------------------

  -- a node at z is valid when the player's head is clear and there is
  -- floor within one step below the feet
  local function stand_ok(x, y, z)
    if gui.trace_ray(x, y, z + 8, x, y, z + 56, "p") then return false end
    if not gui.trace_ray(x, y, z + 8, x, y, z - 24, "p") then return false end
    return true
  end

  -- pick a standing height nearest to z_guess inside [z_lo, z_hi]
  local function probe_stand(x, y, z_guess, z_lo, z_hi)
    local cands = {}
    for z = z_lo, z_hi, 8 do table.insert(cands, z) end

    table.sort(cands, function (a, b)
      local da, db = math.abs(a - z_guess), math.abs(b - z_guess)
      if da ~= db then return da < db end
      return a > b
    end)

    for _, z in ipairs(cands) do
      if stand_ok(x, y, z) then return z end
    end

    return nil
  end

  local function link_type(dz)
    if dz > 96 then return LINK_ELEVATOR end
    if dz > 32 then return LINK_BARRIER end
    return LINK_WALK
  end

  -- a real link needs continuity between the two nodes: no wall between
  -- them, floor under the whole span (no links across pits) and headroom
  -- along the way.  Steep spans (stairs) are sampled more densely.
  local function link_ok(a, b)
    local A, B = nodes[a], nodes[b]
    if not A or not B then return false end
    if A.storey and B.storey and A.mezz == B.mezz and
       not TAK4_STOREYS.link(A.mezz,A,B) then return false,"door jamb" end

    -- Sample roughly every 48 units along the span (steep spans
    -- denser), with floor search widened so sloped terrain under
    -- the interpolated line still validates.  Avoid sampling
    -- exactly on seed boundaries (wall face planes).
    local dist = math.sqrt((B.x - A.x) ^ 2 + (B.y - A.y) ^ 2)
    local nsamp = math.min(12, math.max(2, math.ceil(dist / 48)))
    if math.abs(A.z - B.z) > 24 then nsamp = math.min(12, nsamp + 2) end

    for i = 1, nsamp do
      local t = i / (nsamp + 1)
      local x = A.x + (B.x - A.x) * t
      local y = A.y + (B.y - A.y) * t
      local z = A.z + (B.z - A.z) * t

      if gui.trace_ray(x, y, z + 16, x, y, z + 56, "p") then
        return false, string.format("head@%.0f,%.0f,%.0f", x, y, z)
      end
      if not gui.trace_ray(x, y, z + 16, x, y, z - 64, "p") then
        return false, string.format("floor@%.0f,%.0f,%.0f", x, y, z)
      end
    end

    return true
  end

  local linked_pairs = {}
  -- A dense patch of terrain can spend the entire NAV3 budget before
  -- later rooms get a single edge. Keep a spanning forest per room and
  -- postpone redundant local paths until doors, stairs and repairs land.
  -- Never union across rooms: a locked door must not imply a local path.
  local parent, shortcuts, pending = {}, {}, {}
  local function root(id)
    while parent[id] do
      parent[id] = parent[parent[id]] or parent[id]
      id = parent[id]
    end
    return id
  end

  local function needs_links(id)
    return (edges[id] and #edges[id] or 0) + (pending[id] or 0) < 8
  end

  local function add_link_once(a, b, ltype, flags, door_keys)
    if a == b then return false end
    local pair = math.min(a, b) .. ":" .. math.max(a, b)

    if linked_pairs[pair] then return false end

    -- NAV3 s16 limit: stop adding fill links past the budget
    -- (structural links added via add_link directly still land;
    -- navdiag reports the final count)
    if link_total + 2 > LINK_BUDGET then return false end

    linked_pairs[pair] = true
    if nodes[a].room == nodes[b].room and not door_keys and ltype ~= LINK_TELEPORT then
      local ra, rb = root(a), root(b)
      if ra == rb then
        local A, B = nodes[a], nodes[b]
        local dist = (A.x-B.x)^2 + (A.y-B.y)^2 + (A.z-B.z)^2
        shortcuts[#shortcuts+1] = {a=a, b=b, kind=ltype, flags=flags, dist=dist}
        pending[a] = (pending[a] or 0) + 1
        pending[b] = (pending[b] or 0) + 1
        return false
      end
      parent[math.max(ra,rb)] = math.min(ra,rb)
    end
    add_link(a, b, ltype, flags, door_keys)
    return true
  end

  -- connected components over the current edge set, optionally limited
  -- to a subset of node ids
  local function components_of(subset)
    local comp = {}
    local comp_size = {}
    local cid = 0

    local ids = {}
    if subset then
      for id in pairs(subset) do table.insert(ids, id) end
    else
      for id in pairs(nodes) do table.insert(ids, id) end
    end

    for _, id in ipairs(ids) do
      if not comp[id] then
        cid = cid + 1
        comp[id] = cid
        local q = { id }
        local head = 1

        while head <= #q do
          local cur = q[head]; head = head + 1
          for _, E in ipairs(edges[cur] or {}) do
            if (not subset or subset[E.to]) and not comp[E.to] then
              comp[E.to] = cid
              table.insert(q, E.to)
            end
          end
        end

        comp_size[cid] = #q
      end
    end

    return comp, comp_size, cid
  end

  ----------------------------------------------------------------
  -- nodes
  ----------------------------------------------------------------

  local seed_nodes = {}
  local probe_count = 0
  local seed_is_stair = {}
  local seed_flags = {}

  -- Probe one seed for standable node points.  Sparse mode keeps
  -- the classic 2 nodes/seed; dense mode (reactive pass below)
  -- probes a 16u grid and keeps up to 4 farthest-point nodes.
  -- Outdoor (nature/scenic) areas probe only even seed columns
  -- (half the horizontal density) unless forced by the caller.
  local function probe_seed(S, R, A, flags, is_stair, z_lo, z_hi, dense_mode, force)
    local x, y = S.mid_x, S.mid_y
    local guess = S.floor_h or A.floor_h
    if is_stair then guess = (z_lo + z_hi) / 2 end

    if not force and (A.mode == "nature" or A.mode == "scenic")
    and (S.sx % 2 == 1) then
      return {}
    end

    local probe_offsets = {}
    if dense_mode and not is_stair then
      for _, ox in ipairs({0, 16, -16, 32, -32, 48, -48}) do
        for _, oy in ipairs({0, 16, -16, 32, -32, 48, -48}) do
          table.insert(probe_offsets, {ox, oy})
        end
      end
      table.sort(probe_offsets, function(a, b)
        return a[1] * a[1] + a[2] * a[2] < b[1] * b[1] + b[2] * b[2]
      end)
    else
      probe_offsets = {{0, 0}, {32, 0}, {-32, 0}, {0, 32}, {0, -32},
                       {32, 32}, {-32, -32}, {32, -32}, {-32, 32},
                       {48, 0}, {-48, 0}, {0, 48}, {0, -48}}
    end

    local cands = {}
    for oi, o in ipairs(probe_offsets) do
      -- dense probing is the expensive path: poll the UI/abort
      -- switch regularly so a big densify pass cannot freeze the GUI
      if dense_mode and oi % 8 == 0 and gui.abort() then return {} end
      local px, py = x + o[1], y + o[2]
      if px > S.x1 + 8 and px < S.x2 - 8 and py > S.y1 + 8 and py < S.y2 - 8 then
        local pz = probe_stand(px, py, guess, z_lo, z_hi)
        if pz then table.insert(cands, {px, py, pz}) end
      end
      if is_stair and #cands >= 1 then break end
    end

    if #cands == 0 then return {} end

    local chosen = {cands[1]}
    if not is_stair then
      local maxn = dense_mode and 4 or 2
      local minsep2 = (dense_mode and 32 or 48) ^ 2
      while #chosen < maxn do
        local best, bestd
        for _, c in ipairs(cands) do
          local mind = math.huge
          for _, s in ipairs(chosen) do
            mind = math.min(mind, (c[1] - s[1]) ^ 2 + (c[2] - s[2]) ^ 2)
          end
          if mind >= minsep2 and (not bestd or mind > bestd) then
            best, bestd = c, mind
          end
        end
        if not best then break end
        chosen[#chosen + 1] = best
      end
    end

    local ids = {}
    for ci, c in ipairs(chosen) do
      local key = dense_mode and string.format("seed%d,%d,%d", S.sx, S.sy, ci) or nil
      local id = add_node(c[1], c[2], c[3], R, A, flags, key)
      ids[#ids + 1] = id
    end
    return ids
  end

  for _, R in pairs(LEVEL.rooms) do
    for _, A in pairs(R.areas or {}) do
      if A.floor_h and A.mode ~= "void" and A.mode ~= "scenic" then
        local is_liquid = (A.mode == "liquid") or (A.liquid_mode and A.liquid_mode ~= "none")
        local is_hazard = is_liquid and LEVEL.liquid and LEVEL.liquid.damage

        local flags = 0
        if is_liquid then flags = flags + NODE_UNDERWATER end
        if is_hazard then flags = flags + NODE_HAZARD + NODE_NOMONSTERS end

        local is_stair = A.chunk and A.chunk.kind == "stair"

        -- the vertical window to search for a standing surface.  Plain
        -- floors stay near the area height; stair chunks span the two
        -- floors they connect, so every step gets sampled.
        local z_lo, z_hi = A.floor_h - 24, A.floor_h + 40

        -- Rough terrain (nature/cave floors) deviates far from the
        -- area height; widen the probe window or whole seed rows
        -- get no nodes and fragment the room graph.
        if A.mode == "nature" or R.is_cave or R.is_outdoor then
          z_lo, z_hi = A.floor_h - 160, A.floor_h + 160
        end

        if is_stair then
          local f = A.chunk.from_area and A.chunk.from_area.floor_h
          local d = A.chunk.dest_area and A.chunk.dest_area.floor_h

          if f and d then
            z_lo = math.min(f, d) - 16
            z_hi = math.max(f, d) + 16
          else
            z_lo, z_hi = A.floor_h - 16, A.floor_h + 160
          end
        end

        for _, S in pairs(A.seeds or {}) do
          probe_count = probe_count + 1
          if probe_count % 256 == 0 and gui.abort() then return end
          seed_flags[S.sx .. "," .. S.sy] = flags
          local ids = probe_seed(S, R, A, flags, is_stair, z_lo, z_hi, false, false)
          if #ids > 0 then
            seed_nodes[S.sx] = seed_nodes[S.sx] or {}
            seed_nodes[S.sx][S.sy] = ids

            if is_stair then
              seed_is_stair[S.sx] = seed_is_stair[S.sx] or {}
              seed_is_stair[S.sx][S.sy] = true
            end
          end
        end
      end
    end
  end

  ----------------------------------------------------------------
  -- links between adjacent seeds inside the same room
  --
  -- Seed centres are one SEED_SIZE apart, so the old fixed grid links
  -- only joined every other node and ignored steps entirely.  Walking
  -- the actual seed neighbourhood links every sampled node, and small
  -- height changes (steps, stair chunks) become real links too.
  ----------------------------------------------------------------

  local MAX_STEP      = 64
  local MAX_STAIR_STEP = 160

  for sx, row in pairs(seed_nodes) do
    if gui.abort() then return end
    for sy, ids in pairs(row) do
      for _, d in ipairs({ { 1, 0 }, { 0, 1 }, { 1, 1 }, { 1, -1 }, { 2, 0 } }) do
        local nrow = seed_nodes[sx + d[1]]
        local others = nrow and nrow[sy + d[2]]

        if others then
          local max_dz = MAX_STEP
          if (seed_is_stair[sx] and seed_is_stair[sx][sy]) or
             (seed_is_stair[sx + d[1]] and seed_is_stair[sx + d[1]][sy + d[2]]) then
            max_dz = MAX_STAIR_STEP
          end

          -- a doorway junction between the areas: its panel blocks
          -- traces while closed, but the door opens in play, so
          -- link across it without a trace (same-room only here,
          -- so no lock is bypassed; cross-room doors use anchors)
          local through_door = false

          for _, id in ipairs(ids) do
            for _, other in ipairs(others) do
              if nodes[other].room == nodes[id].room then
                local dz = math.abs(nodes[id].z - nodes[other].z)

                if dz <= max_dz then
                  if link_ok(id, other) then
                    add_link_once(id, other, link_type(dz), 0)
                  elseif dz <= 64 and nodes[id].area and nodes[other].area
                  and nodes[id].area ~= nodes[other].area then
                    local junc = Junction_lookup(LEVEL, nodes[id].area, nodes[other].area)
                    if junc and ((junc.E1 and junc.E1.kind == "doorway")
                                 or (junc.E2 and junc.E2.kind == "doorway")) then
                      add_link_once(id, other, link_type(dz), 0)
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

  ----------------------------------------------------------------
  -- stair chunks are the designed bridge between two areas
  --
  -- A stair's walkable run does not always line up with the seed
  -- midpoints used for nodes, so geometric adjacency alone can miss
  -- the connection.  The chunk knows which two areas it joins, so
  -- link the nearest nodes of each end explicitly.
  ----------------------------------------------------------------

  for _, R in pairs(LEVEL.rooms) do
    for _, A in pairs(R.areas or {}) do
      local CK = A.chunk

      if CK and CK.kind == "stair" and CK.from_area and CK.dest_area then
        local stair_ids = {}

        for id, N in pairs(nodes) do
          if N.area == A then table.insert(stair_ids, id) end
        end

        local function area_candidates(T)
          local list = {}

          for id, N in pairs(nodes) do
            if N.area == T then
              table.insert(list, id)
            elseif N.room == T.room and T.floor_h and
                   math.abs(N.z - T.floor_h) <= 48 then
              table.insert(list, id)
            end
          end

          return list
        end

        local function bridge(T)
          if not T or not T.floor_h then return end

          local cand = area_candidates(T)
          local comp = components_of()
          local best_by_comp = {}

          for _, sid in ipairs(stair_ids) do
            local S = nodes[sid]

            for _, tid in ipairs(cand) do
              local M = nodes[tid]
              local d = (S.x - M.x) ^ 2 + (S.y - M.y) ^ 2
              local dz = math.abs(S.z - M.z)

              if dz <= 160 then
                local c = comp[tid] or 0
                local B = best_by_comp[c]

                if not B or d < B.d then
                  best_by_comp[c] = { d = d, sid = sid, tid = tid }
                end
              end
            end
          end

          local list = {}
          for _, B in pairs(best_by_comp) do table.insert(list, B) end
          table.sort(list, function (P, Q) return P.d < Q.d end)

          for k = 1, math.min(4, #list) do
            local B = list[k]
            local dz = math.abs(nodes[B.sid].z - nodes[B.tid].z)

            add_link_once(B.sid, B.tid, link_type(dz), 0)
          end
        end

        bridge(CK.from_area)
        bridge(CK.dest_area)
      end
    end
  end

  ----------------------------------------------------------------
  -- links between connected rooms
  ----------------------------------------------------------------

  local hash = {}
  local function hkey(ix, iy) return ix .. "," .. iy end

  for id, N in pairs(nodes) do
    local ix, iy = math.floor(N.x / cell), math.floor(N.y / cell)
    local k = hkey(ix, iy)
    hash[k] = hash[k] or {}
    table.insert(hash[k], id)
  end

  local function nearby(x, y)
    local list = {}
    local ix, iy = math.floor(x / cell), math.floor(y / cell)
    for dx = -1, 1 do
      for dy = -1, 1 do
        for _, id in ipairs(hash[hkey(ix + dx, iy + dy)] or {}) do
          table.insert(list, id)
        end
      end
    end
    return list
  end

  local max_dist = math.max(cell * 2.5, 320)

  -- midpoint of the edge row: EDGE.S is the left-most seed and the row
  -- runs along RIGHT[dir]
  local function edge_center(E)
    if not E or not E.S then return nil end

    local dx, dy = geom.delta(geom.RIGHT[E.dir])
    local half = ((E.long or 1) - 1) / 2

    return E.S.mid_x + dx * SEED_SIZE * half,
           E.S.mid_y + dy * SEED_SIZE * half
  end

  local function conn_center(C)
    local ax, ay = edge_center(C.E1)
    local bx, by = edge_center(C.E2)

    if ax and bx then return (ax + bx) / 2, (ay + by) / 2 end

    return ax or bx, ay or by
  end

  local function nearest_node(room, x, y)
    local best, best_d

    for _, id in ipairs(nodes_by_room[room] or {}) do
      local N = nodes[id]
      local d = (N.x - x) ^ 2 + (N.y - y) ^ 2

      if not best_d or d < best_d then
        best_d = d
        best = id
      end
    end

    return best
  end

  -- a room without any node still needs an anchor at the connection
  local function ensure_anchor(room, x, y, z_guess)
    local id = nearest_node(room, x, y)
    if id then return id end

    local z = probe_stand(x, y, z_guess or 0, (z_guess or 0) - 40, (z_guess or 0) + 80)
    if not z then return nil end

    return add_node(x, y, z, room, nil, 0)
  end

  local function door_keys_of(C)
    local list = {}

    if C.lock and C.lock.goals then
      for _, G in ipairs(C.lock.goals) do
        if G.kind == "KEY" and G.item then table.insert(list, G.item) end
      end
    end

    return list
  end

  for _, C in pairs(LEVEL.conns or {}) do
    local R1, R2 = C.R1, C.R2

    if R1 and R2 then
      local ex, ey = conn_center(C)

      if ex then
        local z1 = C.A1 and C.A1.floor_h
        local z2 = C.A2 and C.A2.floor_h

        local n1 = ensure_anchor(R1, ex, ey, z1 or z2 or 0)
        local n2 = ensure_anchor(R2, ex, ey, z2 or z1 or 0)

        if n1 and n2 then
          local dz = math.abs(nodes[n1].z - nodes[n2].z)

          local ltype = link_type(dz)
          if C.kind == "teleporter" then ltype = LINK_TELEPORT end

          add_link_once(n1, n2, ltype, 0, door_keys_of(C))
        end
      end
    end
  end

  -- intra-room direct connections (local doors/openings between
  -- areas of one room): trace-validated links fail across closed
  -- door panels, fragmenting the room graph.  Anchor the closest
  -- node pair across each internal connection, like cross-room
  -- anchors above.  Stair internal conns are bridged separately.
  for _, R in pairs(LEVEL.rooms) do
    for _, IC in pairs(R.internal_conns or {}) do
      if IC.kind == "direct" and IC.A1 and IC.A2 then
        local best_a, best_b, best_d
        for id1, N1 in pairs(nodes) do
          if N1.area == IC.A1 then
            for id2, N2 in pairs(nodes) do
              if N2.area == IC.A2 then
                local d = (N1.x - N2.x) ^ 2 + (N1.y - N2.y) ^ 2
                if not best_d or d < best_d then
                  best_d, best_a, best_b = d, id1, id2
                end
              end
            end
          end
        end
        if best_a and best_b then
          local dz = math.abs(nodes[best_a].z - nodes[best_b].z)
          add_link_once(best_a, best_b, link_type(dz), 0)
        end
      end
    end
  end

  -- teleporter connections have no edges (and no shared geometry): the
  -- two ends are arbitrary spots, so join the main component of each
  -- room with a teleport link
  for _, C in pairs(LEVEL.conns or {}) do
    local R1, R2 = C.R1, C.R2

    if C.kind == "teleporter" and R1 and R2 then
      local comp, comp_size = components_of()

      local function main_node(room)
        local best, best_size, best_d

        local cx, cy, count = 0, 0, 0
        for _, id in ipairs(nodes_by_room[room] or {}) do
          cx, cy, count = cx + nodes[id].x, cy + nodes[id].y, count + 1
        end
        if count > 0 then cx, cy = cx / count, cy / count end

        for _, id in ipairs(nodes_by_room[room] or {}) do
          local c = comp[id]
          local size = comp_size[c] or 0
          local d = (nodes[id].x - cx) ^ 2 + (nodes[id].y - cy) ^ 2

          if not best or size > best_size or (size == best_size and d < best_d) then
            best, best_size, best_d = id, size, d
          end
        end

        return best
      end

      local n1 = main_node(R1)
      local n2 = main_node(R2)

      if n1 and n2 then
        add_link_once(n1, n2, LINK_TELEPORT, 0, door_keys_of(C))
      end
    end
  end

  for _, C in pairs(LEVEL.conns or {}) do
    if gui.abort() then return end
    local R1, R2 = C.R1, C.R2
    if R1 and R2 and C.kind ~= "teleporter" then
      local keys = door_keys_of(C)

      for _, id1 in ipairs(nodes_by_room[R1] or {}) do
        local N1 = nodes[id1]

        for _, id2 in ipairs(nearby(N1.x, N1.y)) do
          local N2 = nodes[id2]

          if N2.room == R2 then
            local dz = math.abs(N1.z - N2.z)
            local dist = math.sqrt((N1.x - N2.x) ^ 2 + (N1.y - N2.y) ^ 2)

            if dz <= 160 and dist <= max_dist and (needs_links(id1) or needs_links(id2)) and link_ok(id1, id2) then
              local ltype = link_type(dz)

              if C.kind == "teleporter" then ltype = LINK_TELEPORT end

              add_link_once(id1, id2, ltype, 0, keys)
            end
          end
        end
      end
    end
  end

  -- intra-room nearby links: sloped terrain (cave/wilderness
  -- floors) can exceed the 32-unit seed-adjacent step limit between
  -- neighbouring seeds, fragmenting one room's graph into clusters
  -- (the conn anchor then reaches only its own cluster).  Bridge
  -- same-room clusters through any trace-validated nearby pair,
  -- using the same criteria as the cross-room links above.
  for id1, N1 in pairs(nodes) do
    if gui.abort() then return end
    for _, id2 in ipairs(nearby(N1.x, N1.y)) do
      if id2 > id1 then
        local N2 = nodes[id2]

        if N2.room == N1.room then
          local dz = math.abs(N1.z - N2.z)
          local dist = math.sqrt((N1.x - N2.x) ^ 2 + (N1.y - N2.y) ^ 2)

          if dz <= 160 and dist <= max_dist and (needs_links(id1) or needs_links(id2)) and link_ok(id1, id2) then
            add_link_once(id1, id2, link_type(dz), 0)
          end
        end
      end
    end
  end

  -- Bridge fragmented same-room clusters: rough terrain can leave
  -- node gaps > max_dist between clusters of one room (the conn
  -- anchor then reaches only its own cluster).  Repeatedly link
  -- the closest trace-valid pair across components of each room.
  -- Run again after mezzanine nodes are added: a stair foot linked
  -- to an island cluster must be re-bridged to the main graph.
  local nav_diag = { frag = 0, topfail = 0, botfail = 0 }
  local warn_rooms = {}
  local bridge_diag_done = {}

  local function bridge_room_fragments()
  for _, R in pairs(LEVEL.rooms) do
    local rnodes = nodes_by_room[R] or {}

    if #rnodes > 1 then
      local guard = 0
      local tested_pairs = {}
      local total_pair_tests = 0
      while guard < 16 do
        if gui.abort() then return end
        guard = guard + 1
        local subset = {}
        for _, id in ipairs(rnodes) do subset[id] = true end
        local comp = components_of(subset)
        local sizes = {}
        for _, id in ipairs(rnodes) do sizes[comp[id]] = (sizes[comp[id]] or 0) + 1 end
        local ncomp = 0
        for _ in pairs(sizes) do ncomp = ncomp + 1 end
        if ncomp <= 1 then break end

        -- Defer rooms needing more merges than this pass can make to
        -- reactive probing instead of repeating expensive pair searches.
        if (ncomp - 1) > (16 - guard + 1) then
          nav_diag.frag = nav_diag.frag + 1
          warn_rooms[R] = true
          break
        end

        local available_links = math.max(0, math.floor((LINK_BUDGET - link_total) / 2))
        if (ncomp - 1) > available_links then
          nav_diag.frag = nav_diag.frag + 1
          warn_rooms[R] = true
          if not bridge_diag_done[R] then
            bridge_diag_done[R] = true
            gui.printf("NAVBRIDGE room=%s comps=%d bridging skipped (needs %d links, NAV link budget %d)\n",
              tostring(R.id), ncomp, ncomp - 1, available_links)
          end
          break
        end

        -- try the closest few cross-component pairs (the single
        -- closest may face a rock spur while a neighbour pair is open).
        -- Candidates come from a spatial hash (256u cells, 3x3
        -- neighbourhood): the closest pairs are local by definition,
        -- and the old all-pairs scan per iteration dominated build
        -- time on dense graphs (GUI previews appeared frozen).
        local pairs_list = {}
        local BCELL = 256
        local bhash = {}
        for _, id in ipairs(rnodes) do
          local N = nodes[id]
          local key = math.floor(N.x / BCELL) .. "," .. math.floor(N.y / BCELL)
          local lst = bhash[key]
          if not lst then lst = {} ; bhash[key] = lst end
          table.insert(lst, id)
        end
        for _, a in ipairs(rnodes) do
          local A = nodes[a]
          local cx, cy = math.floor(A.x / BCELL), math.floor(A.y / BCELL)
          for dx = -1, 1 do
            for dy = -1, 1 do
              for _, b in ipairs(bhash[(cx + dx) .. "," .. (cy + dy)] or {}) do
                if b > a and comp[a] ~= comp[b] then
                  local B = nodes[b]
                  local pair = a .. ":" .. b
                  local dz = math.abs(A.z - B.z)

                  -- mezzanine ring nodes must connect via the stairs,
                  -- never directly across the slab edge. Reject height
                  -- deltas before sorting or tracing: they cannot be
                  -- represented by a bridge link in this pass.
                  if dz <= 256 and not tested_pairs[pair] and
                     not ((A.ring or B.ring) and A.ring ~= B.ring) then
                    pairs_list[#pairs_list + 1] = {(A.x - B.x) ^ 2 + (A.y - B.y) ^ 2, a, b, pair}
                  end
                end
              end
            end
          end
        end
        table.sort(pairs_list, function(p, q) return p[1] < q[1] end)
        local linked = false
        local link_budget_hit = false
        local first_failure
        for i = 1, math.min(64, #pairs_list) do
          local _, ba, bb, pair = pairs_list[i][1], pairs_list[i][2], pairs_list[i][3], pairs_list[i][4]
          local dz = math.abs(nodes[ba].z - nodes[bb].z)
          total_pair_tests = total_pair_tests + 1
          tested_pairs[pair] = true
          local valid, why = link_ok(ba, bb)
          if valid then
            if add_link_once(ba, bb, link_type(dz), 0) then
              linked = true
              break
            elseif link_total + 2 > LINK_BUDGET then
              link_budget_hit = true
              break
            end
          elseif not first_failure then
            first_failure = { ba, bb, why }
          end
        end
        if not linked then
          if #pairs_list > 0 or link_budget_hit then
            nav_diag.frag = nav_diag.frag + 1
          end
          warn_rooms[R] = true
          if link_budget_hit and not bridge_diag_done[R] then
            bridge_diag_done[R] = true
            gui.printf("NAVBRIDGE room=%s comps=%d bridging stopped (NAV link budget %d/%d)\n",
              tostring(R.id), ncomp, link_total, LINK_BUDGET)
          end
          -- diagnostic: report the closest pair and why it fails
          if #pairs_list > 0 and not link_budget_hit then
            local ba, bb, why
            if first_failure then
              ba, bb, why = first_failure[1], first_failure[2], first_failure[3]
            else
              ba, bb, why = pairs_list[1][2], pairs_list[1][3], "link not added"
            end
            local A, B = nodes[ba], nodes[bb]
            if not bridge_diag_done[R] then
              bridge_diag_done[R] = true
              gui.printf("NAVBRIDGE room=%s comps=%d bestpair=(%.0f,%.0f,%.0f ring=%s mezz=%s)-(%.0f,%.0f,%.0f ring=%s mezz=%s) dz=%.0f %s (checked %d unique pairs)\n",
                tostring(R.id), ncomp, A.x, A.y, A.z, tostring(A.ring), tostring(A.mezz ~= nil),
                B.x, B.y, B.z, tostring(B.ring), tostring(B.mezz ~= nil),
                math.abs(A.z - B.z), why, total_pair_tests)
            end
          end
          break
        end
      end

      -- guard exhausted with components remaining (silent before)
      do
        local subset = {}
        for _, id in ipairs(rnodes) do subset[id] = true end
        local comp2 = components_of(subset)
        local sizes2 = {}
        for _, id in ipairs(rnodes) do sizes2[comp2[id]] = true end
        local n2 = 0
        for _ in pairs(sizes2) do n2 = n2 + 1 end
        if n2 > 1 then
          warn_rooms[R] = true
          if guard >= 16 and not bridge_diag_done[R] then
            nav_diag.frag = nav_diag.frag + 1
            bridge_diag_done[R] = true
            gui.printf("NAVBRIDGE room=%s comps=%d guard exhausted after %d linkage iterations\n",
              tostring(R.id), n2, guard)
          elseif not bridge_diag_done[R] then
            nav_diag.frag = nav_diag.frag + 1
            bridge_diag_done[R] = true
            gui.printf("NAVBRIDGE room=%s comps=%d no viable bridge after %d unique pair checks\n",
              tostring(R.id), n2, total_pair_tests)
          end
        end
      end
    end
  end
  end

  bridge_room_fragments()

  ----------------------------------------------------------------
  -- mezzanine upper floors (4TAK two-level rooms)
  --
  -- The mezzanine module registers the slab it built in LEVEL.mezzanines.
  -- Each upper slab seed gets its own node (kept out of nodes_by_room so
  -- reachability really has to go through the stairs), plus one node per
  -- staircase step.  The top step joins the upper ring and the bottom
  -- step joins the lower floor graph.
  ----------------------------------------------------------------

  if GAME.format == "4TAK" and Mezzanine_is_enabled() and LEVEL.mezzanines then
    for _, MEZ in ipairs(LEVEL.mezzanines) do
      local R = MEZ.room
      local A = MEZ.area
      local z = MEZ.floor_h

      local step   = ((LEVEL.map_W * LEVEL.map_H) <= 4096) and 32 or 64
      local margin = MEZZANINE.rail_thick + 16 + 8

      local grid = {}
      local ring = {}

      local ring_count = 0

      local function spot_ok(x, y)
        if MEZ.connector and not TAK4_STOREYS.clear(MEZ,x,y,16) then return false end
        if x < MEZ.x1 + margin or x > MEZ.x2 - margin then return false end
        if y < MEZ.y1 + margin or y > MEZ.y2 - margin then return false end

        if MEZ.open_x1 then
          if x > MEZ.open_x1 - margin and x < MEZ.open_x2 + margin and
             y > MEZ.open_y1 - margin and y < MEZ.open_y2 + margin then
            return false
          end
        end

        local head  = gui.trace_ray(x, y, z + 8, x, y, z + 56, "p")
        local floor = gui.trace_ray(x, y, z + 8, x, y, z - 24, "p")

        return (not head) and floor
      end

      -- upper floor nodes, radius 16
      for _, S in pairs(MEZ.seeds) do
        for gx = S.x1, S.x2 - 1, step do
          for gy = S.y1, S.y2 - 1, step do
            local x = gx + step / 2
            local y = gy + step / 2

            if spot_ok(x, y) then
              local id = add_node(x, y, z, R, A, 0,
                                  string.format("mz%d:%d,%d", MEZ.id, gx, gy), true)

              nodes[id].mezz = MEZ
              if MEZ.room_at then nodes[id].storey = MEZ.room_at(x,y) end
              nodes[id].ring = true

              mezz_nodes[id] = MEZ
              grid[gx .. "," .. gy] = id
              ring[id] = true
              ring_count = ring_count + 1
            end
          end
        end
      end

      -- corner nodes: the 64-grid + margin can miss slab/opening
      -- corners, splitting the ring at gallery opening corners
      local corner_pts = {
        { MEZ.x1 + margin, MEZ.y1 + margin }, { MEZ.x2 - margin, MEZ.y1 + margin },
        { MEZ.x1 + margin, MEZ.y2 - margin }, { MEZ.x2 - margin, MEZ.y2 - margin },
      }
      if MEZ.open_x1 then
        corner_pts[#corner_pts + 1] = { MEZ.open_x1 - margin, MEZ.open_y1 - margin }
        corner_pts[#corner_pts + 1] = { MEZ.open_x2 + margin, MEZ.open_y1 - margin }
        corner_pts[#corner_pts + 1] = { MEZ.open_x1 - margin, MEZ.open_y2 + margin }
        corner_pts[#corner_pts + 1] = { MEZ.open_x2 + margin, MEZ.open_y2 + margin }
      end
      for _, P in ipairs(corner_pts) do
        if spot_ok(P[1], P[2]) then
          local dup = false
          for id in pairs(ring) do
            local M = nodes[id]
            if (M.x - P[1]) ^ 2 + (M.y - P[2]) ^ 2 < 32 * 32 then dup = true ; break end
          end
          if not dup then
            local id = add_node(P[1], P[2], z, R, A, 0,
                                string.format("mz%d:corner%.0f,%.0f", MEZ.id, P[1], P[2]), true)
            nodes[id].mezz = MEZ
            if MEZ.room_at then nodes[id].storey = MEZ.room_at(P[1],P[2]) end
            nodes[id].ring = true
            mezz_nodes[id] = MEZ
            ring[id] = true
            ring_count = ring_count + 1
          end
        end
      end

      -- horizontal links across adjacent mezzanine seeds
      for _, S in pairs(MEZ.seeds) do
        for gx = S.x1, S.x2 - 1, step do
          for gy = S.y1, S.y2 - 1, step do
            local id = grid[gx .. "," .. gy]

            if id then
              local ex = grid[(gx + step) .. "," .. gy]
              local ey = grid[gx .. "," .. (gy + step)]

              if ex and (not MEZ.connector or link_ok(id,ex)) then add_link(id, ex, LINK_WALK, 0) end
              if ey and (not MEZ.connector or link_ok(id,ey)) then add_link(id, ey, LINK_WALK, 0) end
            end
          end
        end
      end

      -- the slab ring is one continuous walkway: join pieces the seed
      -- grid left apart (railing gaps, opening, failed spots)
      if ring_count > 1 then
        for _ = 1, ring_count do
          local comp, _, cid = components_of(ring)
          if cid <= 1 then break end

          local best_a, best_b, best_d

          for id1 in pairs(ring) do
            for id2 in pairs(ring) do
              if id1 < id2 and comp[id1] ~= comp[id2] then
                local N1, N2 = nodes[id1], nodes[id2]
                local d = (N1.x - N2.x) ^ 2 + (N1.y - N2.y) ^ 2

                if (not best_d or d < best_d) and link_ok(id1, id2) then
                  best_d, best_a, best_b = d, id1, id2
                end
              end
            end
          end

          if not best_a then
            gui.printf("NAV: mezzanine %s ring bridging stuck (%d components, %d ring nodes)\n",
              tostring(MEZ.name), cid, ring_count)
            break
          end

          add_link(best_a, best_b, LINK_WALK, 0)
        end
      end

      -- staircase step nodes
      for _,dir in ipairs(MEZ.stair_dirs) do
      local stair_nodes = {}
      local steps = MEZ.stair_steps or 0
      local tread = MEZZANINE.step_tread

      local edge, center

      if dir == 4 then edge, center = MEZ.x1, (MEZ.y1 + MEZ.y2) / 2
      elseif dir == 6 then edge, center = MEZ.x2, (MEZ.y1 + MEZ.y2) / 2
      elseif dir == 2 then edge, center = MEZ.y1, (MEZ.x1 + MEZ.x2) / 2
      else edge, center = MEZ.y2, (MEZ.x1 + MEZ.x2) / 2 end
      if MEZ.connector then center = MEZ.connector.center end

      for i = 1, steps do
        local d = (steps - i + 0.5) * tread
        local x, y

        if dir == 4 then x, y = edge - d, center
        elseif dir == 6 then x, y = edge + d, center
        elseif dir == 2 then x, y = center, edge - d
        else x, y = center, edge + d end

        local zz = MEZ.base_h + i * MEZZANINE.step_rise

        local id = add_node(x, y, zz, R, A, 0,
                            string.format("st%d:%d:%d", MEZ.id, dir, i), true)

        nodes[id].mezz = MEZ
        mezz_nodes[id] = MEZ
        stair_nodes[i] = id
      end

      for i = 1, steps - 1 do
        add_link(stair_nodes[i], stair_nodes[i + 1], LINK_WALK, 0)
      end

      -- top of the stairs joins the upper ring (nearest link that is
      -- actually walkable, not merely the nearest spot)
      if steps > 0 then
        local top = stair_nodes[steps]
        local N = nodes[top]

        local cands = {}

        for id in pairs(ring) do
          local M = nodes[id]
          table.insert(cands, { id = id, d2 = (M.x - N.x) ^ 2 + (M.y - N.y) ^ 2 })
        end

        table.sort(cands, function (P, Q) return P.d2 < Q.d2 end)

        local linked_top = false
        for _, C in ipairs(cands) do
          if (not MEZ.entry or nodes[C.id].storey == MEZ.entry) and link_ok(top, C.id) then
            add_link(top, C.id, LINK_WALK, 0)
            if MEZ.connector then MEZ.connector.top_node = C.id end
            linked_top = true
            break
          end
        end
        if not linked_top then
          nav_diag.topfail = nav_diag.topfail + 1
          gui.printf("NAV: mezzanine %s stair dir=%d top step at %.0f,%.0f,%.0f found no walkable ring link (%d candidates)\n",
            tostring(MEZ.name), dir, N.x, N.y, N.z, #cands)
        end
      end

      -- foot of the stairs joins the lower floor graph, preferring the
      -- room's main walkable component over a stranded island
      if steps > 0 then
        local bottom = stair_nodes[1]
        local N = nodes[bottom]

        local comp, comp_size = components_of()

        local candidates = {}

        for _, id in ipairs(nodes_by_room[R] or {}) do
          local M = nodes[id]
          local d2 = (M.x - N.x) ^ 2 + (M.y - N.y) ^ 2
          local dz = math.abs(M.z - N.z)

          if not M.mezz and d2 <= 320 * 320 and dz <= 48 then
            local c = comp[id] or 0

            table.insert(candidates,
              { id = id, d2 = d2, dz = dz, comp = c, size = comp_size[c] or 0 })
          end
        end

        table.sort(candidates, function (P, Q)
          if P.size ~= Q.size then return P.size > Q.size end
          if P.dz ~= Q.dz then return P.dz < Q.dz end
          return P.d2 < Q.d2
        end)

        local used_comp = {}
        local linked_bottom = false

        for _, C in ipairs(candidates) do
          if not used_comp[C.comp] and link_ok(bottom, C.id) then
            used_comp[C.comp] = true
            linked_bottom = true
            if MEZ.connector then MEZ.connector.bottom_node = C.id end
            add_link(bottom, C.id, link_type(C.dz), 0)


            if table.size(used_comp) >= 3 then break end
          end
        end

        if not linked_bottom then
          nav_diag.botfail = nav_diag.botfail + 1
          gui.printf("NAV: mezzanine %s stair dir=%d bottom step at %.0f,%.0f,%.0f found no walkable lower link (%d candidates)\n",
            tostring(MEZ.name), dir, N.x, N.y, N.z, #candidates)
        end
      end

      gui.printf("NAV: mezzanine %s: %d upper nodes, %d steps dir=%d\n",
        tostring(MEZ.name), ring_count, steps, dir)
      end
    end
  end

  -- mezzanine stair feet may have linked to island clusters;
  -- re-bridge room fragments now that stair nodes exist
  bridge_room_fragments()

  -- Reactive densification: only rooms that actually produced a
  -- bridging warning (still split after bridging) get dense
  -- re-probing of their problem seeds.  No assumptions elsewhere:
  -- un-warned rooms keep the cheap sparse graph as-is.
  do
    local dense_rooms, dense_seeds = 0, 0
    local comp_all = components_of()
    -- Hard budgets: a heavily fragmented giant map must not turn
    -- densification into minutes of probing (GUI freeze).  Access
    -- pads remain the fallback for whatever is left unreached.
    local dense_t0 = os.clock()
    local dense_spent = false

    for _, R in pairs(LEVEL.rooms) do
      if dense_spent then break end
      if warn_rooms[R] and not gui.abort() then
        local sizes = {}
        for _, id in ipairs(nodes_by_room[R] or {}) do
          sizes[comp_all[id]] = (sizes[comp_all[id]] or 0) + 1
        end
        local largest, ncomp = nil, 0
        for c, s in pairs(sizes) do
          ncomp = ncomp + 1
          if not largest or s > sizes[largest] then largest = c end
        end

        if ncomp > 1 then
          dense_rooms = dense_rooms + 1

          local seed_by_coord = {}
          for _, A2 in pairs(R.areas or {}) do
            for _, S in pairs(A2.seeds or {}) do
              seed_by_coord[S.sx .. "," .. S.sy] = {S, A2}
            end
          end

          local pseed = {}
          for key, e in pairs(seed_by_coord) do
            local S, A2 = e[1], e[2]
            if A2.floor_h and A2.mode ~= "void" and A2.mode ~= "scenic" then
              local ids = seed_nodes[S.sx] and seed_nodes[S.sx][S.sy]
              local problem = false
              if not ids then
                problem = true
              else
                for _, id in ipairs(ids) do
                  if comp_all[id] ~= largest and not nodes[id].ring then
                    problem = true; break
                  end
                end
              end
              if problem then pseed[key] = e end
            end
          end

          -- expand one seed in each direction (boundary bridging
          -- needs both sides probed dense)
          local expanded = {}
          for key, e in pairs(pseed) do
            expanded[key] = e
            local S = e[1]
            for _, d in ipairs({{1,0},{-1,0},{0,1},{0,-1}}) do
              local nk = (S.sx + d[1]) .. "," .. (S.sy + d[2])
              if seed_by_coord[nk] and not expanded[nk] then
                expanded[nk] = seed_by_coord[nk]
              end
            end
          end

          local new_ids = {}
          local new_seed_of = {}
          for key, e in pairs(expanded) do
            if gui.abort() then return end
            if dense_seeds >= 500 or (os.clock() - dense_t0) > 20 then
              dense_spent = true
              break
            end
            local S, A2 = e[1], e[2]
            local is_stair2 = A2.chunk and A2.chunk.kind == "stair"
            local zlo, zhi = A2.floor_h - 24, A2.floor_h + 40
            if A2.mode == "nature" or R.is_cave or R.is_outdoor then
              zlo, zhi = A2.floor_h - 160, A2.floor_h + 160
            end
            local ids = probe_seed(S, R, A2, seed_flags[key] or 0,
                                   is_stair2, zlo, zhi, true, true)
            if #ids > 0 then
              seed_nodes[S.sx] = seed_nodes[S.sx] or {}
              local existing = seed_nodes[S.sx][S.sy] or {}
              for _, id in ipairs(ids) do
                table.insert(existing, id)
                table.insert(new_ids, id)
                new_seed_of[id] = S
              end
              seed_nodes[S.sx][S.sy] = existing
              dense_seeds = dense_seeds + 1
            end
          end

          for _, nid in ipairs(new_ids) do
            if gui.abort() then return end
            if (os.clock() - dense_t0) > 35 then dense_spent = true ; break end
            local N = nodes[nid]
            local S = new_seed_of[nid]

            for _, d in ipairs({{1,0},{-1,0},{0,1},{0,-1},{1,1},{1,-1},{-1,1},{-1,-1},{2,0},{-2,0}}) do
              local row = seed_nodes[S.sx + d[1]]
              local others = row and row[S.sy + d[2]]
              if others then
                for _, oid in ipairs(others) do
                  if oid ~= nid and nodes[oid].room == R then
                    local dz = math.abs(N.z - nodes[oid].z)
                    local max_dz = MAX_STEP
                    if seed_is_stair[S.sx] and seed_is_stair[S.sx][S.sy] then
                      max_dz = MAX_STAIR_STEP
                    end
                    if dz <= max_dz then
                      if link_ok(nid, oid) then
                        add_link_once(nid, oid, link_type(dz), 0)
                      elseif dz <= 64 and N.area and nodes[oid].area
                      and N.area ~= nodes[oid].area then
                        local junc = Junction_lookup(LEVEL, N.area, nodes[oid].area)
                        if junc and ((junc.E1 and junc.E1.kind == "doorway")
                                     or (junc.E2 and junc.E2.kind == "doorway")) then
                          add_link_once(nid, oid, link_type(dz), 0)
                        end
                      end
                    end
                  end
                end
              end
            end

            for _, oid in ipairs(nearby(N.x, N.y)) do
              if oid ~= nid and nodes[oid].room == R and not nodes[oid].mezz then
                local O = nodes[oid]
                local dz = math.abs(N.z - O.z)
                local dist = math.sqrt((N.x - O.x) ^ 2 + (N.y - O.y) ^ 2)
                if dz <= 160 and dist <= max_dist
                and (needs_links(nid) or needs_links(oid))
                and link_ok(nid, oid) then
                  add_link_once(nid, oid, link_type(dz), 0)
                end
              end
            end
          end
        end
      end
    end

    if dense_rooms > 0 then
      LEVEL._tak4_dense_rooms = dense_rooms
      LEVEL._tak4_dense_seeds = dense_seeds
      gui.printf("NAV: reactive densify: %d warned room(s), %d seeds re-probed dense\n",
        dense_rooms, dense_seeds)
      bridge_room_fragments()
    end
  end

  if link_total + 2 * #shortcuts > LINK_BUDGET then
    table.sort(shortcuts, function(P,Q)
      if P.dist ~= Q.dist then return P.dist < Q.dist end
      if P.a ~= Q.a then return P.a < Q.a end
      return P.b < Q.b
    end)
  end
  for _, P in ipairs(shortcuts) do
    if link_total + 2 > LINK_BUDGET then break end
    add_link(P.a, P.b, P.kind, P.flags)
  end

  local num_nodes = 0
  for _ in pairs(nodes) do num_nodes = num_nodes + 1 end

  local num_links = 0
  for _, list in pairs(edges) do num_links = num_links + #list end
  num_links = num_links / 2

  gui.printf("NAV: %d nodes, %d links on %d unit grid\n", num_nodes, num_links, cell)

  ----------------------------------------------------------------
  -- reachability simulation (keys open doors)
  ----------------------------------------------------------------

  -- Reaching one corner of a room does not collect a key on another
  -- platform. Anchor progression at the planned goal chunks.
  local key_nodes, start_node, exit_node = {}
  for _, R in ipairs(LEVEL.rooms) do
    for _, G in ipairs(R.goals or {}) do
      local C = G.chunk
      if C and C.mx and C.my then
        local id = nearest_node(R, C.mx, C.my)
        if id and G.kind == "KEY" and G.item then
          key_nodes[id] = key_nodes[id] or {}
          table.insert(key_nodes[id], G.item)
        elseif G.kind == "START" and R == LEVEL.start_room then
          start_node = id
        elseif G.kind == "EXIT" and R == LEVEL.exit_room then
          exit_node = id
        end
      end
    end
  end

  local required = {}
  for _, C in ipairs(LEVEL.conns or {}) do
    for _, k in ipairs(door_keys_of(C)) do required[k] = true end
  end
  local have_key = {}

  local function flood_from_start(report, withheld)
    local inventory = withheld and {} or have_key
    local seen

    -- keys found during the flood open doors encountered earlier, so
    -- re-run until no new key turns up
    while true do
      local keys_before = table.size(inventory)

      seen = {}
      local queue = {}

      local start = start_node or (nodes_by_room[LEVEL.start_room] or {})[1]
      if start then
        seen[start] = true
        table.insert(queue, start)
      end

      local head = 1

      while head <= #queue do
        local id = queue[head]
        head = head + 1

        for _, E in ipairs(edges[id] or {}) do
          local pass = true

          for _, k in ipairs(E.door_keys or {}) do
            if not inventory[k] then pass = false; break end
          end

          if pass and not seen[E.to] then
            seen[E.to] = true
            table.insert(queue, E.to)
          end
        end
      end

      -- Finish the entire closed-gate flood before spending any new keys.
      if report then
        gui.printf("NAV progression: %d keys, %d nodes, exit goal %s\n", keys_before,
          #queue, not exit_node and "unmapped" or (seen[exit_node] and "reachable" or "blocked"))
      end
      for _, id in ipairs(queue) do
        for _, k in ipairs(key_nodes[id] or {}) do
          if report and not inventory[k] then
            gui.printf("NAV progression: found %s in %s\n",k,nodes[id].room.name)
          end
          if k ~= withheld then inventory[k] = true end
        end
      end
      if table.size(inventory) == keys_before then break end
    end

    return seen
  end

  local seen = flood_from_start(true)

  local reached_exit = false
  local reached_count = 0
  local reached_rooms = {}

  for id in pairs(seen) do
    reached_count = reached_count + 1

    local N = nodes[id]
    if N then
      if N.room then reached_rooms[N.room] = true end
      if id == exit_node or (not exit_node and N.room == LEVEL.exit_room) then reached_exit = true end
    end
  end

  local room_total, room_reached = 0, 0
  for _ in pairs(LEVEL.rooms) do room_total = room_total + 1 end
  for _ in pairs(reached_rooms) do room_reached = room_reached + 1 end

  -- Access fallback: connect unreached rooms with two-way teleporters.
  -- Rooms behind a locked frontier are left to the key/softlock report.
  local locked_frontier = {}
  for _, C in pairs(LEVEL.conns or {}) do
    if C.lock and C.R1 and C.R2 and (reached_rooms[C.R1] ~= reached_rooms[C.R2]) then
      local to = reached_rooms[C.R1] and C.R2 or C.R1
      locked_frontier[to] = true
    end
  end

  local fix_count = 0
  local repaired = {}

  -- Land one walk link away from the reverse pad. Spawning inside the
  -- reverse trigger would send a player straight back.
  local function landing(id)
    local N = nodes[id]
    if N.pad or N.mezz or not N.area or N.area.mode ~= "floor" then return end
    for _,E in ipairs(edges[id] or {}) do
      local M = nodes[E.to]
      if E.type == LINK_WALK and M.area == N.area and not M.pad and not M.mezz and M.z == N.z and
         (M.x-N.x)^2+(M.y-N.y)^2 >= 96^2 and link_ok(id,E.to) then
        return E.to
      end
    end
  end

  local function add_access_teleporter(a, b, n)
    local A, B = nodes[a], nodes[b]
    if not A or not B then return end

    local src = "tak4_fix_" .. n .. "_src"
    local dst = "tak4_fix_" .. n .. "_dst"

    local function pad(id,dest,reverse,target)
      local N,arrival = nodes[id],nodes[dest]
      N.pad,arrival.pad = true,true
      -- Holding forward across the teleport should lead off the landing,
      -- not straight into the return pad.
      local dx,dy = arrival.x-reverse.x,arrival.y-reverse.y
      for _,E in ipairs(edges[dest] or {}) do
        local M = nodes[E.to]
        if M ~= reverse and M.area == arrival.area and E.type == LINK_WALK and
           (M.x-arrival.x)*dx + (M.y-arrival.y)*dy >= 0 then
          dx,dy = M.x-arrival.x,M.y-arrival.y
          break
        end
      end
      raw_add_entity({id="misc_teleporter",x=N.x,y=N.y,z=N.z+24,target=target})
      raw_add_entity({id="misc_teleporter_dest",x=arrival.x,y=arrival.y,
                      z=arrival.z+24,targetname=target,angle=geom.calc_angle(dx,dy)})
      gui.nav_add_link(id,dest,LINK_TELEPORT,0)
      edges[id] = edges[id] or {}
      table.insert(edges[id],{to=dest,type=LINK_TELEPORT})
    end
    local from_a,from_b = landing(b),landing(a)
    pad(a,from_a,B,dst)
    pad(b,from_b,A,src)
  end

  local direct_seen = seen
  for _, R in ipairs(LEVEL.rooms) do
    if not reached_rooms[R] and not locked_frontier[R] then
      local first

      -- Prefer the largest connected floor, away from the stairs.
      local comp,sizes = components_of()
      for _,id in ipairs(nodes_by_room[R] or {}) do
        if landing(id) and (not first or sizes[comp[id]] > sizes[comp[first]]) then
          first = id
        end
      end

      if first then
        local N = nodes[first]
        local best, best_d

        for id in pairs(seen) do
          local M = nodes[id]
          -- A repair link must never skip a quest boundary or secret gate.
          if not M.room or M.room.quest ~= R.quest or R.is_secret or M.room.is_secret or
             not landing(id) then goto skip end
          local d = (M.x - N.x) ^ 2 + (M.y - N.y) ^ 2
          if not best_d or d < best_d then best_d = d; best = id end
          ::skip::
        end

        if best then
          fix_count = fix_count + 1
          add_access_teleporter(best, first, fix_count)
          table.insert(repaired, tostring(R.name))

          gui.printf("NAV: added access teleporter to %s\n", tostring(R.name))
          -- One landing can reconnect a whole branch, including keys.
          -- Recheck before adding another pair to a now reachable room.
          seen = flood_from_start(false)
          for id in pairs(seen) do
            local room = nodes[id].room
            if room then reached_rooms[room] = true end
          end
        end
      end
    end
  end

  -- mezzanine islands: upper floors whose stair foot linked only
  -- to a lower-floor island (terrain fragmentation) get their own
  -- access pad to the foot's component
  if next(mezz_nodes) then
    local seen2 = flood_from_start(false)
    for _, MEZ in ipairs(LEVEL.mezzanines or {}) do
      local any_unreached = false
      for id, M in pairs(mezz_nodes) do
        if M == MEZ and not seen2[id] then any_unreached = true ; break end
      end

      if any_unreached then
        -- destination: lower node linked from the lowest stair node
        local foot, dest
        for id, M in pairs(mezz_nodes) do
          if M == MEZ and not nodes[id].ring then
            if not foot or nodes[id].z < nodes[foot].z then foot = id end
          end
        end
        if foot then
          -- BFS over the foot's component for a node with a landing
          local bfs_seen = { [foot] = true }
          local queue = { foot }
          local head = 1
          while head <= #queue and not dest do
            local id = queue[head]; head = head + 1
            for _, E in ipairs(edges[id] or {}) do
              if not bfs_seen[E.to] then
                bfs_seen[E.to] = true
                if not nodes[E.to].mezz and landing(E.to) then dest = E.to ; break end
                table.insert(queue, E.to)
              end
            end
          end
        end

        if dest then
          local N = nodes[dest]
          local best, best_d
          for id in pairs(seen2) do
            local M = nodes[id]
            if M.room and M.room.quest == N.room.quest and not M.mezz
            and not N.room.is_secret and not M.room.is_secret
            and landing(id) then
              local d = (M.x - N.x) ^ 2 + (M.y - N.y) ^ 2
              if not best_d or d < best_d then best_d = d; best = id end
            end
          end

          if best then
            fix_count = fix_count + 1
            add_access_teleporter(best, dest, fix_count)
            table.insert(repaired, tostring(MEZ.name))
            gui.printf("NAV: added access teleporter to %s island\n", tostring(MEZ.name))
            seen2 = flood_from_start(false)
          end
        end
      end
    end
  end

  gui.nav_finish()
  if fix_count > 0 then
    have_key = {}
    seen = flood_from_start(true)
    reached_count, reached_rooms = table.size(seen), {}
    for id in pairs(seen) do
      local R = nodes[id].room
      if R then reached_rooms[R] = true end
    end
    room_reached = table.size(reached_rooms)
    reached_exit = (exit_node and seen[exit_node]) or (not exit_node and reached_rooms[LEVEL.exit_room])
  end
  if LEVEL.exit_room and not reached_exit then
    gui.printf("NAV REACHABILITY WARNING: exit room %s not reached (%d/%d nodes, %d/%d rooms)\n",
      tostring(LEVEL.exit_room.name), reached_count, num_nodes, room_reached, room_total)

    -- which door keys are still blocking?
    local blocked = {}
    for _, list in pairs(edges) do
      for _, E in ipairs(list) do
        for _, k in ipairs(E.door_keys or {}) do
          if not have_key[k] then
            blocked[k] = (blocked[k] or 0) + 1
          end
        end
      end
    end

    for k, n in pairs(blocked) do
      gui.printf("  blocked door key: %s (%d links)\n", tostring(k), math.floor(n / 2))
    end

    -- rooms just past the reached frontier
    local frontier = {}
    for _, C in pairs(LEVEL.conns or {}) do
      if C.R1 and C.R2 and (reached_rooms[C.R1] ~= reached_rooms[C.R2]) then
        local to = reached_rooms[C.R1] and C.R2 or C.R1
        table.insert(frontier, tostring(to.name) .. (C.lock and " [locked]" or ""))
      end
    end

    if #frontier > 0 then
      gui.printf("  frontier: %s\n", table.concat(frontier, ", ", 1, math.min(#frontier, 8)))
    end
  else
    gui.printf("NAV REACHABILITY: exit reachable (%d/%d nodes, %d/%d rooms)\n",
      reached_count, num_nodes, room_reached, room_total)
  end

  -- Verify the final route with each lock's key withheld independently.
  -- Checking only the initial flood misses shortcuts that need another key.
  local issues, key_list = {}, {}
  -- Probe the two standing lanes after all geometry has been emitted.
  -- Keep the static completion test independent of the callable platform.
  local F = LEVEL.freight
  if F then
    local vertical = F.dir == 4 or F.dir == 6
    local rcx = F.rect and (F.rect.x1 + F.rect.x2) / 2 or F.shaft.x1 + 64
    local rcy = F.rect and (F.rect.y1 + F.rect.y2) / 2 or F.shaft.y1 + 64
    local rtop = F.floors and (F.floors[#F.floors] + 56) or (F.base + 320)
    local blocked = 0
    for _,u in ipairs({-32,0,32}) do
      for _,v in ipairs({-24,0,24}) do
        local x = rcx + (vertical and u or v)
        local y = rcy + (vertical and v or u)
        if gui.trace_ray(x,y,F.base+20,x,y,rtop-16,"p") then blocked = blocked+1 end
      end
    end
    if blocked > 0 then table.insert(issues, "freight shaft obstructed at "..blocked.." samples") end
  end
  if LEVEL.tak4_quest_reachable == false then table.insert(issues, "quest graph blocks exit") end
  if not start_node then table.insert(issues, "unmapped start") end
  if not exit_node then table.insert(issues, "unmapped exit")
  elseif not reached_exit then table.insert(issues, "exit unreachable") end
  for k in pairs(required) do table.insert(key_list, k) end
  table.sort(key_list)
  for _, k in ipairs(key_list) do
    gui.property("tak4_check_lock_" .. k, k)
    if not have_key[k] then table.insert(issues, "unreachable key " .. k) end
    if reached_exit and exit_node and flood_from_start(false, k)[exit_node] then
      table.insert(issues, "exit reachable without " .. k)
    end
  end

  local upper = ""
  if LEVEL.storeys then
    for _,room in ipairs(LEVEL.storeys.rooms) do
      local total, reached, direct = 0,0,0
      for id in pairs(mezz_nodes) do
        if nodes[id].storey == room then
          total = total+1
          if seen[id] then reached = reached+1 end
          if direct_seen[id] then direct = direct+1 end
        end
      end
      gui.printf("NAV: %s reachable %d/%d direct, %d/%d final, entities=%d\n",
        room.name,direct,total,reached,total,room.entities or 0)
      if total == 0 or reached < total then
        table.insert(issues,"inaccessible "..room.name)
      end
    end
    for _,edge in ipairs(LEVEL.storeys.links) do
      if edge.kind == "stair" and not (edge.top_node and edge.bottom_node) then
        table.insert(issues,"disconnected stair to "..edge.to.name)
      elseif edge.kind == "door" then
        local connected = false
        for id in pairs(mezz_nodes) do
          if nodes[id].storey == edge.from then
            for _,link in ipairs(edges[id] or {}) do
              if nodes[link.to].storey == edge.to then connected = true ; break end
            end
          end
          if connected then break end
        end
        if not connected then table.insert(issues,"disconnected door to "..edge.to.name) end
      end
    end
  end
  -- second pass now that the access teleporters exist in the graph,
  -- used to prove the mezzanine upper floors can be reached from start
  if next(mezz_nodes) then
    local final_seen = seen

    local total, direct, final = 0, 0, 0

    for id in pairs(mezz_nodes) do
      total = total + 1
      if direct_seen[id] then direct = direct + 1 end
      if final_seen[id] then final = final + 1 end
    end

    if final > direct then
      gui.printf("NAV: mezzanine upper nodes reachable from start: %d/%d direct, %d/%d after access fixes\n",
        direct, total, final, total)
    else
      gui.printf("NAV: mezzanine upper nodes reachable from start: %d/%d\n",
        final, total)
    end

    for _, MEZ in ipairs(LEVEL.mezzanines or {}) do
      local t, r = 0, 0

      for id, M in pairs(mezz_nodes) do
        if M == MEZ then
          t = t + 1
          if final_seen[id] then r = r + 1 end
        end
      end

      gui.printf("NAV:   %s reachable %d/%d\n", tostring(MEZ.name), r, t)
    end

    upper = string.format(", upper %d/%d", final, total)
    if final < total then
      table.insert(issues, string.format("%d unreachable upper nodes", total - final))
      gui.printf("NAV: WARNING: %d mezzanine upper nodes unreachable\n", total - final)
    end
  end
  -- clearance/bridging audit diagnostics (only emitted on problems)
  do
    local allcomp = components_of()
    local roomcomps = {}
    for id, N in pairs(nodes) do
      if N.room then
        roomcomps[N.room] = roomcomps[N.room] or {}
        roomcomps[N.room][allcomp[id]] = true
      end
    end
    local fragrooms = 0
    for _, set in pairs(roomcomps) do
      local n = 0
      for _ in pairs(set) do n = n + 1 end
      if n > 1 then fragrooms = fragrooms + 1 end
    end
    local nlinks = 0
    for _, lst in pairs(edges) do nlinks = nlinks + #lst end
    if fragrooms > 0 or nav_diag.topfail > 0 or nav_diag.botfail > 0
    or nav_diag.frag > 0 or (LEVEL._tak4_low_count or 0) > 0
    or (LEVEL._tak4_dense_rooms or 0) > 0
    or num_nodes > 8000 or nlinks > 20000 then
      LEVEL._tak4_navdiag = string.format(
        " | navdiag fragrooms=%d fragfail=%d mezz_topfail=%d mezz_botfail=%d lowfabs=%d dense=%d/%d nodes=%d links=%d",
        fragrooms, nav_diag.frag, nav_diag.topfail, nav_diag.botfail,
        LEVEL._tak4_low_count or 0, LEVEL._tak4_dense_rooms or 0,
        LEVEL._tak4_dense_seeds or 0, num_nodes, nlinks)
    end
  end

  local result = not exit_node and "unmapped" or (reached_exit and "reachable" or "blocked")
  ArcTAK4_quality(LEVEL,{rooms=room_reached/math.max(1,room_total),
    nodes=reached_count/math.max(1,num_nodes), repairs=fix_count,issues=#issues,
    complete=start_node and exit_node and reached_exit and LEVEL.tak4_quest_reachable ~= false})
  gui.property("tak4_check_summary", string.format(
    "exit %s, nodes %d/%d, rooms %d/%d%s, lock keys [%s], access pairs %d%s%s",
    result, reached_count, num_nodes, room_reached, room_total, upper, table.concat(key_list, ", "), fix_count, LEVEL._tak4_navdiag or "", LEVEL._tak4_sky_diag or ""))
  -- signal Level_build_it to reroll layouts whose exit node ended
  -- up in a disconnected nav component (terrain fragmentation)
  if exit_node and not reached_exit then LEVEL.tak4_nav_exit_isolated = true end
  if #issues > 0 then gui.property("tak4_check_issue", table.concat(issues, "; ")) end
  if #repaired > 0 then gui.property("tak4_check_repairs", table.concat(repaired, ", ")) end
end
