// Generate additional 4TAK prefab fabs (box-component .map files + .lua
// defs) in the style of the existing hand-made library.  See genfabs.py
// design notes in commit history; this is the Node port of that script.
const fs = require('fs')
const path = require('path')
const ROOT = 'C:\\Users\\PC\\Documents\\4TAK Obsidian\\4TAK-Obsidian\\games\\4TAK\\fabs'

function faces(x, y, z, X, Y, Z, tex) {
  const a = [x, y, z], b = [X, y, z], c = [x, Y, z], d = [X, Y, z]
  const e = [x, y, Z], f = [X, y, Z], g = [x, Y, Z]
  const spec = [[e, g, f, 2], [a, b, c, 2], [a, e, b, 1], [c, d, g, 1], [a, c, e, 0], [b, f, d, 0]]
  const F = p => `( ${p[0]} ${p[1]} ${p[2]} )`
  return spec.map(([p0, p1, p2, axis]) => {
    let u, v, du, dv
    if (axis === 0) { u = '0 1 0'; v = '0 0 -1'; du = 16 - (y + Y) / 2; dv = 16 + (z + Z) / 2 }
    else if (axis === 1) { u = '1 0 0'; v = '0 -1 0'; du = 16 - (x + X) / 2; dv = 16 + (z + Z) / 2 }
    else { u = '1 0 0'; v = '0 0 -1'; du = 16 - (x + X) / 2; dv = 16 + (y + Y) / 2 }
    const duS = Number.isInteger(du) ? String(du) : du.toFixed(1)
    const dvS = Number.isInteger(dv) ? String(dv) : dv.toFixed(1)
    return `${F(p0)} ${F(p1)} ${F(p2)} ${tex} [ ${u} ${duS} ] [ ${v} ${dvS} ] 0 1 1`
  })
}

function brush(boxes, keys) {
  const lines = ['{']
  if (keys) for (const [k, v] of keys) lines.push(`"${k}" "${v}"`)
  for (const bx of boxes) {
    lines.push('// brush', '{', ...faces(...bx), '}')
  }
  lines.push('}')
  return lines.join('\n')
}

function ent(classname, keys = [], boxes = [], origin = null) {
  return { cls: classname, keys, boxes, origin }
}

function renderEnt(e, dx, dy) {
  const ks = [['classname', e.cls], ...e.keys]
  if (e.origin) ks.push(['origin', `${e.origin[0] + dx} ${e.origin[1] + dy} ${e.origin[2]}`])
  const shifted = e.boxes.map(([x, y, z, X, Y, Z, t]) => [x + dx, y + dy, z, X + dx, Y + dy, Z, t])
  return brush(shifted, ks)
}

function light(x, y, z, v = 180) { return ent('light', [['light', String(v)]], [], [x, y, z]) }
function lightEnt(cx = 64, cy = 64, z = 96, v = 180) { return light(cx, cy, z, v) }

function writeFab(cat, name, worldBoxes, extras) {
  const d = path.join(ROOT, cat)
  fs.mkdirSync(d, { recursive: true })
  // Normalize so the fitted-prefab origin check passes: bbox min at 0
  let minx = Infinity, miny = Infinity
  const scan = b => { minx = Math.min(minx, b[0], b[3]); miny = Math.min(miny, b[1], b[4]) }
  worldBoxes.forEach(scan)
  for (const e of extras) e.boxes.forEach(scan)
  if (!isFinite(minx)) { minx = 0; miny = 0 }
  const dx = -minx, dy = -miny
  let text = '{\n"classname" "worldspawn"\n"mapversion" "220"\n'
  for (const [x, y, z, X, Y, Z, t] of worldBoxes)
    text += '// brush\n{\n' + faces(x + dx, y + dy, z, X + dx, Y + dy, Z, t).join('\n') + '\n}\n'
  text += '}\n'
  for (const e of extras) text += renderEnt(e, dx, dy) + '\n'
  fs.writeFileSync(path.join(d, `4TAK_${name}.map`), text)
}

function writeLua(cat, name, text) {
  const d = path.join(ROOT, cat)
  fs.mkdirSync(d, { recursive: true })
  fs.writeFileSync(path.join(d, `4TAK_${name}.lua`), text)
}

function luaDef(name, fields) {
  return `PREFABS.${name} =\n{\n${fields.map(f => '  ' + f).join('\n')}\n}\n`
}
const fFile = (cat, name) => `file   = "${cat}/4TAK_${name}.map",`

const FLOOR = 'e1u1/floor3_1', FLOOR3 = 'e1u1/floor3_3', CEIL = 'e1u1/ceil1_1'
const METAL = 'e1u1/metal1_1', METAL4 = 'e1u1/metal1_4', METAL21 = 'e1u1/metal2_1'
const SUP = 'e1u1/support1_1', SUP3 = 'e1u1/support1_3', GRATE = 'e1u1/grate1_4'
const GRATE1 = 'e1u1/grate1_1', WIN = 'e1u1/window1', HAZ = 'e1u1/yellow1_2'
const FLAT = 'e1u1/flat1_2', ALARM = 'e1u1/alarm1', BASLT = 'e1u1/baselt_2'
const COMP = 'e1u1/comp1_1', PIPE = 'e1u1/pipe1_2'
const LBUTT = 'e1u1/lbutt5_3', DARK = 'e3u1/darkmet1_1', DARK2 = 'e3u1/darkmet1_2'
const COMP7 = 'e2u1/comp7_1', COMPU = 'e2u1/compu1_2', BASIC = 'e2u1/basic1_8'
const CRUSH = 'e2u1/crush1_1', BOX1 = 'e1u1/box1_1', BOX3 = 'e1u1/box3_1'
const TRIGGER_TEX = 'e1u1/trigger'

const slabFloor = (w = 128, d = 128, tex = FLOOR) => [0, 0, -16, w, d, 0, tex]
const slabCeil = (w = 128, d = 128, z = 128, tex = CEIL) => [0, 0, z, w, d, z + 16, tex]
const title = s => s.split('_').map(p => p ? p[0].toUpperCase() + p.slice(1) : p).join('_')
  .replace(/([0-9])([a-z])/g, '$1$2')

// ---------------------------------------------------------------- doors
function edgeFrame(openW, openH, o = {}) {
  const { ceilZ = 128, jambTex = METAL, lintelTex = METAL, depth = 32, sillZ = null,
          glassTex = null, panelTex = null, panel2 = false, bars = 0, centerPost = false,
          width = 128 } = o
  const W = width
  const j = (W - openW) / 2
  const boxes = [slabFloor(W, depth), slabCeil(W, depth, ceilZ)]
  boxes.push([0, 0, 0, j, depth, ceilZ, jambTex])
  boxes.push([W - j, 0, 0, W, depth, ceilZ, jambTex])
  if (openH < ceilZ) boxes.push([j, 0, openH, W - j, depth, ceilZ, lintelTex])
  if (sillZ !== null) boxes.push([j, 0, 0, W - j, depth, sillZ, jambTex])
  const ents = []
  if (glassTex) boxes.push([j, 12, sillZ || 0, W - j, 20, openH, glassTex])
  if (centerPost) boxes.push([W / 2 - 4, 0, 0, W / 2 + 4, depth, openH, jambTex])
  if (bars && !panelTex) {
    for (let i = 0; i < bars; i++) {
      const bx = bars > 1 ? j + 12 + i * Math.floor((openW - 24) / (bars - 1)) : j + 12
      boxes.push([bx, depth - 6, 0, bx + 6, depth, openH, SUP])
    }
  }
  if (panelTex) {
    const doorEnt = pb => ent('func_door', [['angle', '0'], ['speed', '200'], ['wait', '-1']], pb)
    if (panel2) {
      for (const [px0, px1] of [[j, W / 2 - 4], [W / 2 + 4, W - j]]) {
        const pb = [[px0, 8, 0, px1, 24, openH, panelTex]]
        if (bars) for (let i = 0; i < bars; i++) pb.push([px0 + 8 + i * 10, 4, 0, px0 + 13 + i * 10, 8, openH, SUP])
        ents.push(doorEnt(pb))
      }
    } else {
      const pb = [[j, 8, 0, W - j, 24, openH, panelTex]]
      if (bars) for (let i = 0; i < bars; i++) {
        const bx = bars > 1 ? j + 10 + i * Math.floor((openW - 20) / (bars - 1)) : j + 10
        pb.push([bx, 4, 0, bx + 5, 8, openH, SUP])
      }
      ents.push(doorEnt(pb))
    }
  }
  return [boxes, ents]
}

