// Make an independent Valve 220 inspection map and 4TAK WAL textures.
// Usage: node inspect_textures.js build/maps/4TAK_01.map inspection_mod
'use strict'
const fs = require('node:fs')
const path = require('node:path')
const [, , input, output, assets = input && path.resolve(path.dirname(input), '../_tak4assets')] = process.argv
if (!output) throw Error('Expected input.map output_mod [extracted_baseq2]')
const palette = fs.readFileSync(path.join(assets, 'pics/colormap.pcx')).subarray(-768)
const folder = path.join(output, 'textures/intent')
fs.mkdirSync(folder, {recursive:true})
fs.mkdirSync(path.join(output, 'maps'), {recursive:true})

// Five-bit rows, top to bottom. Keep strokes legible at the first mip.
const font = {
  1:[4,12,4,4,4,4,14], 2:[14,17,1,2,4,8,31], 3:[30,1,1,14,1,1,30],
  A:[14,17,17,31,17,17,17], B:[30,17,17,30,17,17,30], C:[15,16,16,16,16,16,15],
  D:[30,17,17,17,17,17,30], E:[31,16,16,30,16,16,31], F:[31,16,16,30,16,16,16],
  G:[15,16,16,23,17,17,15], H:[17,17,17,31,17,17,17], I:[31,4,4,4,4,4,31],
  J:[7,2,2,2,2,18,12], K:[17,18,20,24,20,18,17], L:[16,16,16,16,16,16,31],
  M:[17,27,21,21,17,17,17], N:[17,25,25,21,19,19,17], O:[14,17,17,17,17,17,14],
  P:[30,17,17,30,16,16,16], Q:[14,17,17,17,21,18,13], R:[30,17,17,30,20,18,17],
  S:[15,16,16,14,1,1,30], T:[31,4,4,4,4,4,4], U:[17,17,17,17,17,17,14],
  V:[17,17,17,17,17,10,4], W:[17,17,17,21,21,21,10], X:[17,17,10,4,10,17,17],
  Y:[17,17,10,4,4,4,4], Z:[31,1,2,4,8,16,31]
}
const colors = {
  wall:'586679', floor:'366c68', ceiling:'76628a', slope:'965f39', frame:'a67938',
  console:'206586', light:'dfc06c', grille:'486058', rock:'805e48', glass:'448ca8',
  door:'ab6333', blue_key:'184faf', red_key:'ad3028', yellow_key:'d29c25',
  lift:'976126', rotor:'953c28', button:'b83b32', train:'873e66',
  call:'e4a228', stop1:'246688', stop2:'247256', stop3:'984627',
  freight:'a26324', hazard:'b6832a', tread:'457472'
}
function nearest(rgb) {
  let best, cost=Infinity
  for (let i=0;i<255;i++) {
    const d=rgb.reduce((sum,v,k)=>sum+(v-palette[i*3+k])**2,0)
    if (d<cost) { best=i; cost=d }
  }
  return best
}
function tile(role, name, flags) {
  const rgb=colors[role].match(/../g).map(n=>parseInt(n,16))
  const pixels=Buffer.alloc(128*128,nearest(rgb))
  const ink=nearest([18,22,27]), white=nearest([242,240,224])
  const grid=nearest(rgb.map(v=>v*1.24+12))
  const primary=nearest(rgb.map(v=>v*0.48+124))
  function rect(x,y,w,h,c) {
    for (let j=y;j<y+h;j++) pixels.fill(c,128*j+x,128*j+x+w)
  }
  for(let i=0;i<128;i+=16) {
    rect(i,0,1,128,grid)
    rect(0,i,128,1,grid)
  }
  for(let i=0;i<128;i+=64) {
    rect(i,0,3,128,ink); rect(0,i,128,3,ink)
    rect(i,0,2,128,primary); rect(0,i,128,2,primary)
  }
  rect(0,0,128,3,ink); rect(0,0,3,128,ink)
  // Arrow toward the top of the texture; short tick marks on the U axis.
  for(let i=0;i<10;i++) rect(64-i,10+i,2*i+1,1,white)
  rect(62,20,5,12,white)
  for(let i=16;i<128;i+=16) rect(i,3,2,5,white)
  const label=role.replace('_',' ').toUpperCase()
  rect(3,31,125,26,ink)
  for (const [i,ch] of [...label].entries()) {
    if(ch===' ') continue
    font[ch].forEach((row,y)=>{
      for(let x=0;x<5;x++) if(row & (16>>x))
        rect(66-label.length*6+i*12+x*2,37+y*2,2,2,white)
    })
  }
  if (role==='call' || role.startsWith('stop')) {
    const glyph=font[role==='call'?'C':role.at(-1)]
    for(let y=0;y<128;y+=32) for(let x=0;x<128;x+=32) {
      rect(x,y,32,32,ink)
      rect(x+5,y+5,22,22,nearest(rgb))
      rect(x+5,y+5,22,2,primary)
      glyph.forEach((row,j)=>{
        for(let i=0;i<5;i++) if(row & (16>>i)) rect(x+11+i*2,y+9+j*2,2,2,white)
      })
    }
  }
  const header=Buffer.alloc(100)
  header.write('intent/'+name)
  header.writeInt32LE(128,32); header.writeInt32LE(128,36)
  flags.copy(header,88)
  const parts=[header,pixels]
  header.writeInt32LE(100,40)
  let offset=100+pixels.length
  for(let level=1;level<=3;level++) {
    const size=128>>level, mip=Buffer.alloc(size*size), prev=parts.at(-1)
    const cache=new Map()
    for(let j=0;j<mip.length;j++) {
      const p=(j%size)*2+Math.floor(j/size)*4*size
      const ids=[prev[p],prev[p+1],prev[p+2*size],prev[p+2*size+1]]
      const key=ids.join()
      if(!cache.has(key)) cache.set(key,nearest([0,1,2].map(k=>ids.reduce((s,i)=>s+palette[i*3+k],0)/4)))
      mip[j]=cache.get(key)
    }
    header.writeInt32LE(offset,40+4*level)
    offset+=mip.length
    parts.push(mip)
  }
  fs.writeFileSync(path.join(folder,name+'.wal'),Buffer.concat(parts))
}
const made=new Map()
function material(role,flags=Buffer.alloc(12)) {
  const id=role+flags.toString('hex')
  if(!made.has(id)) {
    const name=flags.some(Boolean)?role+'_'+made.size:role
    tile(role,name,flags)
    made.set(id,'intent/'+name)
  }
  return made.get(id)
}
for(const role of Object.keys(colors)) material(role)
const source=fs.readFileSync(input,'utf8')
const locks=new Map()
for(const entity of source.split(/^}/m)) {
  if(entity.includes('"classname" "trigger_key"'))
    locks.set(entity.match(/^"target" "(.+)"/m)?.[1],entity.match(/^"item" "(.+)"/m)?.[1])
}
const headers=new Map()
let classname, key, stop, selector, freight
const map=source.replace(/^.*$/gm,line=>{
  const pair=line.match(/^"(\w+)" "([^"]*)"/)
  if(pair) {
    if(pair[1]==='classname') { classname=pair[2]; key=null; stop=null; selector=false; freight=false }
    if(pair[1]==='angle') selector=pair[2]==='90' // car selectors face the player; calls use 0/180
    if(pair[1]==='pathtarget') stop=pair[2].match(/_freight_([012])$/)?.[1]
    if(pair[1]==='targetname') freight=pair[2].endsWith('_freight')
    if(pair[1]==='key') key=pair[2]
    if(pair[1]==='targetname' && locks.has(pair[2])) key=locks.get(pair[2])
  }
  const face=line.match(/^((?:\( [^)]+\) ){3})(\S+) \[/)
  if(!face || /^(trigger_|func_areaportal)/.test(classname)) return line
  const tex=face[2]
  if(!/^[\w/-]+$/.test(tex) || /sky|water|lava|slime|clip|trigger|origin|nodraw|portal/i.test(tex)) return line
  if(!headers.has(tex)) {
    const file=path.join(assets,'textures',tex+'.wal')
    headers.set(tex,fs.existsSync(file)?fs.readFileSync(file).subarray(0,100):Buffer.alloc(100))
  }
  const header=headers.get(tex)
  if(header[56] || (header.readInt32LE(88)&(4|8|128)) || (header.readInt32LE(92)&56)) return line
  const [x,y,z,a,b,c,d,e,f]=face[1].match(/[-+.\deE]+/g).map(Number)
  const nz=(a-x)*(e-y)-(b-y)*(d-x)
  let role=!nz?'wall':z!==c||z!==f?'slope':nz<0?'floor':'ceiling'
  if(/support/.test(tex)) role='frame'
  if(/yellow1_/.test(tex)) role='hazard'
  if(/wplat/.test(tex)) role='tread'
  if(/rocks/.test(tex)) role='rock'
  if(/comp/.test(tex)) role='console'
  if(/grate/.test(tex)) role='grille'
  if(/window/.test(tex)) role='glass'
  if(/baselt|wslt|citlit/.test(tex) || header.readInt32LE(88)&1) role='light'
  if(classname.startsWith('func_door')) role=({key_blue_key:'blue_key',key_red_key:'red_key',key_yellow_key:'yellow_key'})[key]||'door'
  if(/^func_plat/.test(classname)) role='lift'
  if(classname==='func_rotating') role='rotor'
  if(classname==='func_button') role='button'
  if(classname==='func_button' && stop!=null) role=selector?'stop'+(Number(stop)+1):'call'
  if(classname==='func_train') role=freight?(role==='hazard'?'hazard':'freight'):'train'
  return face[1]+material(role,header.subarray(88))+line.slice(face[1].length+tex.length)
})
const dest=path.join(output,'maps',path.basename(input,'.map')+'_intent.map')
fs.writeFileSync(dest,map)
console.log(`${made.size} WALs; ${dest}`)
