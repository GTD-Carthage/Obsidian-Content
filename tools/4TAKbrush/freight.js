// Authoring recipe for the editable 128-unit freight module. Run explicitly
// to regenerate the .map; the level builder only reads the finished prefab.
'use strict'
const fs = require('node:fs')
const path = require('node:path')
const lines = []
const detail = 1 << 27
const trim = detail | 64 // CONTENTS_MIST: visible, outside player collision mask
function entity(classname, props, draw) {
  lines.push('{', `"classname" "${classname}"`)
  for (const [k,v] of Object.entries(props)) lines.push(`"${k}" "${v}"`)
  if (draw) draw()
  lines.push('}')
}
function box(x,y,z,X,Y,Z,tex,flags=detail) {
  const a=[x,y,z], b=[X,y,z], c=[x,Y,z], d=[X,Y,z]
  const e=[x,y,Z], f=[X,y,Z], g=[x,Y,Z]
  lines.push('{')
  for (const [p,q,r,axis] of [[e,g,f,2],[a,b,c,2],[a,e,b,1],[c,d,g,1],[a,c,e,0],[b,f,d,0]]) {
    const u=axis===0?'0 1 0':'1 0 0', v=axis===2?'0 -1 0':'0 0 -1'
    // Align each switch to the center of a 32-unit pushbutton tile.
    const control = flags===0 && (tex==='lbutt5_3' || tex===hazard && Z-z===32)
    const du=control ? 16-(axis===0?y+Y:x+X)/2 : 0
    const dv=control ? 16+(axis===2?y+Y:z+Z)/2 : 0
    lines.push([p,q,r].map(pt=>`( ${pt.join(' ')} )`).join(' ')+
      ` e1u1/${tex} [ ${u} ${du} ] [ ${v} ${dv} ] 0 1 1 ${flags} 0 0`)
  }
  lines.push('}')
}
const steel='metal1_1', beam='support1_1', hazard='yellow1_2', lamp='baselt_2'
const stops=[16,128,256]
entity('worldspawn',{mapversion:220},()=>{
  // Keep pursuing monsters out of the moving deck and its crush zone.
  box(0,0,0,128,128,332,steel,detail | 0x20000)
  for (const y of [0,116]) {
    for (const x of [8,104]) {
      box(x,y,0,x+16,y+12,336,beam)
      for (const z of [0,120,248,320]) box(x-3,y?114:0,z,x+19,y?128:14,z+12,hazard,trim)
    }
    box(0,y,336,128,y+12,352,beam)
    box(60,y,0,68,y+12,336,steel)
  }
  for (const x of [8,104]) box(x,12,336,x+16,116,352,steel)
  box(24,52,340,104,76,348,beam)
  box(32,56,336,96,72,340,lamp)
  for (const h of stops) {
    box(16,116,h+16,112,128,h+68,steel)
    // One, two and three illuminated pips above each destination switch.
    for (let j=0;j<3;j++) for (let i=0;i<=j;i++) {
      const x=30+32*j+6*i-3*j
      box(x,113,h+56,x+4,116,h+62,lamp,trim)
    }
    box(100,0,h+12,120,16,h+60,steel)
    box(108,0,h+60,120,16,h+66,lamp,trim)
  }
  box(8,0,24,28,16,76,steel)
})
const base='__AUTO___freight'
entity('func_train',{targetname:base,target:base+'_0',speed:96,dmg:10},()=>{
  box(4,20,4,124,108,12,steel,0)
  box(12,20,12,116,108,16,'wplat1_2',0)
  for (const x of [4,116]) box(x,20,12,x+8,108,16,hazard,0)
})
entity('trigger_elevator',{origin:'64 64 300',targetname:base+'_control',target:base})
function button(stop,angle,boxArgs,selector) {
  // All freight buttons are pushable by touch: no health (shooting a
  // selector cannot fire it) and no targetname (a targetname disables
  // touch, and +use is not consumed server-side). lip/speed/wait give
  // the push animation. Car selectors carry movewith=<train> so the
  // single destination panel rides with the car (requires the patched
  // 4TAK-dll that registers the movewith spawn field).
  entity('func_button',{angle,lip:5,wait:1,speed:56,target:base+'_control',
    pathtarget:base+'_'+stop,...(selector?{movewith:base}:{})},()=>box(...boxArgs,selector?'lbutt5_3':hazard,0))
}
stops.forEach((h,i)=>{
  entity('path_corner',{origin:`4 20 ${h-12}`,targetname:base+'_'+i,wait:-1})
  button(i,180,[120,0,h+20,128,18,h+52],false)
  if (!i) button(i,0,[0,0,36,8,18,68],false)
})
// Single destination panel rides with the car: authored at the lowest
// stop; movewith offsets it by the train's travel from there. The shaft
// wall pips at each stop align just above the panel at that floor.
for (let j=0;j<3;j++) {
  const x=20+j*32
  button(j,90,[x,108,stops[0]+26,x+24,116,stops[0]+50],true)
}
fs.writeFileSync(path.join(__dirname,'../../games/4TAK/fabs/architecture/freight.map'),lines.join('\n')+'\n')