function doorFab(name, openW, openH, o = {}) {
  const { keyed = true, colors = false } = o
  const [boxes, dents] = edgeFrame(openW, openH, { panelTex: METAL, ...o })
  writeFab('door', name, boxes, [...dents, lightEnt((o.width || 128) / 2, 16, (o.ceilZ || 128) - 18)])
  const T = title(name).replace(/^Door_/, '')
  let lua = `--\n-- 4TAK ${name.replace(/_/g, ' ')} door (generated component)\n--\n\n`
  lua += luaDef('TAK4_Door_' + T, [fFile('door', name), '',
    'prob   = 400,', '', 'where  = "edge",', 'kind   = "door",', '',
    'door_action = "S1_OpenDoor",', '', `seed_w = ${o.seedW || 1},`, '', 'deep = 16,', 'over = 16,',
    'x_fit  = "stretch",', '', 'bound_z1 = 0,', `bound_z2 = ${o.ceilZ || 128},`])
  if (keyed) lua += `
PREFABS.TAK4_Door_${T}_keyed =
{
  template = "TAK4_Door_${T}",
  key =
  {
    barred = 1, secret = 1,
    sw_metal = 1, sw_red = 1, sw_blue = 1,
  },
}
`
  if (colors) for (const [cn, key, dkey] of [['Red', 'k_red', 'key_red_key'], ['Blue', 'k_blue', 'key_blue_key'], ['Yellow', 'k_yellow', 'key_yellow_key']]) {
    lua += `
PREFABS.TAK4_Door_${T}_${cn} =
{
  template = "TAK4_Door_${T}",
  key = "${key}",
  door_key = "${dkey}",
}
`
  }
  writeLua('door', name, lua)
}

// 192x128 minimum clearance: all door fabs are 256 wide (2 seeds)
// with a 192 opening, 128 high, ceiling plane at 144 (192 pitch).
const DOOR192 = { width: 256, seedW: 2, ceilZ: 144 }
doorFab('door_1', 192, 128, { ...DOOR192, colors: true })
doorFab('wide', 192, 128, { ...DOOR192, colors: true })
doorFab('medium', 192, 128, { ...DOOR192, colors: true })
doorFab('tall', 192, 144, { ...DOOR192, ceilZ: 160, colors: true })
doorFab('low', 192, 128, { ...DOOR192 })
doorFab('narrow', 192, 128, { ...DOOR192 })
doorFab('double', 192, 128, { ...DOOR192, panelTex: METAL, panel2: true, colors: true })
doorFab('hazard', 192, 128, { ...DOOR192, panelTex: HAZ, lintelTex: HAZ, colors: true })
doorFab('grate', 192, 128, { ...DOOR192, panelTex: GRATE })
doorFab('barred', 192, 128, { ...DOOR192, panelTex: METAL, bars: 4 })
doorFab('secret', 192, 128, { ...DOOR192, panelTex: METAL21, jambTex: METAL21, lintelTex: METAL21 })

// ---------------------------------------------------------------- arch
function archFab(name, openW, openH, o = {}) {
  const { ceilZ = 128, stepped = false, center = false, width = 128, seedW = 1 } = o
  let [boxes] = edgeFrame(openW, openH, { ceilZ, centerPost: center, width })
  if (stepped) {
    const j = (width - openW) / 2
    boxes = boxes.filter(b => !(b[2] === openH && b[5] === ceilZ))
    boxes.push([j, 0, openH, j + 32, 32, ceilZ, METAL])
    boxes.push([width - j - 32, 0, openH, width - j, 32, ceilZ, METAL])
    boxes.push([j + 32, 0, openH + 16, width - j - 32, 32, ceilZ, METAL])
  }
  writeFab('door', name, boxes, [lightEnt(width / 2, 16, ceilZ - 18)])
  let lua = `--\n-- 4TAK ${name.replace(/_/g, ' ')} arch (generated component)\n--\n\n`
  lua += luaDef('TAK4_Arch_' + title(name).replace(/^Arch_/, ''), [fFile('door', name), '',
    'prob   = 400,', '', 'where  = "edge",', 'kind   = "arch",', '',
    `seed_w = ${seedW},`, '', 'deep = 16,', 'over = 16,', '',
    'x_fit  = "stretch",', '', 'bound_z1 = 0,', `bound_z2 = ${ceilZ},`])
  writeLua('door', name, lua)
}
archFab('arch_1', 192, 128, { width: 256, seedW: 2, ceilZ: 144 })
archFab('widearch', 192, 128, { width: 256, seedW: 2, ceilZ: 144 })
archFab('tallarch', 192, 144, { width: 256, seedW: 2, ceilZ: 160 })
archFab('steppedarch', 192, 128, { width: 256, seedW: 2, ceilZ: 144, stepped: true })
archFab('postarch', 192, 128, { width: 256, seedW: 2, ceilZ: 144, center: true })

// ---------------------------------------------------------------- windows
function windowFab(name, glassW, z0, z1, o = {}) {
  const { ceilZ = 128, bars = 0, glassTex = WIN, mullion = false, depth = 32 } = o
  const j = (128 - glassW) / 2
  const boxes = [slabFloor(128, depth), slabCeil(128, depth, ceilZ)]
  boxes.push([0, 0, 0, j, depth, ceilZ, METAL])
  boxes.push([128 - j, 0, 0, 128, depth, ceilZ, METAL])
  if (z1 < ceilZ) boxes.push([j, 0, z1, 128 - j, depth, ceilZ, METAL])
  if (z0 > 0) boxes.push([j, 0, 0, 128 - j, depth, z0, METAL])
  boxes.push([j, 12, z0, 128 - j, 20, z1, glassTex])
  if (mullion) boxes.push([60, 12, z0, 68, 20, z1, SUP])
  for (let i = 0; i < bars; i++) {
    const bx = bars > 1 ? j + 10 + i * Math.floor((glassW - 20) / (bars - 1)) : j + 10
    boxes.push([bx, 20, z0, bx + 5, 26, z1, SUP])
  }
  writeFab('window', name, boxes, [lightEnt(64, 16, ceilZ - 18)])
  let lua = `--\n-- 4TAK ${name.replace(/_/g, ' ')} window (generated component)\n--\n\n`
  lua += luaDef('TAK4_Window_' + title(name), [fFile('window', name), '',
    'prob   = 400,', '', 'where  = "edge",', 'kind   = "window",', '',
    'shape  = "any",', 'group  = "any",', 'key    = "any",', '',
    'seed_w = 1,', '', 'deep = 16,', 'over = 16,', '',
    'x_fit  = "stretch",', '', 'bound_z1 = 0,', `bound_z2 = ${ceilZ},`])
  writeLua('window', name, lua)
}
windowFab('wide', 112, 32, 96)
windowFab('tallglass', 64, 16, 128, { ceilZ: 144 })
windowFab('slit', 112, 52, 76)
windowFab('barredwide', 96, 32, 96, { bars: 4 })
windowFab('gratepanel', 96, 32, 96, { glassTex: GRATE1 })
windowFab('bay', 96, 32, 96, { depth: 48 })
windowFab('low', 112, 8, 64)
windowFab('pair', 112, 32, 96, { mullion: true })

// ---------------------------------------------------------------- wall inserts
function wallInsert(name, featureBoxes, o = {}) {
  const boxes = [[0, 0, 0, 128, 16, 128, o.backing || METAL21], ...featureBoxes]
  const extras = o.lightAt ? [light(o.lightAt[0], o.lightAt[1], o.lightAt[2], 160)] : []
  writeFab('wall', name, boxes, extras)
  let lua = `--\n-- 4TAK ${name.replace(/_/g, ' ')} wall insert (generated component)\n--\n\n`
  lua += luaDef('TAK4_Wall_' + title(name), [fFile('wall', name), '',
    'prob   = 300,', '', 'where  = "seeds",', 'shape  = "any",', 'key    = "any",', '',
    'group  = "BASE",', '', 'x_fit  = "stretch",', '', 'bound_z1 = 0,'])
  writeLua('wall', name, lua)
}
const R = (n, fn) => Array.from({ length: n }, (_, i) => fn(i))

wallInsert('vent', [[24, 16, 48, 104, 22, 96, CEIL], ...R(3, i => [24, 22, 56 + i * 12, 104, 26, 60 + i * 12, SUP])])
wallInsert('pipes_h', [[0, 18, 36, 128, 26, 44, PIPE], [0, 18, 88, 128, 26, 96, PIPE],
                       [24, 18, 36, 32, 26, 96, PIPE], [96, 18, 36, 104, 26, 96, PIPE]])
wallInsert('pipes_v', [[24, 18, 0, 32, 26, 128, PIPE], [96, 18, 0, 104, 26, 128, PIPE],
                       [24, 18, 60, 104, 26, 68, PIPE]])
wallInsert('conduit', [[0, 18, 56, 128, 28, 72, METAL4], [56, 18, 48, 72, 28, 80, SUP]])
wallInsert('console', [[8, 16, 16, 120, 28, 64, METAL21],
                       ...R(3, i => [16 + i * 36, 24, 68, 44 + i * 36, 30, 104, COMPU])])
