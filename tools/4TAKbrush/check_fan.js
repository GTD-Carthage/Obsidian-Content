// Check a map containing one of the 4TAK ceiling fans. Optional second
// argument: "service" or "guarded" to require a specific installation.
const assert = require('node:assert/strict');
const {ents,bbox} = require('./parse');
const world = ents[0].brushes.map(bbox);
const fans = ents.filter(e => e.keys.classname === 'func_rotating' && e.brushes.length === 5);
assert.ok(fans.length, 'No five-brush rotor');
for (const fan of fans) {
  const [x,y,z] = fan.keys.origin.split(/\s+/).map(Number);
  assert.equal(Number(fan.keys.spawnflags) & 13, 1, 'Expected active Z-axis rotor');
  assert.ok(Number(fan.keys.speed) > 0);
  const parts = fan.brushes.map(bbox);
  const hub = parts.find(b => b.mn[2] === z-8 && b.mx[2] === z+8);
  assert.ok(hub, 'Pivot height differs from hub');
  assert.deepEqual(hub.mn, [x-10,y-10,z-8]);
  assert.deepEqual(hub.mx, [x+10,y+10,z+8]);
  const radius = Math.max(...parts.flatMap(b => b.vs.map(v => Math.hypot(v[0]-x,v[1]-y))));
  assert.ok(radius < 40 && radius > 36, 'Blade sweep does not fit the chase');
  // Test a cylinder enclosing the rotor at every angle against world AABBs.
  for (const {mn,mx} of world) {
    if (mx[2] <= z-8 || mn[2] >= z+8) continue;
    const dx = Math.max(mn[0]-x, x-mx[0], 0);
    const dy = Math.max(mn[1]-y, y-mx[1], 0);
    assert.ok(Math.hypot(dx,dy) >= radius, `Obstruction at ${mn}..${mx}`);
  }
  const guarded = world.some(b => b.mn[2] === z-24 && b.mx[2] === z-20 &&
    b.mn[0] > x-40 && b.mx[0] < x+40 && b.mn[1] === y-40 && b.mx[1] === y+40);
  const type = guarded ? 'guarded' : 'service';
  if (process.argv[3]) assert.equal(type, process.argv[3]);
  if (!guarded) {
    const passage = world.filter(b => b.mn[0] < x+40 && b.mx[0] > x-40 &&
      b.mn[1] < y+80 && b.mx[1] > y-80);
    const floor = Math.max(...passage.map(b => b.mx[2]).filter(t => t <= z-88));
    assert.ok(Number.isFinite(floor), 'No floor under chase');
    assert.ok(passage.every(b => b.mx[2] <= floor || b.mn[2] >= z-24),
      'Blocked service passage');
    console.log(`Service clearance: 80 wide, ${z-24-floor} high`);
  }
  console.log(`${type} rotor at ${x},${y},${z}: radius ${radius.toFixed(2)}, sweep clear`);
}
