// Top-down ASCII occupancy render of a Valve 220 map.
//
//   node tools/4TAKbrush/topdown.js <map> [cell] [z0] [z1]
//
// cell: grid cell size in world units (default 64).  z0/z1: optional
// z slice; only world brushes intersecting the slice are drawn
// (default: all heights).  Legend: '#' solid column, '.' empty,
// S player start, s co-op start, E exit (target_changelevel),
// K key item, M monster, T teleporter dest, * other entity.
const { ents, bbox } = require('./parse.js')

const cell = Number(process.argv[3]) || 64
const z0 = process.argv[4] !== undefined ? Number(process.argv[4]) : -Infinity
const z1 = process.argv[5] !== undefined ? Number(process.argv[5]) : Infinity

const W = ents.find(e => e.keys.classname === 'worldspawn')
if (!W) { console.error('no worldspawn'); process.exit(1) }
const boxes = W.brushes.map(b => bbox(b)).filter(Boolean)
  .filter(bb => bb.mx[2] >= z0 && bb.mn[2] <= z1)
if (!boxes.length) { console.error('no brushes in slice'); process.exit(1) }

let minx = Infinity, miny = Infinity, maxx = -Infinity, maxy = -Infinity
for (const bb of boxes) {
  minx = Math.min(minx, bb.mn[0]); maxx = Math.max(maxx, bb.mx[0])
  miny = Math.min(miny, bb.mn[1]); maxy = Math.max(maxy, bb.mx[1])
}
const cols = Math.ceil((maxx - minx) / cell)
const rows = Math.ceil((maxy - miny) / cell)
const grid = Array.from({ length: rows }, () => Array(cols).fill('.'))
for (const bb of boxes) {
  const c0 = Math.max(0, Math.floor((bb.mn[0] - minx) / cell))
  const c1 = Math.min(cols - 1, Math.floor((bb.mx[0] - minx) / cell))
  const r0 = Math.max(0, Math.floor((bb.mn[1] - miny) / cell))
  const r1 = Math.min(rows - 1, Math.floor((bb.mx[1] - miny) / cell))
  for (let r = r0; r <= r1; r++) for (let c = c0; c <= c1; c++) grid[r][c] = '#'
}

function mark(ch, x, y) {
  const c = Math.floor((x - minx) / cell), r = Math.floor((y - miny) / cell)
  if (r >= 0 && r < rows && c >= 0 && c < cols) grid[r][c] = ch
}
for (const e of ents) {
  const o = e.keys.origin; if (!o) continue
  const [x, y, z] = o.split(/\s+/).map(Number)
  if (z < z0 || z > z1) continue
  const cn = e.keys.classname
  let ch = '*'
  if (cn === 'info_player_start') ch = 'S'
  else if (cn === 'info_player_coop') ch = 's'
  else if (cn === 'target_changelevel') ch = 'E'
  else if (cn.startsWith('key_')) ch = 'K'
  else if (cn.startsWith('monster_')) ch = 'M'
  else if (cn === 'misc_teleporter_dest') ch = 'T'
  mark(ch, x, y)
}

console.log(`topdown ${process.argv[2]} cell=${cell} z=[${z0},${z1}] ${cols}x${rows}`)
for (let r = rows - 1; r >= 0; r--) console.log(grid[r].join(''))