wallInsert('hazard', [[0, 16, 0, 128, 20, 32, HAZ], [0, 16, 96, 128, 20, 104, HAZ]])
wallInsert('lightstrip', [[8, 16, 100, 120, 20, 112, BASIC]], { lightAt: [64, 40, 100] })
wallInsert('monitor', [[16, 16, 24, 112, 22, 104, SUP], [24, 22, 32, 104, 24, 96, COMP]])
wallInsert('bulkhead', [[24, 16, 8, 104, 18, 120, CEIL], [16, 16, 0, 24, 20, 128, SUP],
                        [104, 16, 0, 112, 20, 128, SUP], [16, 16, 120, 112, 20, 128, SUP]])
wallInsert('ribbed', R(4, i => [8 + i * 32, 16, 0, 20 + i * 32, 24, 128, SUP]))
wallInsert('tiled', [[16, 16, 64, 64, 20, 112, FLOOR3], [64, 16, 64, 112, 20, 112, METAL4],
                     [16, 16, 16, 64, 20, 64, METAL4], [64, 16, 16, 112, 20, 64, FLOOR3]])
wallInsert('shutter', R(6, i => [16, 16, 16 + i * 16, 112, 24, 28 + i * 16, SUP3]))
wallInsert('sign', [[24, 16, 40, 104, 22, 96, ALARM], [24, 16, 100, 104, 22, 108, BASLT]],
           { lightAt: [64, 40, 104] })
wallInsert('fan', [[24, 16, 24, 104, 24, 104, METAL4], [60, 24, 32, 68, 32, 96, SUP],
                   [32, 24, 60, 96, 32, 68, SUP]])
wallInsert('tank', [[40, 16, 0, 88, 32, 96, METAL4], [36, 16, 96, 92, 32, 104, SUP],
                    [58, 16, 104, 70, 32, 120, PIPE]])
wallInsert('cables', [...R(3, i => [32 + i * 24, 16, 0, 40 + i * 24, 24, 128, DARK2]),
                      [24, 16, 60, 96, 26, 68, SUP]])
wallInsert('lockers', [...R(3, i => [8 + i * 40, 16, 8, 40 + i * 40, 22, 120, METAL4]),
                       ...R(3, i => [36 + i * 40, 22, 60, 40 + i * 40, 26, 64, SUP])])
wallInsert('grate', [[16, 16, 16, 112, 20, 112, GRATE], [8, 16, 8, 120, 22, 128, SUP]])
wallInsert('ladder', [[32, 16, 0, 40, 24, 128, SUP], [88, 16, 0, 96, 24, 128, SUP],
                      ...R(7, i => [32, 16, 12 + i * 16, 96, 24, 18 + i * 16, SUP])])
wallInsert('fusebox', [[40, 16, 40, 88, 26, 104, METAL4], [48, 26, 84, 80, 30, 96, HAZ],
                       [48, 26, 52, 80, 30, 64, ALARM]])
wallInsert('gauges', [[16, 16, 48, 112, 24, 104, METAL21],
                      ...R(3, i => [28 + i * 32, 24, 64, 52 + i * 32, 30, 88, BASLT])])
wallInsert('hosereel', [[40, 16, 32, 88, 28, 80, SUP], [48, 28, 40, 80, 34, 72, HAZ],
                        [56, 28, 80, 72, 34, 104, HAZ]])
wallInsert('extinguisher', [[52, 16, 24, 76, 26, 88, ALARM], [60, 16, 88, 68, 26, 100, SUP],
                            [44, 16, 100, 84, 22, 112, SUP]])

// ---------------------------------------------------------------- halls
function hallFab(name, closed, o = {}) {
  const { h = 128, postsOnly = false, header = true, shape = 'any', axis = '' } = o
  const w = 128
  const boxes = [slabFloor(w, w), slabCeil(w, w, h)]
  const specs = { S: [0, 0, w, 16], N: [0, w - 16, w, w], W: [0, 0, 16, w], E: [w - 16, 0, w, w] }
  for (const side of closed) {
    const [x0, y0, x1, y1] = specs[side]
    if (postsOnly) boxes.push([x0, y0, h - 16, x1, y1, h, SUP])
    else boxes.push([x0, y0, 0, x1, y1, h, METAL21])
  }
  if (postsOnly) for (const [cx, cy] of [[8, 8], [104, 8], [8, 104], [104, 104]])
    boxes.push([cx, cy, 0, cx + 16, cy + 16, h, SUP])
  if (header && h >= 128) for (const side of 'SNWE') {
    if (!closed.includes(side)) {
      const [x0, y0, x1, y1] = specs[side]
      boxes.push([x0, y0, h - 32, x1, y1, h, SUP])
    }
  }
  writeFab('hall', name, boxes, [lightEnt(64, 64, h - 32)])
  let lua = `--\n-- 4TAK ${name.replace(/_/g, ' ')} hall (generated component)\n--\n\n`
  const hallFields = [fFile('hall', name), '',
    'prob   = 400,', '', 'where  = "seeds",', '',
    `shape  = "${shape}",`]
  if (axis) hallFields.push(`map_axis = "${axis}",`)
  hallFields.push('group  = "any",', 'key    = "any",', '',
    'seed_w = 1,', 'seed_h = 1,', '',
    'x_fit  = "stretch",', 'y_fit  = "stretch",', '',
    'bound_z1 = 0,', `bound_z2 = ${h},`)
  if (h < 128) hallFields.push('-- 96u low ceiling: secrets / secondary paths only', 'allow_low = true,')
  lua += luaDef('TAK4_Hall_' + title(name), hallFields)
  writeLua('hall', name, lua)
}
// NOTE: bent hall variants (corner/tee/cross/deadend) were tried and
// dropped: hall placement only rotates straight pieces correctly,
// bent pieces placed unrotated block corridor connections.
hallFab('wide', 'SN', { h: 192, shape: 'I', axis: 'x' })
hallFab('low', 'SN', { h: 96, shape: 'I', axis: 'x' })
hallFab('pillars', 'S', { postsOnly: true, shape: 'P' })
hallFab('straight2', 'SN', { shape: 'I', axis: 'x' })

// ---------------------------------------------------------------- joiners
function joinerFab(name, w, d, o = {}) {
  const { axis = 'y', jamb = 16, ceilZ = 128, cornerWalls = '', sideGap = false } = o
  const boxes = [slabFloor(w, d), slabCeil(w, d, ceilZ)]
  if (axis === 'y') {
    boxes.push([0, 0, 0, jamb, d, ceilZ, METAL])
    if (sideGap) {
      boxes.push([w - jamb, 0, 0, w, 48, ceilZ, METAL])
      boxes.push([w - jamb, 80, 0, w, d, ceilZ, METAL])
      boxes.push([w - jamb, 48, 96, w, 80, ceilZ, METAL])
    } else boxes.push([w - jamb, 0, 0, w, d, ceilZ, METAL])
  } else if (axis === 'x') {
    boxes.push([0, 0, 0, w, jamb, ceilZ, METAL])
    boxes.push([0, d - jamb, 0, w, d, ceilZ, METAL])
  }
  if (cornerWalls.includes('S')) boxes.push([0, 0, 0, w, 16, ceilZ, METAL21])
  if (cornerWalls.includes('E')) boxes.push([w - 16, 0, 0, w, d, ceilZ, METAL21])
  if (cornerWalls.includes('W')) boxes.push([0, 0, 0, 16, d, ceilZ, METAL21])
  if (cornerWalls.includes('N')) boxes.push([0, d - 16, 0, w, d, ceilZ, METAL21])
  writeFab('joiner', name, boxes, [lightEnt(w / 2, d / 2, ceilZ - 32)])
  let lua = `--\n-- 4TAK ${name.replace(/_/g, ' ')} joiner (generated component)\n--\n\n`
  lua += luaDef('TAK4_Joiner_' + title(name), [fFile('joiner', name), '',
    'prob   = 400,', '', 'where  = "seeds",', `shape  = "${o.shape || 'any'}",`, '',
    `seed_w = ${w / 128},`, `seed_h = ${d / 128},`, '',
    'deep = 16,', 'over = 16,', '',
    'x_fit  = "stretch",', 'y_fit  = "stretch",', '',
    'bound_z1 = 0,', `bound_z2 = ${ceilZ},`])
  writeLua('joiner', name, lua)
}
// NOTE: multi-seed and bent joiners (1x2/2x1/2x2/corner/tee) were tried
// and dropped: joiner placement only rotates straight-through pieces
// correctly, bent/multi-seed variants block room connections.
joinerFab('wide', 256, 128, { axis: 'y', jamb: 32, shape: 'I' })
joinerFab('tall', 256, 128, { axis: 'y', jamb: 32, ceilZ: 192, shape: 'I' })
joinerFab('low', 256, 128, { axis: 'y', jamb: 32, ceilZ: 144, shape: 'I' })

