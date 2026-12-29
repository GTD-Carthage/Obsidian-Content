// Class probe: list brushes of entities of a given classname whose
// bbox overlaps an XY rectangle (e.g. func_wall void seals around a
// .pts leak path that worldspawn brushes do not explain).
//
//   node tools/4TAKbrush/probe_class.js <map> <x1> <y1> <x2> <y2> [classname]
//
// classname defaults to func_wall.
const { ents, bbox } = require('./parse.js')
const usage = 'usage: node probe_class.js <map> <x1> <y1> <x2> <y2> [classname]'
const [x1, y1, x2, y2] = process.argv.slice(3, 7).map(Number)
const classname = process.argv[7] || 'func_wall'
if (process.argv.length < 7 || [x1, y1, x2, y2].some(Number.isNaN)) { console.error(usage); process.exit(2) }
let n = 0
for (const e of ents) {
  if (e.keys.classname !== classname) continue
  for (const b of e.brushes) {
    const bb = bbox(b)
    if (bb && bb.mx[0] > x1 && bb.mn[0] < x2 && bb.mx[1] > y1 && bb.mn[1] < y2) {
      console.log(classname, 'mn', bb.mn.map(v => Math.round(v)).join(','), 'mx', bb.mx.map(v => Math.round(v)).join(','))
      n++
    }
  }
}
console.log(classname, 'brushes in region:', n)
