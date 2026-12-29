// Check effective texels per world unit on the actual Valve 220 face plane.
// Usage: node tools/4TAKbrush/check_density.js map1.map [map2.map ...]
'use strict'
const fs = require('node:fs')
const dot = (a,b) => a.reduce((sum,x,i) => sum+x*b[i],0)
const sub = (a,b) => a.map((x,i) => x-b[i])
const cross = (a,b) => a.map((_,i) => a[(i+1)%3]*b[(i+2)%3]-a[(i+2)%3]*b[(i+1)%3])
if (process.argv.length < 3) throw Error('Missing Valve 220 map')
for (const file of process.argv.slice(2)) {
  let faces=0, worst=0
  const lines=fs.readFileSync(file,'utf8').split(/\r?\n/)
  for (const [index,line] of lines.entries()) {
    if (!/^\s*\(/.test(line)) continue
    const parts = line.trim().split(/\s+/)
    const nums = i => parts.slice(i,i+3).map(Number)
    const a=nums(1), b=nums(6), c=nums(11)
    const normal=cross(sub(b,a),sub(c,a))
    const n=normal.map(x=>x/Math.hypot(...normal))
    const u=nums(17), v=nums(23)
    const err=Math.max(Math.abs(dot(u,u)-1),Math.abs(dot(v,v)-1),
      Math.abs(dot(u,v)),Math.abs(dot(u,n)),Math.abs(dot(v,n)),
      Math.abs(Number(parts[29])-1),Math.abs(Number(parts[30])-1))
    if (!(err<1e-5)) throw Error(`${file}:${index+1}: non-unit or skewed frame (${err}): ${line}`)
    worst=Math.max(worst,err)
    faces++
  }
  if (!faces) throw Error(`${file}: no faces`)
  console.log(`${file}: ${faces} faces at 1x, max error ${worst.toExponential(2)}`)
}
