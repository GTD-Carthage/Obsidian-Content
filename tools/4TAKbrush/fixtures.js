// Optional authoring recipe. Running this replaces the three native fixtures.
'use strict'
const fs=require('node:fs'), path=require('node:path')
const shell='metal1_4', rim='support1_3', lens='baselt_2'
function fixture(name,origin,power,color,draw) {
  const lines=['{','"classname" "worldspawn"','"mapversion" "220"']
  function block(x,y,z,X,Y,Z,tex,lit=-1) {
    const a=[x,y,z],b=[X,y,z],c=[x,Y,z],d=[X,Y,z],e=[x,y,Z],f=[X,y,Z],g=[x,Y,Z]
    lines.push('{')
    const sides=[[e,g,f],[a,b,c],[a,e,b],[c,d,g],[a,c,e],[b,f,d]]
    sides.forEach((side,i)=>{
      const u=i<4?'1 0 0':'0 1 0',v=i<2?'0 -1 0':'0 0 -1'
      const flags=i===lit?'1 350':'0 0'
      lines.push(side.map(p=>`( ${p.join(' ')} )`).join(' ')+
        ` e1u1/${tex} [ ${u} ${i<4?-x:-y} ] [ ${v} ${i<2?Y:Z} ] 0 1 1 134217728 ${flags}`)
    })
    lines.push('}')
  }
  draw(block)
  lines.push('}','{','"classname" "light"',`"origin" "${origin}"`,`"light" "${power}"`,
    `"_color" "${color}"`,'}')
  fs.writeFileSync(path.join(__dirname,'../../games/4TAK/fabs/architecture',name+'.map'),lines.join('\n')+'\n')
}
// +Y faces the room. The hood and lens stay inside the wall relief.
fixture('sconce','12 28 24',205,'1 0.78 0.54',b=>{
  b(0,0,0,24,4,48,shell)
  b(4,4,6,20,7,42,lens,3)
  b(0,4,42,24,8,48,rim)
})
// Local origin centered at the bottom. The emitter sits below the twin tubes.
fixture('ceiling_twin','0 0 -20',255,'0.82 0.91 1',b=>{
  b(-32,-16,6,32,16,12,shell)
  for(const x of [-32,26]) b(x,-16,0,x+6,16,6,rim)
  for(const y of [-12,4]) b(-26,y,2,26,y+8,6,lens,1)
})
// Street lamp facing +Y, with a protected footing and a cantilevered head.
fixture('yard_post','0 22 80',310,'1 0.76 0.5',b=>{
  b(-10,-10,0,10,10,8,rim)
  b(-7,-7,8,7,7,28,'yellow1_2')
  b(-4,-4,28,4,4,108,shell)
  b(-6,-6,94,6,6,104,rim)
  b(-5,4,101,5,34,108,rim)
  b(-12,10,96,12,34,101,shell)
  b(-9,13,93,9,31,96,lens,1)
})