// triple-key corridor: three func_door panels in series, each
// 192 wide x 128 high (the k_ALL lock gates on all three keys)
function tripleDoorFab() {
  // authored 1 seed deep; y_fit stretches panels apart for deeper chunks
  const W = 256, D = 128, openH = 128, ceilZ = 144
  const boxes = [slabFloor(W, D), slabCeil(W, D, ceilZ)]
  boxes.push([0, 0, 0, 32, D, ceilZ, METAL])
  boxes.push([W - 32, 0, 0, W, D, ceilZ, METAL])
  boxes.push([32, 0, openH, W - 32, D, ceilZ, METAL])
  const ents = []
  for (const cy of [21, 64, 107]) {
    ents.push(ent('func_door', [['angle', '-1'], ['speed', '200'], ['wait', '-1']],
                  [[32, cy - 4, 0, W - 32, cy + 4, openH, METAL21]]))
  }
  ents.push(lightEnt(W / 2, 32, openH - 18), lightEnt(W / 2, 96, openH - 18))
  writeFab('joiner', 'triple_door', boxes, ents)
}
tripleDoorFab()

// ---------------------------------------------------------------- stairs
function stairDef(name, delta, o = {}) {
  const { sw = 1, sh = 1, bound2 = null, extra = '', shape = 'I', axis = '' } = o
  const fields = [fFile('stairs', name), '', 'prob   = 400,', '',
    'where  = "seeds",', `shape  = "${shape}",`]
  if (axis) fields.push(`map_axis = "${axis}",`)
  fields.push('',
    `seed_w = ${sw},`, `seed_h = ${sh},`, '',
    'x_fit  = "stretch",', 'y_fit  = "stretch",', '',
    'bound_z1 = 0,', `bound_z2 = ${bound2 || (128 + delta)},`, '',
    `delta_h = ${delta},`, 'needs_floor = true,')
  if (extra) fields.push(extra)
  let lua = `--\n-- 4TAK ${name.replace(/_/g, ' ')} stair (generated component)\n--\n\n`
  lua += luaDef('TAK4_Stair_' + title(name), fields)
  writeLua('stairs', name, lua)
}

function stairStraight(name, nsteps, rise, o = {}) {
  const { width = 128, rails = false, treadTex = null } = o
  const tread = 128 / nsteps
  const ceilZ = nsteps * rise + 128
  // side walls along the run (y edges), open at both run ends --
  // like the existing stair fabs; walls at the x ends would block
  // entry/exit and isolate mezzanine upper floors
  const boxes = [[0, 0, -16, 128, 16, ceilZ, METAL], [0, 112, -16, 128, 128, ceilZ, METAL],
                 [0, 0, ceilZ, 128, 128, ceilZ + 16, CEIL]]
  if (width < 128) {
    boxes.push([0, 0, -16, 128, 64 - width / 2, 0, FLAT])
    boxes.push([0, 64 + width / 2, -16, 128, 128, 0, FLAT])
  }
  for (let i = 0; i < nsteps; i++) {
    const top = (i + 1) * rise
    boxes.push([i * tread, 64 - width / 2, 0, (i + 1) * tread, 64 + width / 2, top, METAL21])
    if (treadTex) boxes.push([i * tread, 64 - width / 2, top, (i + 1) * tread, 64 + width / 2, top + 2, treadTex])
    if (rails) for (const sy of [64 - width / 2, 64 + width / 2 - 8]) {
      boxes.push([i * tread, sy, top, i * tread + 8, sy + 8, top + 32, SUP])
      boxes.push([i * tread, sy, top + 28, (i + 1) * tread, sy + 8, top + 32, SUP])
    }
  }
  writeFab('stairs', name, boxes, [lightEnt(64, 64, nsteps * rise + 64)])
  // These maps are authored along local X; chunk placement uses local Y.
  stairDef(name, nsteps * rise, { axis: 'x' })
}
stairStraight('128_8', 8, 16)
stairStraight('64_4', 4, 16)
stairStraight('256_16', 16, 16)
stairStraight('rail_8', 8, 16, { rails: true })
stairStraight('half_8', 8, 16, { width: 64 })
stairStraight('tread_8', 8, 16, { treadTex: HAZ })

function stairL(name) {
  const boxes = [slabFloor(),
                 [0, 0, -16, 128, 16, 256, METAL], [112, 0, -16, 128, 128, 256, METAL],
                 [0, 56, -16, 16, 128, 256, METAL], [0, 112, -16, 72, 128, 256, METAL],
                 [0, 0, 256, 128, 128, 272, CEIL]]
  for (let i = 0; i < 4; i++) boxes.push([i * 16, 0, 0, (i + 1) * 16, 56, (i + 1) * 16, METAL21])
  boxes.push([64, 0, 0, 128, 64, 64, METAL21])
  for (let i = 0; i < 4; i++) boxes.push([72, 64 + i * 16, 64, 128, 64 + (i + 1) * 16, 80 + i * 16, METAL21])
  writeFab('stairs', name, boxes, [lightEnt(64, 64, 160)])
  stairDef(name, 128, { shape: 'L', axis: 'x' })
}
stairL('lturn')

function stairU(name) {
  const boxes = [slabFloor(),
                 [0, 0, -16, 128, 16, 256, METAL], [112, 0, -16, 128, 128, 256, METAL],
                 [0, 112, -16, 128, 128, 256, METAL], [0, 56, -16, 16, 72, 256, METAL],
                 [0, 0, 256, 128, 128, 272, CEIL]]
  for (let i = 0; i < 4; i++) boxes.push([i * 24, 0, 0, (i + 1) * 24, 56, (i + 1) * 16, METAL21])
  boxes.push([96, 0, 0, 128, 128, 64, METAL21])
  for (let i = 0; i < 4; i++)
    boxes.push([96 - (i + 1) * 24, 72, 64, 96 - i * 24, 128, 80 + i * 16, METAL21])
  boxes.push([0, 56, 0, 96, 72, 16, METAL21])
  writeFab('stairs', name, boxes, [lightEnt(64, 64, 192)])
  stairDef(name, 128, { shape: 'U' })
}
stairU('uturn')

function stairSpiral(name) {
  const boxes = [slabFloor(256, 256),
                 [0, 0, -16, 16, 256, 256, METAL], [0, 0, -16, 256, 16, 256, METAL],
                 [240, 0, -16, 256, 112, 256, METAL], [240, 144, -16, 256, 256, 256, METAL],
                 [0, 240, -16, 160, 256, 256, METAL], [224, 240, -16, 256, 256, 256, METAL],
                 [0, 0, 256, 256, 256, 272, CEIL],
                 [112, 112, 0, 144, 144, 128, SUP]]
  const steps = [[[144, 112, 224, 144], 0], [[160, 160, 224, 224], 16],
                 [[112, 144, 144, 224], 32], [[32, 160, 96, 224], 48],
                 [[16, 112, 112, 144], 64], [[32, 32, 96, 96], 80],
                 [[112, 16, 144, 112], 96], [[160, 32, 224, 96], 112]]
  for (const [[x0, y0, x1, y1], z0] of steps)
    boxes.push([x0, y0, z0, x1, y1, z0 + 16, METAL21])
  boxes.push([160, 160, 128, 224, 224, 136, SUP])
  writeFab('stairs', name, boxes, [lightEnt(128, 128, 220)])
  stairDef(name, 128, { sw: 2, sh: 2, bound2: 272, shape: 'U', extra: 'needs_floor = true,' })
}
stairSpiral('spiral2')

// ---------------------------------------------------------------- bridges
function bridgeFab(name, o = {}) {
  const { length = 256, rails = true, arch = false, truss = false, grate = false, point = false } = o
  const deckTex = grate ? GRATE : FLOOR
  // 224-wide deck in a 256-deep (2-seed) fab: 192 clear between rails
  const y0 = 16, y1 = 240
  const boxes = []
  if (arch) {
    boxes.push([0, y0, 0, Math.floor(length / 3), y1, 8, deckTex])
    boxes.push([Math.floor(length / 3), y0, 8, Math.floor(2 * length / 3), y1, 24, deckTex])
    boxes.push([Math.floor(2 * length / 3), y0, 0, length, y1, 8, deckTex])
    boxes.push([Math.floor(length / 3), y0, 0, Math.floor(2 * length / 3), y1, 8, deckTex])
  } else boxes.push([0, y0, 0, length, y1, 8, deckTex])
  if (rails) {
    boxes.push([0, y0, 8, length, y0 + 8, 40, SUP])
    boxes.push([0, y1 - 8, 8, length, y1, 40, SUP])
  }
  if (truss) {
    for (let x = 0; x <= length; x += 64) {
      boxes.push([x, y0, 8, x + 8, y0 + 8, 96, SUP])
      boxes.push([x, y1 - 8, 8, x + 8, y1, 96, SUP])
    }
    boxes.push([0, y0, 88, length, y0 + 8, 96, SUP])
    boxes.push([0, y1 - 8, 88, length, y1, 96, SUP])
  }
  writeFab('bridge', name, boxes, [lightEnt(length / 2, 128, 64)])
  let lua = `--\n-- 4TAK ${name.replace(/_/g, ' ')} bridge (generated component)\n--\n\n`
  lua += luaDef('TAK4_Bridge_' + title(name), [fFile('bridge', name), '',
    'prob   = 450,', '', 'where  = "seeds",', 'shape  = "any",', '',
    `seed_w = ${length / 128},`, 'seed_h = 2,', '',
    'x_fit  = "stretch",', 'y_fit  = "stretch",', '',
    'bound_z1 = -64,', 'bound_z2 = 128,'])
  if (point) lua += `
PREFABS.TAK4_Bridge_${title(name)}_point =
{
  file   = "bridge/4TAK_${name}.map",

  prob   = 90,

  kind   = "bridge",
  where  = "point",
}
`
  writeLua('bridge', name, lua)
}
bridgeFab('long', { length: 256, point: true })
bridgeFab('wide', { length: 256 })
bridgeFab('arch', { length: 256, arch: true, point: true })
bridgeFab('truss', { length: 256, truss: true })
bridgeFab('grate', { length: 256, rails: false, grate: true })
bridgeFab('short', { length: 128 })

