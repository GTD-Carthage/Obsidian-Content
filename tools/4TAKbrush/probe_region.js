// Region probe: list worldspawn brushes and entities overlapping an
// XY rectangle (from a q2tool .pts leak trace, for example).
//
//   node tools/4TAKbrush/probe_region.js <map> <x1> <y1> <x2> <y2>
//
// Prints brush index, first-face texture and true bbox (plane
// intersections via parse.js), sorted by bottom z, then entities
// whose origin lies in the region (expanded, z -100..300).
const { ents, bbox } = require('./parse.js')
const usage = 'usage: node probe_region.js <map> <x1> <y1> <x2> <y2>'
const [x1, y1, x2, y2] = process.argv.slice(3).map(Number)
if (process.argv.length < 7 || [x1, y1, x2, y2].some(Number.isNaN)) { console.error(usage); process.exit(2) }
const W = ents.find(e => e.keys.classname === 'worldspawn')
const boxes = W.brushes.map((b, i) => ({ i, bb: bbox(b), tex: b[0]?.tex })).filter(x => x.bb)
const hits = boxes.filter(({ bb }) => bb.mx[0] > x1 && bb.mn[0] < x2 && bb.mx[1] > y1 && bb.mn[1] < y2)
  .sort((a, b) => a.bb.mn[2] - b.bb.mn[2])
for (const { i, bb, tex } of hits)
  console.log(' brush', i, tex || '', 'mn', bb.mn.map(v => Math.round(v)).join(','), 'mx', bb.mx.map(v => Math.round(v)).join(','))
console.log('--- entities in region')
for (const e of ents) {
  const o = e.keys.origin; if (!o) continue
  const p = o.split(/\s+/).map(Number)
  if (p[0] > x1 - 200 && p[0] < x2 + 200 && p[1] > y1 - 200 && p[1] < y2 + 200 && p[2] > -100 && p[2] < 300)
    console.log(' ', e.keys.classname, o)
}
