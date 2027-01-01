// node check_storeys.js path/to/4TAK_01.map path/to/LOGS.txt
// Check the final exported solids, independently of the planner's span list.
const fs = require('node:fs');
const assert = require('node:assert/strict');
const {ents, plane, dot} = require('./parse');
const log = fs.readFileSync(process.argv[3], 'utf8');
const plans = [...log.matchAll(/4TAK storeys: (.+?) grid=128x128x192 xy=(-?\d+),(-?\d+)\.\.(-?\d+),(-?\d+) floors=(-?\d+)\/(-?\d+) clear=(\d+)\/(\d+) stair=(\d+)/g)];
assert(plans.length, 'No storey generated');
const world = ents.find(e => e.keys.classname === 'worldspawn');
const solids = world.brushes.map(b => b.map(f => plane(f.pts)).filter(Boolean));
const solid = p => solids.some(b => b.every(f => dot(f.n,p) <= f.d + 0.001));
let probes = 0;
function walk(x,y,z) {
  assert(solid([x,y,z-1]), `missing floor at ${x},${y},${z}`);
  for (const h of [1,48,96,127])
    assert(!solid([x,y,z+h]), `blocked at ${x},${y},${z+h}`);
  probes++;
}
// A reroll may leave older plans in the log. One stack per level.
const [,path,...values] = plans.at(-1);
const [x,y,X,Y,base,upper,below,above,dir] = values.map(Number);
assert.equal(upper-base,192);
assert.equal(below,144);
assert(above>=144);
assert.equal((X-x)*(Y-y), (path.split(' -> ').length-1)*256*256);
for (let i=x+64;i<X;i+=128) for (let j=y+64;j<Y;j+=128) {
  walk(i,j,base);
  walk(i,j,upper);
  assert(solid([i,j,upper-47]), 'missing slab underside');
}
const horizontal = dir===2 || dir===8;
const edge = ({2:y,4:x,6:X,8:Y})[dir];
const sign = dir===2 || dir===4 ? -1 : 1;
const point = (u,d) => horizontal ? [u,edge+sign*d] : [edge+sign*d,u];
const centers = [];
for (let u=(horizontal?x:y)+128;u<(horizontal?X:Y);u+=256)
  if (!solid([...point(u,-8),upper+48])) centers.push(u);
assert.equal(centers.length,1,'expected one stair entrance');
if (X-x===512 || Y-y===512) {
  for (const off of [-104,104]) {
    const cx=(x+X)/2, cy=(y+Y)/2;
    assert(solid([cx+(horizontal?0:off),cy+(horizontal?off:0),upper+48]),
      'missing divider jamb');
  }
}
for (const offset of [-95,0,95]) {
  const u = centers[0]+offset;
  walk(...point(u,-8),upper);
  for (let i=0;i<12;i++) walk(...point(u,12+i*24),upper-i*16);
  walk(...point(u,384),base);
  if (X-x===512 || Y-y===512) {
    const cx=(x+X)/2, cy=(y+Y)/2;
    walk(cx+(horizontal?0:offset),cy+(horizontal?offset:0),upper);
  }
}
for (const name of path.split(' -> ').slice(1)) {
  const nav = [...log.matchAll(new RegExp(`NAV: ${name} reachable (\\d+)/(\\d+) direct, (\\d+)/(\\d+) final`,'g'))].at(-1);
  assert(nav && Number(nav[4])>0 && nav[3]===nav[4], `unreachable ${name}`);
  console.log(nav[0]);
}
console.log(`${path}: ${probes} floor and headroom probes passed`);