// ---------------------------------------------------------------- cages
function cageFab(name, o = {}) {
  const { w = 128, d = 128, h = 128, z0 = 0, shelf = false, point = false } = o
  const boxes = []
  for (const [cx, cy] of [[0, 0], [w - 16, 0], [0, d - 16], [w - 16, d - 16]])
    boxes.push([cx, cy, z0, cx + 16, cy + 16, z0 + h, SUP])
  boxes.push([0, 0, z0 + h - 16, w, 16, z0 + h, SUP])
  boxes.push([0, d - 16, z0 + h - 16, w, d, z0 + h, SUP])
  boxes.push([0, 0, z0 + h - 16, 16, d, z0 + h, SUP])
  boxes.push([w - 16, 0, z0 + h - 16, w, d, z0 + h, SUP])
  boxes.push([0, 0, z0 + h / 2, w, 16, z0 + h / 2 + 16, SUP])
  boxes.push([0, d - 16, z0 + h / 2, w, d, z0 + h / 2 + 16, SUP])
  if (shelf) boxes.push([16, 16, z0 + h / 2, w - 16, d - 16, z0 + h / 2 + 8, METAL21])
  boxes.push([0, 0, z0, w, d, z0 + 8, FLAT])
  writeFab('cage', name, boxes, [lightEnt(w / 2, d / 2, z0 + h - 32, 160)])
  let lua = `--\n-- 4TAK ${name.replace(/_/g, ' ')} cage (generated component)\n--\n\n`
  lua += luaDef('TAK4_Cage_' + title(name), [fFile('cage', name), '',
    'prob   = 400,', '', 'where  = "seeds",', 'shape  = "I",', '',
    `seed_w = ${w / 128},`, `seed_h = ${d / 128},`, '',
    'x_fit  = "stretch",', 'y_fit  = "stretch",', '',
    `bound_z1 = ${z0},`, `bound_z2 = ${z0 + h},`])
  if (point) lua += `
PREFABS.TAK4_Cage_${title(name)}_Point =
{
  template = "TAK4_Cage_${title(name)}",

  where  = "point",
  size   = ${Math.max(w, d)},

  key    = "any",

  x_fit  = false,
  y_fit  = false,
}
`
  writeLua('cage', name, lua)
}
cageFab('1x2', { w: 256, d: 128, point: true })
cageFab('2x2', { w: 256, d: 256, point: true })
cageFab('tall', { w: 128, d: 128, h: 192 })
cageFab('pit', { w: 128, d: 128, z0: -64 })
cageFab('shelf', { w: 128, d: 128, shelf: true })

// ---------------------------------------------------------------- fences
function fenceFab(name, o = {}) {
  const { h = 128, mesh = true, gate = false, corner = false } = o
  const boxes = [[0, 56, 0, 16, 72, h, SUP], [112, 56, 0, 128, 72, h, SUP],
                 [0, 56, h - 16, 128, 72, h, SUP], [0, 56, 0, 128, 72, 8, SUP]]
  if (mesh && !gate) boxes.push([16, 60, 8, 112, 68, h - 16, GRATE1])
  if (gate) {
    boxes.push([48, 56, 0, 56, 72, h, SUP])
    boxes.push([72, 56, 0, 80, 72, h, SUP])
  }
  if (corner) {
    boxes.push([112, 56, 0, 128, 128, h, SUP])
    boxes.push([112, 64, h / 2, 128, 128, h / 2 + 16, SUP])
  }
  writeFab('fence', name, boxes, [])
  let lua = `--\n-- 4TAK ${name.replace(/_/g, ' ')} fence (generated component)\n--\n\n`
  lua += luaDef('TAK4_Fence_' + title(name), [fFile('fence', name), '',
    'prob   = 400,', '', 'where  = "seeds",', '',
    'shape  = "any",', 'group  = "any",', 'key    = "any",', '',
    'seed_w = 1,', 'seed_h = 1,', '',
    'x_fit  = "stretch",', 'y_fit  = "stretch",', '',
    'bound_z1 = 0,', `bound_z2 = ${h},`])
  writeLua('fence', name, lua)
}
fenceFab('panel', {})
fenceFab('post2', { h: 96, mesh: false })
fenceFab('gate', { gate: true })
fenceFab('tall', { h: 192 })
fenceFab('low', { h: 64, mesh: false })
fenceFab('corner', { corner: true })

// ---------------------------------------------------------------- floors
function floorFab(name, boxes, bound1 = 0) {
  writeFab('floor', name, boxes, [lightEnt(64, 64, 96)])
  let lua = `--\n-- 4TAK ${name.replace(/_/g, ' ')} floor (generated component)\n--\n\n`
  lua += luaDef('TAK4_Floor_' + title(name), [fFile('floor', name), '',
    'prob   = 350,', '', 'where  = "seeds",', '',
    'shape  = "any",', 'group  = "any",', 'key    = "any",', '',
    'seed_w = 1,', 'seed_h = 1,', '',
    'x_fit  = "stretch",', 'y_fit  = "stretch",', '',
    `bound_z1 = ${bound1},`])
  write_lua('floor', name, lua)
}
const write_lua = writeLua
floorFab('plate', [slabFloor(), [24, 24, 0, 104, 104, 4, METAL4]])
floorFab('hazard', [...[slabFloor(),
  [0, 0, 0, 128, 12, 4, HAZ], [0, 116, 0, 128, 128, 4, HAZ],
  [0, 0, 0, 12, 128, 4, HAZ], [116, 0, 0, 128, 128, 4, HAZ]]])
floorFab('techpanel', [slabFloor(), ...R(4, i => [16 + (i % 2) * 56, 16 + Math.floor(i / 2) * 56, 0,
                                            56 + (i % 2) * 56, 56 + Math.floor(i / 2) * 56, 4, COMP])])
floorFab('dark', [[0, 0, -16, 128, 128, 0, DARK], [32, 32, 0, 96, 96, 4, METAL21]])
// NOTE: pitgrate dropped: its below-floor pit connects to neighbour
// terrain floor gaps at seed boundaries (leak channel).
floorFab('circle', [slabFloor(), [32, 32, 0, 96, 96, 4, METAL4],
                    [40, 0, 0, 88, 32, 4, METAL4], [40, 96, 0, 88, 128, 4, METAL4],
                    [0, 40, 0, 32, 88, 4, METAL4], [96, 40, 0, 128, 88, 4, METAL4]])

// ---------------------------------------------------------------- decor
function decorFab(name, boxes, o = {}) {
  const { size = 128, bound2 = 160 } = o
  writeFab('decor', name, boxes, [lightEnt(size / 2, size / 2, 96, 140)])
  let lua = `--\n-- 4TAK ${name.replace(/_/g, ' ')} decor (generated component)\n--\n\n`
  lua += luaDef('TAK4_Decor_' + title(name), [fFile('decor', name), '',
    'prob   = 300,', '', 'where  = "point",', 'kind   = "decor",', '',
    `size   = ${size},`, '', 'bound_z1 = -16,', `bound_z2 = ${bound2},`])
  writeLua('decor', name, lua)
}
const crate = (x, y, z, s, tex = BOX3) => [x, y, z, x + s, y + s, z + s, tex]
decorFab('crates2', [crate(16, 16, 0, 48), crate(64, 24, 0, 48, BOX1)])
decorFab('crates3', [crate(16, 16, 0, 48), crate(64, 24, 0, 48, BOX1), crate(32, 32, 48, 40, BOX3)])
decorFab('cratesl', [crate(8, 8, 0, 40), crate(48, 8, 0, 40, BOX1), crate(8, 48, 0, 40, BOX3),
                     crate(88, 48, 0, 32), crate(24, 24, 40, 36, BOX1)])
