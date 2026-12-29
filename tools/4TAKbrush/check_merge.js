// Compare two exports of the SAME generated layout, with and without the
// final 4TAK world merge. No sampling: subtract boxes in both directions.
const assert = require('node:assert/strict');
const {ents: before, readMap, plane} = require('./parse');
const after = readMap(process.argv[3]);

function classify(brushes) {
  const boxes = new Map(), other = [];
  for (const sides of brushes) {
    const bounds = [], style = [];
    for (const side of sides) {
      const p = plane(side.pts);
      if (!p) break;
      const axis = p.n.findIndex(x => Math.abs(x) === 1);
      if (axis < 0 || p.n.some((x,i) => i !== axis && x !== 0)) break;
      const slot = 2*axis + Number(p.n[axis] > 0);
      bounds[slot] = side.pts[0][axis];
      style[slot] = [side.tex, side.flags, side.uv];
    }
    if (sides.length !== 6 || Object.keys(bounds).length !== 6) {
      other.push(JSON.stringify(sides));
      continue;
    }
    const key = JSON.stringify(style);
    if (!boxes.has(key)) boxes.set(key, []);
    boxes.get(key).push(bounds);
  }
  return {boxes, other:other.sort()};
}

function subtract(a,b) {
  for (const i of [0,2,4]) {
    if (a[i] >= b[i+1] || a[i+1] <= b[i]) return [a];
  }
  const core = a.slice(), rest = [];
  for (const i of [0,2,4]) {
    if (core[i] < b[i]) {
      const left = core.slice();
      left[i+1] = core[i] = b[i];
      rest.push(left);
    }
    if (core[i+1] > b[i+1]) {
      const right = core.slice();
      right[i] = core[i+1] = b[i+1];
      rest.push(right);
    }
  }
  return rest;
}

function covered(source, target) {
  for (const [style, boxes] of source) {
    for (const box of boxes) {
      let rest = [box];
      for (const cover of target.get(style) || []) {
        rest = rest.flatMap(piece => subtract(piece, cover));
        if (!rest.length) break;
      }
      assert.equal(rest.length, 0, `Unmatched volume ${box} with faces ${style}`);
    }
  }
}

const a = classify(before[0].brushes), b = classify(after[0].brushes);
assert.deepEqual(before.slice(1), after.slice(1), 'Non-world entities changed');
assert.deepEqual(a.other, b.other, 'Non-box geometry changed');
covered(a.boxes,b.boxes);
covered(b.boxes,a.boxes);
console.log(`Equivalent world geometry and face attributes: ${before[0].brushes.length} -> ${after[0].brushes.length} brushes`);
