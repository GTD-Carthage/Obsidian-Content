const fs=require('fs'),path=require('path');
const {ents,bbox}=require('./parse.js');
const mapPath=process.argv[2], root=process.argv[3];
const wal={};
function walk(d){for(const f of fs.readdirSync(d)){const p=path.join(d,f);const st=fs.statSync(p);if(st.isDirectory())walk(p);else if(p.toLowerCase().endsWith('.wal')){const b=fs.readFileSync(p);const rel=path.relative(root,p).replace(/\\/g,'/').replace(/^textures\//,'').replace(/\.wal$/i,'');wal[rel.toLowerCase()]=[b.readInt32LE(88),b.readInt32LE(92),b.readInt32LE(96)];}}}
walk(root);
function eff(tex,flags){
  let [fl,cont,val]=wal[tex.toLowerCase()]||[0,0,0];
  let surf=fl;
  if(flags){cont=flags[0];surf=flags[1];val=flags[2];}
  if(surf & (0x10|0x20|0x100000)){cont|=0x8000000; if(cont&1){cont&=~1;cont|=2;}}
  if(cont & (0x10000|0x20000|0x40000)) cont|=0x8000000;
  if(!(cont & ((0x4|0x8|0x10|0x20|1|2)-1 |0x10000|0x20000|0x40000|0x1000))) cont|=1;
  return cont;
}
const W=ents.find(e=>e.keys.classname==='worldspawn');
let mixed=[], byset={}, bytex={};
for(let i=0;i<W.brushes.length;i++){
  const sides=W.brushes[i];
  const cs=sides.map(s=>eff(s.tex,s.flags));
  const set=[...new Set(cs)];
  if(set.length>1){
    mixed.push([i,sides.map(s=>s.tex.replace(/^.*\//,'')+(s.flags?'['+s.flags[0]+']':'')).join(',')]);
    byset[set.join('/')]=(byset[set.join('/')]||0)+1;
    const key=sides.map(s=>s.tex.replace(/^.*\//,'')).sort().join('+');
    bytex[key]=(bytex[key]||0)+1;
  }
}
console.log('mixed brushes',mixed.length);
console.log('by content set:',byset);
console.log('by texture combo:',Object.entries(bytex).sort((a,b)=>b[1]-a[1]).slice(0,20));
for(const m of mixed.slice(0,10)) console.log(m[0],m[1]);