decorFab('barrels3', [[24, 24, 0, 52, 52, 48, METAL4], [52, 40, 0, 80, 68, 48, METAL21],
                      [72, 16, 0, 100, 44, 48, SUP]])
decorFab('tanklarge', [[24, 24, 0, 104, 104, 96, METAL4], [16, 16, 96, 112, 112, 104, SUP],
                       [56, 56, 104, 72, 72, 128, PIPE]])
decorFab('tanksmall', [[32, 32, 0, 96, 96, 64, METAL4], [40, 40, 64, 88, 88, 72, SUP],
                       [56, 56, 72, 72, 72, 96, ALARM]])
decorFab('pipesv', [[16, 16, 0, 32, 32, 128, PIPE], [40, 40, 0, 56, 56, 128, PIPE],
                    [64, 64, 0, 80, 80, 128, METAL4], [8, 8, 0, 88, 88, 12, SUP]])
decorFab('pipesh', [[0, 24, 64, 128, 40, 80, PIPE], [0, 48, 72, 128, 64, 88, PIPE],
                    [8, 16, 0, 24, 72, 64, SUP], [104, 16, 0, 120, 72, 72, SUP]])
decorFab('machine', [[24, 24, 0, 104, 72, 96, METAL21], [32, 72, 64, 96, 80, 88, COMP],
                     [32, 16, 64, 96, 24, 80, GRATE1]])
decorFab('generator', [[16, 16, 0, 112, 80, 64, METAL4], [24, 24, 64, 104, 72, 96, SUP],
                       [32, 32, 96, 48, 48, 120, PIPE], [80, 32, 96, 96, 48, 120, PIPE]])
decorFab('consolestand', [[48, 40, 0, 80, 88, 64, METAL21], [32, 24, 64, 96, 104, 96, COMP]])
decorFab('rubble', [crate(16, 16, 0, 24, FLAT), crate(48, 32, 0, 20, CEIL), crate(80, 16, 0, 28, FLAT),
                    crate(32, 64, 0, 18, CEIL), crate(64, 72, 0, 22, FLAT), crate(48, 48, 20, 16, FLAT)])
decorFab('spool', [[32, 32, 0, 96, 96, 16, SUP], [40, 40, 16, 88, 88, 48, BOX3],
                   [32, 32, 48, 96, 96, 64, SUP]])
decorFab('shelf', [[16, 16, 0, 24, 96, 96, SUP], [104, 16, 0, 112, 96, 96, SUP],
                   [16, 16, 32, 112, 96, 38, SUP], [16, 16, 64, 112, 96, 70, SUP],
                   crate(32, 32, 38, 24, BOX1), crate(64, 48, 38, 20, BOX3),
                   crate(40, 40, 70, 28, ALARM)])
decorFab('palletstack', [[16, 16, 0, 112, 112, 12, SUP],
                         crate(24, 24, 12, 40, BOX3), crate(64, 56, 12, 40, BOX1),
                         crate(40, 40, 52, 36, BOX3)])
decorFab('toolbox', [[40, 40, 0, 88, 72, 32, ALARM], [48, 48, 32, 80, 64, 44, SUP]])
decorFab('canisters', [[16, 32, 0, 40, 56, 56, METAL4], [48, 32, 0, 72, 56, 56, METAL21],
                       [80, 32, 0, 104, 56, 56, METAL4], [32, 16, 56, 56, 40, 88, SUP]])
decorFab('workbench', [[16, 24, 0, 112, 104, 12, SUP], [16, 24, 36, 112, 104, 44, METAL21],
                       crate(24, 32, 44, 24, BOX1), [64, 64, 44, 88, 88, 58, COMP]])

// ---------------------------------------------------------------- items
function itemFab(name, boxes) {
  writeFab('item', name, boxes, [lightEnt(64, 64, 96, 160)])
  let lua = `--\n-- 4TAK ${name.replace(/_/g, ' ')} item (generated component)\n--\n\n`
  lua += luaDef('TAK4_Item_' + title(name), [fFile('item', name), '',
    'prob   = 400,', '', 'where  = "seeds",', 'shape  = "any",', 'key    = "any",', '',
    'seed_w = 1,', 'seed_h = 1,', '',
    'x_fit  = "stretch",', 'y_fit  = "stretch",', '', 'bound_z1 = 0,'])
  lua += `
PREFABS.TAK4_Item_${title(name)}_Point =
{
  template = "TAK4_Item_${title(name)}",
  where  = "point",
  size   = 64,

  x_fit  = false,
  y_fit  = false,
}
`
  writeLua('item', name, lua)
}
const enclose = boxes => [...boxes,
  [0, 0, 0, 16, 128, 128, METAL], [112, 0, 0, 128, 128, 128, METAL],
  [0, 112, 0, 128, 128, 128, METAL], slabCeil()]
itemFab('alcove', enclose([[0, 0, -16, 128, 128, 0, FLOOR],
                           [24, 88, 32, 104, 112, 40, METAL4]]))
itemFab('dispenser', enclose([slabFloor(), [32, 48, 0, 96, 80, 96, METAL21], [40, 32, 16, 88, 48, 40, HAZ],
                      [24, 24, 0, 104, 32, 8, SUP]]))
itemFab('cache', enclose([slabFloor(), [24, 24, 0, 104, 104, 8, BOX3], [24, 24, 8, 32, 104, 48, BOX3],
                  [96, 24, 8, 104, 104, 48, BOX3], [24, 24, 8, 104, 32, 48, BOX3],
                  [24, 96, 8, 104, 104, 48, BOX3], [24, 104, 8, 104, 112, 48, BOX1]]))
itemFab('pedestalwide', enclose([slabFloor(), [16, 32, 0, 56, 96, 40, METAL21], [72, 32, 0, 112, 96, 40, METAL21],
                         [8, 24, 40, 64, 104, 48, SUP], [64, 24, 40, 120, 104, 48, SUP]]))

// ---------------------------------------------------------------- pictures
function pictureFab(name, panelBoxes) {
  writeFab('picture', name, [[0, 0, 0, 128, 8, 128, METAL21], ...panelBoxes], [])
  let lua = `--\n-- 4TAK ${name.replace(/_/g, ' ')} picture (generated component)\n--\n\n`
  lua += luaDef('TAK4_Picture_' + title(name), [fFile('picture', name), '',
    'prob   = 1200,', '', 'where  = "seeds",', 'shape  = "I",', '',
    'x_fit  = "stretch",', '', 'bound_z1 = 0,'])
  writeLua('picture', name, lua)
}
pictureFab('screen', [[16, 8, 24, 112, 14, 104, COMP], [8, 8, 16, 120, 12, 112, SUP]])
pictureFab('postera', [[24, 8, 32, 104, 14, 112, ALARM]])
pictureFab('posterb', [[24, 8, 32, 104, 14, 112, BASIC]])
pictureFab('hazardsign', [[24, 8, 40, 104, 14, 96, HAZ], [24, 14, 40, 104, 18, 52, SUP]])
pictureFab('mappanel', [[16, 8, 24, 112, 14, 104, COMP7]])
pictureFab('windowpic', [[16, 8, 32, 112, 14, 96, WIN], [16, 14, 32, 64, 18, 96, SUP]])

// ---------------------------------------------------------------- switches
function switchFab(name, boxes) {
  writeFab('switch', name, boxes, [lightEnt(64, 64, 96, 160)])
  let lua = `--\n-- 4TAK ${name.replace(/_/g, ' ')} switch (generated component)\n--\n\n`
  lua += luaDef('TAK4_Switch_' + title(name), [fFile('switch', name), '',
    'prob   = 600,', '', 'where  = "point",', 'kind   = "switch",', '',
    'key    = "any",', '', 'size   = 128,'])
  writeLua('switch', name, lua)
}
switchFab('panel2', [[32, 48, 0, 96, 72, 96, METAL21],
                     [40, 32, 64, 60, 48, 84, LBUTT], [68, 32, 64, 88, 48, 84, LBUTT]])
switchFab('pedestal', [[56, 56, 0, 72, 72, 64, SUP], [40, 40, 64, 88, 88, 80, METAL21],
                       [52, 52, 80, 76, 76, 88, LBUTT]])
switchFab('floorplate', [[24, 24, 0, 104, 104, 8, METAL4], [32, 32, 8, 96, 96, 14, LBUTT]])
switchFab('leverpanel', [[32, 40, 0, 96, 80, 80, METAL21], [56, 64, 80, 72, 96, 104, SUP],
                         [48, 88, 100, 80, 104, 112, ALARM]])

