// node tools/4TAKbrush/check_sky.js path/to/4TAK_01.map
// Check projected shared edges, including partial joins and diagonals.
// A .map has no room graph: inspect reported pairs for intervening walls
// or sky floors before treating a mismatch as a visible ceiling step.
const {ents, bbox, plane, dot} = require('./parse');
const world = ents.find(e => e.keys.classname === 'worldspawn');
const eps = 1e-5;
const lines = new Map();
let slabs = 0, joins = 0, errors = 0;

function report(message) {
  if (++errors <= 10) console.error(message);
}

for (const [id, brush] of world.brushes.entries()) {
  const sky = brush.filter(f => (f.flags?.[1] & 4) || /\/sky1$/i.test(f.tex));
  if (!sky.some(f => plane(f.pts).n[2] < -1 + eps)) continue;
  const {mn, mx, vs} = bbox(brush);
  const bottom = mn[2], top = mx[2];
  slabs++;
  if (Math.abs(top - bottom - 16) > eps)
    report(`brush ${id}: sky z=${bottom}..${top} (expected 16 units)`);

  for (const face of brush) {
    const {n, d} = plane(face.pts);
    if (Math.abs(n[2]) > eps) continue;
    const sign = (Math.abs(n[0]) > eps ? n[0] : n[1]) > 0 ? 1 : -1;
    const key = [n[0], n[1], d].map(v => Math.round(sign * v / eps)).join(',');
    const points = vs.filter(v => Math.abs(dot(n, v) - d) < eps)
      .map(v => sign * (n[0] * v[1] - n[1] * v[0]));
    const start = Math.min(...points), end = Math.max(...points);
    if (end - start < eps) continue;
    if (!lines.has(key)) lines.set(key, []);
    const edges = lines.get(key);
    for (const e of edges) {
      if (e.sign === sign || Math.min(end, e.end) - Math.max(start, e.start) <= eps) continue;
      joins++;
      if (Math.abs(bottom - e.bottom) > eps || Math.abs(top - e.top) > eps)
        report(`brushes ${e.id}/${id}: sky z=${e.bottom}..${e.top} vs ${bottom}..${top}`);
    }
    edges.push({id, sign, start, end, bottom, top});
  }
}
console.log(`${process.argv[2]}: ${slabs} sky slabs, ${joins} shared edges, ${errors} mismatches`);
if (errors) process.exitCode = 1;
