// QA for q2tool QBSPs. Report static light origins and baked RGB samples.
// node tools/4TAKbrush/check_lighting.js maps/4TAK_01.bsp [...]
'use strict'
const fs=require('node:fs')
const files=process.argv.slice(2).filter(f=>f!=='--verbose')
if(!files.length) throw Error('Expected one or more .bsp files')
for(const file of files) {
  const b=fs.readFileSync(file)
  if(b.toString('ascii',0,4)!=='QBSP') throw Error('Expected extended QBSP: '+file)
  const lump=i=>b.subarray(b.readInt32LE(8+i*8),b.readInt32LE(8+i*8)+b.readInt32LE(12+i*8))
  const planes=lump(1),nodes=lump(4),leaves=lump(8),rgb=lump(7)
  function solid(p) {
    let n=0
    while(n>=0) {
      const plane=nodes.readInt32LE(n*44)*20
      const d=p.reduce((s,v,i)=>s+v*planes.readFloatLE(plane+i*4),-planes.readFloatLE(plane+12))
      n=nodes.readInt32LE(n*44+(d>=0?4:8))
    }
    return leaves.readInt32LE((-1-n)*52)&1
  }
  let lights=0, colored=0, blocked=0, oldColor=0
  for(const [entity] of lump(0).toString('latin1').matchAll(/\{[^{}]*\}/g)) {
    if(!/"classname"\s+"light"/.test(entity)) continue
    lights++
    if(/"_color"/.test(entity)) colored++
    if(/"color"/.test(entity)) oldColor++
    const p=entity.match(/"origin"\s+"([^"]+)"/)[1].split(/\s+/).map(Number)
    if(solid(p)) {
      blocked++
      if(process.argv.includes('--verbose')) console.log('solid:',p)
    }
  }
  let dim=0, clipped=0, sum=0
  for(let i=0;i<rgb.length;i+=3) {
    const peak=Math.max(rgb[i],rgb[i+1],rgb[i+2])
    sum+=peak
    if(peak<20) dim++
    if(peak>=254) clipped++
  }
  console.log(`${file}: ${lights} lights (${colored} tinted, ${blocked} in solid leaves, ${oldColor} legacy colors)`)
  if(rgb.length) {
    const n=rgb.length/3
    console.log(`  ${n} RGB samples, mean peak ${(sum/n).toFixed(1)}, dim ${(100*dim/n).toFixed(1)}%, saturated ${(100*clipped/n).toFixed(1)}%`)
  }
  if(!rgb.length || oldColor || blocked) process.exitCode=1
}