// ---------------------------------------------------------------- teleporters (paired 256 fabs)
function teleFab(name, boxes) {
  const extras = [
    ent('trigger_teleport', [['target', '__AUTO__']], [[24, 40, 0, 48, 88, 64, METAL]]),
    ent('misc_teleporter_dest', [['targetname', '__AUTO__']], [], [216, 64, 8]),
    ent('misc_teleporter', [], [], [32, 64, 8]),
    lightEnt(128, 64, 96),
  ]
  writeFab('teleporter', name, boxes, extras)
  let lua = `--\n-- 4TAK ${name.replace(/_/g, ' ')} teleporter (generated component)\n--\n\n`
  lua += luaDef('TAK4_Tele_' + title(name), [fFile('teleporter', name), '',
    'prob   = 400,', '', 'where  = "point",', 'kind   = "teleporter",', '',
    'key    = "any",', '', 'size   = 256,'])
  writeLua('teleporter', name, lua)
}
teleFab('booth', [slabFloor(256, 128),
                  [8, 40, 0, 24, 88, 96, SUP], [56, 40, 0, 72, 88, 96, SUP],
                  [8, 40, 96, 72, 88, 104, SUP],
                  [184, 40, 0, 200, 88, 96, SUP], [232, 40, 0, 248, 88, 96, SUP],
                  [184, 40, 96, 248, 88, 104, SUP]])
teleFab('ring', [slabFloor(256, 128),
                 [16, 40, 0, 56, 88, 8, METAL4], [24, 32, 0, 48, 96, 8, METAL4],
                 [200, 40, 0, 240, 88, 8, METAL4], [208, 32, 0, 232, 96, 8, METAL4]])
teleFab('pit', [[0, 0, -16, 256, 128, 0, FLOOR], [96, 32, -64, 160, 96, -48, CEIL],
                [96, 32, -48, 104, 96, 0, SUP], [152, 32, -48, 160, 96, 0, SUP],
                [96, 32, -48, 160, 40, 0, SUP], [96, 88, -48, 160, 96, 0, SUP]])
teleFab('strip', [[0, 40, -8, 256, 88, 0, FLOOR], [0, 40, 0, 256, 48, 4, HAZ],
                  [0, 80, 0, 256, 88, 4, HAZ]])

// ---------------------------------------------------------------- traps
function trapFab(name, boxes, extras, bound1 = 0) {
  writeFab('trap', name, trapEnclose(boxes), extras)
  let lua = `--\n-- 4TAK ${name.replace(/_/g, ' ')} trap (generated component)\n--\n\n`
  lua += luaDef('TAK4_Trap_' + title(name), [fFile('trap', name), '',
    'prob   = 350,', '', 'where  = "seeds",', '',
    'shape  = "any",', 'group  = "any",', 'key    = "any",', '',
    'seed_w = 1,', 'seed_h = 1,', '',
    'x_fit  = "stretch",', 'y_fit  = "stretch",', '',
    `bound_z1 = ${bound1},`])
  writeLua('trap', name, lua)
}
const hurtBox = (x0, y0, z0, x1, y1, z1, dmg) =>
  ent('trigger_hurt', [['dmg', String(dmg)]], [[x0, y0, z0, x1, y1, z1, TRIGGER_TEX]])
const rim = [[0, 0, -16, 128, 32, 0, FLAT], [0, 96, -16, 128, 128, 0, FLAT],
             [0, 32, -16, 32, 96, 0, FLAT], [96, 32, -16, 128, 96, 0, FLAT]]
const trapEnclose = boxes => [...boxes,
  [0, 0, 0, 16, 128, 128, METAL], [112, 0, 0, 128, 128, 128, METAL],
  [0, 112, 0, 128, 128, 128, METAL], slabCeil()]
// NOTE: pit/spike/shaft traps dropped: below-floor pits connect to
// neighbour terrain gaps at seed boundaries (leak channel).
trapFab('spikes', [slabFloor(), [32, 32, 0, 96, 96, 6, GRATE],
                   ...R(6, i => [40 + (i % 3) * 20, 40 + Math.floor(i / 3) * 20, 6,
                                 46 + (i % 3) * 20, 46 + Math.floor(i / 3) * 20, 28, SUP])],
        [hurtBox(32, 32, 6, 96, 96, 40, 25), lightEnt(64, 64, 96, 140)])
trapFab('steam', [slabFloor(), [16, 16, 0, 112, 112, 6, GRATE]],
        [hurtBox(16, 16, 6, 112, 112, 40, 10), lightEnt(64, 64, 96, 140)])
trapFab('electric', [slabFloor(), [16, 16, 0, 112, 112, 4, METAL4], [24, 24, 4, 104, 104, 8, BASLT]],
        [hurtBox(16, 16, 8, 112, 112, 20, 15), lightEnt(64, 64, 96, 140)])
trapFab('crusher', [slabFloor(), [48, 48, 96, 80, 80, 128, CRUSH], [40, 40, 88, 88, 88, 96, HAZ],
                    [16, 16, 0, 24, 24, 96, SUP], [104, 16, 0, 112, 24, 96, SUP],
                    [16, 104, 0, 24, 112, 96, SUP], [104, 104, 0, 112, 112, 96, SUP]],
        [lightEnt(64, 64, 96, 140)])

// ---------------------------------------------------------------- lights
function lightFab(name, boxes, origin, size = 32) {
  writeFab('light', name, boxes, [lightEnt(origin[0], origin[1], origin[2], 200)])
  let lua = `--\n-- 4TAK ${name.replace(/_/g, ' ')} light (generated component)\n--\n\n`
  lua += luaDef('TAK4_Light_' + title(name), [fFile('light', name), '',
    'prob   = 1200,', '', 'where  = "point",', 'kind   = "light",', '',
    'light_color = "white",', '', `size   = ${size},`])
  for (const [cn, col] of [['_Beige', 'beige'], ['_Blue', 'blue'], ['_Orange', 'orange']]) {
    lua += `
PREFABS.TAK4_Light_${title(name)}${cn} =
{
  template = "TAK4_Light_${title(name)}",
  light_color = "${col}",
}
`
  }
  writeLua('light', name, lua)
}
lightFab('sconce2', [[56, 8, 56, 72, 24, 96, SUP], [48, 24, 48, 80, 36, 104, BASLT]], [64, 40, 76])
lightFab('hanging', [[60, 60, 96, 68, 68, 128, SUP], [52, 52, 72, 76, 76, 96, BASLT]], [64, 64, 84])
lightFab('strip128', [[0, 56, 120, 128, 72, 128, BASLT]], [64, 64, 110], 64)
lightFab('panel', [[16, 16, 124, 112, 112, 128, BASLT]], [64, 64, 110], 64)

// ---------------------------------------------------------------- beams
function beamFab(name, boxes, bound2 = 128) {
  writeFab('beam', name, boxes, [])
  let lua = `--\n-- 4TAK ${name.replace(/_/g, ' ')} beam (generated component)\n--\n\n`
  lua += luaDef('TAK4_Beam_' + title(name), [fFile('beam', name), '',
    'prob   = 400,', '', 'where  = "seeds",', '',
    'shape  = "any",', 'group  = "any",', 'key    = "any",', '',
    'seed_w = 1,', 'seed_h = 1,', '',
    'x_fit  = "stretch",', 'y_fit  = "stretch",', '',
    'bound_z1 = 0,', `bound_z2 = ${bound2},`])
  writeLua('beam', name, lua)
}
beamFab('trussv', [[16, 56, 0, 28, 72, 192, SUP], [100, 56, 0, 112, 72, 192, SUP],
                   [16, 56, 88, 112, 72, 100, SUP],
                   [16, 56, 24, 64, 72, 36, SUP], [64, 56, 56, 112, 72, 68, SUP]], 192)
beamFab('trussh', [[0, 56, 24, 128, 72, 36, SUP], [0, 56, 92, 128, 72, 104, SUP],
                   [24, 56, 36, 36, 72, 92, SUP], [64, 56, 36, 76, 72, 92, SUP],
                   [104, 56, 36, 116, 72, 92, SUP]])
beamFab('column', [[40, 40, 0, 88, 88, 128, METAL21], [32, 32, 0, 96, 96, 12, SUP],
                   [32, 32, 116, 96, 96, 128, SUP]])
beamFab('girder', [[0, 56, 88, 128, 72, 104, SUP], [0, 60, 24, 128, 68, 88, SUP],
                   [0, 56, 8, 128, 72, 24, SUP]])
beamFab('brace', [[0, 48, 0, 32, 80, 32, SUP], [32, 48, 32, 64, 80, 64, SUP],
                  [64, 48, 64, 96, 80, 96, SUP], [96, 48, 96, 128, 80, 128, SUP]])
beamFab('post', [[56, 56, 0, 72, 72, 128, SUP], [48, 48, 0, 80, 80, 10, METAL21],
                 [48, 48, 118, 80, 80, 128, METAL21]])

// ---------------------------------------------------------------- start / exit
function startFab(name, boxes, sw = 1) {
  const ents = [ent('info_player_start', [], [], [64, 64, 24]),
                ent('info_player_coop', [], [], [48, 64, 24]),
                ent('info_player_coop', [], [], [80, 64, 24]),
                ent('info_player_coop', [], [], [64, 48, 24]),
                lightEnt(64, 64, 96)]
  writeFab('start', name, boxes, ents)
  let lua = `--\n-- 4TAK ${name.replace(/_/g, ' ')} start (generated component)\n--\n\n`
  lua += luaDef('TAK4_Start_' + title(name), [fFile('start', name), '',
    'prob   = 500,', '', 'where  = "seeds",', '',
    `seed_w = ${sw},`, 'seed_h = 1,', '',
    'x_fit  = "stretch",', 'y_fit  = "stretch",', '', 'bound_z1 = 0,'])
  writeLua('start', name, lua)
}
startFab('alcove', [slabFloor(), slabCeil(),
                    [0, 112, 0, 128, 128, 128, METAL21],
                    [0, 96, 0, 16, 128, 128, SUP], [112, 96, 0, 128, 128, 128, SUP]])
startFab('bay', [slabFloor(256, 128), slabCeil(256, 128),
                 [0, 112, 0, 256, 128, 128, METAL21]], 2)

function exitFab(name, boxes) {
  const extras = [ent('trigger_once', [['target', '__AUTO__']], [[16, 16, 0, 112, 32, 96, METAL]]),
                  ent('target_changelevel', [['map', '__NEXTMAP__'], ['targetname', '__AUTO__']], [], [64, 64, 48]),
                  lightEnt(64, 64, 96)]
  writeFab('exit', name, boxes, extras)
  let lua = `--\n-- 4TAK ${name.replace(/_/g, ' ')} exit (generated component)\n--\n\n`
  lua += luaDef('TAK4_Exit_' + title(name), [fFile('exit', name), '',
    'prob   = 500,', '', 'where  = "seeds",', '',
    'shape  = "any",', 'group  = "any",', 'key    = "any",', '',
    'seed_w = 1,', 'seed_h = 1,', '',
    'x_fit  = "stretch",', 'y_fit  = "stretch",', '', 'bound_z1 = 0,'])
  writeLua('exit', name, lua)
}
exitFab('door', [slabFloor(), slabCeil(),
                 [16, 0, 96, 112, 32, 128, METAL], [0, 0, 0, 16, 32, 128, SUP],
                 [112, 0, 0, 128, 32, 128, SUP]])
exitFab('booth', [slabFloor(),
                  [16, 16, 0, 32, 112, 96, SUP], [96, 16, 0, 112, 112, 96, SUP],
                  [16, 16, 96, 112, 112, 104, HAZ]])
exitFab('sign', [slabFloor(), slabCeil(), [16, 96, 96, 112, 112, 120, ALARM]])

// ---------------------------------------------------------------- architecture
function arch2Fab(name, boxes, o = {}) {
  const { sw = 1, sh = 1 } = o
  writeFab('architecture', name, boxes, [lightEnt(64 * sw, 64 * sh, 96, 160)])
  let lua = `--\n-- 4TAK ${name.replace(/_/g, ' ')} architecture (generated component)\n--\n\n`
  lua += luaDef('TAK4_Arch2_' + title(name), [fFile('architecture', name), '',
    'prob   = 350,', '', 'where  = "seeds",', 'shape  = "any",', '',
    `seed_w = ${sw},`, `seed_h = ${sh},`, '',
    'x_fit  = "stretch",', 'y_fit  = "stretch",', '', 'bound_z1 = 0,'])
  writeLua('architecture', name, lua)
}
arch2Fab('pillarround', [[48, 48, 0, 80, 80, 128, SUP], [32, 56, 0, 96, 72, 128, SUP],
                         [56, 32, 0, 72, 96, 128, SUP], [40, 40, 0, 88, 88, 12, METAL21],
                         [40, 40, 116, 88, 88, 128, METAL21]])
arch2Fab('pillarwide', [[96, 48, 0, 160, 80, 128, SUP], [88, 40, 0, 168, 88, 12, METAL21],
                        [88, 40, 116, 168, 88, 128, METAL21]], { sw: 2 })
arch2Fab('archfree', [[16, 56, 0, 32, 72, 96, SUP], [96, 56, 0, 112, 72, 96, SUP],
                      [16, 56, 96, 112, 72, 128, METAL21]])
arch2Fab('dais', [[16, 16, 0, 112, 112, 16, METAL21], [32, 32, 16, 96, 96, 32, SUP]])
arch2Fab('balcony', [slabFloor(), slabCeil(),
                     [0, 0, 0, 16, 128, 128, METAL], [112, 0, 0, 128, 128, 128, METAL],
                     [0, 112, 0, 128, 128, 128, METAL],
                     [0, 0, 64, 128, 128, 72, METAL21],
                     [0, 112, 72, 128, 120, 96, SUP], [0, 112, 72, 8, 120, 96, SUP],
                     [60, 112, 72, 68, 120, 96, SUP], [120, 112, 72, 128, 120, 96, SUP]])
arch2Fab('plinth', [[24, 24, 0, 104, 104, 24, FLAT], [40, 40, 24, 88, 88, 40, SUP]])

// ---------------------------------------------------------------- misc points
function miscFab(name, boxes) {
  writeFab('misc', name, boxes, [lightEnt(64, 64, 96, 140)])
  let lua = `--\n-- 4TAK ${name.replace(/_/g, ' ')} misc (generated component)\n--\n\n`
  lua += luaDef('TAK4_Misc_' + title(name), [fFile('misc', name), '',
    'prob   = 300,', '', 'where  = "point",', 'kind   = "decor",', '',
    'key    = "any",', '', 'size   = 64,', 'bound_z1 = -16,', 'bound_z2 = 160,'])
  writeLua('misc', name, lua)
}
miscFab('markerpost', [[56, 56, 0, 72, 72, 96, SUP], [48, 48, 0, 80, 80, 10, METAL21],
                       [48, 48, 96, 80, 80, 112, BASLT]])
miscFab('draincover', [[32, 32, 0, 96, 96, 6, CEIL], [40, 40, 6, 88, 88, 10, GRATE1]])
miscFab('ventcover', [[32, 48, 16, 96, 80, 80, GRATE1], [24, 40, 8, 104, 88, 88, SUP]])

wallInsert('doorframe', [[40, 16, 8, 88, 22, 120, CEIL], [32, 16, 0, 40, 24, 128, SUP],
                        [88, 16, 0, 96, 24, 128, SUP], [32, 16, 120, 96, 24, 128, SUP]])
wallInsert('plugs', [[16, 16, 48, 112, 24, 88, METAL21],
                     ...R(4, i => [24 + i * 24, 24, 60, 40 + i * 24, 30, 76, BASLT])])
wallInsert('mirrorpanel', [[24, 16, 24, 104, 20, 104, METAL4], [16, 16, 16, 112, 18, 112, SUP]])
wallInsert('cracked', [[16, 16, 16, 48, 20, 64, DARK2], [48, 18, 48, 80, 22, 80, DARK2],
                       [80, 18, 72, 112, 22, 112, DARK2]])
wallInsert('lightbarv', [[56, 16, 8, 72, 20, 120, BASIC]], { lightAt: [64, 40, 64] })
wallInsert('diagpipes', [[0, 18, 16, 48, 26, 32, PIPE], [48, 18, 32, 80, 26, 48, PIPE],
                         [80, 18, 48, 128, 26, 64, PIPE], [0, 18, 80, 128, 26, 88, PIPE]])
stairStraight('192_12', 12, 16)
stairStraight('half_rail', 8, 16, { width: 64, rails: true })
hallFab('corner2', 'NE', { shape: 'L' })
hallFab('tee2', 'W', { shape: 'T' })
decorFab('barrel1', [[40, 40, 0, 72, 72, 56, METAL4], [36, 36, 56, 76, 76, 64, SUP]])
decorFab('cabinet', [[32, 32, 0, 96, 80, 112, METAL21], [40, 80, 88, 88, 88, 104, COMP],
                     [40, 80, 24, 88, 88, 40, GRATE1]])
decorFab('pallet', [[16, 16, 0, 112, 112, 10, SUP], crate(32, 32, 10, 32, BOX3)])
// (doorFab('medium') is generated with the 192 door set above)
windowFab('small', 48, 40, 88)
floorFab('checker', [slabFloor(), ...R(16, i => [8 + (i % 4) * 28, 8 + Math.floor(i / 4) * 28, 0,
                                                32 + (i % 4) * 28, 32 + Math.floor(i / 4) * 28, 3,
                                                (i % 2 === 0) ? METAL4 : FLOOR3])])
floorFab('stripes', [slabFloor(), ...R(5, i => [12 + i * 24, 0, 0, 24 + i * 24, 128, 3, METAL4])])
pictureFab('arrow', [[24, 8, 48, 72, 14, 80, HAZ], [72, 8, 56, 104, 14, 72, HAZ],
                     [56, 8, 40, 72, 14, 88, HAZ]])
// (shaft trap dropped with the other below-floor pits)

console.log('all fabs generated')
